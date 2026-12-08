class_name CasaPueblo
extends Node3D
## Una casa del pueblo: el modelo, su puerta, las camas, los muebles y los sitios donde puede aparecer algo (los reparte
## Reparto). Los muebles solo se pintan de cerca: desde lejos no se ven, porque los cristales son opacos.

@export var muebles_hasta := 20.0    ## m desde la cámara


func _ready() -> void:
	for grupo in [^"Camas", ^"Muebles"]:
		for m: GeometryInstance3D in get_node(grupo).find_children("*", "GeometryInstance3D", true, false):
			m.visibility_range_end = muebles_hasta
		for c: StaticBody3D in get_node(grupo).find_children("*", "StaticBody3D", true, false):
			c.add_to_group(&"muebles")
