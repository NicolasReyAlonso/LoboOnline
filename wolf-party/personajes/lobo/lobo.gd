class_name Lobo
extends CharacterBody3D
## Lobo controlable (modelo de juego lobo_v35 del repo Lobo, con sus 9 animaciones) para probar las animaciones.
##
##   WASD trotar · Mayús + WASD correr · Ctrl + WASD andar · Espacio saltar
##   clic izquierdo: zarpazo (alterna brazo derecho / izquierdo) · clic derecho: rugir
##
## Las animaciones del .glb son "en el sitio": este script mueve el cuerpo y el AnimationTree (montado en código en
## _crear_arbol) pone la pose. En el juego, el árbol se puede ver en Remoto > Lobo > AnimationTree.
##
##   output <- accion (OneShot) <- estados (máquina de estados)
##                     ^ shot: accion_tipo (rugir | zarpazo_izq | zarpazo_der)
##   estados:  suelo · saltar · saltar_carrera · caer (bucle) · pisar_suelo
##   suelo:    en_marcha (Blend2: reposo <-> marchas)
##             marchas (Blend3, sync): andar | trotar | correr, cada una tras su TimeScale (ritmo_*)
##
## Marchas: los tres ciclos empiezan igual (fase 0 = la pezuña izquierda toca el suelo), así que se reproducen a la
## vez, sincronizados, y se funden según la velocidad real del cuerpo. El ritmo (ciclos por segundo) es
## velocidad / zancada, con la zancada interpolada entre las de los ciclos: la pezuña apoyada no patina ni al acelerar.
## Acciones: quieto, de cuerpo entero (y no te mueves hasta que acaban); moviéndote, solo de cintura para arriba.

signal golpe(posicion: Vector3)   ## un zarpazo llega a su punto de golpe
signal rugido(posicion: Vector3)  ## el rugido llega a su punto más fuerte

# Zancada (m por ciclo, dos pasos) de cada ciclo: pipeline/animaciones.py, GAITS. Velocidad = zancada / duración:
# andar 1,04 m/s, trotar 2,31 m/s, correr 4,05 m/s (export/lobo_v35/informe.json).
const ZANCADA := {&"andar": 1.25, &"trotar": 1.85, &"correr": 2.70}
const MARCHAS: Array[StringName] = [&"andar", &"trotar", &"correr"]
const ACCIONES: Array[StringName] = [&"rugir", &"zarpazo_izq", &"zarpazo_der"]

const SALTO_IMPULSO_S := 0.4        # saltar: los cascos dejan el suelo (informe.json, impulso_s)
const SALTO_CARRERA_DESDE := 0.3    # salto con carrerilla: se empieza aquí, sin la preparación agachado
const ZARPAZO_GOLPE_S := 0.5        # zarpazo_*: las garras cruzan por delante (informe.json, golpe_s)
const RUGIDO_FUERTE_S := 0.6        # rugir: boca abierta del todo
const RESPIRAR_HASTA_S := 1.0 / 3.0 # rugir: fin de "coger aire" (fotograma 10); el reposo respira hacia esa pose

# Fundido al entrar en cada estado de la máquina de estados (s)
const FUNDIDO := {&"suelo": 0.3, &"saltar": 0.12, &"saltar_carrera": 0.15, &"caer": 0.3, &"pisar_suelo": 0.06}
const ACCION_FUNDIDO_ENTRADA := 0.15
const ACCION_FUNDIDO_SALIDA := 0.3

enum Fase { SUELO, PREPARA_SALTO, AIRE, ATERRIZA }

## Rig de cámara: su giro (eje Y) decide hacia dónde es "adelante".
@export var camara: Node3D

@export_group("Movimiento")
@export var aceleracion := 7.0          ## m/s² al arrancar / cambiar de marcha
@export var frenado := 9.0              ## m/s² al soltar o bajar de marcha
@export var velocidad_giro := 9.0       ## lo rápido que el modelo se encara hacia donde vas
@export var gravedad := 18.0
@export var altura_salto := 1.3         ## m
@export var control_aire := 0.3         ## fracción de la aceleración que queda en el aire
@export var empuje_cajas := 6.0

@export_group("Animación")
@export var respiracion_periodo := 3.4  ## s
@export var respiracion_amplitud := 0.35 ## fracción de "coger aire" del rugido

@onready var modelo: Node3D = $Modelo
@onready var anim_player: AnimationPlayer = $Modelo/AnimationPlayer

