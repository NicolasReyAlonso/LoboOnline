class_name EfectosCupido
extends RefCounted
## Los efectos de Cupido:
##   - La flecha en vuelo deja una cola de chispas rosas y blancas (flecha()). Al clavarse, un chispazo rosa (clavada()).
##   - Al enamorar a dos, en cada uno un corazón grande que late y se va, un aro y una lluvia de corazoncitos (enamorar()).
##   - Al deshacerse el vínculo, el corazón de cada uno se parte en dos mitades que caen (romper()).
##   - El aletazo (doble salto): un golpe de aire bajo los pies y unas plumas que caen bailando (aletazo()).
##   - Planeando, las puntas de las alas sueltan alguna pluma y chispas (Planeo, que pone Cupido en _preparar_modelo).
## Lo que tiene que ver con el vínculo solo lo ve quien ve el vínculo (ReglasPartida.ve_vinculo: en una partida, los dos
## enamorados y Cupido); lo demás (flechas, alas), todos, porque ya se ven.
##
## Lo pone Cupido (y Vinculo al romperse), en todos los equipos.

const ROSA := Color(1.0, 0.36, 0.62)          ## el del vínculo (Vinculo.COLOR)
const ROSA_CLARO := Color(1.0, 0.78, 0.88)
const PLUMA := Color(1.0, 0.90, 0.93)          ## algo rosada: blanca se pierde en la nieve


## La cola de chispas de una flecha que acaba de salir.
static func flecha(f: Node3D) -> void:
	var cola := Efectos.particulas(60, 0.35, ROSA, 0.02, 0.05)
	cola.name = "Cola"
	cola.one_shot = false
	cola.explosiveness = 0.0
	cola.spread = 180.0
	cola.initial_velocity_min = 0.05
	cola.initial_velocity_max = 0.3
	cola.gravity = Vector3(0, -0.4, 0)
	cola.color_ramp = _rampa([[0.0, Color.WHITE], [0.3, ROSA_CLARO], [1.0, Color(ROSA, 0.0)]])
	f.add_child(cola)
	cola.position = Vector3.ZERO                   # la cola de la flecha (el origen del modelo)
	if f.has_signal(&"clavada"):
		f.clavada.connect(func(_q, _p) -> void:
			cola.emitting = false)


## La flecha ha dado en "punto" (a "quien", que puede ser null).
static func clavada(donde: Node, quien: Node3D, punto: Vector3, hacia: Vector3) -> void:
	if donde == null:
		return
	var en_alguien := quien != null and quien is CharacterBody3D
	Efectos.chispazo(donde, punto, hacia, ROSA, "ChispazoFlecha", 1.0 if en_alguien else 0.6)


