# Una carta lanzada por la vidente: vuela recta y rápida, girando un poco sobre sí misma, y se clava por la punta en lo
# primero que toca (se queda pegada a ello aunque se mueva). Si es algo que recibe golpes (grupo "golpeables" con
# recibir_golpe) le hace el daño, el aturdimiento y el empuje que lleve (en red, por autor.golpear; según su tipo, del
# Mazo: lo demás que haga lo decide Vidente al clavarse); si es un cuerpo rígido, lo empuja. Clavada un rato, se desvanece.
# Los efectos (estela, chispas al clavarse, humo al irse) no son cosa suya: conectar "clavada" y "desvaneciendo"
# (los pone EfectosCarta).
extends Node3D

signal clavada(posicion: Vector3, normal: Vector3, quien: Node)
signal desvaneciendo                 ## clavada CLAVADA_S, empieza a irse

const MODELO = preload("res://personajes/vidente/modelo/carta.glb")
const PUNTA = 0.1275                 # m del agarre (origen del modelo) a la punta (carta.json)
const HUNDE = 0.025                  # m que entra la punta al clavarse
const VUELO_MAX = 3.0                # s en el aire antes de desaparecer
const CLAVADA_S = 8.0                # s clavada antes de desvanecerse
const MAX_CLAVADAS = 24              # las más viejas se quitan antes

var rapidez := 30.0
var tipo: StringName = &""          ## del Mazo (solo lo sabe su dueña; en las copias, &"")
var danio := 12.0
var aturde := 0.0                     ## s
var empuje := 2.0
var giro := 9.0                      # rad/s alrededor de su eje (la punta sigue delante)
var autor: Node = null
var excluir: Array[RID] = []
var velocidad := Vector3.ZERO
var esta_clavada := false
var _t := 0.0
var _yendose := false
var _modelo: Node3D


func _ready() -> void:
	_modelo = MODELO.instantiate()
	Toon.vestir(_modelo)
	add_child(_modelo)


## Sale de "desde" hacia "direccion" (se coloca y se orienta: la punta, +Z, hacia donde vuela).
func lanzar(desde: Vector3, direccion: Vector3) -> void:
	var d := direccion.normalized()
	velocidad = d * rapidez
	var arriba := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	global_transform = Transform3D(Basis.looking_at(-d, arriba), desde)


func _physics_process(delta: float) -> void:
	_t += delta
	if esta_clavada:
		if _t > CLAVADA_S:
			if not _yendose:
				_yendose = true
				desvaneciendo.emit()
			scale = Vector3.ONE * maxf(1.0 - (_t - CLAVADA_S) / 0.4, 0.01)
			if _t > CLAVADA_S + 0.4:
				queue_free()
		return
	var antes := global_position
	var despues := antes + velocidad * delta
	# el rayo llega hasta la punta
	var dir := velocidad.normalized()
	var rayo := PhysicsRayQueryParameters3D.create(antes, despues + dir * PUNTA, 1, excluir)
	var choque := get_world_3d().direct_space_state.intersect_ray(rayo)
	if not choque.is_empty():
		_clavar(choque, dir)
		return
	global_position = despues
	_modelo.rotate_object_local(Vector3.FORWARD, giro * delta)
	if _t > VUELO_MAX:
		queue_free()


func _clavar(choque: Dictionary, dir: Vector3) -> void:
	esta_clavada = true
	_t = 0.0
	global_position = choque.position - dir * (PUNTA - HUNDE)
	var quien: Object = choque.collider
	if quien.has_method(&"recibir_golpe"):
		if danio > 0.0 or aturde > 0.0 or empuje > 0.0 or not quien is Personaje:     # las cosas (campanas...) con todas
			_golpear(quien, danio, (dir + Vector3.UP * 0.2) * empuje)
	elif quien is RigidBody3D:
		var rb := quien as RigidBody3D
		if autor is Personaje:
			autor.empujar(rb, dir * empuje * minf(rb.mass, 10.0) * 0.5, choque.position - rb.global_position)
		else:
			rb.apply_impulse(dir * empuje * minf(rb.mass, 10.0) * 0.5, choque.position - rb.global_position)
	if quien is Node3D and is_instance_valid(quien):
		reparent(quien as Node3D, true)              # se mueve con lo que tiene clavado
	add_to_group(&"cartas_clavadas")
	var todas := get_tree().get_nodes_in_group(&"cartas_clavadas")
	if todas.size() > MAX_CLAVADAS:
		todas[0].queue_free()
	clavada.emit(choque.position, choque.normal, quien as Node)


# en red solo cuenta la carta de quien la ha lanzado de verdad (Personaje.golpear); las de las copias son de adorno
func _golpear(quien: Object, cuanto: float, hacia: Vector3) -> void:
	if autor is Personaje:
		autor.golpear(quien, cuanto, hacia, aturde)
	else:
		quien.recibir_golpe(cuanto, hacia, autor, aturde)
