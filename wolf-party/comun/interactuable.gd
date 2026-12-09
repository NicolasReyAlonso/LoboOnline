class_name Interactuable
extends Area3D
## Algo del mapa que un personaje puede usar: apuntándolo con la mira, de cerca, y pulsando &"interactuar". Va en la
## capa de física CAPA para que no estorbe a nadie. Cada objeto redefine texto_de_uso() y usar().
## Lo que tenga "cerca" (puertas, camas, objetos) se puede usar también sin apuntarlo: basta con tenerlo al lado y delante.

const CAPA := 1 << 2
const ALCANCE := 3.5                 ## m desde el personaje

## m a los que se puede usar sin apuntarlo. 0: hay que apuntarlo
var cerca := 0.0:
	set(v):
		cerca = v
		if v > 0.0:
			add_to_group(&"usables_de_cerca")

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


## En red, en el servidor: ¿lo puede usar "quien" ahora? Solo lo que depende del objeto (que siga libre); lo que
## depende del personaje ya lo ha mirado su dueño con usable().
func libre_en_red(_quien: Personaje) -> bool:
	return disponible


## ¿Es algo que solo puede usar su rol (la azada, la escoba, lo que se recoge)? Usarlo a la vista de otro jugador lo
## delata, como una habilidad (ver ReglasPartida).
func es_habilidad(_quien: Personaje) -> bool:
	return false


## El punto que tiene que quedar cerca y delante de quien lo use.
func punto_de_uso() -> Vector3:
	return global_position


## Lo que "quien" puede usar: lo que apunta o, si no apunta nada que le sirva, lo que tenga al lado.
static func apuntado_por(quien: Personaje) -> Interactuable:
	var cosa := _en_la_mira(quien)
	if cosa and cosa.usable(quien):
		return cosa
	var al_lado := _al_lado(quien)
	return al_lado if al_lado else cosa


static func _al_lado(quien: Personaje) -> Interactuable:
	var mejor: Interactuable = null
	var menos := INF
	var pecho := quien.global_position + Vector3.UP * 1.1
	var frente := Vector3(sin(quien.modelo.global_rotation.y), 0.0, cos(quien.modelo.global_rotation.y))
	var camara := quien.get_viewport().get_camera_3d()
	var vista := -camara.global_basis.z if camara else frente
	vista = Vector3(vista.x, 0.0, vista.z).normalized()
	for n: Interactuable in quien.get_tree().get_nodes_in_group(&"usables_de_cerca"):
		if not n.disponible:
			continue
		var d := n.punto_de_uso() - pecho
		var plano := Vector3(d.x, 0.0, d.z)
		var lejos := plano.length()
		if lejos > n.cerca or absf(d.y) > 1.5:
			continue
		var de_cara := maxf(plano.normalized().dot(frente), plano.normalized().dot(vista)) if lejos > 0.3 else 1.0
		var cuenta := lejos - de_cara
		if de_cara < 0.35 or cuenta >= menos or not n.usable(quien) or _tapado(quien, n, pecho):
			continue
		menos = cuenta
		mejor = n
	return mejor


# ¿hay una pared en medio? (los muebles, grupo "muebles", y quienes estén en medio no tapan)
static func _tapado(quien: Personaje, n: Interactuable, pecho: Vector3) -> bool:
	var hasta := n.punto_de_uso()
	var fuera: Array[RID] = [quien.get_rid()]
	for k in 4:
		var choque := quien.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pecho, hasta, 1, fuera))
		if choque.is_empty() or choque.position.distance_to(hasta) < 0.12:
			return false
		var cuerpo := choque.collider as Node
		if not (cuerpo.is_in_group(&"muebles") or cuerpo.is_in_group(&"golpeables")):
			return true
		fuera.append(choque.rid)
	return true


## El que está en el centro de la pantalla, al alcance de "quien" y sin nada sólido delante.
static func _en_la_mira(quien: Personaje) -> Interactuable:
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
