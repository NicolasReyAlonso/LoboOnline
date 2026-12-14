class_name Nevada
extends GPUParticles3D
## Nieve que cae alrededor de la cámara. Bajo techo no se ve.

var _t := 0.0


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	global_position = cam.global_position - cam.global_basis.z * 6.0 + Vector3.UP * 5.0
	_t -= delta
	if _t <= 0.0:
		_t = 0.15
		var rayo := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + Vector3.UP * 7.0, 1)
		visible = get_world_3d().direct_space_state.intersect_ray(rayo).is_empty()
