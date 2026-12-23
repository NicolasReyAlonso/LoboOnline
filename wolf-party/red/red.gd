extends Node
## Wolf Party en red (autoload "Red"): crear una partida (este equipo es el servidor y juega) o unirse a una, la sala
## de espera, el reparto de roles y el paso al mapa. En la misma red (o desde fuera, con la IP), ENet; por internet, por
## el repetidor del Backend de Render (PeerRepetidor), sin abrir puertos. El resto del juego no distingue una de otra.
##
## Las salas (ver SalasLan): cada una tiene un código de LARGO letras. Las públicas salen en la lista de la red local;
## a las privadas solo se entra con el código (en la red local basta el código; desde fuera, IP y código). El anfitrión
## elige qué roles especiales entran (ESPECIALES) y al empezar el servidor reparte: lobos_para(n) lobos, los especiales
## que quepan en el pueblo y el resto elfos.
##
## Quién manda en qué:
##  - El servidor (peer 1): quién está en la sala, qué personaje lleva cada uno, la vida, los golpes y lo que pasa en el
##    mapa. Los golpes los propone quien los da (golpe(), curar(), empujar()) y aquí se comprueban y se aplican.
##  - Cada jugador: el movimiento y las animaciones de su personaje, del que es la autoridad (ver PartidaRed y la parte
##    «red» de Personaje).
## Sin red (practicar solo) el peer es un OfflineMultiplayerPeer: is_server() e is_multiplayer_authority() dan true y
## todo funciona como siempre.
##
## Para pruebas, desde la línea de órdenes (después de «--»):
##   --wp-crear  o  --wp-unirse=IP     entra directo a la sala, creándola o uniéndose (IP "auto": la que se oiga en la
##                                     red con --wp-codigo, o la primera pública)
##   --wp-privada  --wp-codigo=CODIGO  (al crear) sala privada y con ese código; (al unirse) el código que se manda
##   --wp-roles=vidente,cupido...      (al crear) los roles especiales que entran (sin él, los guardados)
##   --wp-bots=N                       (al crear) añade N bots a la sala
##   --wp-internet                     por internet (el Backend de --servidor=URL o el de siempre): --wp-unirse=CODIGO,
##                                     o "auto" para la primera pública
##   --wp-puerto=N  --nick=NOMBRE  --personaje=CARPETA (lobo, cazador...: ese personaje, sin reparto, para probar)
##   --wp-empezar=N                    el servidor empieza solo en cuanto haya N jugadores
##   --wp-prueba=GUION                 en la partida, mueve al personaje y escribe lo que ve (pruebas/automaticas/prueba_red.gd)
##   --wp-mapa=ID                      (al crear) el mapa de la partida: pueblo, mansion... (Mapas.LISTA; sin él, el guardado)
##   --wp-dia=S  --wp-noche=S  --wp-hora=H   (anfitrión) cuánto dura el día y la noche, y a qué hora se empieza

signal sala_cambiada                  ## ha entrado o salido alguien, o el anfitrión ha cambiado los roles o el mapa
signal conectado                      ## ya estamos en la sala (creada o unidos)
signal fallo(texto: String)           ## no se ha podido crear o unirse, o se ha cortado
signal jugador_fuera(id: int)         ## (en el servidor) alguien se ha ido de la partida
signal mapa_cargado(id: int)          ## (en el servidor) alguien ya tiene cargado el mapa de la partida (mapa_listo)

const PUERTO := 7777
const MAX_JUGADORES := 20
const SALA := "res://red/sala_red.tscn"
const MENU := "res://menu/menu_principal.tscn"
const AJUSTES := "user://wolf_party.cfg"
const DIA_S := 180.0                  ## lo que dura el día en una partida (s)
const NOCHE_S := 60.0                 ## y la noche
const HORA_INICIO := 8.0              ## a la que empieza
const MIN_JUGADORES := 3              ## para empezar desde la sala (las pruebas, con --wp-empezar, empiezan con menos)
## Tope de lobos: hay 9 prendas de lobo y el albino (que los lobos ven como uno más) necesita una que no lleve nadie.
const MAX_LOBOS := 8
## Los roles especiales que el anfitrión puede poner o quitar (carpetas de personajes/), en el orden de la sala. Los
## demás del pueblo son elfos.
const ESPECIALES: Array[String] = ["vidente", "cupido", "baltasar", "bruja", "papanoel", "cazador", "lobo_albino"]
## Los bots (los pone el anfitrión en la sala, para probar o para ser más): jugadores sin equipo que lleva el servidor
## (red/bot.gd). Su id es negativo; su personaje es del servidor.
const NOMBRES_BOT: Array[String] = ["Toño", "Lola", "Paco", "Rosa", "Manolo", "Carmen", "Pepe", "Lucía", "Chema",
	"Maite", "Quique", "Nuria", "Fermín", "Elena", "Rufo", "Pili", "Damián", "Sole", "Goyo"]
