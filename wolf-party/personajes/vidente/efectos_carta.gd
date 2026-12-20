class_name EfectosCarta
extends RefCounted
## Los efectos de las cartas de la vidente (personajes/vidente/carta.gd), con sus colores: violeta de las piedras del marco,
## plata del acero y la nieve del copo del dorso.
##
##   en vuelo        una estela fina detrás de la carta (EstelaCarta: una cinta de cara a la cámara que se afila y se va
##                   en VIDA_ESTELA s) y unas chispitas que va soltando
##   al clavarse     un chispazo violeta con copos de nieve, en el sentido de la superficie, y un círculo de runas que se
##                   abre pegado a ella y se apaga. En un personaje, sin runas (quedarían dentro del cuerpo) y el chispazo
##                   más grande
##   al desvanecerse una voluta de humo violeta donde estaba
##
## Los pone Vidente en _soltar_carta (en todos los equipos, también en las copias de la red): poner(carta).

const VIOLETA := Color(0.50, 0.20, 0.90)
const LAVANDA := Color(0.88, 0.80, 1.0)
const PLATA := Color(0.92, 0.94, 1.0)
const VIDA_ESTELA := 0.11             ## s que tarda en irse cada punto de la estela (a 30 m/s, unos 3 m)
const ANCHO_ESTELA := 0.07            ## m, en lo más gordo
const RUNAS_S := 0.45                 ## s que dura el círculo de runas
const RUNAS_RADIO := 0.32             ## m al abrirse del todo

const SOMBREADOR_ESTELA := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 nucleo : source_color;
uniform vec3 borde : source_color;
// UV.y: de lado a lado (0 a 1). COLOR.a: lo que queda de él
void fragment() {
	float d = abs(UV.y * 2.0 - 1.0);
	float dentro = 1.0 - smoothstep(0.0, 0.55, d);
	ALBEDO = mix(borde, nucleo, dentro);
	ALPHA = COLOR.a * (1.0 - smoothstep(0.75, 1.0, d));
}
"""

# un círculo con marcas de runa, que se abre (radio) y se apaga (fuerza); gira un poco con TIME
const SOMBREADOR_RUNAS := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 color : source_color;
uniform float fuerza = 1.0;
uniform float giro = 0.0;
float anillo(float r, float en, float grueso) {
	float s = fwidth(r) * 1.2;
	return smoothstep(en - grueso - s, en - grueso, r) * (1.0 - smoothstep(en + grueso, en + grueso + s, r));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = fract((atan(p.y, p.x) + giro) / TAU);
	float v = anillo(r, 0.92, 0.035) + anillo(r, 0.62, 0.02) * 0.8;
	// doce runas entre los dos anillos: un palo y, en las pares, un travesaño
	float cual = floor(a * 12.0);
	float dentro = fract(a * 12.0);
	float arco = abs(dentro - 0.5) * TAU / 12.0 * r;          // distancia al centro de la runa, en el arco
	float palo = 1.0 - smoothstep(0.018, 0.03, arco);
	palo *= step(0.68, r) * step(r, 0.86);
	float trav = (1.0 - smoothstep(0.012, 0.03, abs(r - 0.77 - 0.04 * sin(cual * 2.3)))) * step(abs(dentro - 0.5), 0.3) * step(0.5, mod(cual, 2.0));
	v += max(palo, trav) * 0.9;
	v *= 1.0 - smoothstep(0.96, 1.0, r);
	ALBEDO = mix(color, vec3(1.0), clamp(fuerza - 1.0, 0.0, 1.0) * 0.6);
	ALPHA = clamp(v, 0.0, 1.0) * clamp(fuerza, 0.0, 1.0);
}
"""

static var _mat_estela: ShaderMaterial
static var _sombreador_runas: Shader
static var _mat_chispa: StandardMaterial3D


## Le pone a la carta su estela y sus chispitas, y lo de clavarse y desvanecerse.
static func poner(carta: Node3D) -> void:
	var estela := EstelaCarta.new(carta)
	carta.add_child(estela)
	var chispas := _chispas_vuelo()
	carta.add_child(chispas)
	carta.clavada.connect(func(pos: Vector3, normal: Vector3, quien: Node) -> void:
		chispas.emitting = false
		_soltar(chispas, carta)
		var donde := _donde_poner(carta)
		if donde:
			impacto(donde, pos, normal, quien is Personaje))
	carta.desvaneciendo.connect(func() -> void:
		var donde := _donde_poner(carta)
		if donde:
			humo(donde, carta.global_position))