## Dos enamorados: en cada uno, el corazón que late y se va, un aro y corazoncitos.
static func enamorar(v: Vinculo) -> void:
	if not ReglasPartida.ve_vinculo(v):
		return
	var donde := v.get_parent()
	for n: Node3D in [v.a, v.b]:
		if not is_instance_valid(n) or donde == null:
			continue
		var pos := n.global_position + Vector3.UP * 1.1
		var raiz := Node3D.new()
		raiz.name = "Enamorados"
		donde.add_child(raiz, true)          # con nombre legible aunque haya otro igual
		raiz.global_position = pos
		var corazon := _sprite(Vinculo.corazon(), 0.006)
		raiz.add_child(corazon)
		corazon.scale = Vector3.ONE * 0.3
		var t := corazon.create_tween()
		t.tween_property(corazon, "scale", Vector3.ONE * 1.25, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(corazon, "scale", Vector3.ONE * 0.95, 0.12)
		t.tween_property(corazon, "scale", Vector3.ONE * 1.15, 0.12)
		t.parallel().tween_property(corazon, "position", Vector3.UP * 0.9, 0.7).set_delay(0.1)
		t.tween_property(corazon, "modulate:a", 0.0, 0.3)
		Efectos.aro(raiz, ROSA, 0.6, 3.0, 0.4)
		var lluvia := _corazoncitos(18)
		raiz.add_child(lluvia)
		Efectos.irse(raiz, 1.4)


## El vínculo se ha deshecho: el corazón de cada uno se parte en dos mitades que caen.
static func romper(v: Vinculo) -> void:
	if not ReglasPartida.ve_vinculo(v):
		return
	var donde := v.get_parent()
	for n in [v.a, v.b]:
		if not is_instance_valid(n) or donde == null or not (n as Node3D).is_inside_tree():
			continue
		var raiz := Node3D.new()
		raiz.name = "CorazonRoto"
		donde.add_child(raiz, true)          # con nombre legible aunque haya otro igual
		raiz.global_position = (n as Node3D).global_position + Vector3.UP * 2.1
		var tex := Vinculo.corazon()
		var mitad := tex.get_width() / 2
		for lado in [-1, 1]:
			var s := _sprite(tex, 0.0065)
			s.region_enabled = true
			s.region_rect = Rect2(0 if lado < 0 else mitad, 0, mitad, tex.get_height())
			s.position = Vector3(lado * mitad * 0.0065 * 0.5, 0, 0)
			s.modulate = ROSA.darkened(0.15)
			raiz.add_child(s)
			var t := s.create_tween().set_parallel()
			# un momento entero, y luego se separa, gira y cae mientras se apaga
			t.tween_property(s, "position", s.position + Vector3(lado * 0.3, -0.6, 0), 0.9).set_delay(0.18).set_ease(Tween.EASE_IN)
			t.tween_property(s, "rotation:z", -lado * 0.9, 0.9).set_delay(0.18)
			t.tween_property(s, "modulate", Color(0.55, 0.45, 0.5, 0.0), 0.6).set_delay(0.6)
		Efectos.irse(raiz, 1.25)


## El aletazo: un golpe de aire bajo los pies y plumas que caen bailando.
static func aletazo(c: Node3D) -> void:
	var donde := c.get_parent()
	if donde == null or not c.is_visible_in_tree():
		return
	var raiz := Node3D.new()
	raiz.name = "Aletazo"
	donde.add_child(raiz, true)          # con nombre legible aunque haya otro igual
	raiz.global_position = c.global_position + Vector3.UP * 0.9
	var aire := Efectos.particulas(14, 0.35, Color(1, 1, 1, 0.55), 0.06, 0.14)
	aire.direction = Vector3.DOWN
	aire.spread = 55.0
	aire.initial_velocity_min = 2.0
	aire.initial_velocity_max = 3.5
	aire.damping_min = 5.0
	aire.damping_max = 7.0
	aire.position = Vector3.DOWN * 0.6
	raiz.add_child(aire)
	raiz.add_child(plumas(10, 0.45))
	Efectos.irse(raiz, 1.8)


## "cuantas" plumas que salen hacia fuera desde un poco por detrás y caen despacio, girando.
static func plumas(cuantas: int, radio: float, seguidas := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Plumas"
	p.amount = cuantas
	p.lifetime = 1.5
	p.one_shot = not seguidas
	p.explosiveness = 0.0 if seguidas else 0.9
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radio
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.gravity = Vector3(0, -0.7, 0)
	p.damping_min = 1.0
	p.damping_max = 1.6
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -200.0
	p.angular_velocity_max = 200.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.0
	p.color_ramp = _rampa([[0.0, PLUMA], [0.7, PLUMA], [1.0, Color(PLUMA, 0.0)]])
	var malla := QuadMesh.new()
	malla.size = Vector2(0.09, 0.19)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = textura_pluma()
	malla.material = m
	p.mesh = malla
	p.emitting = true
	return p


## Planeando, de cada punta de las alas salen alguna pluma y unas chispas rosas.
class Planeo extends Node3D:
	var cupido: Node3D
	var esqueleto: Skeleton3D
	var _puntas: Array[int] = []
	var _emisores: Array[CPUParticles3D] = []

	func _init(de: Node3D, sk: Skeleton3D) -> void:
		name = "PlumasPlaneo"
		cupido = de
		esqueleto = sk
		top_level = true

	func _ready() -> void:
		for h in ["AlaL_1", "AlaR_1"]:
			var i := esqueleto.find_bone(h)
			if i < 0:
				continue
			_puntas.append(i)
			var plumas := EfectosCupido.plumas(5, 0.08, true)
			plumas.emitting = false
			add_child(plumas)
			_emisores.append(plumas)
			var chispas := Efectos.particulas(10, 0.4, ROSA_CLARO, 0.015, 0.035)
			chispas.one_shot = false
			chispas.explosiveness = 0.0
			chispas.spread = 180.0
			chispas.initial_velocity_min = 0.1
			chispas.initial_velocity_max = 0.4
			chispas.gravity = Vector3(0, 0.2, 0)
			chispas.emitting = false
			add_child(chispas)
			_emisores.append(chispas)

	## ¿Está soltando plumas ahora?
	func sale() -> bool:
		return not _emisores.is_empty() and _emisores[0].emitting

	func _process(_delta: float) -> void:
		var si: bool = cupido.planeando and cupido.modelo.is_visible_in_tree()
		for k in _puntas.size():
			var pos := (esqueleto.global_transform * esqueleto.get_bone_global_pose(_puntas[k])).origin
			for e in [_emisores[k * 2], _emisores[k * 2 + 1]]:
				(e as CPUParticles3D).global_position = pos
				if e.emitting != si:
					e.emitting = si


static func _sprite(tex: Texture2D, pixel: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = pixel
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.modulate = ROSA
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s


static func _corazoncitos(cuantos: int) -> CPUParticles3D:
	var p := Efectos.particulas(cuantos, 0.9, ROSA, 0.09, 0.16)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0, -1.0, 0)
	var m := (p.mesh as QuadMesh).material as StandardMaterial3D
	m.albedo_texture = Vinculo.corazon()
	p.color_ramp = _rampa([[0.0, ROSA_CLARO], [0.3, ROSA], [1.0, Color(ROSA, 0.0)]])
	return p


static func _rampa(puntos: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(puntos.map(func(p): return p[0]))
	g.colors = PackedColorArray(puntos.map(func(p): return p[1]))
	return g


static var _pluma: Texture2D


## Una pluma (32 x 64): un óvalo blanco algo puntiagudo arriba, con el cañón en medio y los bordes deshilachados.
static func textura_pluma() -> Texture2D:
	if _pluma:
		return _pluma
	var w := 32
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var u := (x + 0.5) / w * 2.0 - 1.0              # -1 a 1
			var v := 1.0 - (y + 0.5) / h                     # 0 abajo, 1 arriba
			var ancho := sin(clampf(v, 0.0, 1.0) * PI) * (0.95 - 0.35 * v)
			var barbas := 0.9 + 0.1 * sin(v * 40.0 + signf(u) * 2.0)      # deshilachada
			var a := clampf((ancho * barbas - absf(u)) * w * 0.25, 0.0, 1.0) if v > 0.12 else 0.0
			var canon := absf(u) < 0.07 and v < 0.95
			if canon:
				a = 1.0
			# el borde algo más oscuro, para que se vea sobre la nieve
			var borde := clampf(1.0 - (ancho * barbas - absf(u)) * 6.0, 0.0, 1.0)
			var c := Color(0.86, 0.72, 0.78) if canon else Color(1, 1, 1).lerp(Color(0.85, 0.62, 0.72), borde * 0.8)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	_pluma = ImageTexture.create_from_image(img)
	return _pluma
