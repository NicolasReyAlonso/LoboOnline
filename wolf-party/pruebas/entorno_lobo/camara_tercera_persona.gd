class_name CamaraTerceraPersona
extends Node3D
## Cámara en tercera persona que sigue a "objetivo".
## Ratón: orbitar · rueda / dos dedos en el trackpad: acercar y alejar · Esc: soltar el ratón (clic para volver).
## Estructura: este nodo (giro Y) > Inclinacion (giro X) > Brazo (SpringArm3D, no atraviesa paredes) > Camara.

@export var objetivo: Node3D
@export var altura := 1.75                ## punto que mira, sobre los pies del objetivo (m)
@export var distancia := 5.5
@export var distancia_min := 2.0
@export var distancia_max := 12.0
@export var sensibilidad := 0.0025        ## rad por píxel
@export_range(-89, 0) var inclinacion_min := -70.0
@export_range(0, 89) var inclinacion_max := 35.0
@export var seguimiento := 10.0           ## más alto = sigue más pegado

@onready var _inclinacion: Node3D = $Inclinacion
@onready var _brazo: SpringArm3D = $Inclinacion/Brazo
@onready var _camara: Camera3D = $Inclinacion/Brazo/Camara

var _yaw := PI          # empieza detrás del lobo (el modelo mira a +Z)
var _pitch := deg_to_rad(-12.0)
var _distancia_objetivo := 0.0
var _sacudida := 0.0
var _sacudida_t := 0.0
var _ignorar_raton_hasta := 0


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # se mueve en _process
	_distancia_objetivo = distancia
	_brazo.spring_length = distancia
	if objetivo is CollisionObject3D:
		_brazo.add_excluded_object((objetivo as CollisionObject3D).get_rid())
	if objetivo:
		_yaw = objetivo.global_rotation.y + PI
		global_position = _punto_objetivo()
	_capturar(true)


func _input(event: InputEvent) -> void:
	# con el ratón suelto, el primer clic solo lo vuelve a capturar (no ataca)
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_capturar(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel"):
		_capturar(false)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if Time.get_ticks_msec() < _ignorar_raton_hasta:
			return  # al capturar, el sistema centra el puntero y llega un salto enorme
		_yaw -= event.relative.x * sensibilidad
		_pitch = clampf(_pitch - event.relative.y * sensibilidad, deg_to_rad(inclinacion_min), deg_to_rad(inclinacion_max))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distancia_objetivo = clampf(_distancia_objetivo - 0.6, distancia_min, distancia_max)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distancia_objetivo = clampf(_distancia_objetivo + 0.6, distancia_min, distancia_max)
	elif event is InputEventPanGesture:
		_distancia_objetivo = clampf(_distancia_objetivo + event.delta.y * 0.25, distancia_min, distancia_max)


func _process(delta: float) -> void:
	if objetivo:
		global_position = global_position.lerp(_punto_objetivo(), 1.0 - exp(-seguimiento * delta))
	rotation = Vector3(0.0, _yaw, 0.0)
	_inclinacion.rotation = Vector3(_pitch, 0.0, 0.0)
	_brazo.spring_length = lerpf(_brazo.spring_length, _distancia_objetivo, 1.0 - exp(-8.0 * delta))
	if _sacudida_t > 0.0:
		_sacudida_t -= delta
		var k := _sacudida * clampf(_sacudida_t, 0.0, 1.0)
		_camara.h_offset = randf_range(-k, k)
		_camara.v_offset = randf_range(-k, k)
	else:
		_camara.h_offset = 0.0
		_camara.v_offset = 0.0


## Tiembla la cámara (p. ej. con el rugido).
func sacudir(intensidad: float, duracion: float) -> void:
	_sacudida = intensidad
	_sacudida_t = duracion


func _punto_objetivo() -> Vector3:
	return objetivo.get_global_transform_interpolated().origin + Vector3.UP * altura


func _capturar(si: bool) -> void:
	if si and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_ignorar_raton_hasta = Time.get_ticks_msec() + 150
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if si else Input.MOUSE_MODE_VISIBLE
