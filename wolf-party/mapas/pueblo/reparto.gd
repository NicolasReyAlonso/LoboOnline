class_name Reparto
extends Node
## Reparte los objetos por las casas, al azar y sin repetir sitio ni poner dos iguales en la misma casa: la bola de cristal,
## la vela, las pociones de vitalidad, los pares de flechas de Cupido y las azadas. Las escobas no: están fuera, en la escena.
##
## Los sitios son los Marker3D del grupo "sitios_objeto" que trae cada casa (metadato "clase": &"mesa" o &"suelo"; las azadas
## solo van en el suelo). La bola y la vela no salen en las casas marcadas como difíciles (metadato "dificil"), a las que no
## todos pueden entrar. Lo que se recoge vuelve a salir en otro sitio: la poción y las flechas, al rato; la bola y la vela, si quien las
## lleva se va de la partida.

signal repartido

@export var pociones := 7
@export var azadas := 3
@export var bolas := 1
@export var velas := 1
@export var flechas := 6              ## pares de flechas para Cupido
@export var pocion_vuelve_en := 60.0  ## s después de recogerla (también las flechas)
@export var semilla := 0              ## 0: distinto cada vez

var _azar := RandomNumberGenerator.new()
var _ocupados := {}                   # sitio -> [qué, nodo]
var _vuelta := 0


func _ready() -> void:
	repartir.call_deferred()


func repartir() -> void:
	_vuelta += 1
	if semilla != 0:
		_azar.seed = semilla
	else:
		_azar.randomize()
	var libres: Array[Azada] = []
	for s in _ocupados:
		var n: Node = _ocupados[s][1]
		if not is_instance_valid(n):
			continue
		if n is Azada:
			libres.append(n)
		else:
			n.queue_free()
	_ocupados.clear()
	for par in [[&"bola", bolas], [&"vela", velas], [&"vitalidad", pociones], [&"flechas", flechas]]:
		for k in par[1]:
			_poner(par[0])
	for k in azadas:
		var a: Azada = libres.pop_back() if not libres.is_empty() else null
		var s := _sitio_para(&"azada")
		if s == null:
			break
		if a == null:
			a = (load("res://objetos/azada/azada.tscn") as PackedScene).instantiate() as Azada
			add_child(a)
			a.rota.connect(func(_donde: Vector3) -> void: _mudar(a))
		a.mudar(_en_el_suelo(s))
		_ocupados[s] = [&"azada", a]
	repartido.emit()


func _poner(que: StringName) -> void:
	var s := _sitio_para(que)
	if s == null:
		return
	var h := Hallazgo.new()
	h.tipo = que
	add_child(h)
	h.global_position = s.global_position
	h.reset_physics_interpolation()
	h.recogido.connect(_recogido)
	_ocupados[s] = [que, h]


## Un sitio libre al azar en el que pueda ir "que".
func _sitio_para(que: StringName) -> Marker3D:
	var usadas := {}                  # casa -> cosas que ya tiene
	for s: Node in _ocupados:
		usadas[s.get_parent()] = int(usadas.get(s.get_parent(), 0)) + (100 if _ocupados[s][0] == que else 1)
	var mejores: Array[Marker3D] = []
	var menos := 100
	for s: Marker3D in get_tree().get_nodes_in_group(&"sitios_objeto"):
		var casa := s.get_parent()
		if _ocupados.has(s) or (que == &"azada" and s.get_meta(&"clase", &"mesa") != &"suelo"):
			continue
		if que in [&"bola", &"vela"] and casa.owner and casa.owner.get_meta(&"dificil", false):
			continue
		var n := int(usadas.get(casa, 0))
		if n < menos:                 # primero las casas que tengan menos cosas
			menos = n
			mejores.clear()
		if n == menos and n < 100:
			mejores.append(s)
	return mejores[_azar.randi() % mejores.size()] if not mejores.is_empty() else null


func _en_el_suelo(s: Marker3D) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _azar.randf() * TAU), s.global_position)


func _mudar(a: Azada) -> void:
	for s in _ocupados.keys():
		if _ocupados[s][1] == a:
			_ocupados.erase(s)
	var s := _sitio_para(&"azada")
	if s:
		a.sitio = _en_el_suelo(s)
		_ocupados[s] = [&"azada", a]


func _recogido(h: Hallazgo, quien: Personaje) -> void:
	for s in _ocupados.keys():
		if _ocupados[s][1] == h:
			_ocupados.erase(s)
	var que := h.tipo
	var vuelta := _vuelta
	var otra_vez := func() -> void:
		if vuelta == _vuelta and is_inside_tree():
			_poner(que)
	if que in [&"vitalidad", &"flechas"]:
		get_tree().create_timer(pocion_vuelve_en, false).timeout.connect(otra_vez)
	else:
		quien.tree_exited.connect(func() -> void: otra_vez.call_deferred(), CONNECT_ONE_SHOT)
