class_name EfectosDisparo
extends RefCounted
## Lo que se ve al disparar la escopeta o el rifle (Cazador._tiro_hecho, en todos los equipos):
##   fogonazo  - en la boca del arma: una llamarada corta hacia delante, un destello, una luz de un instante y un poco de humo
##   rastro    - una raya clara y fina de la boca a cada impacto (o hacia donde iba, si no ha dado en nada), que se borra en
##               un instante
##   impacto   - donde da cada perdigón o bala: chispas y polvo que saltan de la superficie y un agujero oscuro que se va a
##               los pocos segundos (grupo "impactos"); en lo que se mueve (un personaje, una diana, una caja), solo un
##               chispazo, sin agujero
## Usa las piezas de los efectos de la poción (EfectosPocion: partículas, materiales, rampas).

const ORO := Color(1.0, 0.83, 0.35)
const CREMA := Color(1.0, 0.96, 0.85)
const NARANJA := Color(1.0, 0.55, 0.15)
const POLVO := Color(0.62, 0.56, 0.48)
const AGUJERO_S := 4.0               ## s que se queda el agujero antes de irse (en 1 s más)
const RASTRO_S := 0.09               ## s que tarda en borrarse el rastro

const SOMBREADOR_AGUJERO := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float alfa = 1.0;
uniform float semilla = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float borde = 0.55 + 0.12 * sin(a * 5.0 + semilla) + 0.06 * sin(a * 11.0 + semilla * 2.3);
	float hueco = 1.0 - smoothstep(0.16, 0.24, r);
	float tizne = (1.0 - smoothstep(borde * 0.6, borde, r)) * 0.55;
	ALBEDO = vec3(0.05, 0.04, 0.035);
	ALPHA = max(hueco, tizne) * alfa;
}
"""

static var _agujero: Shader


## El fogonazo en la boca, mirando hacia "dir". La escopeta, más grande y con más humo que el rifle.
static func fogonazo(donde: Node, boca: Vector3, dir: Vector3, arma: StringName) -> void:
	var grande := arma == &"escopeta"
	var raiz := Node3D.new()
	raiz.name = "Fogonazo"
	donde.add_child(raiz)
	raiz.global_position = boca
	var n := dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD

	var luz := OmniLight3D.new()
	luz.light_color = ORO
	luz.light_energy = 3.0 if grande else 2.0
	luz.omni_range = 4.0 if grande else 3.0
	luz.shadow_enabled = false
	raiz.add_child(luz)
	luz.position = n * 0.15
	var tl := luz.create_tween()
	tl.tween_property(luz, ^"light_energy", 0.0, 0.08)

	# la llamarada: un destello redondo y una lengua alargada hacia delante
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = EfectosPocion._punto_suave()
	mat.albedo_color = ORO.lerp(CREMA, 0.4)
	var destello := MeshInstance3D.new()
	destello.name = "Destello"
	destello.mesh = EfectosPocion._quad(0.55 if grande else 0.38, mat)
	destello.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(destello)
	destello.position = n * 0.06
	var td := destello.create_tween().set_parallel()
	td.tween_property(destello, ^"scale", Vector3.ONE * 1.4, 0.06)
	td.tween_property(mat, ^"albedo_color:a", 0.0, 0.07).set_delay(0.02)

	var llama := _particulas(raiz, "Llama", 12 if grande else 7, 0.06, 0.15 if grande else 0.10, true)
	llama.direction = n
	llama.spread = 14.0 if grande else 7.0
	llama.initial_velocity_min = 4.0
	llama.initial_velocity_max = 9.0
	llama.damping_min = 40.0
	llama.damping_max = 60.0
	llama.scale_amount_curve = EfectosPocion._curva([Vector2(0, 1.2), Vector2(1, 0)])
	llama.color_ramp = EfectosPocion._rampa([[0.0, CREMA], [0.4, ORO], [1.0, Color(NARANJA, 0.0)]])

	var humo := _particulas(raiz, "Humo", 6 if grande else 3, 0.8, 0.20 if grande else 0.13, false)
	humo.position = n * 0.12
	humo.direction = n + Vector3.UP * 0.3
	humo.spread = 25.0
	humo.initial_velocity_min = 0.8
	humo.initial_velocity_max = 2.0
	humo.damping_min = 2.0
	humo.damping_max = 3.0
	humo.gravity = Vector3(0, 0.6, 0)
	humo.scale_amount_curve = EfectosPocion._curva([Vector2(0, 0.5), Vector2(1, 1.6)])
	humo.color_ramp = EfectosPocion._rampa([[0.0, Color(0.85, 0.83, 0.80, 0.30)], [1.0, Color(0.85, 0.83, 0.80, 0.0)]])

	for p in [llama, humo]:
		(p as CPUParticles3D).restart()
	_borrar(raiz, 1.2)


## La raya de la bala, de "desde" a "hasta".
static func rastro(donde: Node, desde: Vector3, hasta: Vector3, grueso := 0.012) -> void:
	var largo := desde.distance_to(hasta)
	if largo < 0.3:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(CREMA, 0.55)
	mat.disable_receive_shadows = true
	var caja := BoxMesh.new()
	caja.size = Vector3(grueso, grueso, largo)
	caja.material = mat
	var m := MeshInstance3D.new()
	m.name = "Rastro"
	m.mesh = caja
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	donde.add_child(m)
	var arriba := Vector3.UP if absf((hasta - desde).normalized().y) < 0.95 else Vector3.RIGHT
	m.global_transform = Transform3D(Basis.looking_at(hasta - desde, arriba), (desde + hasta) / 2.0)
	var t := m.create_tween()
	t.tween_property(mat, ^"albedo_color:a", 0.0, RASTRO_S)
	t.tween_callback(m.queue_free)


## Donde ha dado: en una superficie fija (normal "cara"), chispas, polvo y el agujero; en algo que se mueve, un chispazo.
static func impacto(donde: Node, en: Vector3, cara: Vector3, se_mueve := false) -> void:
	var n := cara.normalized() if cara.length() > 0.01 else Vector3.UP
	var raiz := Node3D.new()
	raiz.name = "Chispazo"
	donde.add_child(raiz)
	raiz.global_position = en + n * 0.02

	var chispas := _particulas(raiz, "Chispas", 6 if se_mueve else 5, 0.22, 0.05, true)
	chispas.direction = n
	chispas.spread = 55.0
	chispas.initial_velocity_min = 2.5
	chispas.initial_velocity_max = 5.0
	chispas.gravity = Vector3(0, -9.8, 0)
	chispas.scale_amount_curve = EfectosPocion._curva([Vector2(0, 1), Vector2(1, 0)])
	chispas.color_ramp = EfectosPocion._rampa([[0.0, CREMA], [0.5, ORO], [1.0, Color(NARANJA, 0.0)]])
	var partes: Array[CPUParticles3D] = [chispas]

	if not se_mueve:
		var polvo := _particulas(raiz, "Polvo", 5, 0.55, 0.16, false)
		polvo.direction = n
		polvo.spread = 35.0
		polvo.initial_velocity_min = 0.6
		polvo.initial_velocity_max = 1.4
		polvo.damping_min = 2.0
		polvo.damping_max = 3.0
		polvo.gravity = Vector3(0, -0.5, 0)
		polvo.scale_amount_curve = EfectosPocion._curva([Vector2(0, 0.6), Vector2(1, 1.5)])
		polvo.color_ramp = EfectosPocion._rampa([[0.0, Color(POLVO, 0.7)], [1.0, Color(POLVO, 0.0)]])
		partes.append(polvo)
		_agujero_en(donde, en, n)
	for p in partes:
		p.restart()
	_borrar(raiz, 0.8)


static func _agujero_en(donde: Node, en: Vector3, cara: Vector3) -> void:
	if _agujero == null:
		_agujero = Shader.new()
		_agujero.code = SOMBREADOR_AGUJERO
	var mat := ShaderMaterial.new()
	mat.shader = _agujero
	mat.set_shader_parameter(&"semilla", randf() * 100.0)
	var m := EfectosPocion._pegado(donde, "Impacto", en + cara * 0.008, cara, randf_range(0.09, 0.12), mat)
	m.rotate_object_local(Vector3.BACK, randf() * TAU)
	m.add_to_group(&"impactos")
	var t := m.create_tween()
	t.tween_interval(AGUJERO_S)
	t.tween_method(func(a: float) -> void: mat.set_shader_parameter(&"alfa", a), 1.0, 0.0, 1.0)
	t.tween_callback(m.queue_free)


# partículas de un golpe, todas a la vez, con su punto suave (sumando: brillan)
static func _particulas(raiz: Node3D, nombre: String, cuantas: int, vida: float, lado: float, sumar: bool) -> CPUParticles3D:
	var p := EfectosPocion._particulas(raiz, nombre, cuantas, vida, EfectosPocion._quad(lado, EfectosPocion._material_punto(sumar)))
	p.explosiveness = 1.0
	return p


static func _borrar(n: Node, tras: float) -> void:
	var t := n.create_tween()
	t.tween_interval(tras)
	t.tween_callback(n.queue_free)