## Para distinguir a cada jugador: el color de su nombre.
const COLORES: Array[Color] = [Color("#f2c66d"), Color("#6dc2f2"), Color("#f26d8f"), Color("#7ef26d"), Color("#c38df2"),
	Color("#f2996d"), Color("#6df2d0"), Color("#f26dee"), Color("#d6f26d"), Color("#8d9ff2")]

var nick := ""
var personaje := ""                   ## solo para pruebas (--personaje): el que llevo, sin reparto ("" = el del reparto)
## Los de la sala: peer -> {"nick": String, "personaje": String ("" = el del reparto)}. La manda el servidor.
var jugadores := {}
## Cómo es la sala (la manda el servidor): "publica" (bool), "codigo" (String), "roles" (los especiales que
## entran) y "mapa" (dónde se juega: el id de uno de Mapas.LISTA).
var sala := {}
var puerto_abierto := PUERTO          ## el de la partida en la que estoy (o la que he abierto)
var lan := SalasLan.new()             ## las salas que se oyen en la red local, y el anuncio de la mía
var internet := SalasInternet.new()   ## las salas públicas por internet
var por_internet := false             ## la sala en la que estoy va por el repetidor
var pestana_internet := false         ## la última pestaña de la sala: por internet o en tu red
var roles_guardados: Array[String] = ESPECIALES.duplicate()   ## los últimos que puse como anfitrión
var mapa_guardado := "pueblo"          ## y el último mapa
var publica_guardada := true
## Lo que lleva cada uno en la partida (lo decide el servidor al empezar): peer -> {"nick", "personaje", "skin", "color"}.
var reparto := {}
## Cómo es la partida (lo decide el servidor al empezar): "dia_s" y "noche_s" (lo que duran), "hora" (a la que se empieza)
## y "mapa" (el id del mapa en el que se juega).
var ajustes := {}
var en_partida := false
## (servidor) Los que ya tienen cargado el mapa de esta partida: peer -> true. Lo lee PartidaRed al aparecer.
var cargados := {}
var ultimo_fallo := ""                ## para enseñarlo en la sala al volver
var opciones := {}                    ## las de la línea de órdenes (ver arriba)

var _en_sala := false
var _codigo_para_entrar := ""


func _ready() -> void:
	lan.name = "SalasLan"
	add_child(lan)
	internet.name = "SalasInternet"
	add_child(internet)
	sala_cambiada.connect(_contar_al_repetidor)
	multiplayer.peer_disconnected.connect(_al_irse)
	multiplayer.connected_to_server.connect(_al_entrar)
	multiplayer.connection_failed.connect(_cortar.bind("No se ha podido conectar con la partida."))
	multiplayer.server_disconnected.connect(_cortar.bind("Se ha cerrado la partida."))
	_leer_ajustes()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			opciones[kv[0]] = kv[1] if kv.size() > 1 else ""
	if opciones.has("nick"):
		nick = opciones.nick
	if opciones.has("personaje"):
		personaje = opciones.personaje
	if opciones.has("wp-internet"):
		pestana_internet = true
	if opciones.has("wp-crear") or opciones.has("wp-unirse"):
		_arrancar_por_opciones.call_deferred()


## ¿Hay una partida en red de verdad (no el peer de practicar solo)?
func activa() -> bool:
	var p := multiplayer.multiplayer_peer
	return p != null and not (p is OfflineMultiplayerPeer) \
		and p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func soy_servidor() -> bool:
	return multiplayer.is_server()


func mi_id() -> int:
	return multiplayer.get_unique_id()


# --- sala ----------------------------------------------------------------------------------------------------------

## Abre una partida en "puerto": este equipo es el servidor y el primer jugador. Pública (sale en la lista de la red) o
## privada (solo con el código).
func crear(con_nick: String, publica := true, puerto := PUERTO) -> bool:
	_cerrar()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(puerto, MAX_JUGADORES)
	if err != OK:
		fallo.emit("No se ha podido abrir la partida en el puerto %d (¿hay otra abierta?)." % puerto)
		return false
	multiplayer.multiplayer_peer = peer
	puerto_abierto = puerto
	nick = _limpiar_nick(con_nick)
	publica_guardada = publica
	var codigo := SalasLan.limpiar(opciones.get("wp-codigo", ""))
	if codigo.length() != SalasLan.LARGO:
		codigo = SalasLan.codigo_nuevo()
	_abrir_sala(publica, codigo)
	lan.anunciar(true)
	return true


