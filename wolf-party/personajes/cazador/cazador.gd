class_name Cazador
extends Personaje
## El cazador (modelo de juego cazador_v84 del repo lobo-characters, con sus armas). El movimiento y el salto son los
## de Personaje; aquí van su montaje (físicas de la camisa, el pelo y el equipo, ojos, armas), sus animaciones y las tres
## armas, que lleva siempre una en la mano:
##
##   hacha:     clic izq. / RT  hachazo (sin apuntar)
##   escopeta:  clic der. / LT  apuntar (mira ancha) · clic izq. / RT  disparar (8 perdigones, poco alcance) · 2 cartuchos
##   rifle:     clic der. / LT  apuntar (mira fina, la cámara cierra) · clic izq. / RT  disparar (lejos) y palanca · 7 balas
##   rueda / cruceta izq.-der.: cambiar de arma (coge la nueva de la espalda) · R / X: recargar (también si se dispara sin
##   balas; el rifle mete bala a bala, y disparar o apuntar lo corta tras la que esté metiendo)
##   en el aire, contra un canto: se agarra solo (Personaje, «bordillos»). Colgado, Espacio / A sube y Ctrl / B suelta.
##   En el canto guarda el arma (las dos manos agarradas) y al volver al suelo la coge otra vez
##
## Apuntando se anda hacia cualquier lado mirando al frente, como la bruja: las piernas van hacia donde se va (o de
## espaldas) y el tronco se contragira (comun/torso.gd); además se inclina con la cámara para que el arma siga la mira.
## Los tiros salen del centro de la pantalla (rayos desde la cámara).
##
## Árbol de animación (montado en _crear_arbol):
##   output <- arriba (Blend2, de cintura para arriba) <- estados (piernas: suelo, saltos, caídas, caerse, levantarse)
##                                                    <- brazos (lo que hace con el arma, BRAZOS)
## Derribado, "arriba" baja a 0 y manda el cuerpo entero (caerse, levantarse).

signal disparo(origen: Vector3, direccion: Vector3, impactos: Array)   ## para colgar efectos (fogonazo, trazas)
signal hachazo(posicion: Vector3)                                      ## el filo llega abajo

const Montaje = preload("montaje.gd")
const Torso = preload("res://comun/torso.gd")
const MODELO := "res://personajes/cazador/modelo"

const ARMAS: Array[StringName] = [&"hacha", &"escopeta", &"rifle"]
const VELOCIDADES := {&"andar": 1.083, &"trotar": 2.4, &"correr": 4.2}   ## m/s sin que patinen los pies
# tiempos (s) de cazador/export/cazador_v84/informe.json en lobo-characters
const SALTO_DESPEGUE := 0.28
const SALTO_FIN := 0.533
const ATERRIZAJE_FIN := 0.533
const SALTO_C_DESPEGUE := 0.12
const SALTO_C_FIN := 0.233
const ATERRIZAJE_C_FIN := 0.30
const GOLPE_HACHA_S := 0.56          ## hachazo: el filo abajo
const ENTRAN_CARTUCHOS_S := 1.34     ## recargar_escopeta: los dos cartuchos dentro
const ENTRA_BALA_S := 0.50           ## recargar_rifle_cartucho: la bala dentro

const ESTADOS := ["suelo", "saltar", "saltar_corriendo", "caer", "caer_corriendo", "aterrizar", "aterrizar_corriendo",
	"caerse", "levantarse", "aturdido", "agarrarse", "colgado", "subir", "encaramarse", "colgado_lateral_der", "colgado_lateral_izq"]
## Las medidas de sus animaciones de los cantos (lobo-characters, cazador/pipeline/bordillos.py; export/cazador_v84/informe.json)
const BORDILLOS := {"pared_m": 0.42, "canto_m": 1.98, "encaramarse_canto_m": 0.92, "arriba_m": 0.52, "radio_capsula_m": 0.4,
	"lateral_anim_m_s": 0.7}   # y lo que avanza por el canto en un ciclo de colgado_lateral_der / _izq (0,42 m en 0,6 s)
## Aturdido (ver Mareo): sin soltar el arma; los brazos van con el tronco
const MAREO := {"periodo": 1.8, "baja": 0.06, "abre": 0.03, "vaiven": 0.045, "cadera": 6.0, "encorva": 13.0, "tronco": 12.0, "cuelga": 4.0, "cabeza": 14.0,
	"brazos": 0.0}