var arbol: AnimationTree
var reproduccion: AnimationNodeStateMachinePlayback
var _accion_nodo: AnimationNodeOneShot

var fase := Fase.SUELO
var estado_anim: StringName = &"suelo"
var marcha: StringName = &"trotar"
var rapidez := 0.0          # velocidad horizontal real (m/s)
var mezcla_marchas := -1.0  # -1 andar, 0 trotar, 1 correr
var ritmo := 0.0            # ciclos por segundo de la marcha

var _hay_entrada := false
var _salto_t := 0.0
var _salto_impulso_en := 0.0
var _salto_con_carrerilla := false
var _impulsado := false
var _tiempo_en_aire := 0.0
var _aterriza_t := 0.0

var accion: StringName = &""       # acción en curso ("" = ninguna)
var accion_cuerpo_entero := false
var _accion_t := 0.0
var _accion_duracion := 0.0
var _accion_efecto_hecho := false
var _accion_pendiente: StringName = &""
var _pendiente_t := 0.0
var _siguiente_der := true
var _duraciones := {}


func _ready() -> void:
	floor_snap_length = 0.3
	_ocultar_piel_cubierta()
	_crear_animaciones_extra()
	_crear_arbol()


# --- preparación -------------------------------------------------------------------------------------------------

## El cuerpo lleva aparte (material M_Cuerpo_Cubierto) las caras tapadas por el calzoncillo: se ocultan para que la
## piel no asome a través de la tela al moverse.
func _ocultar_piel_cubierta() -> void:
	var cuerpo := modelo.find_child("Lobo_Cuerpo", true, false) as MeshInstance3D
	if cuerpo == null:
		return
	var sombreador := Shader.new()
	sombreador.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never;\n" \
		+ "void vertex() { POSITION = vec4(0.0, 0.0, -2.0, 1.0); }\nvoid fragment() { discard; }\n"
	var oculto := ShaderMaterial.new()
	oculto.shader = sombreador
	for s in cuerpo.mesh.get_surface_count():
		var m := cuerpo.mesh.surface_get_material(s)
		if m and m.resource_name == "M_Cuerpo_Cubierto":
			cuerpo.set_surface_override_material(s, oculto)


## Dos animaciones que el .glb no trae, hechas con las suyas (biblioteca "extra" del AnimationPlayer):
##   reposo:          la pose de pie con la que empiezan todas las acciones, respirando (va y viene hacia el
##                    "coger aire" del rugido).
##   saltar_carrera:  saltar desde SALTO_CARRERA_DESDE (con carrerilla no se agacha antes).
func _crear_animaciones_extra() -> void:
	var lib := AnimationLibrary.new()
	lib.add_animation(&"reposo", _respiracion(anim_player.get_animation(&"rugir")))
	lib.add_animation(&"saltar_carrera", _recortar(anim_player.get_animation(&"saltar"), SALTO_CARRERA_DESDE))
	anim_player.add_animation_library(&"extra", lib)
	for n in [&"saltar", &"caer", &"pisar_suelo"] + ACCIONES:
		_duraciones[n] = anim_player.get_animation(n).length
	_duraciones[&"saltar_carrera"] = lib.get_animation(&"saltar_carrera").length


func _pose(a: Animation, t: float) -> Array:
	var p := []
	for i in a.get_track_count():
		match a.track_get_type(i):
			Animation.TYPE_POSITION_3D: p.append(a.position_track_interpolate(i, t))
			Animation.TYPE_ROTATION_3D: p.append(a.rotation_track_interpolate(i, t))
			Animation.TYPE_SCALE_3D: p.append(a.scale_track_interpolate(i, t))
			_: p.append(null)
	return p


## Animación vacía con las mismas pistas de hueso que a. Devuelve [animación, índices de a que tienen pista].
func _vacia_como(a: Animation, duracion: float) -> Array:
	var n := Animation.new()
	n.length = duracion
	n.step = a.step
	var indices := []
	for i in a.get_track_count():
		var tipo := a.track_get_type(i)
		if tipo in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			var j := n.add_track(tipo)
			n.track_set_path(j, a.track_get_path(i))
			n.track_set_interpolation_type(j, a.track_get_interpolation_type(i))
			indices.append(i)
	return [n, indices]


func _poner_pose(n: Animation, indices: Array, t: float, pose: Array) -> void:
	for j in indices.size():
		var v = pose[indices[j]]
		match n.track_get_type(j):
			Animation.TYPE_POSITION_3D: n.position_track_insert_key(j, t, v)
			Animation.TYPE_ROTATION_3D: n.rotation_track_insert_key(j, t, v)
			Animation.TYPE_SCALE_3D: n.scale_track_insert_key(j, t, v)


