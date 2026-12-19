class_name Barricada
extends StaticBody3D
## Tablas que cierran un paso. Se rompen a golpes: los de cerca (zarpazos, puñetazos, hachazos) le hacen todo el daño y lo
## que llega de lejos (balas, cartas, pociones), una cuarta parte. Por dentro, quien se acerque la tira sola, para que nadie
## se quede encerrado. Al rato se vuelve a montar. Por fuera mira a +Z.
## En red decide el servidor (le llegan los golpes, y mira quién se acerca) y avisa a los demás de cuándo se rompe y se
## vuelve a montar.

signal rota

@export var modelo: PackedScene
@export var vida_maxima := 90.0
@export var reaparece_en := 45.0
@export var de_lejos := 0.25         ## fracción del daño que llega desde más de CERCA
@export var hondo := 9.5             ## m de recinto por detrás: con alguien dentro no se monta

const CERCA := 3.4
const HUECO := Vector3(3.0, 3.0, 0.5)

var vida := 0.0
var _cuerpo: Node3D
var _forma := CollisionShape3D.new()
var _falta := 0.0
var _tiembla: Tween


func _ready() -> void:
	add_to_group(&"golpeables")
	add_to_group(&"reponibles")
	add_to_group(&"sin_agarre")                   # se rompe y vuelve: nadie se agarra a ella (Bordillos)
	vida = vida_maxima
	var caja := BoxShape3D.new()
	caja.size = HUECO
	_forma.shape = caja
	_forma.position.y = HUECO.y / 2.0
	add_child(_forma)
	_cuerpo = modelo.instantiate() as Node3D
	add_child(_cuerpo)


func esta_rota() -> bool:
	return _falta > 0.0


func recibir_golpe(danio: float, _empuje: Vector3, autor: Node = null, _aturde := 0.0) -> void:
	if esta_rota() or danio <= 0.0:
		return
	var quien := autor as Node3D
	vida -= danio * (1.0 if quien and quien.global_position.distance_to(global_position) < CERCA else de_lejos)
	if vida <= 0.0:
		romper()
		return
	if Red.activa() and multiplayer.is_server():
		_temblar.rpc()
	_temblar()


@rpc("authority", "call_remote", "unreliable")
func _temblar() -> void:
	if _tiembla:
		_tiembla.kill()
	_tiembla = create_tween()
	Sonidos.tocar(&"barricada_golpe", global_position + Vector3.UP * 1.5, -2.0)
	for k in 4:
		_tiembla.tween_property(_cuerpo, "rotation:x", [0.05, -0.04, 0.02, 0.0][k], 0.05)


func romper() -> void:
	if esta_rota():
		return
	if Red.activa() and multiplayer.is_server():
		_romper_red.rpc()
	_falta = reaparece_en
	_cuerpo.visible = false
	_forma.set_deferred(&"disabled", true)
	remove_from_group(&"golpeables")
	_astillas()
	Sonidos.tocar(&"barricada_rota", global_position + Vector3.UP * 1.5)
	rota.emit()


@rpc("authority", "call_remote", "reliable")
func _romper_red() -> void:
	romper()


@rpc("authority", "call_remote", "reliable")
func _reponer_red() -> void:
	reponer()


func reponer() -> void:
	if Red.activa() and multiplayer.is_server():
		_reponer_red.rpc()
	if _falta > 0.0:                         # estaba rota: la vuelven a montar
		Sonidos.tocar(&"barricada_montar", global_position + Vector3.UP * 1.5, -3.0)
	_falta = 0.0
	vida = vida_maxima
	_cuerpo.visible = true
	_cuerpo.rotation.x = 0.0
	_forma.set_deferred(&"disabled", false)
	if not is_in_group(&"golpeables"):
		add_to_group(&"golpeables")


func _physics_process(delta: float) -> void:
	if Red.activa() and not multiplayer.is_server():
		return                        # lo decide el servidor (_romper_red, _reponer_red)
	if not esta_rota():
		for p: Node3D in get_tree().get_nodes_in_group(&"personajes"):
			var d := to_local(p.global_position)
			if d.z < -0.2 and d.z > -1.3 and absf(d.x) < 1.2 and absf(d.y) < 1.5:
				romper()
				return
		return
	_falta = maxf(_falta - delta, 0.001)
	if _falta <= 0.001 and not _hay_alguien():
		reponer()


func _hay_alguien() -> bool:
	for p: Node3D in get_tree().get_nodes_in_group(&"personajes"):
		var d := to_local(p.global_position)
		if d.z < 1.5 and d.z > -hondo and absf(d.x) < 9.0 and absf(d.y) < 12.0:
			return true
	return false


# las tablas salen volando y se hunden en la nieve
func _astillas() -> void:
	for k in 7:
		var t := RigidBody3D.new()
		t.collision_layer = 0
		t.mass = 4.0
		var malla := BoxMesh.new()
		malla.size = Vector3(randf_range(0.5, 1.2), 0.14, 0.30)
		malla.material = load("res://mapas/pueblo/materiales/%s.tres" % ("Galleta" if k % 2 else "Veta"))
		var ver := MeshInstance3D.new()
		ver.mesh = malla
		t.add_child(ver)
		var f := CollisionShape3D.new()
		var c := BoxShape3D.new()
		c.size = malla.size
		f.shape = c
		t.add_child(f)
		get_parent().add_child(t)
		t.global_transform = global_transform * Transform3D(Basis(Vector3.BACK, randf_range(-0.6, 0.6)), Vector3(randf_range(-0.8, 0.8), 0.3 + 0.3 * k, 0.0))
		t.linear_velocity = global_basis * Vector3(randf_range(-2.0, 2.0), randf_range(1.5, 4.0), randf_range(-4.0, 4.0))
		t.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		var fin := t.create_tween()
		fin.tween_interval(4.0)
		fin.tween_property(ver, "scale", Vector3.ONE * 0.01, 0.5)
		fin.tween_callback(t.queue_free)