const BRAZOS := ["guardia_hacha", "hachazo", "coger_hacha",
	"porte_escopeta", "encarar_escopeta", "apuntar_escopeta", "disparar_escopeta", "coger_escopeta", "recargar_escopeta",
	"porte_rifle", "encarar_rifle", "apuntar_rifle", "disparar_rifle", "coger_rifle",
	"recargar_rifle_empieza", "recargar_rifle_cartucho", "recargar_rifle_cartucho_b", "recargar_rifle_acaba",
	"aturdido_hacha", "aturdido_escopeta", "aturdido_rifle"]
# las de una vez, y a qué pasan al acabar (las demás son bucles)
const DESPUES := {"hachazo": "guardia_hacha", "coger_hacha": "guardia_hacha",
	"coger_escopeta": "porte_escopeta", "encarar_escopeta": "apuntar_escopeta", "disparar_escopeta": "apuntar_escopeta",
	"recargar_escopeta": "porte_escopeta",
	"coger_rifle": "porte_rifle", "encarar_rifle": "apuntar_rifle", "disparar_rifle": "apuntar_rifle",
	"recargar_rifle_empieza": "recargar_rifle_cartucho", "recargar_rifle_cartucho": "recargar_rifle_cartucho_b",
	"recargar_rifle_cartucho_b": "recargar_rifle_cartucho", "recargar_rifle_acaba": "porte_rifle"}

@export_group("Armas")
## por arma de fuego: balas del cargador, perdigones por tiro, semiángulo de dispersión (rad), alcance y desde dónde
## pierden fuerza (m), daño por perdigón, empuje (m/s por perdigón), y la cámara al apuntar (fov, sensibilidad)
@export var escopeta := {"cargador": 2, "perdigones": 8, "abertura": 0.06, "alcance": 28.0, "caida": 8.0,
	"danio": 5.0, "empuje": 1.3, "fov": 50.0, "sensibilidad": 0.6, "sacudida": 0.035}
@export var rifle := {"cargador": 7, "perdigones": 1, "abertura": 0.0, "alcance": 220.0, "caida": 220.0,
	"danio": 32.0, "empuje": 3.5, "fov": 24.0, "sensibilidad": 0.32, "sacudida": 0.02}
@export var danio_hacha := 30.0
@export var empuje_hacha := 6.0
@export var alcance_hacha := 2.3

var montaje: Dictionary
var torso := Torso.new()
var arbol: AnimationTree
var arma: StringName = &"hacha"
var balas := {&"escopeta": 2, &"rifle": 7}
var brazos := "guardia_hacha"        ## lo que hacen ahora (BRAZOS)
var apuntando := false

var _estado := "suelo"
var _brazos_t := 0.0
var _hecho := false                  # el momento de la animación de brazos (golpe, cartuchos dentro) ya ha pasado
var _cortar_recarga := false
var _piernas := 0.0
var _de_espaldas := false
var _arriba := 1.0
var _levantandose := -1.0
var _en_canto := false               # en un canto: sin arma en la mano


## Su ragdoll (Ragdoll.activar): la mano derecha lleva el arma que tenga, que si no se queda tiesa en el aire.
const RAGDOLL := {"objetos": [{"hueso": "RightHand", "malla": "Cazador_Hacha"},
		{"hueso": "RightHand", "malla": "Cazador_Escopeta"}, {"hueso": "RightHand", "malla": "Cazador_Rifle"}]}


func _preparar_modelo() -> void:
	ragdoll_ajustes = RAGDOLL
	var zancadas := {}
	for m in Marchas.NOMBRES:
		zancadas[m] = VELOCIDADES[m] * anim_player.get_animation(m).length
	marchas = Marchas.new(anim_player, zancadas)
	montaje = Montaje.montar(modelo, MODELO)
	torso.name = "Torso"
	montaje.esqueleto.add_child(torso)
	montaje.esqueleto.move_child(torso, 0)          # antes que los ojos y las físicas
	_crear_animaciones_extra()
	_crear_arbol()
	Montaje.arma(montaje, "Hacha")
	balas = {&"escopeta": int(escopeta.cargador), &"rifle": int(rifle.cargador)}


