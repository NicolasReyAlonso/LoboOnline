# Los ojos de la vidente siguen a "objetivo" (un Node3D) sin salirse de sus topes; sin objetivo miran al frente.
# Es un SkeletonModifier3D: actúa después de la animación.
extends SkeletonModifier3D

var objetivo: Node3D = null
var tope_lado := 28.0        # grados
var tope_vertical := 20.0


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for nombre in ["LeftEye", "RightEye"]:
		var b := sk.find_bone(nombre)
		if b < 0:
			continue
		var padre := sk.get_bone_global_pose(sk.get_bone_parent(b))
		var neutro := padre * sk.get_bone_rest(b)
		var reposo := sk.get_bone_global_rest(b).basis.orthonormalized()
		var cabeza := neutro.basis.orthonormalized() * reposo.inverse()     # lo que ha girado la cabeza
		var d := Vector3(0, 0, 1)
		if objetivo:
			d = cabeza.inverse() * (sk.global_transform.affine_inverse() * objetivo.global_position - neutro.origin)
		var lado := clampf(atan2(d.x, d.z), -deg_to_rad(tope_lado), deg_to_rad(tope_lado))
		var alto := clampf(atan2(d.y, Vector2(d.x, d.z).length()), -deg_to_rad(tope_vertical), deg_to_rad(tope_vertical))
		var giro := Basis(Vector3.UP, lado) * Basis(Vector3.RIGHT, -alto)
		var local := padre.basis.orthonormalized().inverse() * (cabeza * giro * reposo)
		sk.set_bone_pose_rotation(b, local.get_rotation_quaternion())
