extends RigidBody3D
## Caja de regalo que se empuja, y que vale de escalón. Vuelve a su sitio al empezar de nuevo.

var _sitio: Transform3D


func _ready() -> void:
	add_to_group(&"empujable")
	add_to_group(&"reponibles")
	_sitio = global_transform


func reponer() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = _sitio
	reset_physics_interpolation()
