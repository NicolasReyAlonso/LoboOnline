class_name Reparto
extends Node
## Reparte los objetos por las casas, al azar y sin repetir sitio ni poner dos iguales en la misma casa: las cartas sueltas
## de la vidente, la vela, las pociones de vitalidad y de veneno, los haces de flechas de Cupido, las cajas de cartuchos y
## de balas del cazador, las azadas y, en partida, los adornos del árbol (Objetivos). Las escobas no: están fuera, en la escena.
##
## Los sitios son los Marker3D del grupo "sitios_objeto" que trae cada casa (metadato "clase": &"mesa" o &"suelo"; las azadas
## solo van en el suelo). Las cartas y la vela no salen en las casas marcadas como difíciles (metadato "dificil"), a las que no
## todos pueden entrar. En la mansión las "casas" son las salas (mapas/mansion/sitios.tscn), y las cantidades, otras
## (mapas/mansion/objetos.tscn). Lo que se recoge no vuelve hasta el día siguiente: al amanecer (CicloDia) se quita lo que quede y se
## reparte todo otra vez, cada cosa en casas distintas de las del día anterior si puede ser; las azadas que estén por ahí
## se mudan (las que lleva alguien, no).
##
## Con "premios" (la mansión), cada una de esas casas difíciles tiene además uno, sorteados en cada reparto: así no se sabe en qué
## escondite está el bueno. La estrella y el racimo solo valen en partida, y no se pone otra estrella mientras alguien lleve la de
## un escondite: en su lugar va una taza de chocolate.
##
## En red lo decide todo el servidor: reparte cuando han cargado todos (PartidaRed) y cada amanecer, y dice a los demás qué
## va dónde (_poner_en, _azada_en, _quitar), con el mismo nombre de nodo en todos para que se pueda usar (Red.usar).

signal repartido
signal cosa_rota(n: Node3D)           ## un lobo ha roto un hallazgo o una azada (en todos los equipos)

@export var pociones := 7              ## de vitalidad (las azules)
@export var venenos := 4              ## pociones de veneno para la bruja (las verdes)
@export var azadas := 3
@export var cartas := 4               ## cartas sueltas para la vidente (una al azar del Mazo cada una)
@export var velas := 1
@export var flechas := 6              ## haces de flechas para Cupido (Cupido.por_hallazgo en cada uno)
@export var cartuchos := 2            ## cajas de cartuchos para el cazador (una recarga de escopeta cada una)
@export var balas := 2                ## cajas de balas para el cazador (una recarga de rifle cada una)
@export var adornos := 5              ## adornos para el árbol de la plaza (solo en partida: Objetivos)
@export var premios: Array[StringName] = []   ## uno en cada casa difícil: &"estrella", &"racimo" o &"chocolate" (Hallazgo)
@export var semilla := 0              ## 0: distinto cada vez

var dias := 0                         ## repartos hechos (el primero y uno por amanecer)
var _azar := RandomNumberGenerator.new()
var _ocupados := {}                   # sitio -> [qué, nodo]
var _hoy := {}                        # (quien reparte) qué -> {casa: true} donde se ha puesto en este reparto
var _ayer := {}                       # lo mismo, del reparto anterior: se evitan esas casas
var _nombres := 0                     # para que cada cosa se llame igual en todos los equipos


func _ready() -> void:
	add_to_group(&"repartos")
	var ciclo := get_parent().get_node_or_null(^"CicloDia")
	if ciclo == null:                 # en la mansión va dentro de "Objetos"
		ciclo = get_parent().get_parent().get_node_or_null(^"CicloDia")
	if ciclo and ciclo.has_signal(&"amanecer"):
		ciclo.amanecer.connect(_al_amanecer)
	if not Red.activa():              # en red, el servidor cuando estén todos
		repartir.call_deferred()


func _al_amanecer() -> void:
	if _manda() and dias > 0:
		repartir()


# en red, solo el servidor decide qué va dónde
func _manda() -> bool:
	return not Red.activa() or multiplayer.is_server()


