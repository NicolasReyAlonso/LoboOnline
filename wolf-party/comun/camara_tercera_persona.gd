class_name CamaraTerceraPersona
extends Node3D
## Cámara en tercera persona que sigue a "objetivo".
## Ratón o stick derecho: orbitar · rueda, cruceta o dos dedos en el trackpad: acercar y alejar (la rueda no, si el
## personaje la usa: Personaje.usa_rueda()).
## Estructura: este nodo (giro Y) > Inclinacion (giro X) > Brazo (SpringArm3D, no atraviesa paredes) > Camara.

const PARED_LADO := 0.3                   ## m que deja con la pared de al lado al apartarse en los menús

@export var objetivo: Node3D
@export var altura := 1.75                ## punto que mira, sobre los pies del objetivo (m)
@export var distancia := 5.5
@export var distancia_min := 2.0
@export var distancia_max := 12.0
@export var sensibilidad := 0.0025        ## rad por píxel
@export_range(-89, 0) var inclinacion_min := -70.0
@export_range(0, 89) var inclinacion_max := 35.0
@export var seguimiento := 10.0           ## más alto = sigue más pegado
@export var giro_mando := 3.0             ## rad/s con el stick derecho a fondo
@export var inclinacion_mando := 2.0      ## rad/s

@export_group("Apuntando (al hombro)")
@export var apuntar_distancia := 2.3
@export var apuntar_lado := 0.7           ## m a la derecha: el personaje queda a la izquierda
@export var apuntar_altura := 0.25        ## m de más sobre el punto que mira
@export var apuntar_fov := 50.0
@export var apuntar_sensibilidad := 0.65  ## fracción de la normal
@export_range(0, 89) var apuntar_inclinacion_max := 60.0

## En los menús: no hace caso a la entrada y deja el ratón suelto.
var bloqueada := false:
	set(v):
		bloqueada = v
		if v and is_inside_tree():
			_capturar(false)

## Desplaza la vista a un lado (m): negativo deja al personaje a la derecha.
var desplazamiento := 0.0

@onready var _inclinacion: Node3D = $Inclinacion
@onready var _brazo: SpringArm3D = $Inclinacion/Brazo
@onready var _camara: Camera3D = $Inclinacion/Brazo/Camara

var _yaw := PI          # empieza detrás del lobo (el modelo mira a +Z)
var _pitch := deg_to_rad(-12.0)
var _distancia_objetivo := 0.0
var _sacudida := 0.0
var _de_mas := 0.0
var _quiere_apuntar := false
var _apunta := 0.0       # 0 normal .. 1 al hombro
var _largo := 0.0
var _fov := 60.0
var _sacudida_t := 0.0
var _ignorar_raton_hasta := 0
var _mirar_personajes := 0.0       # s hasta volver a mirar quién hay
var _fov_apuntando := -1.0         # los de apuntar() si los da; si no, apuntar_fov y apuntar_sensibilidad
var _sensibilidad_apuntando := -1.0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # se mueve en _process
	_distancia_objetivo = distancia
	_largo = distancia
	_fov = _camara.fov
	_brazo.spring_length = distancia
	if objetivo:
		seguir(objetivo, altura, distancia)
	_capturar(not bloqueada)


## Pasa a seguir a otro (o al mismo, recolocado), sin recorrido.
func seguir(nuevo: Node3D, sobre_los_pies: float, a_distancia: float) -> void:
	objetivo = nuevo
	altura = sobre_los_pies
	distancia = a_distancia
	_de_mas = 0.0
	_distancia_objetivo = a_distancia
	_largo = a_distancia
	_quiere_apuntar = false
	_apunta = 0.0
	_brazo.spring_length = a_distancia
	_brazo.clear_excluded_objects()
	if objetivo is CollisionObject3D:
		_brazo.add_excluded_object((objetivo as CollisionObject3D).get_rid())
	_atravesar_personajes()
	global_position = _punto_objetivo()


## El brazo no choca con los demás: si no, con alguien pegado detrás la cámara se mete dentro del propio. Se repite cada poco
## porque en red van llegando y yéndose.
func _atravesar_personajes() -> void:
	_mirar_personajes = 0.2
	for p: Node in get_tree().get_nodes_in_group(&"personajes"):
		_brazo.add_excluded_object((p as CollisionObject3D).get_rid())
	for c: Node in get_tree().get_nodes_in_group(&"cuerdas"):          # tan finas que solo harían que diera saltos
		_brazo.add_excluded_object((c as CollisionObject3D).get_rid())


## Se pone detrás de un personaje que mira hacia "giro" (rad) y vuelve a coger el ratón.
func detras(giro: float) -> void:
	_yaw = giro + PI
	_pitch = deg_to_rad(-12.0)
	desplazamiento = 0.0
	_capturar(true)


## Le mira de frente, dejándole a la derecha para el menú.
func de_frente(giro: float) -> void:
	_yaw = giro + 0.3
	_pitch = deg_to_rad(-6.0)
	desplazamiento = -distancia_menu() * 0.22


func distancia_menu() -> float:
	return _distancia_objetivo


func _input(event: InputEvent) -> void:
	if bloqueada:
		return
	# con el ratón suelto, el primer clic solo lo vuelve a capturar (no ataca)
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_capturar(true)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if bloqueada:
		return
	if event is InputEventMouseButton and _rueda_ajena():
		return
	if event.is_action_pressed(&"zoom_acercar"):
		_acercar(-0.6)
	elif event.is_action_pressed(&"zoom_alejar"):
		_acercar(0.6)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if Time.get_ticks_msec() < _ignorar_raton_hasta:
			return  # al capturar, el sistema centra el puntero y llega un salto enorme
		girar(event.relative)
	elif event is InputEventMouseButton and event.pressed and not _rueda_ajena():
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_acercar(-0.6)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_acercar(0.6)
	elif event is InputEventPanGesture:
		_acercar(event.delta.y * 0.25)


