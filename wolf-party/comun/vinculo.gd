class_name Vinculo
extends Node3D
## Dos enamorados: lo pone Cupido con dos flechas, una a cada uno. Mientras dura ("dura_s"), el daño que recibe uno se lo
## llevan los dos: si a uno le quitan 20 de vida, al otro también (sin el empujón). Entre los dos se ve un hilo rosa, un
## corazón encima de cada uno y corazoncitos que le salen alrededor; en una partida, solo lo ven los dos enamorados y
## Cupido (ReglasPartida.ve_vinculo). Lo lleva cualquiera que tenga una variable "vinculo" y la consulte en recibir_golpe
## (Personaje y Diana), como el escudo. Cada uno solo puede estar en un vínculo: uno nuevo deshace el que tuviera.

signal acabado                        ## se ha pasado el tiempo, o uno de los dos ya no está

const COLOR := Color(1.0, 0.36, 0.62)
const AVISA_S := 1.5                  ## parpadea cuando le queda menos
const ALTO := 1.05                    ## a qué altura de cada uno va el hilo

var a: Node3D
var b: Node3D
var autor: Node3D                     ## quien lo ha puesto
var dura_s := 10.0
var tiempo := 0.0
var _hilo := MeshInstance3D.new()
var _corazones: Array[Sprite3D] = []
var _nubes: Array[CPUParticles3D] = []  # los corazoncitos que salen alrededor de cada uno
var _repartiendo := false             # para que el daño que pasa al otro no vuelva rebotado
var _fuera := false

static var _textura: Texture2D


## ¿Se le puede poner a este nodo?
static func vale_para(n: Node) -> bool:
	return n is Node3D and &"vinculo" in n and n.has_method(&"recibir_golpe")


## Une a "uno" y "otro" durante "segundos". Si alguno ya estaba en otro vínculo, ese se deshace.
static func unir(uno: Node3D, otro: Node3D, segundos: float, de: Node3D = null) -> Vinculo:
	for n in [uno, otro]:
		if n.vinculo:
			n.vinculo.quitar()
	var v := Vinculo.new()
	v.name = "Vinculo"
	v.a = uno
	v.b = otro
	v.autor = de
	v.dura_s = segundos
	uno.vinculo = v
	otro.vinculo = v
	var donde: Node = de.get_parent() if de and de.get_parent() else uno.get_parent()
	donde.add_child(v)
	return v


## El otro enamorado de "n" (null si n no está en este vínculo).
func pareja(n: Node3D) -> Node3D:
	return b if n == a else a if n == b else null


## Lo llama recibir_golpe de "n" con el daño que le entra (ya descontado el escudo): se lo pasa a su pareja.
func compartir(n: Node3D, danio: float, de: Node = null) -> void:
	var otro := pareja(n)
	if _repartiendo or _fuera or danio <= 0.0 or not is_instance_valid(otro):
		return
	_repartiendo = true
	otro.recibir_golpe(danio, Vector3.ZERO, de)
	_repartiendo = false


func quitar() -> void:
	if _fuera:
		return
	_fuera = true
	for n in [a, b]:
		if is_instance_valid(n) and n.vinculo == self:
			n.vinculo = null
	acabado.emit()
	queue_free()


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = COLOR
	m.emission_enabled = true
	m.emission = COLOR
	m.emission_energy_multiplier = 1.4
	var c := CylinderMesh.new()
	c.top_radius = 0.018
	c.bottom_radius = 0.018
	c.height = 1.0
	c.radial_segments = 6
	c.rings = 1
	c.material = m
	_hilo.mesh = c
	_hilo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_hilo)
	for i in 2:
		var s := Sprite3D.new()
		s.texture = corazon()
		s.pixel_size = 0.005
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.shaded = false
		s.no_depth_test = true
		s.modulate = COLOR
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(s)
		_corazones.append(s)
		var nube := _corazoncitos()
		add_child(nube)
		_nubes.append(nube)
	visible = ReglasPartida.ve_vinculo(self)
	_colocar()


# corazoncitos que suben alrededor del cuerpo y se desvanecen (en el mundo: el emisor se mueve con él en _colocar)
func _corazoncitos() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.local_coords = false
	p.amount = 10
	p.lifetime = 1.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.55
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.6
	p.gravity = Vector3(0, 0.25, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.1
	var desvanece := Gradient.new()
	desvanece.set_color(0, Color(1, 1, 1, 0.0))
	desvanece.add_point(0.2, Color(1, 1, 1, 1.0))
	desvanece.set_color(desvanece.get_point_count() - 1, Color(1, 1, 1, 0.0))
	p.color_ramp = desvanece
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = corazon()
	m.albedo_color = COLOR
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = true
	return p


func _process(delta: float) -> void:
	tiempo += delta
	if tiempo >= dura_s or not _vale(a) or not _vale(b):
		quitar()
		return
	_colocar()


# sin tipo: si uno de los dos ya no existe (se ha ido de la partida), aquí llega liberado
func _vale(n: Variant) -> bool:
	return is_instance_valid(n) and (n as Node3D).is_inside_tree() and n.vinculo == self


func _colocar() -> void:
	var p := a.global_position + Vector3.UP * ALTO
	var q := b.global_position + Vector3.UP * ALTO
	var largo := p.distance_to(q)
	var queda := dura_s - tiempo
	var ve := queda > AVISA_S or fmod(queda, 0.3) > 0.12
	_hilo.visible = ve and largo > 0.05
	if _hilo.visible:
		var y := (q - p) / largo
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
		_hilo.global_transform = Transform3D(Basis(x, y * largo, x.cross(y)), (p + q) / 2.0)
	var latido := 1.0 + 0.18 * maxf(sin(tiempo * 7.0), 0.0)
	for i in 2:
		var n: Node3D = a if i == 0 else b
		_corazones[i].visible = ve
		_corazones[i].global_position = n.global_position + Vector3.UP * (_alto(n) + 0.35)
		_corazones[i].scale = Vector3.ONE * latido
		_nubes[i].global_position = n.global_position + Vector3.UP * _alto(n) * 0.55


func _alto(n: Node3D) -> float:
	for f in n.find_children("*", "CollisionShape3D", false, false):
		var cap := (f as CollisionShape3D).shape as CapsuleShape3D
		if cap:
			return (f as CollisionShape3D).position.y + cap.height / 2.0
	return 1.8


## Un corazón blanco con el borde suave (se tiñe con modulate).
static func corazon() -> Texture2D:
	if _textura:
		return _textura
	var lado := 64
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	for j in lado:
		for i in lado:
			var x := (i + 0.5) / lado * 2.6 - 1.3
			var y := 1.25 - (j + 0.5) / lado * 2.6
			var f := pow(x * x + y * y - 1.0, 3.0) - x * x * y * y * y
			img.set_pixel(i, j, Color(1, 1, 1, clampf(-f * 40.0, 0.0, 1.0)))
	_textura = ImageTexture.create_from_image(img)
	return _textura
