# Lo que necesita la mansión para jugar una partida en ella: las entradas por las que se aparece, la hora, los objetivos (la
# campana, la estrella y el árbol) y la malla por la que andan los bots.
#   godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_partida_mansion.tscn -- [buscar | solo=entradas,hora,objetivos,bots]
# "buscar" dice, por salas, los mejores sitios para una entrada (las de ahora, en mapas/mansion/objetos.tscn, nodo Entradas).
extends "res://pruebas/automaticas/prueba_mansion.gd"

const RADIO_MAX := 0.5               ## el del más ancho (el lobo)
const ALTO_MAX := 2.0

var salas := [["01", -1, -1, -5], ["02", -1, 1, -5], ["05", 1, 1, -5], ["06", 1, -1, -5], ["07", -1, -1, 0], ["08", -1, 1, 0],
	["09", 1, 1, 0], ["10", 1, -1, 0], ["21", -1, -1, 5], ["12", -1, 1, 5], ["13", 1, 1, 5], ["14", 1, -1, 5], ["15", -1, -1, 10],
	["16", -1, 1, 10], ["17", 1, 1, 10], ["18", 1, -1, 10], ["20", 1, 1, 15]]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var solo := PackedStringArray(["entradas", "hora", "objetivos", "bots"])
	for a in args:
		if a.begins_with("solo="):
			solo = a.substr(5).split(",")
	juego = (load("res://mapas/mansion/mansion.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(0.5)
	if "buscar" in args:
		_buscar_entradas()
	else:
		if "entradas" in solo:
			_entradas()
		if "hora" in solo:
			await _hora()
		if "objetivos" in solo:
			await _objetivos()
		if "bots" in solo:
			await _bots()
	print("FALLOS %d (%d s)" % [fallos, Time.get_ticks_msec() / 1000])
	get_tree().quit()


# ¿cabe de pie el más ancho con los pies en "p", con el suelo debajo?
func _cabe(p: Vector3) -> bool:
	var e := juego.get_world_3d().direct_space_state
	var suelo := e.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 0.3, 1))
	if suelo.is_empty() or absf(suelo.position.y - p.y) > 0.12:
		return false
	var c := CapsuleShape3D.new()
	c.radius = RADIO_MAX
	c.height = ALTO_MAX
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = c
	q.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * (ALTO_MAX / 2.0 + 0.04))
	q.collision_mask = 1
	return e.intersect_shape(q, 1).is_empty()


# lo que hay libre desde "p" hacia "d" (m), a la altura de la cámara
func _libre(p: Vector3, d: Vector3, hasta: float) -> float:
	var a := p + Vector3.UP * 1.7
	var r := juego.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + d * hasta, 1))
	return a.distance_to(r.position) if r else hasta


func _huecos(t: Transform3D) -> Array:
	var r := []
	for i in PartidaRed.EN_CADA:
		r.append(t * Vector3([0.0, -1.0, 1.0][i % 3] * PartidaRed.JUNTOS.x, 0.0, (i / 3) * PartidaRed.JUNTOS.y))
	return r


func _buscar_entradas() -> void:
	for s: Array in salas:
		var mejores := []
		for iu in 11:
			for iv in 12:
				for g in 4:
					var o := Vector3(s[1] * (12.5 + iu), s[3], s[2] * (0.5 + iv))
					var t := Transform3D(Basis(Vector3.UP, g * PI / 2.0), o)
					if not _huecos(t).all(_cabe):
						continue
					var detras := _libre(o, t.basis.z, 4.0)
					var delante := _libre(o, -t.basis.z, 8.0)
					mejores.append([detras * 1.5 + delante, o, g * 90, snappedf(detras, 0.1), snappedf(delante, 0.1)])
		mejores.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		print("SALA %s: %d · %s" % [s[0], mejores.size(), mejores.slice(0, 3).map(func(m: Array) -> Array: return m.slice(1))])


func _entradas() -> void:
	var hay: Array[Transform3D] = juego.entradas()
	comprobar("hay entradas de sobra para 20", hay.size() * PartidaRed.EN_CADA >= 20, hay.size())
	comprobar("la primera es la puerta de la casa", hay[0].origin.distance_to(juego.inicio.global_position) < 0.5, hay[0].origin)
	for k in hay.size():
		var huecos := _huecos(hay[k])
		comprobar("en la entrada %d cabe cada uno en su hueco" % k, huecos.all(_cabe), huecos.map(_cabe))
		comprobar("y la cámara, detrás", _libre(hay[k].origin, hay[k].basis.z, 4.0) > 1.6, _libre(hay[k].origin, hay[k].basis.z, 4.0))


# el día y la noche: cambian la luz, y al amanecer se reparte todo otra vez
func _hora() -> void:
	var ciclo := juego.get_node_or_null(^"CicloDia") as CicloDia
	comprobar("tiene día y noche donde lo buscan las reglas", ciclo != null)
	if ciclo == null:
		return
	ciclo.avanza = false
	var luz := juego.get_node(^"Luces").get_child(0) as OmniLight3D
	ciclo.hora = 12.0
	await seg(0.1)
	var de_dia := luz.light_energy
	ciclo.hora = 1.0
	await seg(0.1)
	comprobar("de noche las lámparas alumbran menos", luz.light_energy < de_dia, [de_dia, luz.light_energy])
	comprobar("y salen las estrellas", ciclo.find_children("Estrellas", "MeshInstance3D", true, false)[0].visible)
	var reparto: Reparto = juego.reparto
	var dias := reparto.dias
	ciclo.saltar_a(CicloDia.AMANECE)
	await seg(0.1)
	comprobar("al amanecer se reparte otra vez", reparto.dias == dias + 1, [dias, reparto.dias])
	ciclo.hora = 12.0


