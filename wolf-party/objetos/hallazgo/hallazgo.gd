class_name Hallazgo
extends Interactuable
## Un objeto de los que aparecen al azar por las casas y se recogen con E / X: la poción de vitalidad (para quien tenga la
## habilidad &"pociones" o &"beber": la bruja, Papá Noel y Baltasar), la de veneno (&"pociones": la bruja), la carta suelta (&"cartas": la vidente; una al azar del Mazo), la vela
## (&"cartas" o &"vela": la vidente y Papá Noel) y el haz de flechas (&"flechas": Cupido). Los lobos no recogen nada,
## pero los rompen de un zarpazo (recibir_golpe). Quien lo recoge decide si le cabe
## (Personaje.puede_recoger / recoger). Dónde aparecen lo decide el mapa (mapas/pueblo/reparto.gd).

signal recogido(cual: Hallazgo, quien: Personaje)

const TIPOS := {
	&"vitalidad": {"nombre": "poción de vitalidad", "habilidad": [&"pociones", &"beber"], "de": "la bruja, Papá Noel y Baltasar",
		"solo": "solo la recogen", "color": Color(0.25, 0.55, 1.0),
		"modelo": "res://personajes/bruja/modelo/pocion_azul.glb", "alto": 0.05, "escala": 1.6},
	&"veneno": {"nombre": "poción de veneno", "habilidad": &"pociones", "de": "la bruja", "color": Color(0.36, 0.85, 0.20),
		"modelo": "res://personajes/bruja/modelo/pocion_verde.glb", "alto": 0.05, "escala": 1.6, "lleno": "No caben más pociones de veneno"},
	&"carta": {"nombre": "carta", "habilidad": &"cartas", "de": "la vidente", "color": Color(0.70, 0.40, 1.0),
		"modelo": "res://personajes/vidente/modelo/carta.glb", "alto": 0.12, "escala": 2.2, "lleno": "Ya llevas 10 cartas"},
	&"vela": {"nombre": "vela", "habilidad": [&"cartas", &"vela"], "de": "la vidente y Papá Noel", "solo": "solo la recogen",
		"color": Color(1.0, 0.65, 0.25),
		"modelo": "res://personajes/vidente/modelo/vela.glb", "alto": 0.0, "escala": 1.6},
	&"flechas": {"nombre": "haz de flechas", "habilidad": &"flechas", "de": "Cupido", "color": Color(1.0, 0.40, 0.65),
		"modelo": "res://personajes/cupido/modelo/flecha.glb", "alto": 0.12, "escala": 1.0, "copias": 5, "largo": 0.566,
		"recoger": "el haz de flechas", "solo": "solo las recoge", "lleno": "El carcaj está lleno"},
}

@export var tipo: StringName = &"vitalidad"

var _cuerpo: Node3D
var _t := randf() * TAU


func _ready() -> void:
	add_to_group(&"hallazgos")
	add_to_group(&"rompibles")             # los lobos no los recogen, pero los rompen de un zarpazo (Reparto)
	cerca = 1.9
	var d: Dictionary = TIPOS[tipo]
	_cuerpo = _modelo(d)
	_cuerpo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cuerpo.scale = Vector3.ONE * d.escala
	Toon.vestir(_cuerpo)
	add_child(_cuerpo)
	var forma := CollisionShape3D.new()
	var bola := SphereShape3D.new()
	bola.radius = 0.28
	forma.shape = bola
	forma.position.y = 0.15
	add_child(forma)
	add_child(_halo(d.color))


# el modelo, o varios cruzados en abanico (las flechas: el origen está en la cola, se centran para que giren por el medio)
func _modelo(d: Dictionary) -> Node3D:
	var escena := load(d.modelo) as PackedScene
	if d.get("copias", 1) == 1:
		return escena.instantiate() as Node3D
	var n := Node3D.new()
	for i in int(d.copias):
		var c := escena.instantiate() as Node3D
		var giro := Basis(Vector3.UP, deg_to_rad(lerpf(-40.0, 40.0, i / (d.copias - 1.0)))) * Basis(Vector3.RIGHT, deg_to_rad(-10.0))
		c.transform = Transform3D(giro, giro * Vector3(0, 0, d.largo / 2.0) + Vector3(0, 0.015 * i, 0))
		n.add_child(c)
	return n


