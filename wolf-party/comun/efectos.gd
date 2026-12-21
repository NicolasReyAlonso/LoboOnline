class_name Efectos
extends RefCounted
## Piezas de efectos que comparten los personajes:
##   - Efectos.Estela: la cinta que deja un arma al barrer (la azada del elfo, el bastón de Baltasar). Une, fotograma a
##     fotograma, dos puntos del arma (la base y la punta) mientras "activa" diga que sí, va con el cuerpo de quien la lleva y
##     se afina hacia la punta hasta desaparecer en "vida" segundos. Dentro, el color "nucleo"; hacia la punta, "borde".
##   - particulas(): una ráfaga de una vez (CPUParticles3D) de puntos blandos, con el tamaño en metros.
##   - chispazo(): chispas y un aro que se abre, donde un golpe da a alguien.
##   - aro(): solo el aro, de cara a la cámara.
##   - irse(): borra un nodo al rato.

const SOMBREADOR_ESTELA := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 nucleo : source_color;
uniform vec3 borde : source_color;
// UV.y: 0 en la base, 1 en la punta. COLOR.a: opacidad
void fragment() {
	float hacia_punta = smoothstep(0.0, 0.55, UV.y);
	float filo = smoothstep(0.55, 0.95, UV.y);
	ALBEDO = mix(nucleo, borde, filo * 0.85);
	ALPHA = COLOR.a * hacia_punta * (1.0 - smoothstep(0.96, 1.0, UV.y) * 0.6);
}
"""


class Estela extends MeshInstance3D:
	var quien: Node3D                 ## con quien va (la cinta se guarda respecto a él)
	var arma: Node3D
	var punta: Vector3                ## en el arma
	var base: Vector3
	var activa: Callable              ## () -> bool: ¿está barriendo ahora?
	var vida := 0.22
	var _malla := ImmediateMesh.new()
	var _puntos: Array = []           # [edad, punta, base], respecto a quien, del más viejo al más nuevo

	static var _materiales := {}

	func _init(de: Node3D, con: Node3D, p: Vector3, b: Vector3, cuando: Callable, nucleo: Color, borde: Color,
			segundos := 0.22, nombre := "Estela") -> void:
		name = nombre
		quien = de
		arma = con
		punta = p
		base = b
		activa = cuando
		vida = segundos
		var clave := [nucleo, borde]
		if not _materiales.has(clave):
			var m := ShaderMaterial.new()
			m.shader = Shader.new()
			m.shader.code = SOMBREADOR_ESTELA
			m.set_shader_parameter(&"nucleo", nucleo)
			m.set_shader_parameter(&"borde", borde)
			_materiales[clave] = m
		material_override = _materiales[clave]

	func _ready() -> void:
		mesh = _malla
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))

	## ¿Se está viendo ahora?
	func se_ve() -> bool:
		return is_visible_in_tree() and _malla.get_surface_count() > 0

	func _process(delta: float) -> void:
		for p: Array in _puntos:
			p[0] += delta
		while not _puntos.is_empty() and _puntos[0][0] >= vida:
			_puntos.pop_front()
		if is_instance_valid(arma) and arma.is_visible_in_tree() and activa.call():
			var a_mi := get_global_transform_interpolated().affine_inverse() * arma.get_global_transform_interpolated()
			_puntos.append([0.0, a_mi * punta, a_mi * base])
		_dibujar()

	func _dibujar() -> void:
		_malla.clear_surfaces()
		if _puntos.size() < 2:
			return
		_malla.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in _puntos.size():
			var p: Array = _puntos[i]
			var queda := 1.0 - float(p[0]) / vida
			var a := clampf(queda, 0.0, 1.0) * clampf(float(i) / 2.0, 0.0, 1.0) * 0.9
			var en_punta: Vector3 = p[1]
			var en_base: Vector3 = (p[2] as Vector3).lerp(en_punta, 1.0 - queda)       # se afina hacia la punta
			var u := float(i) / (_puntos.size() - 1)
			_malla.surface_set_color(Color(1, 1, 1, a))
			_malla.surface_set_uv(Vector2(u, 0.0))
			_malla.surface_add_vertex(en_base)
			_malla.surface_set_color(Color(1, 1, 1, a))
			_malla.surface_set_uv(Vector2(u, 1.0))
			_malla.surface_add_vertex(en_punta)
		_malla.surface_end()


## Una ráfaga de una vez: "cuantas" puntos de color "color" que viven "vida" s, de "desde" a "hasta" m.
static func particulas(cuantas: int, vida: float, color: Color, desde: float, hasta: float) -> CPUParticles3D:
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
	m.albedo_texture = textura_punto()
	malla.material = m
	p.mesh = malla
	p.color = color
	p.emitting = true
	return p


## Chispas de "color" (y unas blancas) que saltan hacia atrás de "frente", con un aro que se abre. Lo deja en "donde".
static func chispazo(donde: Node, pos: Vector3, frente: Vector3, color: Color, nombre := "Chispazo", grande := 1.0) -> Node3D:
	var n := Node3D.new()
	n.name = nombre
	donde.add_child(n)
	n.global_position = pos
	var chispas := particulas(int(18 * grande), 0.32, color, 0.025 * grande, 0.05 * grande)
	chispas.direction = -frente
	chispas.spread = 80.0
	chispas.initial_velocity_min = 3.0 * grande
	chispas.initial_velocity_max = 6.0 * grande
	chispas.gravity = Vector3(0, -6.0, 0)
	n.add_child(chispas)
	var blancas := particulas(8, 0.2, Color.WHITE, 0.02, 0.04)
	blancas.spread = 180.0
	blancas.initial_velocity_min = 1.5
	blancas.initial_velocity_max = 3.0
	n.add_child(blancas)
	aro(n, color, 0.32 * grande, 2.2, 0.2)
	irse(n, 0.6)
	return n


## Un aro de "color" de cara a la cámara, que crece de "lado" m a "crece" veces más en "s" segundos mientras se apaga.
static func aro(en: Node3D, color: Color, lado: float, crece: float, s: float) -> MeshInstance3D:
	var anillo := MeshInstance3D.new()
	var plano := QuadMesh.new()
	plano.size = Vector2.ONE * lado
	anillo.mesh = plano
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = textura_aro()
	m.albedo_color = color
	anillo.material_override = m
	anillo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	en.add_child(anillo)
	var t := anillo.create_tween().set_parallel()
	t.tween_property(anillo, "scale", Vector3.ONE * crece, s).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(m, "albedo_color:a", 0.0, s)
	return anillo


static func irse(n: Node, s: float) -> void:
	n.get_tree().create_timer(s).timeout.connect(func() -> void:
		if is_instance_valid(n):
			n.queue_free())


static var _punto: Texture2D
static var _aro: Texture2D


## Un punto blando (degradado radial, blanco).
static func textura_punto() -> Texture2D:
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
static func textura_aro() -> Texture2D:
	if _aro == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var r := (Vector2(x, y) + Vector2(0.5, 0.5) - Vector2(n, n) / 2.0).length() / (n / 2.0)
				var a := clampf(1.0 - absf(r - 0.8) / 0.12, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * a))
		_aro = ImageTexture.create_from_image(img)
	return _aro
