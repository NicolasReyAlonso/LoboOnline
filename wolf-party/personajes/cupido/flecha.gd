extends Node3D
## La flecha de Cupido en vuelo: va recta (cae un poco) y en cada paso de física mira con un rayo si la punta ha dado con
## algo. Al dar se queda clavada (en el personaje, si es uno, y se mueve con él) unos segundos. Dice a quién ha
## dado (señal clavada) y Cupido decide: el daño y a quién enamora. El modelo mira a -Z con el origen en la cola.

signal clavada(quien: Node3D, punto: Vector3)     ## quien: lo que ha tocado (null si se ha perdido a lo lejos)

const CAIDA := 3.0                    ## m/s² que cae (menos que la gravedad: vuelo tenso)
const QUEDA_S := 4.0                  ## s que se queda clavada
const ENTRA := 0.12                   ## m de punta que se mete

var velocidad := Vector3.ZERO
var autor: CollisionObject3D          ## no choca con él
var alcance := 60.0
var largo := 0.566

var _recorrido := 0.0
var _clavada_t := -1.0


## Echarla a volar desde "cola" (con el nodo ya en el árbol).
func preparar(modelo: PackedScene, de: CollisionObject3D, cola: Vector3, vel: Vector3) -> void:
	var m := modelo.instantiate() as Node3D
	Toon.vestir(m)
	add_child(m)
	autor = de
	velocidad = vel
	top_level = true
	_orientar(cola)
	reset_physics_interpolation()


func _orientar(cola: Vector3) -> void:
	var d := velocidad.normalized()
	global_transform = Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.97 else Vector3.FORWARD), cola)


func _physics_process(delta: float) -> void:
	if _clavada_t >= 0.0:
		_clavada_t += delta
		if _clavada_t >= QUEDA_S:
			queue_free()
		return
	velocidad.y -= CAIDA * delta
	var d := velocidad.normalized()
	var punta := global_position + d * largo
	var paso := velocidad * delta
	var rayo := PhysicsRayQueryParameters3D.create(punta, punta + paso, 1, [autor.get_rid()] if is_instance_valid(autor) else [])
	var choque := get_world_3d().direct_space_state.intersect_ray(rayo)
	if not choque.is_empty():
		_orientar(choque.position - d * (largo - ENTRA))
		_clavar(choque.collider as Node3D, choque.position)
		return
	_orientar(global_position + paso)
	_recorrido += paso.length()
	if _recorrido > alcance:
		clavada.emit(null, global_position)
		queue_free()


func _clavar(quien: Node3D, punto: Vector3) -> void:
	_clavada_t = 0.0
	if quien is CharacterBody3D or quien is RigidBody3D:
		var donde := global_transform  # se va con él
		top_level = false
		reparent(quien, false)
		global_transform = donde
	reset_physics_interpolation()
	clavada.emit(quien, punto)