func _recortar(a: Animation, desde: float) -> Animation:
	var duracion := a.length - desde
	var r := _vacia_como(a, duracion)
	var pasos := int(round(duracion / a.step))
	for k in pasos + 1:
		var t := minf(k * a.step, duracion)
		_poner_pose(r[0], r[1], t, _pose(a, desde + t))
	return r[0]


func _respiracion(rugir: Animation) -> Animation:
	var de_pie := _pose(rugir, 0.0)
	var aire := _pose(rugir, RESPIRAR_HASTA_S)
	var r := _vacia_como(rugir, respiracion_periodo)
	var n: Animation = r[0]
	n.loop_mode = Animation.LOOP_LINEAR
	var pasos := 48
	for k in pasos + 1:
		var t := respiracion_periodo * k / pasos
		var w := respiracion_amplitud * (0.5 - 0.5 * cos(TAU * k / pasos))
		var pose := []
		for i in de_pie.size():
			var a = de_pie[i]
			var b = aire[i]
			if a is Quaternion:
				pose.append((a as Quaternion).slerp(b, w))
			elif a is Vector3:
				pose.append((a as Vector3).lerp(b, w))
			else:
				pose.append(a)
		_poner_pose(n, r[1], t, pose)
	return n


func _nodo_anim(nombre: StringName) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = nombre
	return a


func _crear_arbol() -> void:
	# suelo: reposo <-> las tres marchas sincronizadas
	var suelo := AnimationNodeBlendTree.new()
	suelo.add_node(&"reposo", _nodo_anim(&"extra/reposo"), Vector2(0, -160))
	var marchas := AnimationNodeBlend3.new()
	marchas.sync = true  # las tres avanzan siempre, también con peso 0: siguen en fase
	suelo.add_node(&"marchas", marchas, Vector2(560, 120))
	for i in MARCHAS.size():
		var m := MARCHAS[i]
		suelo.add_node(m, _nodo_anim(m), Vector2(0, 40 + 140 * i))
		suelo.add_node(StringName("ritmo_" + m), AnimationNodeTimeScale.new(), Vector2(280, 40 + 140 * i))
		suelo.connect_node(StringName("ritmo_" + m), 0, m)
		suelo.connect_node(&"marchas", i, StringName("ritmo_" + m))  # 0 "-blend" andar, 1 "in" trotar, 2 "+blend" correr
	suelo.add_node(&"en_marcha", AnimationNodeBlend2.new(), Vector2(800, 0))
	suelo.connect_node(&"en_marcha", 0, &"reposo")
	suelo.connect_node(&"en_marcha", 1, &"marchas")
	suelo.connect_node(&"output", 0, &"en_marcha")

	# estados: suelo y aire, todos conectados entre sí (travel() va directo con el fundido del estado destino)
	var estados := AnimationNodeStateMachine.new()
	estados.add_node(&"suelo", suelo, Vector2(300, 100))
	estados.add_node(&"saltar", _nodo_anim(&"saltar"), Vector2(600, 0))
	estados.add_node(&"saltar_carrera", _nodo_anim(&"extra/saltar_carrera"), Vector2(600, 200))
	estados.add_node(&"caer", _nodo_anim(&"caer"), Vector2(900, 100))
	estados.add_node(&"pisar_suelo", _nodo_anim(&"pisar_suelo"), Vector2(600, 350))
	var nombres: Array[StringName] = [&"suelo", &"saltar", &"saltar_carrera", &"caer", &"pisar_suelo"]
	for a in nombres:
		for b in nombres:
			if a == b:
				continue
			var transicion := AnimationNodeStateMachineTransition.new()
			transicion.xfade_time = FUNDIDO[b]
			estados.add_transition(a, b, transicion)
	var inicio := AnimationNodeStateMachineTransition.new()
	inicio.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	estados.add_transition(&"Start", &"suelo", inicio)

	# acciones por encima: OneShot con filtro de cintura para arriba (se activa solo si te mueves)
	var raiz := AnimationNodeBlendTree.new()
	raiz.add_node(&"estados", estados, Vector2(0, 0))
	var tipo := AnimationNodeTransition.new()
	tipo.input_count = ACCIONES.size()
	for i in ACCIONES.size():
		tipo.set_input_name(i, ACCIONES[i])
		raiz.add_node(ACCIONES[i], _nodo_anim(ACCIONES[i]), Vector2(0, 200 + 140 * i))
	raiz.add_node(&"accion_tipo", tipo, Vector2(300, 300))
	for i in ACCIONES.size():
		raiz.connect_node(&"accion_tipo", i, ACCIONES[i])
	_accion_nodo = AnimationNodeOneShot.new()
	_accion_nodo.fadein_time = ACCION_FUNDIDO_ENTRADA
	_accion_nodo.fadeout_time = ACCION_FUNDIDO_SALIDA
	var esqueleto := modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ruta_esqueleto := String(modelo.get_path_to(esqueleto))
	for b in esqueleto.get_bone_count():
		var hueso := esqueleto.get_bone_name(b)
		if hueso in ["Root", "Hips"] or hueso.contains("Leg") or hueso.contains("Foot") or hueso.contains("Toes"):
			continue
		_accion_nodo.set_filter_path(NodePath(ruta_esqueleto + ":" + hueso), true)
	raiz.add_node(&"accion", _accion_nodo, Vector2(600, 0))
	raiz.connect_node(&"accion", 0, &"estados")
	raiz.connect_node(&"accion", 1, &"accion_tipo")
	raiz.connect_node(&"output", 0, &"accion")

	arbol = AnimationTree.new()
	arbol.name = "AnimationTree"
	arbol.tree_root = raiz
	add_child(arbol)
	arbol.anim_player = arbol.get_path_to(anim_player)
	arbol.root_node = arbol.get_path_to(modelo)  # las pistas son "Lobo_Esqueleto/Skeleton3D:<hueso>" desde el modelo
	arbol.active = true
	reproduccion = arbol.get(&"parameters/estados/playback")
	reproduccion.start(&"suelo")
	_actualizar_marchas(0.0)
	arbol.advance(0.0)  # pose de reposo desde el primer fotograma (si no, se ve un instante la T-pose)