# filtra un nodo de mezcla a las pistas de "Spine" y lo que cuelga de él (también el arma y sus piezas)
func _de_cintura_arriba(nodo: AnimationNode, sk: Skeleton3D) -> void:
	nodo.filter_enabled = true
	for nombre in BRAZOS:
		var anim := anim_player.get_animation(_anim(nombre))
		for i in anim.get_track_count():
			var ruta := anim.track_get_path(i)
			var hueso := sk.find_bone(ruta.get_concatenated_subnames())
			while hueso >= 0:
				if sk.get_bone_name(hueso) == "Spine":
					nodo.set_filter_path(ruta, true)
					break
				hueso = sk.get_bone_parent(hueso)


func _anim(nombre: String) -> String:
	if nombre.begins_with("aturdido"):
		return "extra/" + nombre
	return "recargar_rifle_cartucho" if nombre == "recargar_rifle_cartucho_b" else nombre


# aturdido: las piernas, desde el reposo, y los brazos, desde cómo lleva cada arma
func _crear_animaciones_extra() -> void:
	var lib := AnimationLibrary.new()
	for par in [["aturdido", "reposo"], ["aturdido_hacha", "guardia_hacha"], ["aturdido_escopeta", "porte_escopeta"], ["aturdido_rifle", "porte_rifle"]]:
		lib.add_animation(par[0], Mareo.crear(anim_player.get_animation(par[1]), montaje.esqueleto, MAREO))
	anim_player.add_animation_library(&"extra", lib)


func _crear_arbol() -> void:
	var raiz := AnimationNodeBlendTree.new()
	var estados := AnimationNodeTransition.new()
	estados.xfade_time = 0.15
	for e in ESTADOS:
		estados.add_input(e)
		if e == "suelo":
			raiz.add_node("e_suelo", marchas.crear_arbol(&"reposo"))
		elif e.begins_with("colgado_lateral"):
			nodo_lateral(raiz, "e_" + e, e)
		else:
			var a := AnimationNodeAnimation.new()
			a.animation = _anim(e)
			raiz.add_node("e_" + e, a)
	raiz.add_node("estados", estados)
	for i in ESTADOS.size():
		raiz.connect_node("estados", i, "e_" + ESTADOS[i])
	var cambio := AnimationNodeTransition.new()
	cambio.xfade_time = 0.14
	cambio.allow_transition_to_self = true           # un hachazo tras otro
	for b in BRAZOS:
		cambio.add_input(b)
		var a := AnimationNodeAnimation.new()
		a.animation = _anim(b)
		raiz.add_node("b_" + b, a)
	raiz.add_node("brazos", cambio)
	for i in BRAZOS.size():
		raiz.connect_node("brazos", i, "b_" + BRAZOS[i])
	var arriba := AnimationNodeBlend2.new()
	_de_cintura_arriba(arriba, montaje.esqueleto)
	raiz.add_node("arriba", arriba)
	raiz.connect_node("arriba", 0, "estados")
	raiz.connect_node("arriba", 1, "brazos")
	raiz.connect_node("output", 0, "arriba")
	arbol = AnimationTree.new()
	arbol.name = "AnimationTree"
	modelo.add_child(arbol)
	arbol.anim_player = arbol.get_path_to(anim_player)
	arbol.root_motion_track = pista_raiz()          # subir y encaramarse: el que sube es el cuerpo (Personaje._subiendo)
	arbol.tree_root = raiz
	arbol.active = true
	arbol.set("parameters/arriba/blend_amount", 1.0)
	arbol.set("parameters/estados/transition_request", "suelo")   # sin esto no hay marchas hasta el primer salto
	_poner_brazos("guardia_hacha")
	arbol.advance(0.0)


# --- lo que pide Personaje --------------------------------------------------------------------------------------

func _poner_estado(estado: StringName) -> void:
	if esta_derribado() or _levantandose >= 0.0:
		return
	var e := "suelo"
	match estado:
		&"saltar", &"saltar_corriendo": e = String(estado)
		&"caer": e = "caer_corriendo" if _estado == "saltar_corriendo" else "caer"
		&"aturdido", &"agarrarse", &"colgado", &"subir", &"encaramarse": e = String(estado)
		&"colgado_lateral_der", &"colgado_lateral_izq":
			e = String(estado)
			ritmo_lateral(arbol, "e_" + e)
		&"pisar_suelo": e = "aterrizar_corriendo" if _estado == "caer_corriendo" else "aterrizar"
	_estado = e
	arbol.set("parameters/estados/transition_request", e)