# los efectos sueltos van al padre del personaje (el mapa), que la carta se clava en cosas que se van
static func _donde_poner(carta: Node3D) -> Node:
	# la vidente puede estar ya borrada: se mira antes de guardarla en una variable con tipo
	if is_instance_valid(carta.autor) and carta.autor is Node and (carta.autor as Node).get_parent():
		return (carta.autor as Node).get_parent()
	return carta.get_tree().current_scene if carta.is_inside_tree() else null


# las chispas que ya ha soltado siguen su vida aunque la carta se clave en algo que se va: pasan al mapa
static func _soltar(p: CPUParticles3D, carta: Node3D) -> void:
	var donde := _donde_poner(carta)
	if donde == null:
		return
	p.reparent(donde, true)
	p.get_tree().create_timer(p.lifetime + 0.1, false).timeout.connect(p.queue_free)


static func _material_chispa() -> StandardMaterial3D:
	if _mat_chispa == null:
		_mat_chispa = StandardMaterial3D.new()
		_mat_chispa.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_chispa.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_chispa.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_mat_chispa.vertex_color_use_as_albedo = true
		_mat_chispa.no_depth_test = false
		_mat_chispa.disable_receive_shadows = true
		# un punto redondo y suave, hecho con un degradado radial
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.8))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		t.width = 32
		t.height = 32
		_mat_chispa.albedo_texture = t
	return _mat_chispa