# --- bucle ---------------------------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"zarpazo"):
		_pedir_accion(&"zarpazo_der" if _siguiente_der else &"zarpazo_izq")
		_siguiente_der = not _siguiente_der
	elif event.is_action_pressed(&"rugir"):
		_pedir_accion(&"rugir")


func _physics_process(delta: float) -> void:
	var estaba_en_suelo := is_on_floor()
	_actualizar_accion(delta)

	# entrada, relativa a la cámara
	var entrada := Input.get_vector(&"mover_izquierda", &"mover_derecha", &"mover_adelante", &"mover_atras")
	var dir := Vector3(entrada.x, 0.0, entrada.y)
	if camara:
		dir = dir.rotated(Vector3.UP, camara.global_rotation.y)
	if _bloqueado():
		dir = Vector3.ZERO
	_hay_entrada = dir.length_squared() > 0.0001
	if Input.is_action_pressed(&"correr"):
		marcha = &"correr"
	elif Input.is_action_pressed(&"caminar"):
		marcha = &"andar"
	else:
		marcha = &"trotar"
	var objetivo := Vector3.ZERO
	if _hay_entrada:
		objetivo = dir.normalized() * _velocidad_de(marcha) * minf(entrada.length(), 1.0)

	# velocidad horizontal
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var acel := aceleracion if objetivo.length_squared() >= hv.length_squared() else frenado
	if not estaba_en_suelo:
		acel *= control_aire
	hv = hv.move_toward(objetivo, acel * delta)
	velocity.x = hv.x
	velocity.z = hv.z

	# vertical: gravedad y salto
	if not estaba_en_suelo:
		velocity.y -= gravedad * delta
	if Input.is_action_just_pressed(&"saltar") and estaba_en_suelo and not _bloqueado() \
			and (fase == Fase.SUELO or (fase == Fase.ATERRIZA and _aterriza_t > 0.1)):
		_empezar_salto(hv.length())
	if fase == Fase.PREPARA_SALTO:
		_salto_t += delta
		if _salto_t >= _salto_impulso_en:
			velocity.y = sqrt(2.0 * gravedad * altura_salto)
			_impulsado = true
			fase = Fase.AIRE
			_tiempo_en_aire = 0.0
	elif fase == Fase.AIRE:
		_salto_t += delta

	move_and_slide()
	_empujar_cuerpos(delta)
	var en_suelo := is_on_floor()

	# encararse hacia donde se va (+Z del modelo = delante)
	if _hay_entrada:
		var yaw := atan2(dir.x, dir.z)
		modelo.rotation.y = lerp_angle(modelo.rotation.y, yaw, 1.0 - exp(-velocidad_giro * delta))

	rapidez = Vector2(velocity.x, velocity.z).length()
	_actualizar_fase(delta, en_suelo)
	_actualizar_marchas(rapidez)