# un brillo suave de cara a la cámara, para que se vea desde la puerta
func _halo(color: Color) -> MeshInstance3D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(color, 0.55), Color(color, 0.16), Color(color, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = tex
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.75
	q.material = m
	var n := MeshInstance3D.new()
	n.mesh = q
	n.position.y = 0.15
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func _process(delta: float) -> void:
	_t += delta
	_cuerpo.position.y = TIPOS[tipo].alto * TIPOS[tipo].escala + 0.05 + 0.03 * sin(_t * 2.0)
	_cuerpo.rotation.y = _t * 0.8


func texto_de_uso(quien: Personaje) -> String:
	var d: Dictionary = TIPOS[tipo]
	if quien is Lobo:
		return "%s (de un zarpazo, se rompe)" % (String(d.nombre).left(1).to_upper() + String(d.nombre).substr(1))
	if not _es_de(quien):
		return "%s (%s %s)" % [String(d.nombre).left(1).to_upper() + String(d.nombre).substr(1), d.get("solo", "solo la recoge"), d.de]
	if not quien.puede_recoger(tipo):
		return d.get("lleno", "No caben más pociones" if tipo == &"vitalidad" else "Ya la llevas")
	return "E / X: recoger " + d.get("recoger", "la " + d.nombre)


func usable(quien: Personaje) -> bool:
	return _es_de(quien) and quien.puede_recoger(tipo)


# ¿tiene la habilidad (o una de las habilidades) para recogerlo?
func _es_de(quien: Personaje) -> bool:
	var h: Variant = TIPOS[tipo].habilidad
	return (h as Array).any(quien.tiene) if h is Array else quien.tiene(h)


func usar(quien: Personaje) -> void:
	if quien.recoger(tipo):
		recogido.emit(self, quien)
		var son := {&"vitalidad": &"recoger_pocion", &"veneno": &"recoger_pocion", &"flechas": &"recoger_flechas"}.get(tipo, &"recoger") as StringName
		Sonidos.tocar(son, global_position + Vector3.UP * 0.3, -3.0)
		queue_free()


func libre_en_red(quien: Personaje) -> bool:
	return not is_queued_for_deletion() and quien.puede_recoger(tipo)


## Todo lo que se recoge es de un rol (TIPOS: "habilidad").
func es_habilidad(_quien: Personaje) -> bool:
	return true


func punto_de_uso() -> Vector3:
	return global_position + Vector3.UP * 0.2


## Un zarpazo de un lobo lo rompe (lo decide el servidor: Red.golpe); los golpes de los demás no le hacen nada.
func recibir_golpe(_danio: float, _empuje: Vector3, autor: Node = null, _aturde := 0.0) -> void:
	if autor is Lobo and get_parent() is Reparto:
		(get_parent() as Reparto).romper_cosa(self)


## Se hace añicos: unas chispas de su color donde estaba.
func estallar() -> void:
	Sonidos.tocar(&"hallazgo_roto", global_position + Vector3.UP * 0.3, -1.0)
	var chispas := CPUParticles3D.new()
	chispas.one_shot = true
	chispas.emitting = true
	chispas.amount = 24
	chispas.lifetime = 0.7
	chispas.explosiveness = 1.0
	chispas.direction = Vector3.UP
	chispas.spread = 80.0
	chispas.initial_velocity_min = 1.5
	chispas.initial_velocity_max = 3.5
	chispas.gravity = Vector3(0, -6.0, 0)
	chispas.scale_amount_min = 0.5
	chispas.scale_amount_max = 1.0
	var malla := BoxMesh.new()
	malla.size = Vector3.ONE * 0.05
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = TIPOS[tipo].color
	malla.material = mat
	chispas.mesh = malla
	get_parent().add_child(chispas)
	chispas.global_position = global_position + Vector3.UP * 0.15
	chispas.finished.connect(chispas.queue_free)
