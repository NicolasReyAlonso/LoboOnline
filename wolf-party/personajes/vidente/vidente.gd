class_name Vidente
extends Personaje
## La vidente (modelo de juego vidente_v18 del repo lobo-characters). El movimiento y el salto son los de Personaje;
## aquí van su montaje (ropa que casi flota, ojos, carta en la mano, bola y vela), sus animaciones y el ataque:
##
##   clic der. / LT   apuntar (cámara al hombro; la carta aparece en la mano junto a la mejilla)
##   clic izq. / RT   lanzar la carta, recta y rápida, al centro de la pantalla: se clava donde da
##   cargador de CARGADOR cartas; se reponen solas, una cada reponer_s segundos
##
## Apuntando se anda hacia cualquier lado mirando al frente, como el cazador: las piernas van hacia donde se va (o de
## espaldas) y el tronco se contragira (comun/torso.gd) y se inclina con la cámara.
##
## Poder especial (con la bola de cristal y la vela): sin hacer. Están montadas en las palmas, ocultas:
## accesorio("bola" | "vela", true) las enseña y punto_efecto(...) da dónde poner los efectos.
##
## Árbol de animación (montado en _crear_arbol):
##   output <- arriba (Blend2, de cintura para arriba) <- estados (piernas: suelo, saltar, caer, aterrizar, caerse,
##                                                               levantarse)
##                                                    <- brazos (apuntar y lanzar la carta)
## Sin apuntar, "arriba" está a 0 y manda la animación entera (los brazos de andar o correr).

signal carta_lanzada(carta: Node3D)                                       ## para colgar efectos
signal objeto_recogido(que: StringName)
signal carta_clavada(posicion: Vector3, normal: Vector3, quien: Node)

const Montaje = preload("montaje.gd")
const Torso = preload("res://comun/torso.gd")
const Carta = preload("carta.gd")
const MODELO := "res://personajes/vidente/modelo"

const VELOCIDADES := {&"andar": 0.917, &"trotar": 2.2, &"correr": 3.8}   ## m/s sin que patinen los pies
# tiempos (s) de vidente/export/vidente_v18/informe.json en lobo-characters
const SALTO_DESPEGUE := 0.28
const SALTO_FIN := 0.533
const ATERRIZAJE_FIN := 0.533
const SUELTA_S := 0.12               ## lanzar_carta: la carta sale de la mano
const REPUESTA_S := 0.42             ## lanzar_carta: la siguiente ya está en la mano
const ENCARADA_S := 0.2              ## encarar_carta: ya se puede lanzar
const LEVANTARSE_S := 1.3

const ESTADOS := ["suelo", "saltar", "caer", "aterrizar", "caerse", "levantarse", "aturdido"]
## Aturdida (ver Mareo): se lleva la mano izquierda a la sien
const MAREO := {"periodo": 2.0, "baja": 0.045, "abre": 0.02, "vaiven": 0.035, "encorva": 10.0, "tronco": 8.0, "cuelga": 12.0,
	"cabeza": 13.0, "brazos": 12.0, "mano": "Left"}
const BRAZOS := ["encarar_carta", "apuntar_carta", "lanzar_carta"]
const DESPUES := {"encarar_carta": "apuntar_carta", "lanzar_carta": "apuntar_carta"}

@export_group("Cartas")
@export var cargador := 5
@export var reponer_s := 0.8         ## s por carta que se repone
@export var rapidez_carta := 30.0    ## m/s
@export var danio_carta := 18.0
@export var empuje_carta := 2.0      ## m/s
@export var alcance := 150.0         ## m hasta donde se busca el punto de mira
@export var fov_apuntar := 52.0
@export var sensibilidad_apuntar := 0.6

var montaje: Dictionary
var torso := Torso.new()
var arbol: AnimationTree
var cartas := 5
var recogidos: Array[StringName] = []  ## &"bola" y &"vela", si las ha encontrado
var brazos := ""                     ## "" (nada: manda la animación de las piernas) o una de BRAZOS
var apuntando := false

var _estado := "suelo"
var _brazos_t := 0.0
var _soltada := false
var _pendiente := false              # se pulsó lanzar antes de tener la carta lista
var _reponer_t := 0.0
var _piernas := 0.0
var _de_espaldas := false
var _arriba := 0.0
var _levantandose := -1.0


