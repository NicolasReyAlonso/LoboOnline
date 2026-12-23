class_name PartidaRed
extends Node
## La partida en red dentro del mapa: la pone el mapa (entorno_lobo.gd) al cargarse si Red.en_partida.
##
## Cuando todos han cargado el mapa, el servidor crea a cada jugador con su personaje (MultiplayerSpawner: aparece igual
## en todos los equipos, como hijo de "Jugadores" y con el id de su jugador por nombre). Cada personaje es de su jugador
## (set_multiplayer_authority) y lleva un MultiplayerSynchronizer con lo que sus copias tienen que saber (ver la parte
## «red» de Personaje). Al propio lo sigue la cámara; a los demás se les pone una CamaraRemota y su nombre encima.
## Se empieza por las entradas del mapa, repartidos al azar y lo más igual que se pueda (_repartir_entradas): las que diga su
## entradas() (la mansión) o, si no la tiene, cuatro calles en cruz (el pueblo).
## Si alguien se va, su personaje desaparece en todos. Se espera a que carguen todos ESPERA_MAX s como mucho: a quien
## no haya cargado entonces se le saca de la partida con un aviso (_echar_tarde).
##
## Lo del mapa lo decide el servidor: reparte los objetos de las casas cuando están todos (Reparto), los usos pasan por él
## (Red.usar) y las cajas que se empujan (grupo "empujable") solo se mueven en el suyo: en los demás están congeladas y
## siguen lo que él les manda (_cajas_red).
##
## Las reglas (daño, muertes, disfraces y delatarse) van en ReglasPartida, hija de esta.

const INTERVALO := 1.0 / 30.0         ## s entre envíos de lo que cambia sin parar
const INTERVALO_INTERNET := 1.0 / 15.0  ## y por internet (todo pasa por el repetidor: menos tráfico; las copias interpolan)
const ESPERA_MAX := 60.0              ## s esperando a que carguen todos; luego se empieza con los que hayan cargado
const ECHAR_S := 3.0                  ## s que se le da al que llega tarde para que lea el aviso y se vaya solo
const SEPARACION := 2.0               ## m entre jugadores al aparecer
const CALLES := 4                     ## por las que se entra al pueblo: sur (la del inicio), este, norte y oeste
const JUNTOS := Vector2(1.1, 1.3)     ## m entre jugadores (de lado, hacia atrás) en las entradas propias de un mapa: son bajo techo
const EN_CADA := 6                    ## los que caben en cada una de esas, en filas de tres
const CAJAS_CADA := 3                 ## pasos de física entre envíos de las cajas que se mueven

var entorno: Node3D                   ## el mapa (entorno_lobo.gd)
var jugadores := Node3D.new()         ## donde aparecen los personajes
var reglas := ReglasPartida.new()

var _entradas: Array[Transform3D] = []   # las propias del mapa (vacío: las calles)
var _aparecedor := MultiplayerSpawner.new()
var _listos := {}
var _empezada := false
var _cajas: Array[RigidBody3D] = []
var _enviado := {}                    # en el servidor: índice de caja -> Transform3D mandado
var _metas := {}                      # en los demás: índice de caja -> Transform3D al que ir
var _pasos := 0


func _init() -> void:
	name = "PartidaRed"
	jugadores.name = "Jugadores"
	_aparecedor.name = "Aparecedor"


