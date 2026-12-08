extends MultiMeshInstance3D
## Nubes: grupos de manchas blandas que miran siempre a la cámara y se llevan el viento. Dan la vuelta alrededor de la
## cámara (cuadrado de TAMANO), así que siempre hay cielo con nubes encima, vaya donde vaya. Se tiñen con el color que
## les da el ciclo de día y noche (ciclo_dia.gd), si lo hay.

## El nodo del ciclo (para el tinte); vacío = siempre blancas.
@export var ciclo: NodePath = ^"../CicloDia"
## Cuántos grupos de nubes.
@export var cantidad := 30
## Altura de las nubes.
@export var altura := 95.0
## Metros por segundo hacia donde sopla el viento.
@export var viento := Vector2(2.2, 0.8)
## Lo opacas que son (0 a 1).
@export_range(0.0, 1.0) var opacidad := 0.85

const TAMANO := 460.0
const MANCHAS := [5, 9]                  # mínimo y máximo de manchas por grupo

var _base: PackedVector3Array = []       # dónde está cada mancha sin viento
var _escala: PackedFloat32Array = []
var _recorrido := Vector2.ZERO
var _mat: StandardMaterial3D
var _ciclo: Node


func _ready() -> void:
	_ciclo = get_node_or_null(ciclo)
	var degradado := Gradient.new()
	degradado.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	degradado.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var textura := GradientTexture2D.new()
	textura.gradient = degradado
	textura.width = 128
	textura.height = 128
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_texture = textura
	_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_mat.billboard_keep_scale = true
	_mat.no_depth_test = false
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-TAMANO, 0.0, -TAMANO), Vector3(TAMANO * 2.0, altura * 3.0, TAMANO * 2.0))
	top_level = true
	_repartir()


func _repartir() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 24122025
	for i in cantidad:
		var centro := Vector3(rng.randf_range(-0.5, 0.5) * TAMANO, altura + rng.randf_range(-12.0, 25.0),
			rng.randf_range(-0.5, 0.5) * TAMANO)
		var ancho := rng.randf_range(0.7, 1.4)       # unas nubes más largas que otras
		for j in rng.randi_range(MANCHAS[0], MANCHAS[1]):
			_base.append(centro + Vector3(rng.randfn() * 22.0 * ancho, rng.randfn() * 2.5, rng.randfn() * 12.0))
			_escala.append(rng.randf_range(28.0, 52.0))
	multimesh.instance_count = _base.size()


func _process(delta: float) -> void:
	_recorrido += viento * delta
	var cam := get_viewport().get_camera_3d()
	var centro := Vector3.ZERO if cam == null else cam.global_position
	var medio := TAMANO * 0.5
	for i in _base.size():
		var p := _base[i]
		var x := fposmod(p.x + _recorrido.x - centro.x + medio, TAMANO) - medio + centro.x
		var z := fposmod(p.z + _recorrido.y - centro.z + medio, TAMANO) - medio + centro.z
		var e := _escala[i]
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(e, e * 0.55, e)), Vector3(x, p.y, z)))
	var tinte: Color = Color.WHITE if _ciclo == null else _ciclo.color_nubes
	tinte.a = opacidad
	_mat.albedo_color = tinte
