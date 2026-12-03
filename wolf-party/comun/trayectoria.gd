class_name Trayectoria
extends Node3D
## Dibuja la parábola que va a seguir algo lanzado y una marca donde va a caer.

const GRAVEDAD := 9.8
const PASO := 0.05          ## s entre puntos
const PUNTOS := 60

var impacto := Vector3.INF  ## dónde caería (INF si no choca con nada)
var _puntos := MultiMeshInstance3D.new()
var _marca := MeshInstance3D.new()


func _init() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.8)
	var bola := SphereMesh.new()
	bola.radius = 0.022
	bola.height = 0.044
	bola.radial_segments = 8
	bola.rings = 4
	bola.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bola
	mm.instance_count = PUNTOS
	_puntos.multimesh = mm
	_puntos.custom_aabb = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000))
	add_child(_puntos)
	var aro := TorusMesh.new()
	aro.inner_radius = 0.24
	aro.outer_radius = 0.30
	var rojo := mat.duplicate() as StandardMaterial3D
	rojo.albedo_color = Color(1.0, 0.25, 0.2, 0.85)
	aro.material = rojo
	_marca.mesh = aro
	add_child(_marca)
	visible = false


func mostrar(origen: Vector3, v: Vector3, excluir: Array[RID]) -> void:
	visible = true
	global_transform = Transform3D.IDENTITY
	impacto = Vector3.INF
	var antes := origen
	var n := 0
	for i in range(1, PUNTOS + 1):
		var t := i * PASO
		var p := origen + v * t + Vector3.DOWN * GRAVEDAD * t * t * 0.5
		var rayo := PhysicsRayQueryParameters3D.create(antes, p, 1, excluir)
		var choque := get_world_3d().direct_space_state.intersect_ray(rayo)
		if not choque.is_empty():
			impacto = choque.position
			var normal: Vector3 = choque.normal
			_marca.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, normal)), impacto + normal * 0.02)
			break
		_puntos.multimesh.set_instance_transform(n, Transform3D(Basis.IDENTITY, p))
		n += 1
		antes = p
	_puntos.multimesh.visible_instance_count = n
	_marca.visible = impacto != Vector3.INF


func ocultar() -> void:
	visible = false