func _animar_marchas(v: float) -> void:
	marchas.actualizar(arbol, "parameters/e_suelo/", v, -1.0 if _de_espaldas else 1.0)


func _salto(con_carrerilla: bool) -> Array:
	return [&"saltar_corriendo", SALTO_C_DESPEGUE] if con_carrerilla else [&"saltar", SALTO_DESPEGUE]


func _salto_acabado() -> bool:
	return _salto_t >= (SALTO_C_FIN if _salto_con_carrerilla else SALTO_FIN) - 0.03


func _datos_trepar() -> Dictionary:
	return BORDILLOS


## Al agarrarse deja lo que hiciera con el arma (apuntar, recargar, el hachazo) y la guarda: las dos manos van al canto.
func _al_agarrarse() -> void:
	_cortar_recarga = false
	_arriba = 0.0
	arbol.set("parameters/arriba/blend_amount", 0.0)


func _grueso() -> float:
	return 0.11


func _duracion_aterrizaje() -> float:
	return ATERRIZAJE_C_FIN - 0.08 if _estado == "aterrizar_corriendo" else ATERRIZAJE_FIN - 0.18


func _bloqueado() -> bool:
	return _levantandose >= 0.0 or super()


func usa_rueda() -> bool:
	return true


func _physics_process(delta: float) -> void:
	_actualizar_brazos(delta)
	super(delta)
	Montaje.estela(montaje, velocity)
	_arbol_en_bordillo(arbol, delta)


# --- brazos: armas, apuntar, disparar, recargar -------------------------------------------------------------------

func _poner_brazos(nombre: String) -> void:
	brazos = nombre
	_brazos_t = 0.0
	_hecho = false
	arbol.set("parameters/brazos/transition_request", nombre)
	Montaje.cartuchos(montaje, nombre.begins_with("recargar"))
	if nombre == "recargar_escopeta" or nombre == "recargar_rifle_empieza":   # abre la escopeta o tira del cerrojo
		sonar(&"recargar_abrir", Vector3.INF, -4.0, false, true)
	elif nombre == "recargar_rifle_acaba":
		sonar(&"recargar_cerrar", Vector3.INF, -4.0, false, true)
	elif nombre.begins_with("coger_"):
		sonar(&"coger_arma", Vector3.INF, -5.0, false, true)


func _reposo_del_arma() -> String:
	return "porte_" + String(arma) if _de_fuego() else "guardia_hacha"


func _de_fuego() -> bool:
	return arma != &"hacha"


func _datos() -> Dictionary:
	return escopeta if arma == &"escopeta" else rifle


func _ocupado() -> bool:
	return DESPUES.has(brazos) and not brazos.begins_with("encarar")


func _recargando() -> bool:
	return brazos.begins_with("recargar")