func _objetivos() -> void:
	var o := Objetivos.new()
	juego.add_child(o)
	await seg(0.3)
	comprobar("hay estrella, en el observatorio", o.estrella.disponible and o.estrella.global_position.distance_to(Vector3(17, 17.4, 10.8)) < 0.3,
		o.estrella.global_position)
	comprobar("hay árbol, en medio del atrio", o.arbol != null and Vector2(o.arbol.global_position.x, o.arbol.global_position.z).length() < 0.1)
	for f: FichaPersonaje in juego.fichas:
		if f.resource_path.get_base_dir().get_file() == "elfo":
			juego.jugar(f)
	var elfo: Personaje = juego.personaje
	await seg(0.4)
	var cerca := []
	for sitio: Vector3 in [Vector3(0.0, 0.1, 6.6), Vector3(-6.0, 0.1, 0.0), Vector3(0.0, 0.1, -6.0), Vector3(6.0, 0.1, 0.0)]:
		elfo.global_position = sitio
		o.con_adorno.clear()
		o.coger_adorno(elfo, Color.RED)
		await seg(0.2)
		cerca.append(o.arbol.usable(elfo) and not Interactuable._tapado(elfo, o.arbol, elfo.global_position + Vector3.UP * 1.1)
			and Vector2(sitio.x, sitio.z).length() <= o.arbol.cerca + 0.7)
	comprobar("se cuelga desde los cuatro lados del árbol", not false in cerca, cerca)
	for i in o.meta:
		if not o.con_adorno.has(elfo):
			o.coger_adorno(elfo, Color.RED)
		o.colgar(elfo)
	await seg(0.7)
	var chocan := 0
	for b in o._bolas_arbol:
		var q := PhysicsShapeQueryParameters3D.new()
		var bola := SphereShape3D.new()
		bola.radius = 0.35
		q.shape = bola
		q.transform.origin = b.global_position
		for r in juego.get_world_3d().direct_space_state.intersect_shape(q):
			if String(r.collider.name).begins_with("Espiral"):
				chocan += 1
				break
	comprobar("los adornos colgados no se meten en la espiral", o._bolas_arbol.size() == o.meta and chocan == 0, [o._bolas_arbol.size(), chocan])
	elfo.global_position = o.estrella.global_position + Vector3.UP * 0.05
	elfo.velocity = Vector3.ZERO
	await seg(0.4)
	var pecho := elfo.global_position + Vector3.UP * 1.1
	var apunta := Interactuable.apuntado_por(elfo)
	comprobar("la estrella se coge estando a su lado", apunta == o.estrella, [apunta, elfo.global_position,
		juego.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pecho, o.estrella.punto_de_uso(), 1, [elfo.get_rid()]))])
	var campanas := get_tree().get_nodes_in_group(&"campanas_torre")
	comprobar("hay una campana", campanas.size() == 1, campanas.size())
	var campana := campanas[0] as CampanaTorre
	elfo.global_position = campana.global_position + Vector3(0.0, -1.28, 0.9)
	elfo.velocity = Vector3.ZERO
	await seg(0.5)
	var bajo: float = campana.global_position.y - elfo.global_position.y
	comprobar("con sitio debajo para darle", elfo.is_on_floor() and bajo > 1.0 and bajo < 1.5, bajo)
	comprobar("la azada la alcanza y no estorba al cuerpo", campana.collision_layer == 0
		and elfo.golpeables_cerca(elfo.global_position, 2.5).any(func(par: Array) -> bool: return par[0] == campana))
	campana.recibir_golpe(10.0, Vector3.ZERO, elfo)
	await seg(0.3)
	comprobar("y suena y se balancea", campana.toques == 1 and absf(campana.cuerpo.rotation.x) > 0.02, campana.cuerpo.rotation.x)
	o.queue_free()


# por la malla de los bots se llega a todas las salas, a las camas y a las entradas
func _bots() -> void:
	var nav := NavBots.new()
	juego.add_child(nav)
	var t := Time.get_ticks_msec()
	if not nav.lista:
		await nav.hecha
	print("malla de los bots: %d ms, %d polígonos" % [Time.get_ticks_msec() - t, nav.navigation_mesh.get_polygon_count()])
	var desde: Vector3 = juego.inicio.global_position
	var no := []
	var a := {}
	for s: Array in salas:
		a["sala " + s[0]] = nav.cerca_de(Vector3(s[1] * 14.2, s[3], s[2] * 6.0))
	for e in juego.entradas():
		a["entrada %s" % e.origin] = e.origin
	for c: Cama in get_tree().get_nodes_in_group(&"camas"):
		a["cama %s" % juego.get_path_to(c)] = preload("res://red/bot.gd").al_lado_de_la_cama(c, nav, desde)
	for cual: String in a:
		var r := nav.camino(desde, a[cual])
		if r[r.size() - 1].distance_to(a[cual]) > (0.5 if cual.begins_with("cama") else 1.0):
			no.append(cual)
	comprobar("los bots llegan a las %d salas, entradas y camas" % a.size(), no.is_empty(), no)
	nav.queue_free()
