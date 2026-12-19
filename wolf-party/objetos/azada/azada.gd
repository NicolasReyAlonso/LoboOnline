class_name Azada
extends Interactuable
## Azada clavada en el mapa. Solo la coge quien tenga la habilidad &"azada" (el elfo). Aguanta unos cuantos golpes de los
## que dan a alguien; entonces se rompe y al rato reaparece entera en su sitio, como la escoba. Si se suelta, se queda
## clavada donde se ha soltado con los golpes que le quedaban.
##
## El nodo está a ras de suelo; "Cuerpo" es lo que se ve (el origen del modelo es el extremo del mango).

signal rota(posicion: Vector3)       ## para colgar efectos
signal reaparecida(posicion: Vector3)

const Pintura = preload("res://personajes/elfo/pintura.gd")
const LARGO := 1.13
const INCLINADA := 12.0              ## grados que se echa el mango
const HUNDIDA := 0.10                ## m de la cabeza dentro del suelo

enum Estado { LIBRE, OCUPADA, ROTA }

@export var golpes := 3              ## los que aguanta (solo cuentan los que dan a alguien)
@export var reaparece_en := 30.0     ## s después de romperse

var estado := Estado.LIBRE
var quedan := 0
var cuerpo: Node3D

var sitio: Transform3D               ## donde reaparece
var _falta := 0.0
var _posar := false                  # buscar el suelo en el próximo paso de física


func _ready() -> void:
	add_to_group(&"azadas")
	add_to_group(&"rompibles")             # un zarpazo de lobo la rompe hasta el día siguiente (Reparto)
	sitio = global_transform
	quedan = golpes
	cuerpo = (load("res://objetos/azada/azada.glb") as PackedScene).instantiate() as Node3D
	cuerpo.name = "Cuerpo"
	cuerpo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cuerpo)
	_clavar()
	Pintura.vestir(cuerpo, PaletaElfo.new(), {})
	var forma := CollisionShape3D.new()
	forma.name = "Forma"
	var caja := BoxShape3D.new()
	caja.size = Vector3(0.5, 1.2, 0.5)
	forma.shape = caja
	forma.position = Vector3(0.0, 0.6, 0.0)
	add_child(forma)


# con la chapa abajo, metida en el suelo, y el mango echado hacia atrás
func _clavar() -> void:
	var b := Basis(Vector3.RIGHT, deg_to_rad(180.0 - INCLINADA))
	cuerpo.transform = Transform3D(b, Vector3(0.0, -HUNDIDA, 0.0) - b.y * LARGO)
	cuerpo.visible = true


func texto_de_uso(quien: Personaje) -> String:
	if quien is Lobo:
		return "Azada (de un zarpazo, se rompe)"
	if not quien.tiene(&"azada"):
		return "Azada (solo la usa el elfo)"
	return "E / X: coger la azada (%d golpe%s)" % [quedan, "" if quedan == 1 else "s"]


func usable(quien: Personaje) -> bool:
	return estado == Estado.LIBRE and quien.tiene(&"azada") and quien.puede_coger()


func usar(quien: Personaje) -> void:
	Sonidos.tocar(&"coger_arma", global_position + Vector3.UP * 0.5, -4.0)
	quien.coger(self)


func libre_en_red(_quien: Personaje) -> bool:
	return estado == Estado.LIBRE


func es_habilidad(_quien: Personaje) -> bool:
	return true


## Alguien la coge: deja de estar en el mapa para los demás.
func ocupar() -> void:
	estado = Estado.OCUPADA
	disponible = false
	_posar = false


## Se queda clavada en "donde" (en el suelo que haya debajo).
func dejar(donde: Vector3, giro: float) -> void:
	estado = Estado.LIBRE
	disponible = true
	global_transform = Transform3D(Basis(Vector3.UP, giro), donde)
	reset_physics_interpolation()
	_clavar()
	_posar = true


## Ha dado a alguien: un golpe menos. Devuelve true si era el último.
func gastar() -> bool:
	quedan = maxi(quedan - 1, 0)
	return quedan == 0


## Se rompe: vuelve a salir al rato (en otro sitio: Reparto), o con "hasta_manana" en el reparto del día siguiente.
func romper(donde: Vector3, hasta_manana := false) -> void:
	estado = Estado.ROTA
	disponible = false
	cuerpo.visible = false
	_falta = INF if hasta_manana else reaparece_en
	rota.emit(donde)
	Sonidos.tocar(&"azada_rota", donde + Vector3.UP * 0.3, -1.0)


## Un zarpazo de un lobo la rompe si está por ahí (lo decide el servidor: Red.golpe); los golpes de los demás, no.
func recibir_golpe(_danio: float, _empuje: Vector3, autor: Node = null, _aturde := 0.0) -> void:
	if autor is Lobo and estado == Estado.LIBRE and get_parent() is Reparto:
		(get_parent() as Reparto).romper_cosa(self)


## Cambia de sitio en el mapa (entera), también para cuando reaparezca.
func mudar(a: Transform3D) -> void:
	sitio = a
	devolver()


## Vuelve entera a su sitio.
func devolver() -> void:
	dejar(sitio.origin, 0.0)
	global_transform = sitio
	_posar = false
	quedan = golpes


func _physics_process(delta: float) -> void:
	if estado == Estado.ROTA:
		_falta -= delta
		if _falta <= 0.0:
			devolver()
			reaparecida.emit(global_position)
			Sonidos.tocar(&"reaparecer", global_position + Vector3.UP * 0.4, -3.0)
	elif _posar:
		_posar = false
		_bajar_al_suelo()


func _bajar_al_suelo() -> void:
	var fuera: Array[RID] = []
	for n in get_tree().get_nodes_in_group(&"personajes") + get_tree().get_nodes_in_group(&"golpeables"):
		if n is CollisionObject3D:
			fuera.append((n as CollisionObject3D).get_rid())
	var rayo := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.8, global_position + Vector3.DOWN * 200.0, 1, fuera)
	var suelo := get_world_3d().direct_space_state.intersect_ray(rayo)
	if suelo.is_empty():
		global_position = sitio.origin
	else:
		global_position.y = suelo.position.y
	reset_physics_interpolation()