func _actualizar_brazos(delta: float) -> void:
	_brazos_t += delta
	if en_bordillo() != _en_canto:                  # en el canto, sin arma; al bajar, la coge otra vez de la espalda
		_en_canto = en_bordillo()
		if _en_canto:
			Montaje.arma(montaje, "")
			_poner_brazos(_reposo_del_arma())
		elif not esta_derribado():
			_coger(arma)
	if _levantandose >= 0.0:
		_levantandose += delta
		if _levantandose >= levantarse_s:
			_levantandose = -1.0
			_poner_estado(estado_anim)
			_coger(arma)
	var quiere_arriba := 0.0 if esta_derribado() or _levantandose >= 0.0 or cama or _en_canto else 1.0
	_arriba = move_toward(_arriba, quiere_arriba, delta / 0.2)
	arbol.set("parameters/arriba/blend_amount", _arriba)
	var a := String(arma)
	if brazos.begins_with("aturdido") and not esta_aturdido():
		_poner_brazos(_reposo_del_arma())

	# lo que pasa en mitad de cada una
	if not _hecho:
		if brazos == "hachazo" and _brazos_t >= GOLPE_HACHA_S:
			_hecho = true
			_golpe_hacha()
		elif brazos == "recargar_escopeta" and _brazos_t >= ENTRAN_CARTUCHOS_S:
			_hecho = true
			sonar(&"recargar_cerrar", Vector3.INF, -4.0, false, true)    # los dos cartuchos dentro: la cierra
			balas[&"escopeta"] = int(escopeta.cargador)
		elif brazos.begins_with("recargar_rifle_cartucho") and _brazos_t >= ENTRA_BALA_S:
			_hecho = true
			sonar(&"cartucho", Vector3.INF, -4.0, false, true)
			balas[&"rifle"] = mini(balas[&"rifle"] + 1, int(rifle.cargador))

	# al acabar la de una vez, la siguiente
	if DESPUES.has(brazos) and _brazos_t >= anim_player.get_animation(_anim(brazos)).length:
		var sig: String = DESPUES[brazos]
		if brazos == "recargar_rifle_empieza" and _cortar_recarga:
			sig = "recargar_rifle_acaba"
		elif brazos.begins_with("recargar_rifle_cartucho") and (_cortar_recarga or balas[&"rifle"] >= int(rifle.cargador)):
			sig = "recargar_rifle_acaba"
		elif brazos.begins_with("disparar") and balas[arma] <= 0:
			sig = "porte_" + a
		_poner_brazos(sig)
		if brazos.begins_with("porte") and balas.get(arma, 1) <= 0:
			_recargar()

	# apuntar: con arma de fuego, en el suelo, sin estar cogiéndola ni recargando
	var pide := pide(&"accion_secundaria") and not esta_derribado() and not esta_aturdido() and _de_fuego()
	if pide and _recargando():
		_cortar_recarga = true
	var puede := fase == Fase.SUELO or fase == Fase.ATERRIZA
	if pide and puede and brazos == "porte_" + a:
		_poner_brazos("encarar_" + a)
	elif (not pide or not puede) and brazos in ["encarar_" + a, "apuntar_" + a]:
		_poner_brazos("porte_" + a)
	var antes := apuntando
	apuntando = brazos in ["encarar_" + a, "apuntar_" + a, "disparar_" + a]
	marcha_impuesta = &"andar" if apuntando else &""
	if apuntando != antes and camara:
		var d := _datos()
		camara.apuntar(apuntando, d.fov, d.sensibilidad)
	var suave := 1.0 - exp(-12.0 * delta)
	if not apuntando:
		_de_espaldas = false
		_piernas = lerp_angle(_piernas, 0.0, suave)
	torso.giro = -_piernas
	var arriba := 0.0
	if apuntando and camara:
		arriba = clampf(asin(clampf(-camara.vista().global_basis.z.y, -1.0, 1.0)), -0.9, 0.9)
	torso.inclinacion = lerpf(torso.inclinacion, arriba, suave)


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if not controlable or esta_derribado() or esta_aturdido() or _levantandose >= 0.0 or en_bordillo():
		return
	if event.is_action_pressed(&"arma_siguiente"):
		_cambiar_arma(1)
	elif event.is_action_pressed(&"arma_anterior"):
		_cambiar_arma(-1)
	elif event.is_action_pressed(&"recargar"):
		en_todos(&"_recargar")


func _accion_pulsada(cual: StringName) -> void:
	if cual != &"accion_principal" or _levantandose >= 0.0 or _en_canto:
		return
	if arma == &"hacha":
		if brazos == "guardia_hacha" or (brazos == "hachazo" and _brazos_t >= 1.0):
			en_todos(&"_poner_brazos", ["hachazo"])
	elif _recargando():
		en_todos(&"_cortar_la_recarga")
	elif brazos == "apuntar_" + String(arma):
		if balas[arma] > 0:
			_disparar()
		else:
			en_todos(&"_recargar")


## Pulsado interactuar (E / X): usar lo que se tenga delante y, si no hay nada, recargar.
func _interactuar() -> void:
	if apuntado and apuntado.usable(self):
		super()
	else:
		en_todos(&"_recargar")


func _cambiar_arma(paso: int) -> void:
	var i := (ARMAS.find(arma) + paso + ARMAS.size()) % ARMAS.size()
	en_todos(&"_coger", [ARMAS[i]])


func _cortar_la_recarga() -> void:
	_cortar_recarga = true


func metodos_red() -> Array[StringName]:
	return [&"_poner_brazos", &"_coger", &"_recargar", &"_cortar_la_recarga", &"_tiro_hecho"]


## Lo que lo delata si lo ven (ReglasPartida).
func habilidades_red() -> Array[StringName]:
	return [&"_poner_brazos", &"_recargar", &"_tiro_hecho"]


## Hacia dónde van las piernas apuntando (las decide el dueño en _encarar).
func propiedades_red() -> Array[StringName]:
	return [&"_piernas", &"_de_espaldas"]


func info_red() -> String:
	return "arma=%s brazos=%s balas=%d/%d" % [arma, brazos, balas[&"escopeta"], balas[&"rifle"]]