func _ready() -> void:
	reglas.partida = self
	if entorno.has_method(&"entradas"):
		_entradas = entorno.entradas()
	add_child(reglas)
	add_child(jugadores)
	add_child(_aparecedor)
	_aparecedor.spawn_path = _aparecedor.get_path_to(jugadores)
	_aparecedor.spawn_function = _crear
	Red.jugador_fuera.connect(_quitar)
	_preparar_cajas()
	if Red.opciones.has("wp-prueba"):
		var prueba: Node = load("res://pruebas/automaticas/prueba_red.gd").new()
		prueba.name = "PruebaRed"
		add_child(prueba)
	if multiplayer.is_server():
		Red.mapa_cargado.connect(_listo_de)
		for id: int in Red.cargados:              # los que han cargado el mapa antes que este equipo
			_listos[id] = true
		_listo_de(1)
		get_tree().create_timer(float(Red.opciones.get("wp-espera", ESPERA_MAX))).timeout.connect(_aparecer_todos)
	else:
		if Red.opciones.has("wp-tarde"):          # prueba: como si tardara en cargar el mapa
			await get_tree().create_timer(float(Red.opciones["wp-tarde"])).timeout
		Red.mapa_listo()


## El personaje de un jugador (null si no está o aún no ha aparecido).
func personaje_de(id: int) -> Personaje:
	return jugadores.get_node_or_null(str(id)) as Personaje


## Los personajes de todos (en "Jugadores" también va lo que sueltan: cartas, flechas, pociones...).
func personajes() -> Array[Personaje]:
	var r: Array[Personaje] = []
	for n in jugadores.get_children():
		if n is Personaje and not n.is_queued_for_deletion():
			r.append(n)
	return r


func _listo_de(id: int) -> void:
	if _listos.has(id):
		return
	if _empezada:
		_echar_tarde(id)              # ha cargado cuando ya se había empezado sin él
		return
	_listos[id] = true
	var conectados := Array(multiplayer.get_peers()) + [1]
	for peer in Red.reparto:
		if peer in conectados and not _listos.has(peer):
			return                    # aún hay alguien cargando el mapa
	_aparecer_todos()


func _aparecer_todos() -> void:
	if _empezada or not multiplayer.is_server():
		return
	_empezada = true
	var conectados := Array(multiplayer.get_peers()) + [1]
	for peer in conectados:
		if not _listos.has(peer):
			_echar_tarde(peer)
	var ids := Red.ordenados(Red.reparto.keys()).filter(func(id: int) -> bool:
		return Red.es_bot(id) or (id in conectados and _listos.has(id)))
	var sitios := _repartir_entradas(ids)
	for id: int in ids:
		var d: Dictionary = Red.reparto[id].duplicate()
		d.peer = id
		var t: Transform3D = sitios[id]
		d.sitio = Transform3D(Basis.IDENTITY, t.origin)          # el cuerpo no se gira nunca: mira el modelo
		d.giro = t.basis.get_euler().y + PI                      # al pueblo
		_aparecedor.spawn(d)
	reglas.objetivos.empezar()
	for r in get_tree().get_nodes_in_group(&"repartos"):
		r.repartir()


# (servidor) uno que no había cargado el mapa al empezar: lo que se ha creado no le ha llegado bien, así que se le saca
# de la partida con un aviso (vuelve a la sala) y, si no se va solo, se le desconecta
func _echar_tarde(peer: int) -> void:
	Red._rechazado.rpc_id(peer, "Has tardado demasiado en cargar el mapa y la partida ha empezado sin ti.")
	get_tree().create_timer(ECHAR_S).timeout.connect(func() -> void:
		if multiplayer.multiplayer_peer and peer in multiplayer.get_peers():
			multiplayer.multiplayer_peer.disconnect_peer(peer))


# (servidor) por dónde empieza cada uno: id -> Transform3D (como entrada()). Al azar, pero sin que ninguna entrada tenga
# más de uno que otra. Con --wp-entrada=K (pruebas), todos por esa
func _repartir_entradas(ids: Array) -> Dictionary:
	var hay := cuantas_entradas()
	var cuales := range(hay)
	cuales.shuffle()
	var orden := ids.duplicate()
	orden.shuffle()
	var r := {}
	for i in orden.size():
		if Red.opciones.has("wp-entrada"):
			r[orden[i]] = entrada(int(Red.opciones["wp-entrada"]), orden[i])
		else:
			r[orden[i]] = _por_entrada(cuales[i % hay], i / hay)
	return r