func _velocidad_de(m: StringName) -> float:
	return ZANCADA[m] / anim_player.get_animation(m).length


func _bloqueado() -> bool:
	if accion != &"" and accion_cuerpo_entero and _accion_t < _accion_duracion - ACCION_FUNDIDO_SALIDA:
		return true
	return fase == Fase.PREPARA_SALTO and not _salto_con_carrerilla


func _empezar_salto(v: float) -> void:
	fase = Fase.PREPARA_SALTO
	_salto_t = 0.0
	_impulsado = false
	_salto_con_carrerilla = v > 1.5
	if _salto_con_carrerilla:
		_salto_impulso_en = SALTO_IMPULSO_S - SALTO_CARRERA_DESDE
		_viajar(&"saltar_carrera")
	else:
		_salto_impulso_en = SALTO_IMPULSO_S
		_viajar(&"saltar")


func _actualizar_fase(delta: float, en_suelo: bool) -> void:
	match fase:
		Fase.SUELO:
			if en_suelo:
				_tiempo_en_aire = 0.0
				_viajar(&"suelo")
			else:
				_tiempo_en_aire += delta
				if _tiempo_en_aire > 0.15:  # se ha caído de un borde (no por un bache)
					fase = Fase.AIRE
					_salto_t = 999.0
					_viajar(&"caer")
		Fase.PREPARA_SALTO:
			pass
		Fase.AIRE:
			_tiempo_en_aire += delta
			if en_suelo and velocity.y <= 0.0:
				if _impulsado or _tiempo_en_aire > 0.35:
					fase = Fase.ATERRIZA
					_aterriza_t = 0.0
					_viajar(&"pisar_suelo")
				else:
					fase = Fase.SUELO
					_viajar(&"suelo")
				_impulsado = false
			elif estado_anim in [&"saltar", &"saltar_carrera"]:
				var t_anim := _salto_t + (SALTO_CARRERA_DESDE if _salto_con_carrerilla else 0.0)
				if t_anim >= _duraciones[&"saltar"] - 0.05:
					_viajar(&"caer")
		Fase.ATERRIZA:
			_aterriza_t += delta
			if not en_suelo:
				fase = Fase.SUELO  # vuelve a comprobar el borde
			elif _aterriza_t >= _duraciones[&"pisar_suelo"] - FUNDIDO[&"suelo"] or (_hay_entrada and _aterriza_t >= 0.22):
				fase = Fase.SUELO
				_viajar(&"suelo")


func _viajar(estado: StringName) -> void:
	if estado == estado_anim:
		return
	estado_anim = estado
	reproduccion.travel(estado)


## Mezcla y ritmo de las marchas según la velocidad real (m/s).
func _actualizar_marchas(v: float) -> void:
	var va := _velocidad_de(&"andar")
	var vt := _velocidad_de(&"trotar")
	var vc := _velocidad_de(&"correr")
	var zancada: float
	if v <= va:
		mezcla_marchas = -1.0
		zancada = ZANCADA[&"andar"]
	elif v <= vt:
		var w := inverse_lerp(va, vt, v)
		mezcla_marchas = w - 1.0
		zancada = lerpf(ZANCADA[&"andar"], ZANCADA[&"trotar"], w)
	elif v <= vc:
		var w := inverse_lerp(vt, vc, v)
		mezcla_marchas = w
		zancada = lerpf(ZANCADA[&"trotar"], ZANCADA[&"correr"], w)
	else:
		mezcla_marchas = 1.0
		zancada = ZANCADA[&"correr"]
	ritmo = v / zancada
	arbol.set(&"parameters/estados/suelo/marchas/blend_amount", mezcla_marchas)
	arbol.set(&"parameters/estados/suelo/en_marcha/blend_amount", smoothstep(0.05, 0.7, v))
	for m in MARCHAS:
		# misma fase para las tres: cada una avanza "ritmo" ciclos por segundo
		arbol.set(StringName("parameters/estados/suelo/ritmo_%s/scale" % m), ritmo * anim_player.get_animation(m).length)


# --- acciones ------------------------------------------------------------------------------------------------------

