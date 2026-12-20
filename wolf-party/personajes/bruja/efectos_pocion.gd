class_name EfectosPocion
extends RefCounted
## Los efectos de la poción roja de la bruja (la de la llama), con los colores de su dibujo (pociones/roja.svg): rojo del
## líquido, oro y crema de la llama, y el rosa del cristal.
##
##   en vuelo        unas brasas que va soltando detrás (suben un poco y se apagan)
##   al romperse     un destello de luz, una bola de fuego pequeña que sube, cristales y gotas que salen despedidos y caen,
##                   humo gris, un anillo de fuego que se abre por el suelo hasta el radio del estallido (lo que
##                   alcanza el daño) y una quemadura con el borde de brasas, que se enfría y se va. La quemadura va
##                   donde se rompe (suelo o pared); contra un personaje, al suelo de debajo. El anillo, siempre en el
##                   suelo de debajo (si lo hay a menos de ALTO_SUELO m), que en una pared se saldría de ella
##
## Los pone Bruja en _soltar_pocion (en todos los equipos, también en las copias de la red): poner(pocion, radio).

const ROJO := Color(0.91, 0.19, 0.22)
const ORO := Color(1.0, 0.83, 0.35)
const CREMA := Color(1.0, 0.96, 0.85)
const ROSA := Color(0.95, 0.55, 0.57)
const NARANJA := Color(1.0, 0.45, 0.12)        ## entre el oro y el rojo, para el fuego
const HOLLIN := Color(0.07, 0.05, 0.05)
const ONDA_S := 0.32                  ## s que tarda el anillo en llegar al radio
const QUEMADO_RADIO := 0.9            ## m (el hollín llega a unos dos tercios)
const QUEMADO_S := 3.0                ## s que se queda la quemadura antes de irse (en 1,5 s más)
const ALTO_SUELO := 2.5               ## m hasta donde se busca el suelo bajo un personaje

# anillo que se abre: un aro de fuego y un velo muy suave por dentro
const SOMBREADOR_ONDA := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
uniform vec3 color : source_color;
uniform vec3 nucleo : source_color;
uniform float fuerza = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float s = fwidth(r) * 1.5;
	float aro = smoothstep(0.72, 0.94, r) * (1.0 - smoothstep(0.96 - s, 1.0, r));
	float velo = (1.0 - smoothstep(0.0, 0.95, r)) * 0.18;
	ALBEDO = mix(color, nucleo, aro * aro * 0.7);
	ALPHA = clamp((aro + velo) * fuerza, 0.0, 1.0);
}
"""

# quemadura: hollín de borde irregular con salpicones alrededor, y brasas cerca del borde que se apagan ("brillo")
const SOMBREADOR_QUEMADO := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 hollin : source_color;
uniform vec3 brasa : source_color;
uniform float brillo = 1.0;
uniform float fuerza = 1.0;
uniform float semilla = 0.0;
float azar(float x) {
	return fract(sin(x * 127.1 + semilla * 311.7) * 43758.5453);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float borde = 0.6 + 0.09 * sin(a * 5.0 + semilla * 6.0) + 0.05 * sin(a * 9.0 + semilla * 13.0)
		+ 0.03 * sin(a * 17.0 + semilla * 3.0);
	float s = fwidth(r) * 1.5;
	float dentro = 1.0 - smoothstep(borde - 0.16, borde + s, r);
	float gotas = 0.0;
	for (int i = 0; i < 9; i++) {
		float f = float(i);
		float ang = f / 9.0 * 6.2832 + azar(f) * 0.6;
		vec2 c = vec2(cos(ang), sin(ang)) * (0.72 + azar(f + 20.0) * 0.22);
		float rr = 0.03 + azar(f + 40.0) * 0.05;
		float d = length(p - c);
		gotas = max(gotas, 1.0 - smoothstep(rr * 0.6, rr + s, d));
	}
	float brasas = smoothstep(borde - 0.34, borde - 0.12, r) * dentro;
	brasas *= 0.6 + 0.4 * sin(a * 23.0 + semilla * 5.0 + r * 30.0);
	ALBEDO = mix(hollin, brasa, clamp(brasas * brillo, 0.0, 1.0));
	ALPHA = max(dentro * 0.88, gotas * 0.8) * fuerza;
}
"""