## Quita lo que quede del reparto anterior y lo pone todo otra vez, al azar (lo hace quien manda: ver _manda).
func repartir() -> void:
	dias += 1
	if semilla != 0:
		_azar.seed = semilla + dias - 1
	else:
		_azar.randomize()
	var quedan := PackedStringArray()
	for n in get_children():
		if n is Hallazgo and not n.is_queued_for_deletion():
			quedan.append(String(n.name))
	if not quedan.is_empty():
		_avisar(&"_quitar", [quedan])
	_ocupados.clear()
	_ayer = _hoy
	_hoy = {}
	_poner_premios()
	for par in [[&"carta", cartas], [&"vela", velas], [&"vitalidad", pociones], [&"flechas", flechas], [&"veneno", venenos],
			[&"cartuchos", cartuchos], [&"balas", balas], [&"adorno", adornos if Red.en_partida else 0]]:
		for k in par[1]:
			_poner(par[0])
	var hay: Array[Azada] = []
	for n in get_children():
		if n is Azada:
			hay.append(n)
	for k in azadas:
		var a: Azada = hay[k] if k < hay.size() else null
		if a and a.estado == Azada.Estado.OCUPADA:
			continue                  # la lleva alguien: se queda con él
		var s := _sitio_para(&"azada")
		if s == null:
			break
		var nombre := String(a.name) if a else ""
		if a == null:
			_nombres += 1
			nombre = "Azada%d" % _nombres
		_apuntar(&"azada", s)
		_avisar(&"_azada_en", [nombre, _en_el_suelo(s), true])
		_ocupados[s] = [&"azada", get_node(NodePath(nombre))]
	repartido.emit()


# lo que ha quedado sin recoger del reparto anterior se va
@rpc("authority", "call_remote", "reliable")
func _quitar(nombres: PackedStringArray) -> void:
	for nombre in nombres:
		var h := get_node_or_null(NodePath(nombre)) as Hallazgo
		if h:
			remove_child(h)
			h.queue_free()
	for s in _ocupados.keys():
		if not is_instance_valid(_ocupados[s][1]) or _ocupados[s][1] is Hallazgo:
			_ocupados.erase(s)


func _apuntar(que: StringName, s: Marker3D) -> void:
	if not _hoy.has(que):
		_hoy[que] = {}
	_hoy[que][s.get_parent()] = true


# lo hace aquí y, en red, en todos los demás
func _avisar(metodo: StringName, args: Array) -> void:
	if Red.activa():
		callv(&"rpc", [metodo] + args)
	callv(metodo, args)


# un premio en cada escondite (las casas difíciles), a sorteo
func _poner_premios() -> void:
	if premios.is_empty():
		return
	var escondites := {}              # casa -> sus sitios
	for s: Marker3D in get_tree().get_nodes_in_group(&"sitios_objeto"):
		if _dificil(s.get_parent()):
			if not escondites.has(s.get_parent()):
				escondites[s.get_parent()] = []
			escondites[s.get_parent()].append(s)
	var casas := escondites.keys()
	var o := Objetivos.de(self) if Red.en_partida else null
	for que in premios:
		if casas.is_empty():
			return
		var casa: Node = casas.pop_at(_azar.randi() % casas.size())
		if (que != &"chocolate" and o == null) or (que == &"estrella" and o.hay_estrella_de_escondite()):
			que = &"chocolate"
		_poner(que, escondites[casa][_azar.randi() % escondites[casa].size()])


func _poner(que: StringName, s: Marker3D = null) -> void:
	if s == null:
		s = _sitio_para(que)
	if s == null:
		return
	_nombres += 1
	_apuntar(que, s)
	_avisar(&"_poner_en", [que, get_path_to(s), "Hallazgo%d" % _nombres])