## Abre una partida por internet (por el repetidor): este equipo es el servidor y el primer jugador. El código lo da el
## repetidor; hasta que llega no se está en la sala ("conectado").
func crear_por_internet(con_nick: String, publica := true) -> bool:
	_cerrar()
	nick = _limpiar_nick(con_nick)
	publica_guardada = publica
	var peer := PeerRepetidor.new()
	if peer.crear(ServidorLobo.servidor, publica, "Sala de %s" % nick) != OK:
		fallo.emit("La dirección del servidor de internet no vale: %s" % ServidorLobo.servidor)
		return false
	peer.sala_lista.connect(func(codigo: String) -> void: _abrir_sala(publica, codigo), CONNECT_ONE_SHOT)
	multiplayer.multiplayer_peer = peer
	por_internet = true
	return true


## Entra por internet en la sala "codigo". Devuelve un texto si no se puede.
func unirse_por_internet(codigo: String, con_nick: String) -> String:
	codigo = SalasLan.limpiar(codigo)
	if codigo.length() != SalasLan.LARGO:
		return "El código tiene %d letras o números." % SalasLan.LARGO
	_cerrar()
	nick = _limpiar_nick(con_nick)
	_guardar_ajustes()
	var peer := PeerRepetidor.new()
	if peer.unirse(ServidorLobo.servidor, codigo) != OK:
		return "La dirección del servidor de internet no vale: %s" % ServidorLobo.servidor
	_codigo_para_entrar = codigo
	multiplayer.multiplayer_peer = peer
	por_internet = true
	return ""


# lo común de crear una sala, en red local o por internet
func _abrir_sala(publica: bool, codigo: String) -> void:
	var roles := roles_guardados
	if opciones.has("wp-roles"):
		roles = _roles_validos(Array(String(opciones["wp-roles"]).split(",", false)))
	sala = {"publica": publica, "codigo": codigo, "roles": roles,
		"mapa": Mapas.de(opciones.get("wp-mapa", mapa_guardado)).id}
	_guardar_ajustes()
	jugadores = {1: {"nick": nick, "personaje": _personaje_valido(personaje)}}
	for _i in int(opciones.get("wp-bots", "0")):
		var id := -1 - _i
		jugadores[id] = {"nick": "%s (bot)" % NOMBRES_BOT[_i % NOMBRES_BOT.size()], "personaje": "", "bot": true}
	if opciones.has("wp-prueba") or opciones.has("wp-crear"):
		print("RED sala %s (%s)" % [codigo, "pública" if publica else "privada"])
	_en_sala = true
	conectado.emit()
	sala_cambiada.emit()
	_quizas_empezar()


# (anfitrión por internet) lo que sale de la sala en la lista del Backend
func _contar_al_repetidor() -> void:
	var p := multiplayer.multiplayer_peer as PeerRepetidor
	if p and multiplayer.is_server():
		p.mandar_estado(jugadores.size(), en_partida, "Sala de %s" % nick)


## Se une a la partida de "ip", con "codigo" si es privada. Si sale bien llega "conectado"; si no, "fallo".
func unirse(ip: String, con_nick: String, codigo := "", puerto := PUERTO) -> bool:
	_cerrar()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip.strip_edges(), puerto)
	if err != OK:
		fallo.emit("Dirección no válida: %s" % ip)
		return false
	multiplayer.multiplayer_peer = peer
	puerto_abierto = puerto
	_codigo_para_entrar = SalasLan.limpiar(codigo)
	nick = _limpiar_nick(con_nick)
	_guardar_ajustes()
	return true


## Se une a la sala de la red local cuyo código es "codigo" o, si no se oye ninguna, a la de "ip" (fuera de la red).
## Devuelve un texto si no se puede.
func unirse_con_codigo(codigo: String, ip: String, con_nick: String) -> String:
	codigo = SalasLan.limpiar(codigo)
	if codigo.length() != SalasLan.LARGO:
		return "El código tiene %d letras o números." % SalasLan.LARGO
	var s := lan.buscar_codigo(codigo)
	if not s.is_empty():
		unirse(s.ip, con_nick, codigo, s.puerto)
		return ""
	if ip.strip_edges() == "":
		return "No encuentro esa partida en tu red. Si el anfitrión está fuera, escribe también su IP."
	unirse(ip, con_nick, codigo)
	return ""


## (anfitrión) Pone o quita un rol especial de la partida.
func poner_rol(rol: String, si: bool) -> void:
	if not multiplayer.is_server() or en_partida or not rol in ESPECIALES:
		return
	var roles: Array[String] = []
	for r in ESPECIALES:
		if (r == rol and si) or (r != rol and r in sala.get("roles", [])):
			roles.append(r)
	sala.roles = roles
	roles_guardados = roles
	_guardar_ajustes()
	_poner_jugadores.rpc(jugadores, sala)
	sala_cambiada.emit()