static var _sombreador_onda: Shader
static var _sombreador_quemado: Shader
static var _mat_fuego: StandardMaterial3D
static var _mat_humo: StandardMaterial3D
static var _mat_cristal: StandardMaterial3D


## Le pone a la poción sus brasas en vuelo, y lo de romperse (con el radio del estallido, en m).
static func poner(pocion: Node3D, radio: float) -> void:
	var brasas := _brasas_vuelo()
	pocion.add_child(brasas)
	pocion.connect(&"rota", func(_tipo: String, pos: Vector3, normal: Vector3) -> void:
		var donde := pocion.get_parent()
		if donde == null:
			return
		brasas.emitting = false
		brasas.reparent(donde, true)
		brasas.get_tree().create_timer(brasas.lifetime + 0.1, false).timeout.connect(brasas.queue_free)
		estallido(donde, pos, normal, radio, pocion.get("golpeado")))


## El estallido en "pos" (de normal "normal"), contra "golpeado" (null: el suelo). Lo pone todo en "donde" (el mapa).
static func estallido(donde: Node, pos: Vector3, normal: Vector3, radio: float, golpeado: Object = null) -> void:
	var n := normal.normalized() if normal.length_squared() > 1e-6 else Vector3.UP
	var raiz := Node3D.new()
	raiz.name = "EstallidoPocion"
	donde.add_child(raiz)
	raiz.global_position = pos + n * 0.05

	var luz := OmniLight3D.new()
	luz.light_color = ORO.lerp(ROJO, 0.35)
	luz.omni_range = radio * 1.4
	luz.light_energy = 5.0
	luz.shadow_enabled = false
	raiz.add_child(luz)
	luz.position = n * 0.4
	luz.create_tween().tween_property(luz, ^"light_energy", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_destello(raiz, n)

	var fuego := _particulas(raiz, "Fuego", 40, 0.7, _quad(0.9, _material_humo()))
	fuego.position = n * 0.25                         # que no nazca medio metido en la superficie
	fuego.explosiveness = 0.95
	fuego.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fuego.emission_sphere_radius = 0.2
	fuego.direction = n
	fuego.spread = 70.0
	fuego.initial_velocity_min = 2.0
	fuego.initial_velocity_max = 5.0
	fuego.damping_min = 2.5                           # que suban y se separen: frenadas se apilan en el centro
	fuego.damping_max = 4.0
	fuego.gravity = Vector3(0, 3.0, 0)
	fuego.scale_amount_min = 0.7
	fuego.scale_amount_max = 1.3
	fuego.scale_amount_curve = _curva([Vector2(0, 0.5), Vector2(0.2, 1.4), Vector2(0.6, 0.9), Vector2(1, 0)])
	# se va pronto y siendo aún rojo: apiladas, las que se van oscuras y despacio hacían una bola negra
	fuego.color_ramp = _rampa([[0.0, ORO.lerp(CREMA, 0.3)], [0.06, NARANJA.lerp(ORO, 0.3)], [0.25, NARANJA.lerp(ROJO, 0.4)],
		[0.45, Color(ROJO, 0.75)], [0.7, Color(ROJO, 0.2)], [1.0, Color(ROJO, 0.0)]])

	var cristales := _particulas(raiz, "Cristales", 14, 0.7, _cristal())
	cristales.explosiveness = 1.0
	cristales.direction = n
	cristales.spread = 70.0
	cristales.initial_velocity_min = 2.5
	cristales.initial_velocity_max = 5.0
	cristales.gravity = Vector3(0, -9.8, 0)
	cristales.damping_min = 0.3
	cristales.damping_max = 0.8
	cristales.particle_flag_align_y = true            # de canto hacia donde van: brillan como esquirlas
	cristales.scale_amount_min = 0.6
	cristales.scale_amount_max = 1.4
	cristales.scale_amount_curve = _curva([Vector2(0, 1), Vector2(0.75, 1), Vector2(1, 0)])

	var gotas := _particulas(raiz, "Gotas", 24, 0.65, _quad(0.11, _material_humo()))
	gotas.explosiveness = 1.0
	gotas.direction = n
	gotas.spread = 80.0
	gotas.initial_velocity_min = 1.5
	gotas.initial_velocity_max = 4.0
	gotas.gravity = Vector3(0, -9.8, 0)
	gotas.scale_amount_min = 0.6
	gotas.scale_amount_max = 1.3
	gotas.scale_amount_curve = _curva([Vector2(0, 1), Vector2(0.8, 0.8), Vector2(1, 0)])
	gotas.color_ramp = _rampa([[0.0, ROJO.lightened(0.2)], [0.6, ROJO], [1.0, Color(ROJO.darkened(0.4), 0.0)]])

	var humo := _particulas(raiz, "Humo", 10, 1.4, _quad(0.6, _material_humo()))
	humo.position = n * 0.5                           # encima del fuego, no en el centro
	humo.explosiveness = 0.6
	humo.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	humo.emission_sphere_radius = 0.25
	humo.direction = Vector3.UP
	humo.spread = 35.0
	humo.initial_velocity_min = 0.4
	humo.initial_velocity_max = 1.0
	humo.gravity = Vector3(0, 0.5, 0)
	humo.damping_min = 0.6
	humo.damping_max = 1.0
	humo.scale_amount_min = 0.7
	humo.scale_amount_max = 1.2
	humo.scale_amount_curve = _curva([Vector2(0, 0.5), Vector2(1, 1.8)])
	humo.color_ramp = _rampa([[0.0, Color(0.6, 0.56, 0.56, 0.0)], [0.2, Color(0.6, 0.56, 0.56, 0.25)], [1.0, Color(0.7, 0.68, 0.68, 0.0)]])

	for p: CPUParticles3D in [fuego, cristales, gotas, humo]:
		p.restart()                       # con todo ya puesto: velocidades, rampas y tamaños
	raiz.get_tree().create_timer(humo.lifetime + 0.2, false).timeout.connect(raiz.queue_free)

	# la quemadura, donde se rompe (contra un personaje, en el suelo de debajo); el anillo, siempre en el suelo
	var en_personaje := golpeado is CharacterBody3D
	var en_suelo := n.y > 0.7 and not en_personaje
	var suelo := {"position": pos, "normal": n}
	if not en_suelo:
		var excluir: Array[RID] = []
		if golpeado is CollisionObject3D and en_personaje:
			excluir.append((golpeado as CollisionObject3D).get_rid())
		var desde := pos + n * 0.1
		var rayo := PhysicsRayQueryParameters3D.create(desde, desde + Vector3.DOWN * ALTO_SUELO, 1, excluir)
		suelo = raiz.get_world_3d().direct_space_state.intersect_ray(rayo)
	if not en_personaje:
		_quemadura(donde, pos, n)
	if suelo.is_empty():
		return
	var cara := (suelo.normal as Vector3).normalized()
	_onda(donde, suelo.position, cara, radio)
	if en_personaje:
		_quemadura(donde, suelo.position, cara)


# el fogonazo del centro: un resplandor que se suma a la luz, crece y se apaga en un momento
static func _destello(raiz: Node3D, n: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.name = "Destello"
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	m.mesh = q
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _punto_suave()
	mat.albedo_color = ORO.lerp(CREMA, 0.5)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(m)
	m.position = n * 0.3
	m.scale = Vector3.ONE * 0.4
	var tw := m.create_tween().set_parallel()
	tw.tween_property(m, ^"scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, ^"albedo_color:a", 0.0, 0.22).set_delay(0.04)
	tw.chain().tween_callback(m.queue_free)


# un quad de lado "lado" que mira (su +Z) hacia "cara", pegado a la superficie
static func _pegado(donde: Node, nombre: String, en: Vector3, cara: Vector3, lado: float, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = nombre
	var q := QuadMesh.new()
	q.size = Vector2(lado, lado)
	m.mesh = q
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	donde.add_child(m)
	var arriba := Vector3.UP if absf(cara.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	m.global_transform = Transform3D(Basis.looking_at(-cara, arriba), en)
	return m


static func _onda(donde: Node, en: Vector3, cara: Vector3, radio: float) -> void:
	if _sombreador_onda == null:
		_sombreador_onda = Shader.new()
		_sombreador_onda.code = SOMBREADOR_ONDA
	var mat := ShaderMaterial.new()
	mat.shader = _sombreador_onda
	mat.set_shader_parameter(&"color", ROJO)
	mat.set_shader_parameter(&"nucleo", ORO)
	var onda := _pegado(donde, "OndaPocion", en + cara * 0.04, cara, radio * 2.0, mat)
	onda.scale = Vector3.ONE * 0.08
	var tw := onda.create_tween().set_parallel()
	tw.tween_property(onda, ^"scale", Vector3.ONE, ONDA_S).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(f: float) -> void: mat.set_shader_parameter(&"fuerza", f), 1.4, 0.0, ONDA_S * 1.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(onda.queue_free)


static func _quemadura(donde: Node, en: Vector3, cara: Vector3) -> void:
	if _sombreador_quemado == null:
		_sombreador_quemado = Shader.new()
		_sombreador_quemado.code = SOMBREADOR_QUEMADO
	var mat := ShaderMaterial.new()
	mat.shader = _sombreador_quemado
	mat.set_shader_parameter(&"hollin", HOLLIN)
	mat.set_shader_parameter(&"brasa", ORO.lerp(ROJO, 0.55))
	mat.set_shader_parameter(&"semilla", randf() * 10.0)
	var q := _pegado(donde, "QuemaduraPocion", en + cara * 0.02, cara, QUEMADO_RADIO * 2.0, mat)
	q.rotate_object_local(Vector3.FORWARD, randf() * TAU)
	q.add_to_group(&"manchas")
	var tw := q.create_tween()
	tw.tween_method(func(b: float) -> void: mat.set_shader_parameter(&"brillo", b), 1.6, 0.0, 1.8) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(QUEMADO_S - 1.8)
	tw.tween_method(func(f: float) -> void: mat.set_shader_parameter(&"fuerza", f), 1.0, 0.0, 1.5)
	tw.tween_callback(q.queue_free)


static func _brasas_vuelo() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Brasas"
	p.local_coords = false                 # se quedan donde las suelta
	p.amount = 30
	p.lifetime = 0.4
	p.mesh = _quad(0.07, _material_fuego())
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.05
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.4
	p.gravity = Vector3(0, 0.8, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	p.scale_amount_curve = _curva([Vector2(0, 1), Vector2(1, 0)])
	p.color_ramp = _rampa([[0.0, CREMA], [0.3, ORO], [0.7, ROJO], [1.0, Color(ROJO, 0.0)]])
	p.emitting = true
	return p


static func _particulas(raiz: Node3D, nombre: String, cuantas: int, vida: float, malla: Mesh) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = nombre
	p.one_shot = true
	p.amount = cuantas
	p.lifetime = vida
	p.mesh = malla
	raiz.add_child(p)
	p.emitting = false                     # se encienden todas al final, ya puestas (ver estallido)
	return p


static func _punto_suave() -> GradientTexture2D:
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
	return t


static func _material_punto(sumar: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if sumar:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true            # los colores de las rampas están en sRGB, como los de la lámina
	m.disable_receive_shadows = true
	m.albedo_texture = _punto_suave()
	return m


# el fuego y las brasas: se suman a lo de detrás, como la luz
static func _material_fuego() -> StandardMaterial3D:
	if _mat_fuego == null:
		_mat_fuego = _material_punto(true)
	return _mat_fuego


# el humo y las gotas: tapan
static func _material_humo() -> StandardMaterial3D:
	if _mat_humo == null:
		_mat_humo = _material_punto(false)
	return _mat_humo


# una esquirla de cristal rosado, con brillo
static func _cristal() -> BoxMesh:
	if _mat_cristal == null:
		_mat_cristal = StandardMaterial3D.new()
		_mat_cristal.albedo_color = Color(ROSA.lightened(0.3), 0.8)
		_mat_cristal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_cristal.metallic_specular = 1.0
		_mat_cristal.roughness = 0.05
		_mat_cristal.emission_enabled = true
		_mat_cristal.emission = ROSA * 0.25
		_mat_cristal.disable_receive_shadows = true
	var b := BoxMesh.new()
	b.size = Vector3(0.04, 0.12, 0.008)
	b.material = _mat_cristal
	return b


static func _quad(lado: float, mat: Material) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(lado, lado)
	q.material = mat
	return q


static func _rampa(colores: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(colores.map(func(c: Array) -> float: return c[0]))
	g.colors = PackedColorArray(colores.map(func(c: Array) -> Color: return c[1]))
	return g


static func _curva(puntos: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 2.0
	for p: Vector2 in puntos:
		c.add_point(p)
	return c