## Coge "cual" de la espalda (la que llevaba desaparece: no hay animación de guardarla).
func _coger(cual: StringName) -> void:
	arma = cual
	_cortar_recarga = false
	Montaje.arma(montaje, String(cual).capitalize())
	_poner_brazos("coger_" + String(cual))


func _recargar() -> void:
	if not _de_fuego() or _recargando() or _en_canto or brazos.begins_with("coger") or balas[arma] >= int(_datos().cargador):
		return
	_cortar_recarga = false
	_poner_brazos("recargar_escopeta" if arma == &"escopeta" else "recargar_rifle_empieza")


## Rayos desde el centro de la pantalla: cada perdigón, con su desvío dentro de la abertura. Los tira el dueño; en todos
## (también en las copias) se dispara con lo que ha dado (_tiro_hecho).
func _disparar() -> void:
	var d := _datos()
	var vista: Camera3D = camara.vista() if camara else get_viewport().get_camera_3d()
	var centro := get_viewport().get_visible_rect().size / 2.0
	var desde := vista.project_ray_origin(centro)
	var hacia := vista.project_ray_normal(centro)
	var espacio := get_world_3d().direct_space_state
	var impactos := []
	for i in int(d.perdigones):
		var dir := _dispersar(hacia, d.abertura)
		var rayo := PhysicsRayQueryParameters3D.create(desde, desde + dir * d.alcance, 1, [get_rid()])
		var choque := espacio.intersect_ray(rayo)
		if choque.is_empty():
			continue
		impactos.append([choque.position, choque.normal])
		var lejos: float = global_position.distance_to(choque.position)
		var k := clampf(1.0 - maxf(lejos - d.caida, 0.0) / maxf(d.alcance - d.caida, 0.01), 0.2, 1.0)
		var quien: Object = choque.collider
		if quien.has_method(&"recibir_golpe"):
			golpear(quien, d.danio * k, (dir + Vector3.UP * 0.15) * d.empuje * k)
		elif quien is RigidBody3D:
			var rb := quien as RigidBody3D
			empujar(rb, dir * d.empuje * k * minf(rb.mass, 30.0), choque.position - rb.global_position)
	en_todos(&"_tiro_hecho", [arma, desde, hacia, impactos])
	sacudida.emit(d.sacudida, 0.15)


## El tiro ya hecho, con lo que ha dado (pares [posición, normal]): animación, bala menos y marcas.
func _tiro_hecho(con: StringName, desde: Vector3, hacia: Vector3, impactos: Array) -> void:
	if con != arma:
		_coger(con)
	balas[arma] = maxi(balas[arma] - 1, 0)
	_poner_brazos("disparar_" + String(arma))
	sonar(&"disparo_%s" % arma, desde)
	for i in impactos:
		_marca(i[0], i[1])
	disparo.emit(desde, hacia, impactos.map(func(i: Array) -> Vector3: return i[0]))


func _dispersar(dir: Vector3, abertura: float) -> Vector3:
	if abertura <= 0.0:
		return dir
	var x := dir.cross(Vector3.UP)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	var y := x.cross(dir)
	var a := sqrt(randf()) * abertura                 # uniforme dentro del cono
	var t := randf() * TAU
	return (dir * cos(a) + (x * cos(t) + y * sin(t)) * sin(a)).normalized()


## El hachazo: lo que esté delante, al alcance del filo.
func _golpe_hacha() -> void:
	var frente := modelo.global_basis.z.normalized()
	var centro := global_position + frente * 1.0 + Vector3.UP * 1.0
	hachazo.emit(centro)
	sonar(&"hachazo", centro + Vector3.DOWN * 0.6)
	sacudida.emit(0.02, 0.2)
	for par in golpeables_cerca(global_position, alcance_hacha + 0.5):
		var n: Node3D = par[0]
		var hacia := n.global_position - global_position
		hacia.y = 0.0
		if hacia.length() < alcance_hacha and hacia.normalized().dot(frente) > 0.25:
			golpear(n, danio_hacha, frente * empuje_hacha + Vector3.UP * 2.0)
	for cuerpo in get_tree().get_nodes_in_group(&"empujable"):
		var rb := cuerpo as RigidBody3D
		if rb == null:
			continue
		var hacia := rb.global_position - global_position
		hacia.y = 0.0
		if hacia.length() < alcance_hacha and hacia.normalized().dot(frente) > 0.25:
			empujar(rb, (frente * 4.0 + Vector3.UP * 2.0) * rb.mass)


