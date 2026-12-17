class_name NubeRevelar
extends RefCounted
## La nube que sale cuando se descubre a alguien (se delata ante otro, o lo mira la vidente con la bola): lo envuelve y,
## cuando lo tapa del todo, se cambia el elfo del disfraz por su cuerpo real; al irse la nube ya se le ve como es.

const CUBRE_EN := 0.28          ## s hasta que la nube lo tapa del todo (ahí se hace el cambio)
const DURA := 1.5               ## s que dura la nube
const BOLAS := 56


## Pone la nube en "p" y llama a "cambio" cuando ya lo tapa. Con "nube" a false no la saca (la vidente ya trae la suya,
## ver Vidente.humo) y solo retrasa el cambio.
static func lanzar(p: Personaje, cambio: Callable, nube := true) -> void:
	if not is_instance_valid(p) or not p.is_inside_tree():
		cambio.call()
		return
	if nube:
		_sacar(p)
	p.get_tree().create_timer(CUBRE_EN).timeout.connect(func() -> void:
		if is_instance_valid(p):
			cambio.call())


static func _sacar(p: Personaje) -> void:
	var alto := PartidaRed.alto(p)
	var humo := CPUParticles3D.new()
	humo.name = "NubeRevelar"
	humo.one_shot = true
	humo.amount = BOLAS
	humo.lifetime = DURA
	humo.explosiveness = 0.85
	humo.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	humo.emission_sphere_radius = maxf(alto * 0.3, 0.35)
	humo.direction = Vector3.UP
	humo.spread = 180.0
	humo.initial_velocity_min = 0.3
	humo.initial_velocity_max = 0.9
	humo.gravity = Vector3(0, 0.25, 0)
	humo.damping_min = 0.8
	humo.damping_max = 1.4
	humo.scale_amount_min = 1.4
	humo.scale_amount_max = 2.2
	var crece := Curve.new()
	crece.add_point(Vector2(0.0, 0.5))
	crece.add_point(Vector2(0.3, 1.0))
	crece.add_point(Vector2(1.0, 1.35))
	humo.scale_amount_curve = crece
	var colores := Gradient.new()
	colores.set_color(0, Color(0.93, 0.93, 0.95, 0.95))
	colores.set_color(1, Color(0.74, 0.76, 0.82, 0.0))
	humo.color_ramp = colores
	var bola := SphereMesh.new()
	bola.radius = 0.2
	bola.height = 0.4
	bola.radial_segments = 8
	bola.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	bola.material = mat
	humo.mesh = bola
	p.add_child(humo)
	humo.position = Vector3.UP * alto * 0.5
	humo.emitting = true
	humo.finished.connect(humo.queue_free)
