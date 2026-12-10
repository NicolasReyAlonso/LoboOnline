class_name Escoba
extends Interactuable
## Escoba voladora puesta en el mapa. Es un vehículo: solo la usa quien tenga la habilidad &"escoba". Se gasta con el
## tiempo de vuelo; al agotarse se rompe y al rato reaparece entera en su sitio. Si se deja en alto, flota donde se dejó y
## pasado un tiempo baja despacio hasta quedar al alcance.
##
## El nodo está a ras de suelo; "Cuerpo" (lo que se ve y se apunta) flota a ALTURA, en el punto sobre el que gira.

signal rota(posicion: Vector3)       ## para colgar efectos
signal reaparecida(posicion: Vector3)

const ALTURA := 0.8
## Punto de giro de la escoba en su modelo, que está en las coordenadas de la bruja (hueso "Escoba").
const PIVOTE := Vector3(0.0, 0.776, -0.02)

enum Estado { LIBRE, OCUPADA, ROTA }

@export var duracion := 30.0         ## segundos de vuelo
@export var reaparece_en := 30.0     ## s después de romperse
@export var baja_despues_de := 10.0  ## s flotando en alto antes de empezar a bajar
@export var bajada := 1.0            ## m/s

var estado := Estado.LIBRE
var durabilidad := 0.0               ## segundos de vuelo que quedan
var cuerpo: Node3D

var _sitio: Transform3D
var _t := 0.0
var _flotando := 0.0
var _falta := 0.0
var _empuje := Vector3.ZERO


func _ready() -> void:
	add_to_group(&"escobas")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # se mueve en _process
	_sitio = global_transform
	durabilidad = duracion
	cuerpo = Node3D.new()
	cuerpo.name = "Cuerpo"
	cuerpo.position.y = ALTURA
	add_child(cuerpo)
	var malla := (load("res://objetos/escoba/escoba.glb") as PackedScene).instantiate() as Node3D
	malla.position = -PIVOTE
	Toon.vestir(malla)
	cuerpo.add_child(malla)
	# la forma de un Area3D tiene que ser hija directa: sigue al cuerpo en _process
	var forma := CollisionShape3D.new()
	forma.name = "Forma"
	var caja := BoxShape3D.new()
	caja.size = Vector3(0.7, 0.6, 1.9)
	forma.shape = caja
	forma.position = Vector3(0.0, ALTURA, -0.15)
	add_child(forma)


func texto_de_uso(quien: Personaje) -> String:
	if not quien.tiene(&"escoba"):
		return "Escoba (solo la bruja sabe volar)"
	return "E / X: montar en la escoba (%d s de vuelo)" % ceili(durabilidad)


func usable(quien: Personaje) -> bool:
	return estado == Estado.LIBRE and quien.tiene(&"escoba") and quien.puede_montar()


func usar(quien: Personaje) -> void:
	quien.montar(self)


func libre_en_red(_quien: Personaje) -> bool:
	return estado == Estado.LIBRE


func es_habilidad(_quien: Personaje) -> bool:
	return true


## Alguien la coge: deja de estar en el mapa para los demás.
func ocupar() -> void:
	estado = Estado.OCUPADA
	disponible = false


## Se queda donde la ha dejado el jinete; "donde" es la posición del punto de giro y "empuje" (m/s) se va frenando.
func dejar(donde: Transform3D, empuje := Vector3.ZERO) -> void:
	_empuje = empuje
	estado = Estado.LIBRE
	disponible = true
	var giro := donde.basis.get_euler().y
	global_transform = Transform3D(Basis(Vector3.UP, giro), donde.origin - Vector3.UP * ALTURA)
	cuerpo.global_transform = donde.orthonormalized()
	cuerpo.visible = true
	_flotando = 0.0


func gastar(segundos: float) -> bool:
	durabilidad = maxf(durabilidad - segundos, 0.0)
	return durabilidad <= 0.0


func romper(donde: Vector3) -> void:
	estado = Estado.ROTA
	disponible = false
	cuerpo.visible = false
	_falta = reaparece_en
	rota.emit(donde)


## Vuelve entera a su sitio.
func devolver() -> void:
	global_transform = _sitio
	cuerpo.transform = Transform3D(Basis.IDENTITY, Vector3.UP * ALTURA)
	cuerpo.visible = true
	durabilidad = duracion
	estado = Estado.LIBRE
	disponible = true
	_flotando = 0.0


func _process(delta: float) -> void:
	_t += delta
	if estado == Estado.ROTA:
		_falta -= delta
		if _falta <= 0.0:
			devolver()
			reaparecida.emit(global_position)
	elif estado == Estado.LIBRE:
		_flotar(delta)
	var forma := get_node(^"Forma") as CollisionShape3D
	forma.global_transform = cuerpo.global_transform.translated_local(Vector3(0.0, 0.0, -0.15))


# para no posarse en la cabeza de nadie
func _de_los_personajes() -> Array[RID]:
	var r: Array[RID] = []
	for p in get_tree().get_nodes_in_group(&"personajes"):
		r.append((p as CollisionObject3D).get_rid())
	return r


# se mece en el sitio, se endereza y, si está en alto, acaba bajando
func _flotar(delta: float) -> void:
	_flotando += delta
	global_position += _empuje * delta
	_empuje *= exp(-3.0 * delta)
	if _flotando > baja_despues_de:
		var rayo := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * ALTURA,
			global_position + Vector3.DOWN * 200.0, 1, _de_los_personajes())
		var suelo := get_world_3d().direct_space_state.intersect_ray(rayo)
		var abajo: float = suelo.position.y if not suelo.is_empty() else _sitio.origin.y
		global_position.y = move_toward(global_position.y, abajo, bajada * delta)
	var quieta := Transform3D(Basis.IDENTITY, Vector3(0.0, ALTURA + 0.05 * sin(_t * 2.0), 0.0))
	cuerpo.transform = cuerpo.transform.interpolate_with(quieta, 1.0 - exp(-3.0 * delta))
