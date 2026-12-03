# Gira el tronco sobre lo que diga la animación: "giro" (rad, alrededor de la vertical) para que siga mirando al frente
# cuando las piernas van hacia un lado, e "inclinacion" (rad, positiva = hacia arriba) para acompañar la puntería.
extends SkeletonModifier3D

var giro := 0.0
var inclinacion := 0.0

const HUESOS := {"Spine": [0.34, 0.0], "Chest": [0.33, 0.5], "UpperChest": [0.33, 0.5]}   # parte del giro y de la inclinación


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or (absf(giro) < 0.001 and absf(inclinacion) < 0.001):
		return
	for nombre in HUESOS:
		var b := sk.find_bone(nombre)
		var padre := sk.get_bone_global_pose(sk.get_bone_parent(b)).basis.orthonormalized()
		var global := sk.get_bone_global_pose(b).basis.orthonormalized()
		var q := Basis(Vector3.UP, giro * HUESOS[nombre][0]) * Basis(Vector3.RIGHT, -inclinacion * HUESOS[nombre][1])
		sk.set_bone_pose_rotation(b, (padre.inverse() * q * global).get_rotation_quaternion())
