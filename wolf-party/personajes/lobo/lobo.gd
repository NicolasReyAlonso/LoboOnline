class_name Lobo
extends Personaje
## El lobo (modelo de juego lobo_v35 del repo Lobo, con sus 9 animaciones). El movimiento y el salto son los de
## Personaje; aquí van sus animaciones, el zarpazo y el rugido.
##
##   accion_principal: zarpazo (alterna brazo derecho / izquierdo) · accion_secundaria: rugir
##
## Las animaciones del .glb son "en el sitio": el script mueve el cuerpo y el AnimationTree (montado en código en
## _crear_arbol) pone la pose. En el juego, el árbol se puede ver en Remoto > Lobo > AnimationTree.
##
##   output <- accion (OneShot) <- estados (máquina de estados)
##                     ^ shot: accion_tipo (rugir | zarpazo_izq | zarpazo_der)
##   estados:  suelo (ver Marchas) · saltar · saltar_carrera · caer (bucle) · pisar_suelo
## Acciones: quieto, de cuerpo entero (y no te mueves hasta que acaban); moviéndote, solo de cintura para arriba.

signal golpe(posicion: Vector3)   ## un zarpazo llega a su punto de golpe
signal rugido(posicion: Vector3)  ## el rugido llega a su punto más fuerte

# Zancada (m por ciclo, dos pasos) de cada ciclo: pipeline/animaciones.py, GAITS. Velocidad = zancada / duración:
# andar 1,04 m/s, trotar 2,31 m/s, correr 4,05 m/s (export/lobo_v35/informe.json).
const ZANCADA := {&"andar": 1.25, &"trotar": 1.85, &"correr": 2.70}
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

@export_group("Animación")
@export var respiracion_periodo := 3.4  ## s
@export var respiracion_amplitud := 0.35 ## fracción de "coger aire" del rugido

var arbol: AnimationTree
var reproduccion: AnimationNodeStateMachinePlayback
var _accion_nodo: AnimationNodeOneShot

var accion: StringName = &""       # acción en curso ("" = ninguna)
var accion_cuerpo_entero := false
var _accion_t := 0.0
var _accion_duracion := 0.0
var _accion_efecto_hecho := false
var _accion_pendiente: StringName = &""
var _pendiente_t := 0.0
var _siguiente_der := true
var _duraciones := {}


func _preparar_modelo() -> void:
	marchas = Marchas.new(anim_player, ZANCADA)
	_ocultar_piel_cubierta()
	_crear_animaciones_extra()
	_crear_arbol()
	golpe.connect(func(_p: Vector3) -> void: sacudida.emit(0.025, 0.25))
	rugido.connect(func(_p: Vector3) -> void: sacudida.emit(0.06, 1.0))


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
	var suelo := marchas.crear_arbol(&"extra/reposo")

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
	_animar_marchas(0.0)
	arbol.advance(0.0)  # pose de reposo desde el primer fotograma (si no, se ve un instante la T-pose)


# --- lo que pide Personaje --------------------------------------------------------------------------------------

func _poner_estado(estado: StringName) -> void:
	reproduccion.travel(estado)


func _animar_marchas(v: float) -> void:
	marchas.actualizar(arbol, "parameters/estados/suelo/", v)


func _salto(con_carrerilla: bool) -> Array:
	if con_carrerilla:
		return [&"saltar_carrera", SALTO_IMPULSO_S - SALTO_CARRERA_DESDE]
	return [&"saltar", SALTO_IMPULSO_S]


func _salto_acabado() -> bool:
	return _salto_t + (SALTO_CARRERA_DESDE if _salto_con_carrerilla else 0.0) >= _duraciones[&"saltar"] - 0.05


func _duracion_aterrizaje() -> float:
	return _duraciones[&"pisar_suelo"] - FUNDIDO[&"suelo"]


func _bloqueado() -> bool:
	if accion != &"" and accion_cuerpo_entero and _accion_t < _accion_duracion - ACCION_FUNDIDO_SALIDA:
		return true
	return super()


func _antes_de_moverse(delta: float) -> void:
	_actualizar_accion(delta)


func _accion_pulsada(cual: StringName) -> void:
	if cual == &"accion_principal":
		_pedir_accion(&"zarpazo_der" if _siguiente_der else &"zarpazo_izq")
		_siguiente_der = not _siguiente_der
	else:
		_pedir_accion(&"rugir")


func info() -> String:
	var txt := super() + "\n"
	if accion != &"":
		txt += "acción: %s (%s)  %.2f / %.2f s" % [accion, "cuerpo entero" if accion_cuerpo_entero else "torso",
			_accion_t, _accion_duracion]
	else:
		txt += "acción: -"
	return txt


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