## (anfitrión) Elige el mapa de la partida (el id de uno de Mapas.LISTA).
func poner_mapa(id: String) -> void:
	if not multiplayer.is_server() or en_partida or Mapas.de(id).id != id or sala.get("mapa") == id:
		return
	sala.mapa = id
	mapa_guardado = id
	_guardar_ajustes()
	_poner_jugadores.rpc(jugadores, sala)
	sala_cambiada.emit()


## El mapa de esta partida: su entrada de Mapas.LISTA (fuera de una, la del pueblo).
func mapa() -> Dictionary:
	return Mapas.de(ajustes.get("mapa", ""))


## Los ids de los jugadores en el orden de la sala (y de los colores y los sitios al aparecer): las personas (el
## anfitrión, el primero) y luego los bots, por orden de llegada.
static func ordenados(ids: Array) -> Array:
	var r := ids.duplicate()
	r.sort_custom(func(a: int, b: int) -> bool:
		if es_bot(a) != es_bot(b):
			return not es_bot(a)
		return a < b if not es_bot(a) else a > b)
	return r


## ¿Es un bot el jugador "id"?
static func es_bot(id: int) -> bool:
	return id < 0


## (anfitrión) Añade un bot a la sala.
func poner_bot() -> void:
	if not multiplayer.is_server() or en_partida or jugadores.size() >= MAX_JUGADORES:
		return
	var id := -1
	while jugadores.has(id):
		id -= 1
	var usados := jugadores.values().map(func(j: Dictionary) -> String: return j.nick)
	var libres := NOMBRES_BOT.filter(func(n: String) -> bool: return not (n + " (bot)") in usados)
	var nombre: String = (libres.pick_random() if not libres.is_empty() else "Bot") + " (bot)"
	jugadores[id] = {"nick": _nick_libre(nombre), "personaje": "", "bot": true}
	_poner_jugadores.rpc(jugadores, sala)
	sala_cambiada.emit()
	_quizas_empezar()


## (anfitrión) Quita el último bot que se puso.
func quitar_bot() -> void:
	if not multiplayer.is_server() or en_partida:
		return
	var bots := jugadores.keys().filter(es_bot)
	if bots.is_empty():
		return
	bots.sort()
	jugadores.erase(bots[0])
	_poner_jugadores.rpc(jugadores, sala)
	sala_cambiada.emit()


func cuantos_bots() -> int:
	return jugadores.keys().filter(es_bot).size()


## Cuántos lobos hay con "n" jugadores (el albino no cuenta: es del pueblo). Nunca más de MAX_LOBOS.
static func lobos_para(n: int) -> int:
	return mini(_lobos_sin_tope(n), MAX_LOBOS)


static func _lobos_sin_tope(n: int) -> int:
	if n >= 16: return 5
	if n >= 13: return 4
	if n >= 9: return 3
	if n >= 6: return 2
	return 1


## Los roles de una partida de "n" jugadores con los especiales "roles": lobos_para(n) lobos, los especiales que
## quepan en el pueblo (al azar si no caben todos) y el resto elfos. Desordenados.
static func composicion(n: int, roles: Array) -> Array[String]:
	var r: Array[String] = []
	var lobos := mini(lobos_para(n), n)
	for _i in lobos:
		r.append("lobo")
	var especiales := roles.duplicate()
	especiales.shuffle()
	for e: String in especiales.slice(0, n - lobos):
		r.append(e)
	while r.size() < n:
		r.append("elfo")
	r.shuffle()
	return r


## ¿Se puede empezar ya? "" si sí; si no, por qué.
func por_que_no_empezar() -> String:
	if jugadores.size() < MIN_JUGADORES and not opciones.has("wp-empezar"):
		return "Hacen falta al menos %d jugadores." % MIN_JUGADORES
	return ""


