class_name Reja
extends StaticBody3D
## Reja que sube cuando suena su campana (Campana.reja) y baja sola al rato. Por dentro se abre al acercarse, para que nadie
## se quede encerrado, y no baja encima de nadie. Por fuera mira a +Z.

@export var modelo: PackedScene
@export var abierta_s := 20.0
@export var sube := 2.75             ## m

const HUECO := Vector3(2.7, 2.75, 0.2)
var _iba := 0.0                       ## 1 subiendo, -1 bajando, 0 quieta

var _queda := 0.0
var _alto := 0.0                     # 0 abajo .. 1 arriba
var _cuerpo: Node3D
var _forma := CollisionShape3D.new()


func _ready() -> void:
	add_to_group(&"reponibles")
	add_to_group(&"sin_agarre")                   # sube y baja: nadie se agarra a ella (Bordillos)
	var caja := BoxShape3D.new()
	caja.size = HUECO
	_forma.shape = caja
	add_child(_forma)
	_cuerpo = modelo.instantiate() as Node3D
	_cuerpo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cuerpo)
	_colocar()


func esta_abierta() -> bool:
	return _alto > 0.8


func abrir(segundos := -1.0) -> void:
	_queda = maxf(_queda, abierta_s if segundos < 0.0 else segundos)


func reponer() -> void:
	_queda = 0.0


func _physics_process(delta: float) -> void:
	_queda = maxf(_queda - delta, 0.0)
	var debajo := false
	for p: Node3D in get_tree().get_nodes_in_group(&"personajes"):
		var d := to_local(p.global_position)
		if absf(d.x) > 1.6 or absf(d.y) > 2.5:
			continue
		if d.z < 0.0 and d.z > -2.2:
			abrir(1.5)
		debajo = debajo or absf(d.z) < 0.75
	var quiere := 1.0 if _queda > 0.0 or (debajo and _alto > 0.05) else 0.0
	var va := 0.0
	if not is_equal_approx(_alto, quiere):
		va = signf(quiere - _alto)
		_alto = move_toward(_alto, quiere, delta / (0.9 if quiere > 0.5 else 2.2))
		_colocar()
	_sonar(va)


# al echar a subir o a bajar, su ruido de cadenas; al llegar abajo, el golpe
func _sonar(va: float) -> void:
	var donde := global_position + Vector3.UP * 1.5
	if va != _iba and va != 0.0:
		Sonidos.tocar(&"reja_subir" if va > 0.0 else &"reja_bajar", donde, -2.0)
	elif _iba < 0.0 and va == 0.0 and _alto <= 0.001:
		Sonidos.tocar(&"reja_golpe", global_position + Vector3.UP * 0.3, -1.0)
	_iba = va


func _colocar() -> void:
	_cuerpo.position.y = sube * smoothstep(0.0, 1.0, _alto)
	_forma.position.y = HUECO.y / 2.0 + _cuerpo.position.y
