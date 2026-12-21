class_name EfectosAzada
extends RefCounted
## Los efectos del azadazo del elfo:
##   - Estela: una cinta detrás de la chapa mientras baja (DESDE a HASTA de la animación azadazo, cuando la chapa va a más de
##     20 m/s; medido con la azada en la mano), dorada por dentro y verde por el borde, entre el mango y la punta de la chapa.
##     Va con el cuerpo, como la de las garras del lobo, y se afina hasta desaparecer en VIDA segundos.
##   - Golpe en el suelo: donde cae la chapa, una nube de nieve y unos terrones que saltan (aunque no dé a nadie).
##   - Golpe a alguien: chispazo blanco y dorado con un anillo a la altura del pecho de cada uno al que alcanza.
## El aturdimiento (las estrellas que giran sobre la cabeza) es de todos: EstrellasMareo, en comun.
##
## Lo pone Elfo: la estela en _preparar_modelo y golpe() en cada azadazo (también en las copias de la red).

const DESDE := 0.20                   ## s de azadazo: la chapa empieza a bajar
const HASTA := 0.38                   ## y da en el suelo
const VIDA := 0.22                    ## s que tarda en irse cada punto
const NUCLEO := Color(1.0, 0.95, 0.70)
const BORDE := Color(0.25, 0.80, 0.35)
const NIEVE := Color(0.93, 0.96, 1.0)
const TIERRA := Color(0.36, 0.25, 0.16)
const DORADO := Color(1.0, 0.80, 0.30)
# en la azada (modelo: +Y por el mango desde el extremo, +Z la chapa)
const PUNTA := Vector3(0.0, 1.06, 0.19)       ## la punta de la chapa
const MANGO := Vector3(0.0, 0.70, 0.0)        ## por donde empieza la cinta, en el mango

