class_name Puerta
extends Interactuable
## Puerta de una casa: con E / X se abre hacia el lado contrario al de quien la usa y se vuelve a cerrar. El nodo está en
## la bisagra, abajo, y la hoja se extiende hacia +X; la cara de fuera mira a +Z. Cerrada para el paso, los disparos y las
## pociones; mientras se mueve o está abierta, no estorba a nadie.

signal movida(abierta: bool)

const HOJA := Vector3(1.48, 2.58, 0.12)
const ABIERTA := 1.75                ## rad que gira
const TARDA := 0.45                  ## s

@export var modelo: PackedScene
@export var gira := ABIERTA            ## rad que gira la suya

var abierta := false
var _hoja := Node3D.new()
var _solida := CollisionShape3D.new()
var _area := CollisionShape3D.new()
var _giro: Tween
var _callada := false                ## reponer(): se cierra sin sonar


func _ready() -> void:
	add_to_group(&"puertas")
	cerca = 1.7
	_hoja.name = "Hoja"
	_hoja.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_hoja)
	if modelo:
		_hoja.add_child(modelo.instantiate())
	var caja := BoxShape3D.new()
	caja.size = HOJA
	var cuerpo := StaticBody3D.new()
	cuerpo.add_to_group(&"sin_agarre")             # se mueve: nadie se agarra a ella (Bordillos)
	_solida.shape = caja
	_solida.position = Vector3(HOJA.x / 2.0, HOJA.y / 2.0, 0.0)
	cuerpo.add_child(_solida)
	add_child(cuerpo)
	var gorda := BoxShape3D.new()
	gorda.size = HOJA + Vector3(0.0, 0.0, 0.14)
	_area.shape = gorda
	_area.position = _solida.position
	add_child(_area)


func texto_de_uso(_quien: Personaje) -> String:
	return "E / X: %s la puerta" % ("cerrar" if abierta else "abrir")


func usable(_quien: Personaje) -> bool:
	return _giro == null or not _giro.is_running()


func libre_en_red(quien: Personaje) -> bool:
	return usable(quien)


func usar(quien: Personaje) -> void:
	if abierta:
		cerrar()
	else:
		abrir(-1.0 if to_local(quien.global_position).z < 0.0 else 1.0)


## Abre hacia dentro (lado 1) o hacia fuera (-1).
func abrir(lado := 1.0) -> void:
	if abierta:
		return
	abierta = true
	_solida.disabled = true
	_girar(gira * lado)


func cerrar() -> void:
	if not abierta:
		return
	abierta = false
	_girar(0.0)


func _girar(hasta: float) -> void:
	if _giro:
		_giro.kill()
	_giro = create_tween()
	_giro.tween_property(_hoja, "rotation:y", hasta, TARDA).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_area.transform = Transform3D(Basis(Vector3.UP, hasta), Basis(Vector3.UP, hasta) * Vector3(HOJA.x / 2.0, HOJA.y / 2.0, 0.0))
	movida.emit(abierta)
	if _callada:
		return
	var centro := global_transform * Vector3(HOJA.x / 2.0, 1.3, 0.0)
	if abierta:
		Sonidos.tocar(&"puerta_abrir", centro, -2.0)
	else:                                    # al llegar al marco
		_giro.tween_callback(func() -> void: Sonidos.tocar(&"puerta_cerrar", centro, -1.0))


func punto_de_uso() -> Vector3:
	return _area.global_position


## Cerrada, la hoja no se vuelve sólida hasta que no haya nadie en el hueco.
func _physics_process(_delta: float) -> void:
	if abierta or not _solida.disabled or (_giro and _giro.is_running()):
		return
	for p: Node3D in get_tree().get_nodes_in_group(&"personajes"):
		var d := to_local(p.global_position)
		if absf(d.z) < 0.6 and d.x > -0.5 and d.x < HOJA.x + 0.5 and absf(d.y) < 2.5:
			return
	_solida.disabled = false


## Al volver a empezar: cerrada.
func reponer() -> void:
	_callada = true
	cerrar()
	_callada = false