# en filas de tres detrás del inicio, mirando al pueblo (-Z): el primero en medio de la calle y los otros dos a sus lados.
# Más anchas no: en algunas entradas la cámara de los de fuera se queda metida en los árboles
func _sitio(i: int) -> Transform3D:
	var inicio: Transform3D = entorno.inicio.global_transform
	var donde := Vector3([0.0, -1.0, 1.0][i % 3] * SEPARACION, 0.3, (i / 3) * SEPARACION * 1.1)
	return Transform3D(Basis.IDENTITY, inicio * donde)


## Por cuántos sitios se entra a este mapa.
func cuantas_entradas() -> int:
	return CALLES if _entradas.is_empty() else _entradas.size()


## Dónde reaparece el jugador "peer" por la entrada "k" (0 a cuantas_entradas() - 1; la 0 es la del inicio). Mira hacia dentro,
## como al empezar.
func entrada(k: int, peer: int) -> Transform3D:
	var i := maxi(Red.ordenados(Red.reparto.keys()).find(peer), 0)
	return _por_entrada(k, i)


# las cuatro calles del pueblo salen de la plaza en cruz, así que son el inicio girado alrededor del centro del mapa
func _por_entrada(k: int, i: int) -> Transform3D:
	if not _entradas.is_empty():
		var j := i % EN_CADA
		return _entradas[k % _entradas.size()] * Transform3D(Basis.IDENTITY,
			Vector3([0.0, -1.0, 1.0][j % 3] * JUNTOS.x, 0.1, (j / 3) * JUNTOS.y))
	return Transform3D(Basis(Vector3.UP, k * TAU / CALLES), Vector3.ZERO) * _sitio(i)


# lo llama el MultiplayerSpawner en todos los equipos con lo que ha mandado el servidor
func _crear(d: Dictionary) -> Node:
	var f := Red.ficha(d.personaje)
	var p := f.escena.instantiate() as Personaje
	p.name = str(d.peer)
	p.ficha = f
	p.skin = StringName(d.skin)
	p.transform = d.sitio
	p.controlable = false
	p.add_child(_sincronizador(p))
	p.set_multiplayer_authority(1 if Red.es_bot(d.peer) else d.peer)   # a los bots los lleva el servidor
	p.ready.connect(_al_aparecer.bind(p, d), CONNECT_ONE_SHOT)
	return p