func _preparar_modelo() -> void:
	var zancadas := {}
	for m in Marchas.NOMBRES:
		zancadas[m] = VELOCIDADES[m] * anim_player.get_animation(m).length
	marchas = Marchas.new(anim_player, zancadas)
	montaje = Montaje.montar(modelo, MODELO)
	torso.name = "Torso"
	montaje.esqueleto.add_child(torso)
	montaje.esqueleto.move_child(torso, 0)          # antes que los ojos y las físicas
	var lib := AnimationLibrary.new()
	lib.add_animation(&"aturdido", Mareo.crear(anim_player.get_animation(&"reposo"), montaje.esqueleto, MAREO))
	anim_player.add_animation_library(&"extra", lib)
	_crear_arbol()
	cartas = cargador


# filtra un nodo de mezcla a las pistas de "Spine" y lo que cuelga de él (también la carta)
func _de_cintura_arriba(nodo: AnimationNode, sk: Skeleton3D) -> void:
	nodo.filter_enabled = true
	for nombre in BRAZOS:
		var anim := anim_player.get_animation(nombre)
		for i in anim.get_track_count():
			var ruta := anim.track_get_path(i)
			var hueso := sk.find_bone(ruta.get_concatenated_subnames())
			while hueso >= 0:
				if sk.get_bone_name(hueso) == "Spine":
					nodo.set_filter_path(ruta, true)
					break
				hueso = sk.get_bone_parent(hueso)


func _crear_arbol() -> void:
	var raiz := AnimationNodeBlendTree.new()
	var estados := AnimationNodeTransition.new()
	estados.xfade_time = 0.15
	for e in ESTADOS:
		estados.add_input(e)
		if e == "suelo":
			raiz.add_node("e_suelo", marchas.crear_arbol(&"reposo"))
		else:
			var a := AnimationNodeAnimation.new()
			a.animation = "extra/aturdido" if e == "aturdido" else e
			raiz.add_node("e_" + e, a)
	raiz.add_node("estados", estados)
	for i in ESTADOS.size():
		raiz.connect_node("estados", i, "e_" + ESTADOS[i])
	var cambio := AnimationNodeTransition.new()
	cambio.xfade_time = 0.08
	cambio.allow_transition_to_self = true           # lanzar una carta tras otra
	for b in BRAZOS:
		cambio.add_input(b)
		var a := AnimationNodeAnimation.new()
		a.animation = b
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
	arbol.tree_root = raiz
	arbol.active = true
	arbol.set("parameters/arriba/blend_amount", 0.0)
	# las dos transiciones necesitan un estado desde el principio: sin él no sacan nada y el esqueleto se queda en su
	# reposo (la pose T) hasta que algo las pida (en el menú de elegir personaje, siempre). Los brazos no se ven
	# mientras "arriba" esté a 0
	arbol.set("parameters/estados/transition_request", "suelo")
	arbol.set("parameters/brazos/transition_request", "apuntar_carta")
	arbol.advance(0.0)


# --- lo que pide Personaje --------------------------------------------------------------------------------------

func _poner_estado(estado: StringName) -> void:
	if esta_derribado() or _levantandose >= 0.0:
		return
	var e := "suelo"
	match estado:
		&"saltar", &"saltar_corriendo": e = "saltar"
		&"caer": e = "caer"
		&"pisar_suelo": e = "aterrizar"
		&"aturdido": e = "aturdido"
	_estado = e
	arbol.set("parameters/estados/transition_request", e)


func _animar_marchas(v: float) -> void:
	marchas.actualizar(arbol, "parameters/e_suelo/", v, -1.0 if _de_espaldas else 1.0)


func _salto(_con_carrerilla: bool) -> Array:
	return [&"saltar", SALTO_DESPEGUE]


func _salto_acabado() -> bool:
	return _salto_t >= SALTO_FIN - 0.03


func _grueso() -> float:
	return 0.12


func _duracion_aterrizaje() -> float:
	return ATERRIZAJE_FIN - 0.18


func _bloqueado() -> bool:
	return _levantandose >= 0.0 or super()


