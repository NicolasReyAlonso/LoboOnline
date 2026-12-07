class_name DianaQuePega
extends Diana
## Muñeco de prácticas que devuelve los golpes, para ensayar la guardia y el parry: si hay un personaje cerca, se gira
## hacia él, avisa (se echa atrás y se enciende) y pega. Si le hacen un parry se queda aturdido (aturdir).

@export var danio := 20.0
@export var empuje := 7.0            ## m/s
@export var alcance := 2.1           ## m
@export var cada_s := 2.0            ## s entre golpes
@export var aviso_s := 0.55          ## s desde que avisa hasta que pega

var pegados := 0                     ## golpes que ha dado (para las pruebas)
var _espera := 1.0
var _aviso_t := -1.0
var _aturdido_t := 0.0
var _material: StandardMaterial3D


func _ready() -> void:
	color = Color(0.45, 0.22, 0.20)
	super()
	_material = ((_cuerpo.get_child(0) as MeshInstance3D).mesh as CapsuleMesh).material
	_material.emission = Color(1.0, 0.25, 0.05)
	# un brazo, para que se vea hacia dónde mira y cuándo pega
	var brazo := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = 0.1
	c.height = 0.75
	c.material = _material
	brazo.mesh = c
	brazo.position = Vector3(0, 1.35, 0.4)
	brazo.rotation.x = PI / 2.0
	_cuerpo.add_child(brazo)


func aturdir(s: float) -> void:
	_aturdido_t = maxf(_aturdido_t, s)
	_dejar_de_avisar()


func esta_aturdido() -> bool:
	return _aturdido_t > 0.0


func _physics_process(delta: float) -> void:
	super(delta)
	_aturdido_t = maxf(_aturdido_t - delta, 0.0)
	if esta_derribado():
		_dejar_de_avisar()
		return
	_cuerpo.rotation.z = sin(Time.get_ticks_msec() * 0.02) * 0.12 if esta_aturdido() else 0.0
	if esta_aturdido():
		return
	var rival := _rival()
	if _aviso_t >= 0.0:
		_aviso_t += delta
		_cuerpo.rotation.x = -0.28 * minf(_aviso_t / (aviso_s * 0.6), 1.0)
		if _aviso_t >= aviso_s:
			_pegar(rival)
	elif rival and _distancia(rival) < alcance:
		var d := rival.global_position - global_position
		_cuerpo.rotation.y = lerp_angle(_cuerpo.rotation.y, atan2(d.x, d.z), 1.0 - exp(-10.0 * delta))
		_espera -= delta
		if _espera <= 0.0:
			_aviso_t = 0.0
			_material.emission_enabled = true


func _distancia(n: Node3D) -> float:
	var d := n.global_position - global_position
	return Vector2(d.x, d.z).length()


func _rival() -> Personaje:
	var mejor: Personaje = null
	for n: Personaje in get_tree().get_nodes_in_group(&"personajes"):
		if n.controlable and not n.esta_derribado() and (mejor == null or _distancia(n) < _distancia(mejor)):
			mejor = n
	return mejor


func _dejar_de_avisar() -> void:
	_aviso_t = -1.0
	_espera = cada_s
	_material.emission_enabled = false


func _pegar(rival: Personaje) -> void:
	_dejar_de_avisar()
	var t := create_tween()
	t.tween_property(_cuerpo, "rotation:x", 0.35, 0.06)
	t.tween_property(_cuerpo, "rotation:x", 0.0, 0.3)
	if rival and _distancia(rival) < alcance + 0.3:
		pegados += 1
		var d := rival.global_position - global_position
		d.y = 0.0
		rival.recibir_golpe(danio, d.normalized() * empuje, self)