func _sincronizador(p: Personaje) -> MultiplayerSynchronizer:
	var s := MultiplayerSynchronizer.new()
	s.name = "Sincronizador"
	s.root_path = ^".."
	var cada := INTERVALO_INTERNET if Red.por_internet else INTERVALO
	s.replication_interval = cada
	s.delta_interval = cada
	var c := SceneReplicationConfig.new()
	for prop: StringName in Personaje.PROPIEDADES_RED + p.propiedades_red():
		_propiedad(c, prop, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	for prop: StringName in Personaje.PROPIEDADES_RED_CAMBIOS:
		_propiedad(c, prop, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	s.replication_config = c
	s.synchronized.connect(p.al_sincronizar)
	return s


func _propiedad(c: SceneReplicationConfig, prop: StringName, modo: SceneReplicationConfig.ReplicationMode) -> void:
	var ruta := NodePath(".:" + prop)
	c.add_property(ruta)
	c.property_set_spawn(ruta, false)
	c.property_set_replication_mode(ruta, modo)


func _al_aparecer(p: Personaje, d: Dictionary) -> void:
	p.modelo.rotation.y = d.giro      # mirando al pueblo
	p._red_modelo = p.modelo.transform
	if Red.es_bot(d.peer):
		var c := CamaraRemota.new()
		p.camara = c
		p.add_child(c)
		_poner_nombre(p, d.nick, d.color)
		if multiplayer.is_server():
			var b := Bot.new()
			b.partida = self
			b.nav = _nav_bots()
			p.add_child(b)
	elif p.is_multiplayer_authority():
		entorno.jugar_en_red(p)
		PantallaCarga.listo()
	else:
		var c := CamaraRemota.new()
		p.camara = c
		p.add_child(c)
		_poner_nombre(p, d.nick, d.color)
	reglas.nuevo(p)


# (servidor) la malla por la que andan los bots: se hace la primera vez que hace falta
func _nav_bots() -> NavBots:
	var n := get_parent().get_node_or_null(^"NavBots") as NavBots
	if n == null:
		n = NavBots.new()
		get_parent().add_child(n)
	return n


func _poner_nombre(p: Personaje, nick: String, color: Color) -> void:
	var l := Label3D.new()
	l.name = "Nombre"
	l.text = nick
	l.modulate = color
	l.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	l.font_size = 44
	l.outline_size = 12
	l.pixel_size = 0.0045
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.double_sided = true
	l.visibility_range_end = 45.0
	l.position.y = alto(p) + 0.4
	p.add_child(l)


## Lo que mide "p" de pie (lo alto de su cápsula).
static func alto(p: Personaje) -> float:
	for f: CollisionShape3D in p.find_children("*", "CollisionShape3D", false, false):
		var cap := f.shape as CapsuleShape3D
		if cap:
			return f.position.y + cap.height / 2.0
	return 1.8


# --- cajas que se empujan -------------------------------------------------------------------------------------------

# las mismas, en el mismo orden, en todos los equipos; fuera del servidor no se mueven solas
func _preparar_cajas() -> void:
	for n in get_tree().get_nodes_in_group(&"empujable"):
		if n is RigidBody3D and not n.is_queued_for_deletion() and entorno.is_ancestor_of(n):
			_cajas.append(n)
	_cajas.sort_custom(func(a: Node, b: Node) -> bool: return String(a.get_path()) < String(b.get_path()))
	if not multiplayer.is_server():
		for c in _cajas:
			c.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			c.freeze = true


func _physics_process(delta: float) -> void:
	if not _empezada and multiplayer.is_server():
		return
	if not multiplayer.is_server():
		var suave := 1.0 - exp(-15.0 * delta)
		for i: int in _metas:
			var c := _cajas[i]
			if is_instance_valid(c):
				c.global_transform = c.global_transform.interpolate_with(_metas[i], suave)
		return
	_pasos += 1
	if _pasos % CAJAS_CADA != 0:
		return
	var cuales := PackedInt32Array()
	var donde := PackedVector3Array()
	var giros := PackedVector4Array()
	for i in _cajas.size():
		var c := _cajas[i]
		if not is_instance_valid(c):
			continue
		var t := c.global_transform
		if _enviado.has(i):
			var antes: Transform3D = _enviado[i]
			if t.origin.distance_squared_to(antes.origin) < 0.0001 \
					and t.basis.get_rotation_quaternion().angle_to(antes.basis.get_rotation_quaternion()) < 0.005:
				continue
		_enviado[i] = t
		var q := t.basis.get_rotation_quaternion()
		cuales.append(i)
		donde.append(t.origin)
		giros.append(Vector4(q.x, q.y, q.z, q.w))
	if not cuales.is_empty():
		_cajas_red.rpc(cuales, donde, giros)


@rpc("authority", "call_remote", "unreliable_ordered")
func _cajas_red(cuales: PackedInt32Array, donde: PackedVector3Array, giros: PackedVector4Array) -> void:
	for k in cuales.size():
		var i := cuales[k]
		if i >= 0 and i < _cajas.size():
			var g := giros[k]
			_metas[i] = Transform3D(Basis(Quaternion(g.x, g.y, g.z, g.w)), donde[k])


func _quitar(id: int) -> void:
	var p := personaje_de(id)
	if p and multiplayer.is_server():
		p.queue_free()