@rpc("authority", "call_remote", "reliable")
func _poner_en(que: StringName, ruta: NodePath, nombre: String) -> void:
	var s := get_node_or_null(ruta) as Marker3D
	if s == null:
		return
	var h := Hallazgo.new()
	h.name = nombre
	h.tipo = que
	add_child(h)
	h.global_position = s.global_position
	if s.get_parent().has_meta(&"zona"):      # en la mansión solo se dibuja la parte de la casa que se ve (zonas.gd)
		get_tree().call_group(&"zonas", &"apuntar", h, s.get_parent().get_meta(&"zona"))
	h.reset_physics_interpolation()
	h.recogido.connect(_recogido)
	_ocupados[s] = [que, h]


## La azada "nombre" (si no está, la crea) va a "donde": ahora mismo (mudar) o cuando reaparezca.
@rpc("authority", "call_remote", "reliable")
func _azada_en(nombre: String, donde: Transform3D, mudar: bool) -> void:
	var a := get_node_or_null(NodePath(nombre)) as Azada
	if a == null:
		a = (load("res://objetos/azada/azada.tscn") as PackedScene).instantiate() as Azada
		a.name = nombre
		add_child(a)
		a.rota.connect(func(_donde: Vector3) -> void: _mudar(a))
	if mudar:
		a.mudar(donde)
	else:
		a.sitio = donde


## Un sitio libre al azar en el que pueda ir "que": en las casas con menos cosas, sin dos iguales en una casa y, si puede
## ser, no en una en la que ya estuvo el día anterior.
func _sitio_para(que: StringName) -> Marker3D:
	var usadas := {}                  # casa -> cosas que ya tiene
	for s: Node in _ocupados:
		usadas[s.get_parent()] = int(usadas.get(s.get_parent(), 0)) + (100 if _ocupados[s][0] == que else 1)
	for casa: Node in _ayer.get(que, {}):
		usadas[casa] = int(usadas.get(casa, 0)) + 50
	var mejores: Array[Marker3D] = []
	var menos := 100
	for s: Marker3D in get_tree().get_nodes_in_group(&"sitios_objeto"):
		var casa := s.get_parent()
		if _ocupados.has(s) or (que == &"azada" and s.get_meta(&"clase", &"mesa") != &"suelo"):
			continue
		if que in [&"carta", &"vela"] and _dificil(casa):
			continue
		var n := int(usadas.get(casa, 0))
		if n < menos:                 # primero las casas que tengan menos cosas
			menos = n
			mejores.clear()
		if n == menos and n < 100:
			mejores.append(s)
	return mejores[_azar.randi() % mejores.size()] if not mejores.is_empty() else null


func _dificil(casa: Node) -> bool:
	return casa.get_meta(&"dificil", false) or (casa.owner and casa.owner.get_meta(&"dificil", false))


func _en_el_suelo(s: Marker3D) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _azar.randf() * TAU), s.global_position)


func _mudar(a: Azada) -> void:
	if not _manda():
		return
	for s in _ocupados.keys():
		if _ocupados[s][1] == a:
			_ocupados.erase(s)
	var s := _sitio_para(&"azada")
	if s:
		_avisar(&"_azada_en", [String(a.name), _en_el_suelo(s), false])
		_ocupados[s] = [&"azada", a]


## (quien manda) Un lobo ha roto "n" (un hallazgo o una azada que esté por ahí): se rompe en todos y no vuelve hasta el
## reparto del día siguiente.
func romper_cosa(n: Node3D) -> void:
	if _manda() and n.get_parent() == self and not n.is_queued_for_deletion():
		_avisar(&"_rota", [String(n.name)])


@rpc("authority", "call_remote", "reliable")
func _rota(nombre: String) -> void:
	var n := get_node_or_null(NodePath(nombre))
	if n == null:
		return
	for s in _ocupados.keys():
		if _ocupados[s][1] == n:
			_ocupados.erase(s)
	if n is Hallazgo:
		n.estallar()
		remove_child(n)
		n.queue_free()
	elif n is Azada and n.estado == Azada.Estado.LIBRE:
		n.romper(n.global_position, true)
	cosa_rota.emit(n)


# lo recogido ya no está: vuelve con el reparto del día siguiente
func _recogido(h: Hallazgo, _quien: Personaje) -> void:
	for s in _ocupados.keys():
		if _ocupados[s][1] == h:
			_ocupados.erase(s)
