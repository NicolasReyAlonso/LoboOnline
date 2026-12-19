class_name PoseCongelada
extends SkeletonModifier3D
## Una pose quieta (la del ragdoll al levantarse) que se va fundiendo con lo que pone la animación en "dura" segundos, y
## luego se quita sola. Va la primera de los modificadores del esqueleto: los que miran, la ropa y el pelo actúan después.

var poses := {}                          ## índice de hueso -> Transform3D local (respecto a su padre)
var dura := 0.35
var _t := 0.0


## Le pone a "sk" la pose "poses" encima de su animación, fundiéndose en "s" segundos.
static func poner(sk: Skeleton3D, poses_: Dictionary, s: float) -> PoseCongelada:
	for m in sk.get_children():
		if m is PoseCongelada:
			m.queue_free()
	var p := PoseCongelada.new()
	p.name = "PoseCongelada"
	p.poses = poses_
	p.dura = maxf(s, 0.01)
	sk.add_child(p)
	sk.move_child(p, 0)
	return p


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_t += delta
	var k := smoothstep(0.0, dura, _t)        # 0: la pose quieta; 1: la de la animación
	for i: int in poses:
		var p: Transform3D = poses[i]
		var q := p.basis.get_rotation_quaternion().slerp(sk.get_bone_pose_rotation(i), k)
		sk.set_bone_pose_rotation(i, q)
		sk.set_bone_pose_position(i, p.origin.lerp(sk.get_bone_pose_position(i), k))
	if _t >= dura:
		queue_free()