func _pedir_accion(nombre: StringName) -> void:
	if _puede_empezar_accion():
		_empezar_accion(nombre)
	else:
		_accion_pendiente = nombre  # se guarda un momento, para encadenar
		_pendiente_t = 0.4


func _puede_empezar_accion() -> bool:
	return accion == &"" or _accion_t >= _accion_duracion - ACCION_FUNDIDO_SALIDA


func _empezar_accion(nombre: StringName) -> void:
	var quieto := fase == Fase.SUELO and rapidez < 0.35 and not _hay_entrada
	_accion_nodo.filter_enabled = not quieto
	arbol.set(&"parameters/accion_tipo/transition_request", String(nombre))
	arbol.set(&"parameters/accion/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	accion = nombre
	accion_cuerpo_entero = quieto
	_accion_t = 0.0
	_accion_duracion = _duraciones[nombre]
	_accion_efecto_hecho = false


func _actualizar_accion(delta: float) -> void:
	if accion != &"":
		_accion_t += delta
		if not _accion_efecto_hecho:
			if accion == &"rugir" and _accion_t >= RUGIDO_FUERTE_S:
				_accion_efecto_hecho = true
				_onda_rugido()
			elif accion != &"rugir" and _accion_t >= ZARPAZO_GOLPE_S:
				_accion_efecto_hecho = true
				_golpe_zarpazo(accion == &"zarpazo_der")
		if _accion_t >= _accion_duracion:
			accion = &""
	if _accion_pendiente != &"":
		_pendiente_t -= delta
		if _pendiente_t <= 0.0:
			_accion_pendiente = &""
		elif _puede_empezar_accion():
			_empezar_accion(_accion_pendiente)
			_accion_pendiente = &""


## Zarpazo: empuja lo que haya delante, en el sentido del barrido (el brazo derecho cruza hacia la izquierda).
func _golpe_zarpazo(brazo_derecho: bool) -> void:
	var frente := modelo.global_basis.z.normalized()
	var izquierda := modelo.global_basis.x.normalized()  # +X del modelo = izquierda del personaje
	var barrido := izquierda if brazo_derecho else -izquierda
	var centro := global_position + frente * 1.1 + Vector3.UP * 1.2
	golpe.emit(centro)
	for cuerpo in get_tree().get_nodes_in_group(&"empujable"):
		var rb := cuerpo as RigidBody3D
		if rb == null:
			continue
		var d := rb.global_position - global_position
		d.y = 0.0
		if d.length() < 2.6 and d.normalized().dot(frente) > 0.2:
			rb.apply_central_impulse((frente * 5.0 + barrido * 3.0 + Vector3.UP * 3.0) * rb.mass)


## Rugido: onda que empuja lo que haya cerca, más cuanto más cerca.
func _onda_rugido() -> void:
	rugido.emit(global_position + Vector3.UP * 1.8)
	for cuerpo in get_tree().get_nodes_in_group(&"empujable"):
		var rb := cuerpo as RigidBody3D
		if rb == null:
			continue
		var d := rb.global_position - global_position
		d.y = 0.0
		var dist := d.length()
		if dist < 6.0 and dist > 0.01:
			var fuerza := (1.0 - dist / 6.0) * 6.0
			rb.apply_central_impulse((d / dist * fuerza + Vector3.UP * fuerza * 0.4) * rb.mass)


## Las cajas no se mueven solas al chocar con un CharacterBody3D: se empujan aquí.
func _empujar_cuerpos(delta: float) -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var rb := c.get_collider() as RigidBody3D
		if rb:
			var n := -c.get_normal()
			n.y = 0.0
			rb.apply_central_impulse(n.normalized() * empuje_cajas * minf(rb.mass, 60.0) * delta)


## Resumen para el HUD de pruebas.
func info() -> String:
	var nombre_marcha := "andar"
	if mezcla_marchas > 0.5:
		nombre_marcha = "correr"
	elif mezcla_marchas > -0.5:
		nombre_marcha = "trotar"
	var txt := "estado: %s   fase: %s\n" % [reproduccion.get_current_node(), Fase.keys()[fase]]
	txt += "velocidad: %.2f m/s   pide: %s   marchas: %s (%+.2f)   ritmo: %.2f ciclos/s\n" \
		% [rapidez, marcha, nombre_marcha, mezcla_marchas, ritmo]
	if accion != &"":
		txt += "acción: %s (%s)  %.2f / %.2f s" % [accion, "cuerpo entero" if accion_cuerpo_entero else "torso",
			_accion_t, _accion_duracion]
	else:
		txt += "acción: -"
	return txt
