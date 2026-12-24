extends Node3D
## Solo se dibujan las partes de la casa que se ven desde donde está la cámara: con todo a la vez, un móvil no puede.
## La casa va en celdas, y cada una trae un bit por hijo de este nodo (en su orden), calculado de antemano
## (lobo-characters/mapa/mansion/visibles.py). Lo del grupo "por_zonas" (las camas y lo que pone Reparto)
## se enseña con la parte que dice su "zona"; lo de "por_varias_zonas" (las puertas), con cualquiera de las suyas.

@export var origen := Vector3.ZERO
@export var celda := Vector3.ONE
@export var cuantas := Vector3i.ONE
@export var bits: PackedInt64Array
## Los de toda la casa. No se usan aquí: están para que la escena los cargue antes que ningún modelo (lo explica a_godot.py).
@export var materiales: Array

const OBJETOS_HASTA := 20.0                            ## m desde la cámara a los que se dibujan los objetos al azar

var _antes := -2                                      # la última celda (-1: fuera de la casa, donde se ve todo)


func _ready() -> void:
	process_priority = 1000                            # después de que se haya movido la cámara
	add_to_group(&"zonas")


## "n" acaba de aparecer en la parte "parte" de la casa ("08", "A1"...): se dibuja solo cuando se vea esa parte, y de cerca.
func apuntar(n: Node3D, parte: String) -> void:
	var z := get_node_or_null("z_" + parte)
	if z:
		n.set_meta("zona", z.get_index())
		n.add_to_group("por_zonas")
		n.visible = z.visible
		for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
			g.visibility_range_end = OBJETOS_HASTA


## "n" está entre varias partes de la casa (una puerta, entre dos): se dibuja cuando se vea cualquiera de ellas.
func apuntar_a_varias(n: Node3D, partes: PackedStringArray) -> void:
	var suyas := 0
	for parte in partes:
		var z := get_node_or_null("z_" + parte)
		if z:
			suyas |= 1 << z.get_index()
	n.set_meta("zonas", suyas)
	n.add_to_group("por_varias_zonas")
	n.visible = _antes < 0 or bits[_antes] & suyas != 0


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
	for n in get_tree().get_nodes_in_group("por_zonas"):
		n.visible = ve >> int(n.get_meta("zona")) & 1
	for n in get_tree().get_nodes_in_group("por_varias_zonas"):
		n.visible = ve & int(n.get_meta("zonas")) != 0
