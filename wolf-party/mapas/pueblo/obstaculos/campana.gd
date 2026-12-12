class_name Campana
extends StaticBody3D
## Campana colgada en lo alto: si le dan (una bala, una carta, una poción, el rugido del lobo), se balancea y abre su reja.
## El nodo está donde cuelga.

signal tocada

@export var modelo: PackedScene
@export var reja: Reja

var toques := 0
var _cuerpo: Node3D
var _vaiven := 0.0
var _t := 0.0


func _ready() -> void:
	add_to_group(&"golpeables")
	add_to_group(&"sin_agarre")                   # se balancea (Bordillos)
	var bola := SphereShape3D.new()
	bola.radius = 0.5                 # algo más que la campana: se toca de lejos
	var forma := CollisionShape3D.new()
	forma.shape = bola
	forma.position.y = -0.36
	add_child(forma)
	_cuerpo = modelo.instantiate() as Node3D
	_cuerpo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cuerpo)


## En red solo le llegan al servidor (Red.golpe), que avisa a los demás.
func recibir_golpe(_danio: float, _empuje: Vector3, _autor: Node = null, _aturde := 0.0) -> void:
	if Red.activa() and multiplayer.is_server():
		_tocar.rpc()
	_tocar()


@rpc("authority", "call_remote", "reliable")
func _tocar() -> void:
	toques += 1
	_vaiven = 0.8
	_t = 0.0
	if reja:
		reja.abrir()
	tocada.emit()


func _process(delta: float) -> void:
	if _vaiven > 0.005:
		_t += delta
		_vaiven *= exp(-0.9 * delta)
		_cuerpo.rotation.x = _vaiven * sin(_t * 6.0)