## (servidor) Reparte los personajes y pasa a todos al mapa.
func empezar() -> void:
	if not multiplayer.is_server() or en_partida or jugadores.is_empty() or por_que_no_empezar() != "":
		return
	var ids := ordenados(jugadores.keys())
	# los que traen personaje puesto (pruebas) lo llevan; a los demás se les reparte lo que queda
	var quedan := composicion(ids.size(), sala.get("roles", []))
	for id: int in ids:
		var puesto: String = jugadores[id].personaje
		if puesto == "":
			continue
		var k := quedan.find(puesto)
		if k < 0:
			k = quedan.find("elfo")
		quedan.remove_at(k if k >= 0 else quedan.size() - 1)
	var r := {}
	var bolsas := {}      # grupo de skins -> las que quedan por dar, desordenadas
	for i in ids.size():
		var j: Dictionary = jugadores[ids[i]]
		var pj: String = j.personaje if j.personaje != "" else quedan.pop_back()
		r[ids[i]] = {"nick": j.nick, "personaje": pj, "skin": _skin_sin_repetir(pj, bolsas),
			"color": COLORES[i % COLORES.size()]}
	var a := {"dia_s": float(opciones.get("wp-dia", DIA_S)), "noche_s": float(opciones.get("wp-noche", NOCHE_S)),
		"hora": float(opciones.get("wp-hora", HORA_INICIO)), "mapa": Mapas.de(sala.get("mapa", "")).id}
	_empezar.rpc(r, a)


## Una skin de "pj" que no lleve nadie más de su grupo (mientras queden). El lobo albino comparte grupo con los lobos:
## a ellos les parece uno más, y si repitiera prenda con alguno se le notaría.
func _skin_sin_repetir(pj: String, bolsas: Dictionary) -> String:
	var f := ficha(pj)
	if f == null or f.skins.is_empty():
		return ""
	var grupo := "lobo" if pj in ["lobo", "lobo_albino"] else pj
	var bolsa: Array = bolsas.get(grupo, [])
	if bolsa.is_empty():                 # primera vez, o ya se han dado todas: otra vuelta
		bolsa = f.skins.keys()
		bolsa.shuffle()
		bolsas[grupo] = bolsa
	return String(bolsa.pop_back())


## (servidor) La partida ha acabado: todos vuelven a la sala, sin desconectarse, para jugar otra.
func volver_a_la_sala() -> void:
	if multiplayer.is_server() and en_partida:
		_a_la_sala.rpc()


@rpc("authority", "call_local", "reliable")
func _a_la_sala() -> void:
	en_partida = false
	reparto = {}
	ajustes = {}
	cargados = {}
	_contar_al_repetidor()
	PantallaCarga.quitar_ya()
	get_tree().change_scene_to_file(SALA)
	if opciones.has("wp-prueba"):            # en las pruebas, se acaba aquí (o se juega otra, con --wp-rondas)
		print("RED %d vuelve a la sala con %d jugadores" % [mi_id(), jugadores.size()])
		var rondas := int(opciones.get("wp-rondas", "1")) - 1
		if rondas <= 0:
			get_tree().create_timer(2.0).timeout.connect(get_tree().quit)
			return
		opciones["wp-rondas"] = str(rondas)
		if multiplayer.is_server():
			get_tree().create_timer(2.0).timeout.connect(empezar)


## Sale de la partida o de la sala y vuelve al menú principal.
func salir() -> void:
	_cerrar()
	get_tree().change_scene_to_file(MENU)


func _cerrar() -> void:
	var p := multiplayer.multiplayer_peer
	if p and not (p is OfflineMultiplayerPeer):
		p.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	jugadores.clear()
	reparto.clear()
	cargados.clear()
	sala = {}
	lan.anunciar(false)
	por_internet = false
	en_partida = false
	_en_sala = false


func _cortar(texto: String) -> void:
	var rep := multiplayer.multiplayer_peer as PeerRepetidor
	if rep and rep.texto_error != "":
		texto = rep.texto_error
	PantallaCarga.quitar_ya()
	if opciones.has("wp-prueba"):
		print("RED %d cortado: %s" % [mi_id(), texto])
	var estaba := en_partida
	_cerrar()
	ultimo_fallo = texto
	fallo.emit(texto)
	if estaba:
		get_tree().change_scene_to_file(SALA)


func _al_entrar() -> void:
	_presentarse.rpc_id(1, nick, _personaje_valido(personaje), _codigo_para_entrar)


func _al_irse(id: int) -> void:
	if not multiplayer.is_server() or not jugadores.has(id):
		return
	jugadores.erase(id)
	_poner_jugadores.rpc(jugadores, sala)
	sala_cambiada.emit()
	jugador_fuera.emit(id)


@rpc("any_peer", "reliable")
func _presentarse(su_nick: String, su_personaje: String, su_codigo: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var no := ""
	if en_partida:
		no = "La partida ya ha empezado."
	elif jugadores.size() >= MAX_JUGADORES:
		no = "La partida está llena."
	elif not sala.get("publica", true) and SalasLan.limpiar(su_codigo) != sala.get("codigo", ""):
		no = "Esa partida es privada y el código no es el suyo."
	if no != "":
		_rechazado.rpc_id(id, no)
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			if multiplayer.multiplayer_peer and id in multiplayer.get_peers():
				multiplayer.multiplayer_peer.disconnect_peer(id))
		return
	jugadores[id] = {"nick": _nick_libre(_limpiar_nick(su_nick)), "personaje": _personaje_valido(su_personaje)}
	_poner_jugadores.rpc(jugadores, sala)
	sala_cambiada.emit()
	_quizas_empezar()


