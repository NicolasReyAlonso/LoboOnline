class_name EfectosAzada
extends RefCounted
## Los efectos del azadazo del elfo:
##   - Estela: una cinta detrás de la chapa mientras baja (DESDE a HASTA de la animación azadazo, cuando la chapa va a más de
##     20 m/s; medido con la azada en la mano), dorada por dentro y verde por el borde, entre el mango y la punta de la chapa.
##     Es una Efectos.Estela: va con el cuerpo y se afina hasta desaparecer en VIDA segundos.
##   - Golpe en el suelo: donde cae la chapa, una nube de nieve y unos terrones que saltan (aunque no dé a nadie).
##   - Golpe a alguien: chispazo blanco y dorado con un aro a la altura del pecho de cada uno al que alcanza (Efectos.chispazo).
## El aturdimiento (las estrellas que giran sobre la cabeza) es de todos: EstrellasMareo, en comun.
##
## Lo pone Elfo: la estela en _preparar_modelo y golpe() en cada azadazo (también en las copias de la red).

const DESDE := 0.20                   ## s de azadazo: la chapa empieza a bajar
const HASTA := 0.38                   ## y da en el suelo
const VIDA := 0.22                    ## s que tarda en irse cada punto
const NUCLEO := Color(1.0, 0.95, 0.70)
const BORDE := Color(0.25, 0.80, 0.35)
const NIEVE := Color(0.93, 0.96, 1.0)
const TIERRA := Color(0.36, 0.25, 0.16)
const DORADO := Color(1.0, 0.80, 0.30)
# en la azada (modelo: +Y por el mango desde el extremo, +Z la chapa)
const PUNTA := Vector3(0.0, 1.06, 0.19)       ## la punta de la chapa
const MANGO := Vector3(0.0, 0.70, 0.0)        ## por donde empieza la cinta, en el mango


static func poner_estela(elfo: Elfo) -> Efectos.Estela:
	var e := Efectos.Estela.new(elfo, elfo.montaje.azada, PUNTA, MANGO, func() -> bool:
		return elfo.accion == "azadazo" and elfo._t >= DESDE and elfo._t <= HASTA and elfo.modelo.is_visible_in_tree(),
		NUCLEO, BORDE, VIDA, "EstelaAzada")
	elfo.add_child(e)
	return e


## El azadazo ha llegado: la nube donde cae la chapa y el chispazo en cada uno al que da.
static func golpe(elfo: Elfo, alcanzados: Array) -> void:
	var donde := elfo.get_parent()
	if donde == null or not elfo.modelo.is_visible_in_tree():
		return
	var frente := Vector3(0, 0, 1).rotated(Vector3.UP, elfo.modelo.global_rotation.y)
	var cae := elfo.global_position + frente * 0.9
	var rayo := PhysicsRayQueryParameters3D.create(cae + Vector3.UP * 0.8, cae + Vector3.DOWN * 1.2, 1, [elfo.get_rid()])
	var choque := elfo.get_world_3d().direct_space_state.intersect_ray(rayo)
	if not choque.is_empty():
		_suelo(donde, choque.position, choque.normal, frente)
	for quien in alcanzados:
		if quien is Node3D and is_instance_valid(quien):
			var pecho := (quien as Node3D).global_position + Vector3.UP * 0.9 - frente * 0.25
			Efectos.chispazo(donde, pecho, frente, DORADO, "ChispazoAzada")


static func _suelo(donde: Node, pos: Vector3, normal: Vector3, frente: Vector3) -> void:
	var n := Node3D.new()
	n.name = "GolpeAzada"
	donde.add_child(n)
	n.global_position = pos + normal * 0.03
	var nube := Efectos.particulas(14, 0.5, Color(NIEVE, 0.7), 0.05, 0.12)
	nube.direction = normal
	nube.spread = 70.0
	nube.initial_velocity_min = 0.8
	nube.initial_velocity_max = 2.0
	nube.gravity = Vector3(0, -1.2, 0)
	nube.damping_min = 2.0
	nube.damping_max = 3.0
	n.add_child(nube)
	var terrones := Efectos.particulas(10, 0.6, TIERRA, 0.03, 0.06)
	terrones.direction = (normal + frente * 0.6).normalized()
	terrones.spread = 45.0
	terrones.initial_velocity_min = 2.0
	terrones.initial_velocity_max = 3.6
	terrones.gravity = Vector3(0, -9.8, 0)
	n.add_child(terrones)
	Efectos.irse(n, 0.8)