static func _quad(lado: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(lado, lado)
	q.material = _material_chispa()
	return q


static func _rampa(colores: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(colores.map(func(c: Array) -> float: return c[0]))
	g.colors = PackedColorArray(colores.map(func(c: Array) -> Color: return c[1]))
	return g


static func _curva(puntos: Array) -> Curve:
	var c := Curve.new()
	for p: Vector2 in puntos:
		c.add_point(p)
	return c


static func _chispas_vuelo() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Chispas"
	p.local_coords = false                 # se quedan donde las suelta
	p.amount = 28
	p.lifetime = 0.5
	p.mesh = _quad(0.045)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.04
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.5
	p.gravity = Vector3(0, -0.6, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.scale_amount_curve = _curva([Vector2(0, 1), Vector2(1, 0)])
	p.color_ramp = _rampa([[0.0, LAVANDA], [0.4, VIOLETA.lerp(LAVANDA, 0.4)], [1.0, Color(VIOLETA, 0.0)]])
	p.emitting = true
	return p


## El chispazo de clavarse en "pos" (de normal "normal"): chispas violetas y copos, y el círculo de runas.
static func impacto(donde: Node, pos: Vector3, normal: Vector3, en_personaje := false) -> void:
	var grande := 1.5 if en_personaje else 1.0
	var n := normal.normalized() if normal.length_squared() > 1e-6 else Vector3.UP
	var raiz := Node3D.new()
	raiz.name = "ImpactoCarta"
	donde.add_child(raiz)
	raiz.global_position = pos + n * 0.01

	var chispas := CPUParticles3D.new()
	chispas.one_shot = true
	chispas.explosiveness = 1.0
	chispas.amount = int(22 * grande)
	chispas.lifetime = 0.42
	chispas.mesh = _quad(0.05)
	chispas.direction = n
	chispas.spread = 62.0
	chispas.initial_velocity_min = 1.6 * grande
	chispas.initial_velocity_max = 4.2 * grande
	chispas.gravity = Vector3(0, -7.0, 0)
	chispas.damping_min = 3.0
	chispas.damping_max = 5.0
	chispas.scale_amount_min = 0.5
	chispas.scale_amount_max = 1.2
	chispas.scale_amount_curve = _curva([Vector2(0, 1), Vector2(1, 0.1)])
	chispas.color_ramp = _rampa([[0.0, LAVANDA], [0.2, VIOLETA.lerp(LAVANDA, 0.5)], [0.6, VIOLETA], [1.0, Color(VIOLETA, 0.0)]])
	raiz.add_child(chispas)
	chispas.global_position = raiz.global_position
	chispas.emitting = true

	var copos := CPUParticles3D.new()
	copos.one_shot = true
	copos.explosiveness = 0.85
	copos.amount = int(10 * grande)
	copos.lifetime = 1.1
	copos.mesh = _quad(0.06)
	copos.direction = n
	copos.spread = 80.0
	copos.initial_velocity_min = 0.5
	copos.initial_velocity_max = 1.4 * grande
	copos.gravity = Vector3(0, -0.9, 0)
	copos.damping_min = 1.5
	copos.damping_max = 2.5
	copos.scale_amount_min = 0.6
	copos.scale_amount_max = 1.2
	copos.color_ramp = _rampa([[0.0, Color(LAVANDA, 0.95)], [0.7, Color(LAVANDA.lerp(VIOLETA, 0.4), 0.7)], [1.0, Color(VIOLETA, 0.0)]])
	raiz.add_child(copos)
	copos.global_position = raiz.global_position
	copos.emitting = true

	raiz.get_tree().create_timer(copos.lifetime + 0.1, false).timeout.connect(raiz.queue_free)
	if en_personaje:
		return
	var runas := MeshInstance3D.new()
	runas.name = "Runas"
	var q := QuadMesh.new()
	q.size = Vector2(2, 2) * RUNAS_RADIO
	runas.mesh = q
	runas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	if _sombreador_runas == null:
		_sombreador_runas = Shader.new()
		_sombreador_runas.code = SOMBREADOR_RUNAS
	mat.shader = _sombreador_runas
	mat.set_shader_parameter(&"color", VIOLETA)
	runas.material_override = mat
	raiz.add_child(runas)
	# el quad mira por su +Z: que mire hacia fuera de la superficie
	var arriba := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	runas.global_transform = Transform3D(Basis.looking_at(-n, arriba), raiz.global_position + n * 0.005)
	runas.scale = Vector3.ONE * 0.2
	var tw := runas.create_tween().set_parallel()
	tw.tween_property(runas, ^"scale", Vector3.ONE, RUNAS_S * 0.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(f: float) -> void: mat.set_shader_parameter(&"fuerza", f), 1.6, 0.0, RUNAS_S) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_method(func(g: float) -> void: mat.set_shader_parameter(&"giro", g), 0.0, 0.9, RUNAS_S)


## La voluta de humo violeta de una carta que se desvanece.
static func humo(donde: Node, pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.name = "HumoCarta"
	p.one_shot = true
	p.explosiveness = 0.7
	p.amount = 10
	p.lifetime = 0.9
	p.mesh = _quad(0.16)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.05
	p.direction = Vector3.UP
	p.spread = 40.0
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.45
	p.gravity = Vector3(0, 0.3, 0)
	p.damping_min = 0.4
	p.damping_max = 0.8
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	p.scale_amount_curve = _curva([Vector2(0, 0.4), Vector2(1, 1.6)])
	p.color_ramp = _rampa([[0.0, Color(VIOLETA.lerp(LAVANDA, 0.5), 0.7)], [1.0, Color(VIOLETA, 0.0)]])
	donde.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


## El destello de un teletransporte en "pos" (los pies): una columna de chispas verdes y violetas que sube, y un anillo de
## runas en el suelo. Al irse y al llegar (Vidente._destello_teleporte).
static func teleporte(donde: Node, pos: Vector3) -> void:
	if donde == null:
		return
	var raiz := Node3D.new()
	raiz.name = "TeleporteCarta"
	donde.add_child(raiz)
	raiz.global_position = pos
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.8
	p.amount = 40
	p.lifetime = 0.8
	p.mesh = _quad(0.07)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.45
	p.emission_ring_inner_radius = 0.3
	p.emission_ring_height = 0.1
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 3.0
	p.gravity = Vector3.ZERO
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_curve = _curva([Vector2(0, 1), Vector2(1, 0)])
	var verde := Color(0.27, 0.89, 0.73)
	p.color_ramp = _rampa([[0.0, LAVANDA], [0.3, verde], [0.7, VIOLETA], [1.0, Color(VIOLETA, 0.0)]])
	raiz.add_child(p)
	p.position = Vector3.UP * 0.05
	p.emitting = true
	var runas := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2) * 0.6
	q.orientation = PlaneMesh.FACE_Y
	runas.mesh = q
	runas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	if _sombreador_runas == null:
		_sombreador_runas = Shader.new()
		_sombreador_runas.code = SOMBREADOR_RUNAS
	mat.shader = _sombreador_runas
	mat.set_shader_parameter(&"color", verde.lerp(VIOLETA, 0.3))
	runas.material_override = mat
	raiz.add_child(runas)
	runas.position = Vector3.UP * 0.03
	runas.scale = Vector3.ONE * 0.3
	var tw := runas.create_tween().set_parallel()
	tw.tween_property(runas, ^"scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(f: float) -> void: mat.set_shader_parameter(&"fuerza", f), 1.6, 0.0, 0.7) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_method(func(g: float) -> void: mat.set_shader_parameter(&"giro", g), 0.0, -1.4, 0.7)
	raiz.get_tree().create_timer(p.lifetime + 0.1, false).timeout.connect(raiz.queue_free)


static func material_estela() -> ShaderMaterial:
	if _mat_estela == null:
		_mat_estela = ShaderMaterial.new()
		_mat_estela.shader = Shader.new()
		_mat_estela.shader.code = SOMBREADOR_ESTELA
		_mat_estela.set_shader_parameter(&"nucleo", PLATA)
		_mat_estela.set_shader_parameter(&"borde", VIOLETA)
	return _mat_estela


## La estela de una carta en vuelo: apunta cada fotograma dónde está la carta y une los puntos en una cinta de cara a la
## cámara, fina en la carta, gorda un poco detrás y afilada en la cola. Al clavarse deja de apuntar y se va sola.
class EstelaCarta:
	extends MeshInstance3D

	var carta: Node3D
	var _malla := ImmediateMesh.new()
	var _puntos: Array = []           # [edad, posición en el mundo], del más viejo al más nuevo

	func _init(de: Node3D) -> void:
		name = "Estela"
		carta = de
		top_level = true              # en coordenadas del mundo, aunque la carta gire o se clave en algo que se mueve
		mesh = _malla
		material_override = EfectosCarta.material_estela()
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func _ready() -> void:
		global_transform = Transform3D.IDENTITY

	func se_ve() -> bool:
		return is_visible_in_tree() and _malla.get_surface_count() > 0

	func _process(delta: float) -> void:
		for p: Array in _puntos:
			p[0] += delta
		while not _puntos.is_empty() and _puntos[0][0] >= EfectosCarta.VIDA_ESTELA:
			_puntos.pop_front()
		if not carta.esta_clavada:
			_puntos.append([0.0, carta.get_global_transform_interpolated().origin])
		elif _puntos.is_empty():
			_malla.clear_surfaces()
			set_process(false)
			return
		_dibujar()

	func _dibujar() -> void:
		_malla.clear_surfaces()
		var n := _puntos.size()
		if n < 2:
			return
		var camara := get_viewport().get_camera_3d()
		var ojo := camara.global_position if camara else (_puntos[n - 1][1] as Vector3) + Vector3(0, 1.5, 6)
		var a: Vector3 = _puntos[0][1]
		var b: Vector3 = _puntos[n - 1][1]
		custom_aabb = AABB(a.min(b) - Vector3.ONE * 0.2, (a - b).abs() + Vector3.ONE * 0.4)
		_malla.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in n:
			var c: Vector3 = _puntos[i][1]
			var va: Vector3 = (_puntos[mini(i + 1, n - 1)][1] as Vector3) - (_puntos[maxi(i - 1, 0)][1] as Vector3)
			var l := va.cross(ojo - c)
			var lado := l.normalized() if l.length_squared() > 1e-10 else Vector3.UP
			var delante := i / float(n - 1)                    # 0 en la cola, 1 en la carta
			var edad: float = _puntos[i][0] / EfectosCarta.VIDA_ESTELA
			var gordo := smoothstep(0.0, 0.5, delante) * smoothstep(0.0, 0.12, 1.0 - delante + 0.02) * (1.0 - edad)
			var ancho := EfectosCarta.ANCHO_ESTELA / 2.0 * gordo
			var fuerza := clampf(1.0 - edad, 0.0, 1.0)
			for s: float in [0.0, 1.0]:
				_malla.surface_set_color(Color(1, 1, 1, fuerza))
				_malla.surface_set_uv(Vector2(delante, s))
				_malla.surface_add_vertex(c + lado * ancho * (s * 2.0 - 1.0))
		_malla.surface_end()