@rpc("authority", "reliable")
func _rechazado(texto: String) -> void:
	_cortar(texto)


@rpc("authority", "reliable")
func _poner_jugadores(lista: Dictionary, su_sala: Dictionary) -> void:
	jugadores = lista
	sala = su_sala
	if not _en_sala:
		_en_sala = true
		conectado.emit()
	sala_cambiada.emit()


@rpc("authority", "call_local", "reliable")
func _empezar(r: Dictionary, a: Dictionary) -> void:
	reparto = r
	ajustes = a
	cargados = {}
	en_partida = true
	_contar_al_repetidor()
	ultimo_fallo = ""
	if multiplayer.is_server() and opciones.has("wp-tarde-anfitrion"):   # prueba: el anfitrión tarda más en cargar
		await get_tree().create_timer(float(opciones["wp-tarde-anfitrion"])).timeout
	PantallaCarga.ir_a(get_tree(), mapa().escena, true)      # hasta que aparezca el personaje propio (PartidaRed)


## (cliente) Ya tengo cargado el mapa de la partida. Se avisa por aquí (el autoload, que siempre está) y no por
## PartidaRed: si el servidor aún no ha cargado el suyo, su PartidaRed no existe todavía y el aviso se perdería (el
## jugador se quedaba esperando y al final el servidor lo echaba por "tardar", sobre todo al jugar otra partida, que
## se carga antes).
func mapa_listo() -> void:
	_mapa_listo.rpc_id(1)


@rpc("any_peer", "reliable")
func _mapa_listo() -> void:
	if not multiplayer.is_server() or not en_partida:
		return
	var id := multiplayer.get_remote_sender_id()
	cargados[id] = true
	mapa_cargado.emit(id)


func _quizas_empezar() -> void:
	if opciones.has("wp-empezar") and jugadores.size() >= int(opciones["wp-empezar"]):
		empezar.call_deferred()


func _arrancar_por_opciones() -> void:
	var puerto := int(opciones.get("wp-puerto", PUERTO))
	var quien: String = opciones.get("nick", "Jugador")
	var codigo: String = opciones.get("wp-codigo", "")
	get_tree().change_scene_to_file(SALA)
	if opciones.has("wp-internet"):
		_arrancar_por_internet(quien, codigo)
	elif opciones.has("wp-crear"):
		crear(quien, not opciones.has("wp-privada"), puerto)
	elif opciones["wp-unirse"] != "auto":
		unirse(opciones["wp-unirse"], quien, codigo, puerto)
	else:                             # la que se oiga en la red
		lan.escuchar(true)
		for _i in 50:
			await get_tree().create_timer(0.2).timeout
			var s := lan.buscar_codigo(codigo) if codigo != "" else {}
			if s.is_empty() and codigo == "" and not lan.publicas().is_empty():
				s = lan.publicas()[0]
			if not s.is_empty():
				print("RED oye la sala %s en %s:%d" % [s.nombre, s.ip, s.puerto])
				unirse(s.ip, quien, codigo, s.puerto)
				return
		print("RED no oye ninguna sala")
		get_tree().quit()


func _arrancar_por_internet(quien: String, codigo: String) -> void:
	if opciones.has("wp-crear"):
		crear_por_internet(quien, not opciones.has("wp-privada"))
		return
	if opciones["wp-unirse"] == "auto":   # la primera pública
		internet.buscar(true)
		for _i in 120:
			await get_tree().create_timer(0.5).timeout
			if not internet.salas.is_empty():
				codigo = internet.salas[0].codigo
				break
		internet.buscar(false)
		if codigo == "":
			print("RED no hay salas por internet")
			get_tree().quit()
			return
	else:
		codigo = opciones["wp-unirse"]
	print("RED entra por internet en %s" % codigo)
	var no := unirse_por_internet(codigo, quien)
	if no != "":
		print("RED no puede: %s" % no)


# --- personajes ----------------------------------------------------------------------------------------------------

## La ficha de un personaje por el nombre de su carpeta (res://personajes/<id>/).
func ficha(id: String) -> FichaPersonaje:
	return load(FichaPersonaje.CARPETA.path_join(id).path_join("ficha.tres")) as FichaPersonaje


func id_de(f: FichaPersonaje) -> String:
	return f.resource_path.get_base_dir().get_file()