## Gira como si el ratón se hubiera movido "relativo" píxeles (también el dedo: controles táctiles).
func girar(relativo: Vector2) -> void:
	var s := sensibilidad * lerpf(1.0, _sens_apuntando(), _apunta)
	_yaw -= relativo.x * s
	_pitch = clampf(_pitch - relativo.y * s, deg_to_rad(inclinacion_min), _tope_arriba())


## Se separa "metros" más de lo elegido con el zoom (p. ej. volando); 0 para volver.
func alejar(metros: float) -> void:
	_de_mas = metros


func _acercar(cuanto: float) -> void:
	_distancia_objetivo = clampf(_distancia_objetivo + cuanto, distancia_min, distancia_max)


func _process(delta: float) -> void:
	_mirar_personajes -= delta
	if _mirar_personajes <= 0.0:
		_atravesar_personajes()
	if is_instance_valid(objetivo) and objetivo.is_inside_tree():     # en red, el de un jugador que se va desaparece
		global_position = global_position.lerp(_punto_objetivo(), 1.0 - exp(-seguimiento * delta))
	if not bloqueada:
		var palanca := Input.get_vector(&"mirar_izquierda", &"mirar_derecha", &"mirar_arriba", &"mirar_abajo")
		palanca *= palanca.length() * lerpf(1.0, _sens_apuntando(), _apunta)  # fino en el centro, rápido a fondo
		_yaw -= palanca.x * giro_mando * delta
		if palanca.y != 0.0:
			_pitch = clampf(_pitch - palanca.y * inclinacion_mando * delta, deg_to_rad(inclinacion_min), _tope_arriba())
	_apunta = lerpf(_apunta, 1.0 if _quiere_apuntar else 0.0, 1.0 - exp(-10.0 * delta))
	if _pitch > _tope_arriba():           # al dejar de apuntar mirando muy arriba, baja sin salto
		_pitch = lerpf(_pitch, _tope_arriba(), 1.0 - exp(-6.0 * delta))
	rotation = Vector3(0.0, _yaw, 0.0)
	_inclinacion.rotation = Vector3(_pitch, 0.0, 0.0)
	_largo = lerpf(_largo, _distancia_objetivo + _de_mas, 1.0 - exp(-5.0 * delta))
	_brazo.spring_length = lerpf(_largo, apuntar_distancia, _apunta)
	_camara.fov = lerpf(_fov, _fov_apuntando if _fov_apuntando > 0.0 else apuntar_fov, _apunta)
	if _sacudida_t > 0.0:
		_sacudida_t -= delta
		var k := _sacudida * clampf(_sacudida_t, 0.0, 1.0)
		_camara.h_offset = _lado() + randf_range(-k, k)
		_camara.v_offset = randf_range(-k, k)
	else:
		_camara.h_offset = _lado()
		_camara.v_offset = 0.0


## Tiembla la cámara (p. ej. con el rugido).
func sacudir(intensidad: float, duracion: float) -> void:
	_sacudida = intensidad
	_sacudida_t = duracion


func _punto_objetivo() -> Vector3:
	return objetivo.get_global_transform_interpolated().origin + Vector3.UP * (altura + apuntar_altura * _apunta)


## La Camera3D con la que se ve (para apuntar por el centro de la pantalla).
func vista() -> Camera3D:
	return _camara


## Al hombro (apuntando) o normal. fov y sensibilidad (fracción de la normal), si se dan, en vez de los de apuntar_*
## (p. ej. la mira del rifle, más cerrada y más fina).
func apuntar(si: bool, fov := -1.0, sensibilidad_apuntando := -1.0) -> void:
	_quiere_apuntar = si
	if si:
		_fov_apuntando = fov
		_sensibilidad_apuntando = sensibilidad_apuntando


func _sens_apuntando() -> float:
	return _sensibilidad_apuntando if _sensibilidad_apuntando > 0.0 else apuntar_sensibilidad


func _rueda_ajena() -> bool:
	return objetivo is Personaje and (objetivo as Personaje).usa_rueda()


func _lado() -> float:
	return lerpf(_lado_menu(), apuntar_lado, _apunta)


## El desplazamiento de los menús, lo que quepa: con una pared cerca, en proporción a lo que se ha acercado la cámara (si no,
## el personaje se sale de la pantalla) y sin atravesar la que tenga al lado, que el brazo no la mira.
func _lado_menu() -> float:
	if desplazamiento == 0.0:
		return 0.0
	var d := desplazamiento * _brazo.get_hit_length() / maxf(_brazo.spring_length, 0.01)
	var de := _camara.global_position
	var rayo := PhysicsRayQueryParameters3D.create(de, de + _camara.global_basis.x * (d + signf(d) * PARED_LADO), _brazo.collision_mask)
	var choca := get_world_3d().direct_space_state.intersect_ray(rayo)
	if not choca.is_empty():
		d = signf(d) * maxf(de.distance_to(choca.position) - PARED_LADO, 0.0)
	return d


func _tope_arriba() -> float:
	return deg_to_rad(apuntar_inclinacion_max if _quiere_apuntar else inclinacion_max)


func _capturar(si: bool) -> void:
	if si and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_ignorar_raton_hasta = Time.get_ticks_msec() + 150
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if si else Input.MOUSE_MODE_VISIBLE