func _physics_process(delta: float) -> void:
	_actualizar_brazos(delta)
	super(delta)
	Montaje.estela(montaje, velocity)


# --- apuntar y lanzar ---------------------------------------------------------------------------------------------

func _poner_brazos(nombre: String) -> void:
	brazos = nombre
	_brazos_t = 0.0
	_soltada = false
	if nombre != "":
		arbol.set("parameters/brazos/transition_request", nombre)


func _lista() -> bool:
	return cartas > 0 and ((brazos == "apuntar_carta") or (brazos == "encarar_carta" and _brazos_t >= ENCARADA_S)
		or (brazos == "lanzar_carta" and _brazos_t >= REPUESTA_S))


func _actualizar_brazos(delta: float) -> void:
	_brazos_t += delta
	if _levantandose >= 0.0:
		_levantandose += delta
		if _levantandose >= LEVANTARSE_S:
			_levantandose = -1.0
			_poner_estado(estado_anim)

	# el cargador se repone solo
	if cartas < cargador:
		_reponer_t += delta
		if _reponer_t >= reponer_s:
			_reponer_t = 0.0
			cartas += 1
	else:
		_reponer_t = 0.0

	if brazos == "lanzar_carta" and not _soltada and _brazos_t >= SUELTA_S:
		_soltada = true
		_soltar_carta()
	if DESPUES.has(brazos) and _brazos_t >= anim_player.get_animation(brazos).length:
		_poner_brazos(DESPUES[brazos])

	# apuntar: en el suelo, sin estar derribada, aturdida ni levantándose
	var pide := controlable and not esta_derribado() and not esta_aturdido() and _levantandose < 0.0 \
		and Input.is_action_pressed(&"accion_secundaria")
	var puede := fase == Fase.SUELO or fase == Fase.ATERRIZA
	if pide and puede and brazos == "":
		_poner_brazos("encarar_carta")
	elif (not pide or not puede) and brazos in ["encarar_carta", "apuntar_carta"]:
		_poner_brazos("")
		_pendiente = false
	if _pendiente and _lista():
		_lanzar()

	var antes := apuntando
	apuntando = brazos != ""
	marcha_impuesta = &"andar" if apuntando else &""
	if apuntando != antes and camara:
		camara.apuntar(apuntando, fov_apuntar, sensibilidad_apuntar)
	var quiere_arriba := 1.0 if apuntando and not esta_derribado() else 0.0
	_arriba = move_toward(_arriba, quiere_arriba, delta / 0.15)
	arbol.set("parameters/arriba/blend_amount", _arriba)
	# la carta de la mano: apuntando, si queda alguna (o la que está saliendo)
	var en_mano := _arriba > 0.02 and (cartas > 0 or (brazos == "lanzar_carta" and not _soltada))
	Montaje.carta_en_mano(montaje, en_mano)

	var suave := 1.0 - exp(-12.0 * delta)
	if not apuntando:
		_de_espaldas = false
		_piernas = lerp_angle(_piernas, 0.0, suave)
	torso.giro = -_piernas
	var arriba := 0.0
	if apuntando and camara:
		arriba = clampf(asin(clampf(-camara.vista().global_basis.z.y, -1.0, 1.0)), -0.9, 0.9)
	torso.inclinacion = lerpf(torso.inclinacion, arriba, suave)


func _accion_pulsada(cual: StringName) -> void:
	if cual != &"accion_principal" or not apuntando or _levantandose >= 0.0:
		return
	if _lista():
		_lanzar()
	elif cartas > 0:
		_pendiente = true               # en cuanto esté la carta en la mano


func _lanzar() -> void:
	_pendiente = false
	cartas -= 1
	_poner_brazos("lanzar_carta")


## La carta sale del hueso Carta (la de la mano) hacia lo que hay en el centro de la pantalla.
func _soltar_carta() -> void:
	var sk: Skeleton3D = montaje.esqueleto
	var desde := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Carta"))).origin
	var objetivo := punto_de_mira()
	var dir := (objetivo - desde).normalized()
	var c := Carta.new()
	c.name = "Carta"
	c.rapidez = rapidez_carta
	c.danio = danio_carta
	c.empuje = empuje_carta
	c.autor = self
	c.excluir = [get_rid()]
	get_parent().add_child(c)
	c.lanzar(desde, dir)
	c.clavada.connect(func(p: Vector3, n: Vector3, q: Node) -> void: carta_clavada.emit(p, n, q))
	carta_lanzada.emit(c)
	sacudida.emit(0.008, 0.1)


