class_name Interactuable
extends Area3D
## Algo del mapa que un personaje puede usar: apuntándolo con la mira, de cerca, y pulsando &"interactuar". Va en la
## capa de física CAPA para que no estorbe a nadie. Cada objeto redefine texto_de_uso() y usar().

const CAPA := 1 << 2
const ALCANCE := 3.5                 ## m desde el personaje

var disponible := true:
	set(v):
		disponible = v
		collision_layer = CAPA if v else 0


func _init() -> void:
	collision_layer = CAPA
	collision_mask = 0
	monitoring = false


## Lo que se lee al apuntarlo ("" = nada). "usable" dice si ese personaje puede usarlo.
func texto_de_uso(_quien: Personaje) -> String:
	return ""


func usable(_quien: Personaje) -> bool:
	return false


func usar(_quien: Personaje) -> void:
	pass


## El que está en el centro de la pantalla, al alcance de "quien" y sin nada sólido delante.
static func apuntado_por(quien: Personaje) -> Interactuable:
	var camara := quien.get_viewport().get_camera_3d()
	if camara == null:
		return null
	var desde := camara.global_position
	var rayo := PhysicsRayQueryParameters3D.create(desde, desde - camara.global_basis.z * 20.0, 1 | CAPA, [quien.get_rid()])
	rayo.collide_with_areas = true
	var choque := quien.get_world_3d().direct_space_state.intersect_ray(rayo)
	if choque.is_empty():
		return null
	var cosa := choque.collider as Interactuable
	if cosa == null or choque.position.distance_to(quien.global_position + Vector3.UP) > ALCANCE:
		return null
	return cosa