func _roles_validos(roles: Array) -> Array[String]:
	var r: Array[String] = []
	for e in ESPECIALES:
		if e in roles:
			r.append(e)
	return r


func _personaje_valido(id: String) -> String:
	return id if id != "" and ResourceLoader.exists(FichaPersonaje.CARPETA.path_join(id).path_join("ficha.tres")) else ""


func _limpiar_nick(n: String) -> String:
	n = n.strip_edges().left(16)
	return n if n != "" else "Jugador"


func _nick_libre(n: String) -> String:
	var usados := jugadores.values().map(func(j: Dictionary) -> String: return j.nick)
	var r := n
	var k := 2
	while r in usados:
		r = "%s %d" % [n, k]
		k += 1
	return r


func _leer_ajustes() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(AJUSTES) == OK:
		nick = cfg.get_value("red", "nick", "")
		roles_guardados = _roles_validos(cfg.get_value("red", "roles", ESPECIALES))
		mapa_guardado = Mapas.de(str(cfg.get_value("red", "mapa", ""))).id
		publica_guardada = cfg.get_value("red", "publica", true)


func _guardar_ajustes() -> void:
	if opciones.has("wp-crear") or opciones.has("wp-unirse"):
		return                        # las pruebas no pisan lo que haya elegido el jugador
	var cfg := ConfigFile.new()
	cfg.load(AJUSTES)
	cfg.set_value("red", "nick", nick)
	cfg.set_value("red", "roles", roles_guardados)
	cfg.set_value("red", "mapa", mapa_guardado)
	cfg.set_value("red", "publica", publica_guardada)
	if cfg.has_section_key("red", "personaje"):
		cfg.erase_section_key("red", "personaje")   # de cuando se elegía en la sala
	cfg.save(AJUSTES)


# --- golpes: los propone quien los da y los aplica el servidor -----------------------------------------------------

## "autor" le da a "n" (algo con recibir_golpe). Sin red, directo; en red lo comprueba y lo aplica el servidor.
func golpe(autor: Node, n: Node, danio: float, empuje: Vector3, aturde := 0.0) -> void:
	if not is_instance_valid(n) or not n.has_method(&"recibir_golpe"):
		return
	if not activa() or multiplayer.is_server():
		n.recibir_golpe(danio, empuje, autor, aturde)
	else:
		_pedir_golpe.rpc_id(1, autor.get_path(), n.get_path(), danio, empuje, aturde)


## "autor" le hace a "n" algo que no es un golpe (Personaje.EFECTOS: resbalar, teletransportar). Lo aplica el servidor.
func efecto(autor: Node, n: Node, que: StringName, args: Array) -> void:
	if not is_instance_valid(n) or not n.has_method(&"recibir_efecto"):
		return
	if not activa() or multiplayer.is_server():
		n.recibir_efecto(que, args, autor)
	else:
		_pedir_efecto.rpc_id(1, autor.get_path(), n.get_path(), que, args)


@rpc("any_peer", "reliable")
func _pedir_efecto(ruta_autor: NodePath, ruta: NodePath, que: StringName, args: Array) -> void:
	var autor := _autor_valido(ruta_autor)
	var n := get_node_or_null(ruta)
	if autor and n and n.has_method(&"recibir_efecto"):
		n.recibir_efecto(que, args, autor)


## "n" ha caído "caida" m (la mide su dueño al aterrizar): el daño lo decide el servidor (n.recibir_caida).
func caida(n: Node, caida_m: float) -> void:
	if not is_instance_valid(n) or not n.has_method(&"recibir_caida"):
		return
	if not activa() or multiplayer.is_server():
		n.recibir_caida(caida_m)
	else:
		_pedir_caida.rpc_id(1, n.get_path(), caida_m)


## "autor" cura a "n" (pociones de vitalidad).
func curar(autor: Node, n: Node, cuanto: float) -> void:
	if not is_instance_valid(n) or not n.has_method(&"curar"):
		return
	if not activa() or multiplayer.is_server():
		n.curar(cuanto)
	else:
		_pedir_cura.rpc_id(1, autor.get_path(), n.get_path(), cuanto)


## "autor" le da maná a "n" (la poción azul de la bruja a Baltasar). Lo suma el servidor (n.recibir_mana).
func dar_mana(autor: Node, n: Node, cuanto: float) -> void:
	if not is_instance_valid(n) or not n.has_method(&"recibir_mana"):
		return
	if not activa() or multiplayer.is_server():
		n.recibir_mana(cuanto)
	else:
		_pedir_mana.rpc_id(1, autor.get_path(), n.get_path(), cuanto)