# marca provisional del impacto (hasta que tenga sus efectos)
func _marca(donde: Vector3, normal: Vector3) -> void:
	var disco := CylinderMesh.new()
	disco.top_radius = 0.04
	disco.bottom_radius = 0.04
	disco.height = 0.005
	disco.radial_segments = 10
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.05, 0.04, 0.03, 0.9)
	disco.material = mat
	var marca := MeshInstance3D.new()
	marca.name = "Impacto"
	marca.mesh = disco
	marca.add_to_group(&"impactos")
	get_parent().add_child(marca)
	var n := normal.normalized() if normal.length() > 0.01 else Vector3.UP
	marca.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, n)), donde + n * 0.01)
	var fundido := marca.create_tween()
	fundido.tween_interval(4.0)
	fundido.tween_property(mat, "albedo_color:a", 0.0, 1.0)
	fundido.tween_callback(marca.queue_free)


# hacia donde mira la cámara
func _rumbo_punteria() -> float:
	return camara.global_rotation.y + PI if camara else modelo.rotation.y


func _encarar(dir: Vector3, delta: float) -> void:
	if not apuntando:
		super(dir, delta)
		return
	var rumbo := _rumbo_punteria()
	var desvio := 0.0
	_de_espaldas = false
	if _hay_entrada:
		desvio = angle_difference(rumbo, atan2(dir.x, dir.z))
		if absf(desvio) > deg_to_rad(100.0):
			_de_espaldas = true
			desvio = wrapf(desvio - PI, -PI, PI)
		desvio = clampf(desvio, -deg_to_rad(80.0), deg_to_rad(80.0))
	_piernas = lerp_angle(_piernas, desvio, 1.0 - exp(-12.0 * delta))
	modelo.rotation.y = lerp_angle(modelo.rotation.y, rumbo + _piernas, 1.0 - exp(-18.0 * delta))


# --- golpes y derribo ---------------------------------------------------------------------------------------------

func _golpeado(_danio: float, _empuje: Vector3) -> void:
	if brazos.begins_with("disparar") or brazos == "hachazo":
		return
	_cortar_recarga = true


## Corta lo que estuviera haciendo con el arma (el hachazo no llega, la recarga se queda en lo que haya metido).
func aturdir(s: float) -> void:
	super(s)
	if esta_aturdido() and not brazos.begins_with("aturdido") and _levantandose < 0.0:
		_poner_brazos("aturdido_" + String(arma))


func _derribar(si: bool) -> void:
	if si:
		_estado = "caerse"
		arbol.set("parameters/estados/transition_request", "caerse")
		Montaje.arma(montaje, "")          # suelta el arma
		if apuntando and camara:
			camara.apuntar(false)
		apuntando = false
		marcha_impuesta = &""
		_piernas = 0.0
	else:
		_estado = _estado_levantarse(arbol)
		arbol.set("parameters/estados/transition_request", _estado)
		_levantandose = 0.0


# --- HUD y cambios de golpe ---------------------------------------------------------------------------------------

func esta_apuntando() -> bool:
	return apuntando


func mira() -> Dictionary:
	if arma == &"escopeta":
		return {"forma": &"circulo", "abertura": escopeta.abertura}
	return {"forma": &"cruz", "abertura": 0.0}


func municion() -> String:
	if not _de_fuego():
		return "Hacha"
	return "%s  %d / %d" % [String(arma).capitalize(), balas[arma], int(_datos().cargador)]


func aviso() -> String:
	if _de_fuego() and balas[arma] <= 0 and not _recargando():
		return "R / X: recargar"
	return super()


func info() -> String:
	return super() + "\narma: %s   brazos: %s (%.2f s)   balas: escopeta %d, rifle %d" % [arma, brazos, _brazos_t,
		balas[&"escopeta"], balas[&"rifle"]]


func recolocar(donde: Transform3D) -> void:
	super(donde)
	_levantandose = -1.0
	_estado = "suelo"
	arbol.set("parameters/estados/transition_request", "suelo")
	if not Montaje.ARMAS.has(montaje.get("arma", "")):    # se levanta con el arma en la mano
		_coger(arma)
	for f in montaje.fisicas:
		(f.fisica as SpringBoneSimulator3D).reset()
