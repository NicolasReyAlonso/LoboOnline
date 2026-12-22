extends Node3D
## Solo se dibujan las partes de la casa que se ven desde donde está la cámara: con todo a la vez, un móvil no puede.
## La casa va en celdas, y cada una trae un bit por hijo de este nodo (en su orden), calculado de antemano
## (lobo-characters/mapa/mansion/visibles.py). Lo del grupo "por_zonas" (las camas) se enseña con la parte que dice su "zona".

@export var origen := Vector3.ZERO
@export var celda := Vector3.ONE
@export var cuantas := Vector3i.ONE
@export var bits: PackedInt64Array
## Los de toda la casa. No se usan aquí: están para que la escena los cargue antes que ningún modelo (lo explica a_godot.py).
@export var materiales: Array

var _antes := -2                                      # la última celda (-1: fuera de la casa, donde se ve todo)
var _sueltos: Array[Node]


func _ready() -> void:
	process_priority = 1000                            # después de que se haya movido la cámara
	_sueltos = get_tree().get_nodes_in_group("por_zonas")


func _process(_delta: float) -> void:
	var camara := get_viewport().get_camera_3d()
	if camara == null:
		return
	var c := Vector3i(((camara.global_position - origen) / celda).floor())
	var i := c.x + cuantas.x * (c.z + cuantas.z * c.y)
	if c.clamp(Vector3i.ZERO, cuantas - Vector3i.ONE) != c:
		i = -1
	if i == _antes:
		return
	_antes = i
	var ve := bits[i] if i >= 0 else -1
	for k in get_child_count():
		get_child(k).visible = ve >> k & 1
	for n in _sueltos:
		n.visible = ve >> int(n.get_meta("zona")) & 1