## "autor" empuja una caja (RigidBody3D del grupo "empujable"). Las cajas las mueve el servidor (ver PartidaRed).
func empujar(autor: Node, rb: RigidBody3D, impulso: Vector3, en := Vector3.ZERO) -> void:
	if not is_instance_valid(rb):
		return
	if not activa() or multiplayer.is_server():
		rb.apply_impulse(impulso, en)
	else:
		_pedir_empujon.rpc_id(1, autor.get_path(), rb.get_path(), impulso, en)


@rpc("any_peer", "unreliable_ordered")
func _pedir_empujon(ruta_autor: NodePath, ruta: NodePath, impulso: Vector3, en: Vector3) -> void:
	var rb := get_node_or_null(ruta) as RigidBody3D
	if _autor_valido(ruta_autor) and rb:
		rb.apply_impulse(impulso.limit_length(rb.mass * 15.0), en.limit_length(3.0))


@rpc("any_peer", "reliable")
func _pedir_caida(ruta: NodePath, caida_m: float) -> void:
	var n := _autor_valido(ruta)                       # solo el dueño del personaje dice que ha caído
	if n and n.has_method(&"recibir_caida"):
		n.recibir_caida(clampf(caida_m, 0.0, 200.0))


@rpc("any_peer", "reliable")
func _pedir_golpe(ruta_autor: NodePath, ruta: NodePath, danio: float, empuje: Vector3, aturde: float) -> void:
	var autor := _autor_valido(ruta_autor)
	var n := get_node_or_null(ruta)
	if autor == null or n == null or not n.has_method(&"recibir_golpe"):
		return
	n.recibir_golpe(clampf(danio, 0.0, 100.0), empuje.limit_length(40.0), autor, clampf(aturde, 0.0, 5.0))


@rpc("any_peer", "reliable")
func _pedir_mana(ruta_autor: NodePath, ruta: NodePath, cuanto: float) -> void:
	var autor := _autor_valido(ruta_autor)
	var n := get_node_or_null(ruta)
	if autor and n and n.has_method(&"recibir_mana"):
		n.recibir_mana(clampf(cuanto, 0.0, 100.0))


@rpc("any_peer", "reliable")
func _pedir_cura(ruta_autor: NodePath, ruta: NodePath, cuanto: float) -> void:
	var autor := _autor_valido(ruta_autor)
	var n := get_node_or_null(ruta)
	if autor and n and n.has_method(&"curar"):
		n.curar(clampf(cuanto, 0.0, 100.0))


## "autor" usa algo del mapa (puerta, cama, azada, escoba, hallazgo...). Lo decide el servidor: si sigue libre
## (Interactuable.libre_en_red), se usa en todos los equipos a la vez, en el mismo orden.
func usar(autor: Personaje, cosa: Interactuable) -> void:
	if not activa():
		cosa.usar(autor)
	elif multiplayer.is_server():
		_decidir_uso(autor, cosa)
	else:
		_pedir_uso.rpc_id(1, autor.get_path(), cosa.get_path())


@rpc("any_peer", "reliable")
func _pedir_uso(ruta_autor: NodePath, ruta: NodePath) -> void:
	var autor := _autor_valido(ruta_autor) as Personaje
	var cosa := get_node_or_null(ruta) as Interactuable
	if autor and cosa:
		_decidir_uso(autor, cosa)


func _decidir_uso(autor: Personaje, cosa: Interactuable) -> void:
	var lejos := autor.global_position.distance_to(cosa.punto_de_uso())
	if not cosa.libre_en_red(autor) or lejos > Interactuable.ALCANCE + maxf(cosa.cerca, 1.0) + 2.0:
		return
	if cosa.es_habilidad(autor):
		autor.habilidad_usada.emit()
	_usado.rpc(autor.get_path(), cosa.get_path())
	_usado(autor.get_path(), cosa.get_path())


# en todos: el servidor ha dicho que sí; no se vuelve a mirar si ese personaje puede (en las copias no se sabe bien)
@rpc("authority", "call_remote", "reliable")
func _usado(ruta_autor: NodePath, ruta: NodePath) -> void:
	var autor := get_node_or_null(ruta_autor) as Personaje
	var cosa := get_node_or_null(ruta) as Interactuable
	if autor == null or cosa == null:
		return
	autor.usando_en_red = true
	cosa.usar(autor)
	autor.usando_en_red = false


# en el servidor: el nodo que dice ser el autor existe y es de quien lo manda
func _autor_valido(ruta: NodePath) -> Node:
	if not multiplayer.is_server():
		return null
	var autor := get_node_or_null(ruta)
	if autor == null or autor.get_multiplayer_authority() != multiplayer.get_remote_sender_id():
		return null
	return autor