const SOMBREADOR := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 nucleo : source_color;
uniform vec3 borde : source_color;
// UV.y: 0 en el mango, 1 en la punta. COLOR.a: opacidad
void fragment() {
	float hacia_punta = smoothstep(0.0, 0.55, UV.y);
	float filo = smoothstep(0.55, 0.95, UV.y);
	ALBEDO = mix(nucleo, borde, filo * 0.85);
	ALPHA = COLOR.a * hacia_punta * (1.0 - smoothstep(0.96, 1.0, UV.y) * 0.6);
}
"""


## La cinta de la chapa.
class Estela extends MeshInstance3D:
	static var _material: ShaderMaterial

	var elfo: Elfo
	var _malla := ImmediateMesh.new()
	var _puntos: Array = []           # [edad, punta, mango], respecto al elfo, del más viejo al más nuevo
	var _barriendo := false

	func _init(de: Elfo) -> void:
		name = "EstelaAzada"
		elfo = de

	func _ready() -> void:
		if _material == null:
			_material = ShaderMaterial.new()
			_material.shader = Shader.new()
			_material.shader.code = SOMBREADOR
			_material.set_shader_parameter(&"nucleo", NUCLEO)
			_material.set_shader_parameter(&"borde", BORDE)
		mesh = _malla
		material_override = _material
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 5, 6))

	## ¿Se está viendo ahora?
	func se_ve() -> bool:
		return is_visible_in_tree() and _malla.get_surface_count() > 0

	func _process(delta: float) -> void:
		for p: Array in _puntos:
			p[0] += delta
		while not _puntos.is_empty() and _puntos[0][0] >= VIDA:
			_puntos.pop_front()
		var azada := elfo.montaje.azada as Node3D
		_barriendo = elfo.accion == "azadazo" and elfo._t >= DESDE and elfo._t <= HASTA and azada.visible \
			and elfo.modelo.is_visible_in_tree()
		if _barriendo:
			var a_mi := get_global_transform_interpolated().affine_inverse() * azada.get_global_transform_interpolated()
			_puntos.append([0.0, a_mi * PUNTA, a_mi * MANGO])
		_dibujar()

	func _dibujar() -> void:
		_malla.clear_surfaces()
		if _puntos.size() < 2:
			return
		_malla.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in _puntos.size():
			var p: Array = _puntos[i]
			var vida := 1.0 - float(p[0]) / VIDA
			var a := clampf(vida, 0.0, 1.0) * clampf(float(i) / 2.0, 0.0, 1.0) * 0.9
			var punta: Vector3 = p[1]
			var mango: Vector3 = (p[2] as Vector3).lerp(punta, 1.0 - vida)       # se afina hacia la punta
			_malla.surface_set_color(Color(1, 1, 1, a))
			_malla.surface_set_uv(Vector2(float(i) / (_puntos.size() - 1), 0.0))
			_malla.surface_add_vertex(mango)
			_malla.surface_set_color(Color(1, 1, 1, a))
			_malla.surface_set_uv(Vector2(float(i) / (_puntos.size() - 1), 1.0))
			_malla.surface_add_vertex(punta)
		_malla.surface_end()


static func poner_estela(elfo: Elfo) -> Estela:
	var e := Estela.new(elfo)
	elfo.add_child(e)
	return e


## El azadazo ha llegado: la nube donde cae la chapa y el chispazo en cada uno al que da.
static func golpe(elfo: Elfo, alcanzados: Array) -> void:
	var donde := elfo.get_parent()
	if donde == null or not elfo.modelo.is_visible_in_tree():
		return
	var frente := Vector3(0, 0, 1).rotated(Vector3.UP, elfo.modelo.global_rotation.y)
	var cae := elfo.global_position + frente * 0.9
	var rayo := PhysicsRayQueryParameters3D.create(cae + Vector3.UP * 0.8, cae + Vector3.DOWN * 1.2, 1, [elfo.get_rid()])
	var choque := elfo.get_world_3d().direct_space_state.intersect_ray(rayo)
	if not choque.is_empty():
		_suelo(donde, choque.position, choque.normal, frente)
	for quien in alcanzados:
		if quien is Node3D and is_instance_valid(quien):
			var pecho := (quien as Node3D).global_position + Vector3.UP * 0.9 - frente * 0.25
			_chispazo(donde, pecho, frente)


static func _suelo(donde: Node, pos: Vector3, normal: Vector3, frente: Vector3) -> void:
	var n := Node3D.new()
	n.name = "GolpeAzada"
	donde.add_child(n)
	n.global_position = pos + normal * 0.03
	var nube := _particulas(14, 0.5, Color(NIEVE, 0.7), 0.05, 0.12)
	nube.direction = normal
	nube.spread = 70.0
	nube.initial_velocity_min = 0.8
	nube.initial_velocity_max = 2.0
	nube.gravity = Vector3(0, -1.2, 0)
	nube.damping_min = 2.0
	nube.damping_max = 3.0
	n.add_child(nube)
	var terrones := _particulas(10, 0.6, TIERRA, 0.03, 0.06)
	terrones.direction = (normal + frente * 0.6).normalized()
	terrones.spread = 45.0
	terrones.initial_velocity_min = 2.0
	terrones.initial_velocity_max = 3.6
	terrones.gravity = Vector3(0, -9.8, 0)
	n.add_child(terrones)
	_irse(n, 0.8)


static func _chispazo(donde: Node, pos: Vector3, frente: Vector3) -> void:
	var n := Node3D.new()
	n.name = "ChispazoAzada"
	donde.add_child(n)
	n.global_position = pos
	var chispas := _particulas(18, 0.32, DORADO, 0.025, 0.05)
	chispas.direction = -frente
	chispas.spread = 80.0
	chispas.initial_velocity_min = 3.0
	chispas.initial_velocity_max = 6.0
	chispas.gravity = Vector3(0, -6.0, 0)
	n.add_child(chispas)
	var blancas := _particulas(8, 0.2, Color.WHITE, 0.02, 0.04)
	blancas.spread = 180.0
	blancas.initial_velocity_min = 1.5
	blancas.initial_velocity_max = 3.0
	n.add_child(blancas)
	# un anillo que se abre de cara a quien golpea
	var anillo := MeshInstance3D.new()
	var plano := QuadMesh.new()
	plano.size = Vector2.ONE * 0.32
	anillo.mesh = plano
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = _textura_anillo()
	m.albedo_color = DORADO
	anillo.material_override = m
	anillo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(anillo)
	var t := n.create_tween().set_parallel()
	t.tween_property(anillo, "scale", Vector3.ONE * 2.2, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(m, "albedo_color:a", 0.0, 0.2)
	_irse(n, 0.6)


static func _particulas(cuantas: int, vida: float, color: Color, desde: float, hasta: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = cuantas
	p.lifetime = vida
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = false
	# el tamaño va en la malla y la escala se queda cerca de 1 (como en EfectosCarta)
	p.scale_amount_min = desde / hasta
	p.scale_amount_max = 1.0
	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 1.0))
	curva.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curva
	var malla := QuadMesh.new()
	malla.size = Vector2.ONE * hasta
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _textura_punto()
	malla.material = m
	p.mesh = malla
	p.color = color
	p.emitting = true
	return p


static func _irse(n: Node, s: float) -> void:
	n.get_tree().create_timer(s).timeout.connect(func() -> void:
		if is_instance_valid(n):
			n.queue_free())


static var _punto: Texture2D
static var _anillo: Texture2D


static func _textura_punto() -> Texture2D:
	if _punto == null:
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		g.gradient = Gradient.new()
		g.gradient.set_color(0, Color(1, 1, 1, 1))
		g.gradient.set_color(1, Color(1, 1, 1, 0))
		_punto = g
	return _punto


## Un aro fino y blando (64 x 64), hueco por dentro.
static func _textura_anillo() -> Texture2D:
	if _anillo == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var r := (Vector2(x, y) + Vector2(0.5, 0.5) - Vector2(n, n) / 2.0).length() / (n / 2.0)
				var a := clampf(1.0 - absf(r - 0.8) / 0.12, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * a))
		_anillo = ImageTexture.create_from_image(img)
	return _anillo