## Lo que hay en el centro de la pantalla (lo primero delante de ella, no lo que quede entre la cámara y ella).
func punto_de_mira() -> Vector3:
	var vista: Camera3D = camara.vista() if camara else get_viewport().get_camera_3d()
	if vista == null:
		return global_position + modelo.global_basis.z * alcance + Vector3.UP * 1.4
	var centro := get_viewport().get_visible_rect().size / 2.0
	var hacia := vista.project_ray_normal(centro)
	var desde := vista.project_ray_origin(centro)
	desde += hacia * maxf((global_position - desde).dot(hacia), 0.0)
	var rayo := PhysicsRayQueryParameters3D.create(desde, desde + hacia * alcance, 1, [get_rid()])
	var choque := get_world_3d().direct_space_state.intersect_ray(rayo)
	return choque.position if not choque.is_empty() else desde + hacia * alcance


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


# --- bola de cristal y vela (para el poder especial, sin hacer) ---------------------------------------------------

## Enseña u oculta la bola de cristal ("bola", mano izquierda) o la vela ("vela", mano derecha).
func accesorio(cual: String, si: bool) -> void:
	Montaje.accesorio(montaje, cual, si)


## Dónde van los efectos del accesorio (centro de la bola, mecha de la vela): un Node3D que sigue a la mano.
func punto_efecto(cual: String) -> Node3D:
	return Montaje.punto_efecto(montaje, cual)


# --- golpes y derribo ---------------------------------------------------------------------------------------------

## Deja de apuntar; si tenía una carta a medio lanzar, no sale.
func aturdir(s: float) -> void:
	super(s)
	if esta_aturdido():
		_pendiente = false
		_poner_brazos("")


func _derribar(si: bool) -> void:
	if si:
		_estado = "caerse"
		arbol.set("parameters/estados/transition_request", "caerse")
		if apuntando and camara:
			camara.apuntar(false)
		_poner_brazos("")
		apuntando = false
		_pendiente = false
		marcha_impuesta = &""
		_piernas = 0.0
	else:
		_estado = "levantarse"
		arbol.set("parameters/estados/transition_request", "levantarse")
		_levantandose = 0.0


# --- HUD y cambios de golpe ---------------------------------------------------------------------------------------

func esta_apuntando() -> bool:
	return apuntando


## Sin cartas: lo que falta para la siguiente.
func recarga() -> float:
	return 1.0 - _reponer_t / reponer_s if cartas <= 0 else 0.0


func mira() -> Dictionary:
	return {"forma": &"cruz", "abertura": 0.0}


func municion() -> String:
	return "Cartas  %d / %d" % [cartas, cargador]


# --- la bola de cristal y la vela, que se encuentran por las casas. De momento solo las lleva ------------------------

func puede_recoger(que: StringName) -> bool:
	return que in [&"bola", &"vela"] and not recogidos.has(que)


func recoger(que: StringName) -> bool:
	if not puede_recoger(que):
		return false
	recogidos.append(que)
	objeto_recogido.emit(que)
	return true


func objetos() -> String:
	var t := PackedStringArray()
	if recogidos.has(&"bola"):
		t.append("Bola de cristal")
	if recogidos.has(&"vela"):
		t.append("Vela")
	return " · ".join(t)


func aviso() -> String:
	if apuntando and cartas <= 0:
		return "Sin cartas: se reponen solas"
	return super()


func info() -> String:
	return super() + "\nbrazos: %s (%.2f s)   cartas: %d / %d" % [brazos if brazos != "" else "-", _brazos_t, cartas,
		cargador]


func recolocar(donde: Transform3D) -> void:
	super(donde)
	recogidos.clear()
	_levantandose = -1.0
	_estado = "suelo"
	arbol.set("parameters/estados/transition_request", "suelo")
	Montaje.reiniciar(montaje)
