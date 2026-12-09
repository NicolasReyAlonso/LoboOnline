extends Node
## Wolf Party en red (autoload "Red"): crear una partida (este equipo es el servidor y juega) o unirse a una por IP, la
## sala de espera y el paso al mapa. De momento ENet, para jugar en local o en la misma red.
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
##   --wp-crear  o  --wp-unirse=IP     entra directo a la sala, creándola o uniéndose
##   --wp-puerto=N  --nick=NOMBRE  --personaje=CARPETA (lobo, cazador...; sin él, al azar)
##   --wp-empezar=N                    el servidor empieza solo en cuanto haya N jugadores
##   --wp-prueba=GUION                 en la partida, mueve al personaje y escribe lo que ve (pruebas/automaticas/prueba_red.gd)

signal sala_cambiada                  ## ha entrado o salido alguien, o alguien ha elegido otro personaje
signal conectado                      ## ya estamos en la sala (creada o unidos)
signal fallo(texto: String)           ## no se ha podido crear o unirse, o se ha cortado
signal jugador_fuera(id: int)         ## (en el servidor) alguien se ha ido de la partida

const PUERTO := 7777
const MAX_JUGADORES := 20
const PARTIDA := "res://mapas/pueblo/pueblo.tscn"
const SALA := "res://red/sala_red.tscn"
const MENU := "res://menu/menu_principal.tscn"
const AJUSTES := "user://wolf_party.cfg"
## Para distinguir a cada jugador: el color de su nombre.
const COLORES: Array[Color] = [Color("#f2c66d"), Color("#6dc2f2"), Color("#f26d8f"), Color("#7ef26d"), Color("#c38df2"),
	Color("#f2996d"), Color("#6df2d0"), Color("#f26dee"), Color("#d6f26d"), Color("#8d9ff2")]

var nick := ""
var personaje := ""                   ## el que elijo en la sala ("" = al azar)
## Los de la sala: peer -> {"nick": String, "personaje": String ("" = al azar)}. La manda el servidor.
var jugadores := {}
## Lo que lleva cada uno en la partida (lo decide el servidor al empezar): peer -> {"nick", "personaje", "skin", "color"}.
var reparto := {}
var en_partida := false
var ultimo_fallo := ""                ## para enseñarlo en la sala al volver
var opciones := {}                    ## las de la línea de órdenes (ver arriba)

var _en_sala := false


func _ready() -> void:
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

## Abre una partida en "puerto": este equipo es el servidor y el primer jugador.
func crear(con_nick: String, puerto := PUERTO) -> bool:
	_cerrar()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(puerto, MAX_JUGADORES)
	if err != OK:
		fallo.emit("No se ha podido abrir la partida en el puerto %d (¿hay otra abierta?)." % puerto)
		return false
	multiplayer.multiplayer_peer = peer
	nick = _limpiar_nick(con_nick)
	_guardar_ajustes()
	jugadores = {1: {"nick": nick, "personaje": _personaje_valido(personaje)}}
	_en_sala = true
	conectado.emit()
	sala_cambiada.emit()
	_quizas_empezar()
	return true


## Se une a la partida de "ip". Si sale bien llega "conectado"; si no, "fallo".
func unirse(ip: String, con_nick: String, puerto := PUERTO) -> bool:
	_cerrar()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip.strip_edges(), puerto)
	if err != OK:
		fallo.emit("Dirección no válida: %s" % ip)
		return false
	multiplayer.multiplayer_peer = peer
	nick = _limpiar_nick(con_nick)
	_guardar_ajustes()
	return true


func elegir_personaje(id: String) -> void:
	personaje = id
	_guardar_ajustes()
	if not activa():
		return
	if multiplayer.is_server():
		_poner_eleccion(1, id)
	else:
		_elegir.rpc_id(1, id)


## (servidor) Reparte los personajes y pasa a todos al mapa.
func empezar() -> void:
	if not multiplayer.is_server() or en_partida or jugadores.is_empty():
		return
	var fichas := FichaPersonaje.todas()
	var r := {}
	var ids := jugadores.keys()
	ids.sort()
	for i in ids.size():
		var j: Dictionary = jugadores[ids[i]]
		var pj: String = j.personaje if j.personaje != "" else id_de(fichas.pick_random())
		var f := ficha(pj)
		r[ids[i]] = {"nick": j.nick, "personaje": pj, "skin": String(f.skins.keys().pick_random()) if not f.skins.is_empty() else "",
			"color": COLORES[i % COLORES.size()]}
	_empezar.rpc(r)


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
	en_partida = false
	_en_sala = false


func _cortar(texto: String) -> void:
	var estaba := en_partida
	_cerrar()
	ultimo_fallo = texto
	fallo.emit(texto)
	if estaba:
		get_tree().change_scene_to_file(SALA)


func _al_entrar() -> void:
	_presentarse.rpc_id(1, nick, _personaje_valido(personaje))


func _al_irse(id: int) -> void:
	if not multiplayer.is_server() or not jugadores.has(id):
		return
	jugadores.erase(id)
	_poner_jugadores.rpc(jugadores)
	sala_cambiada.emit()
	jugador_fuera.emit(id)


@rpc("any_peer", "reliable")
func _presentarse(su_nick: String, su_personaje: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if en_partida or jugadores.size() >= MAX_JUGADORES:
		_rechazado.rpc_id(id, "La partida ya ha empezado." if en_partida else "La partida está llena.")
		return
	jugadores[id] = {"nick": _nick_libre(_limpiar_nick(su_nick)), "personaje": _personaje_valido(su_personaje)}
	_poner_jugadores.rpc(jugadores)
	sala_cambiada.emit()
	_quizas_empezar()


@rpc("authority", "reliable")
func _rechazado(texto: String) -> void:
	_cortar(texto)


@rpc("authority", "reliable")
func _poner_jugadores(lista: Dictionary) -> void:
	jugadores = lista
	if not _en_sala:
		_en_sala = true
		conectado.emit()
	sala_cambiada.emit()


@rpc("any_peer", "reliable")
func _elegir(id: String) -> void:
	if multiplayer.is_server():
		_poner_eleccion(multiplayer.get_remote_sender_id(), id)


func _poner_eleccion(peer: int, id: String) -> void:
	if not jugadores.has(peer) or en_partida:
		return
	jugadores[peer].personaje = _personaje_valido(id)
	_poner_jugadores.rpc(jugadores)
	sala_cambiada.emit()


@rpc("authority", "call_local", "reliable")
func _empezar(r: Dictionary) -> void:
	reparto = r
	en_partida = true
	ultimo_fallo = ""
	get_tree().change_scene_to_file(PARTIDA)


func _quizas_empezar() -> void:
	if opciones.has("wp-empezar") and jugadores.size() >= int(opciones["wp-empezar"]):
		empezar.call_deferred()


func _arrancar_por_opciones() -> void:
	var puerto := int(opciones.get("wp-puerto", PUERTO))
	var quien: String = opciones.get("nick", "Jugador")
	get_tree().change_scene_to_file(SALA)
	if opciones.has("wp-crear"):
		crear(quien, puerto)
	else:
		unirse(opciones["wp-unirse"], quien, puerto)


# --- personajes ----------------------------------------------------------------------------------------------------

## La ficha de un personaje por el nombre de su carpeta (res://personajes/<id>/).
func ficha(id: String) -> FichaPersonaje:
	return load(FichaPersonaje.CARPETA.path_join(id).path_join("ficha.tres")) as FichaPersonaje


func id_de(f: FichaPersonaje) -> String:
	return f.resource_path.get_base_dir().get_file()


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
		personaje = cfg.get_value("red", "personaje", "")


func _guardar_ajustes() -> void:
	if opciones.has("wp-crear") or opciones.has("wp-unirse"):
		return                        # las pruebas no pisan lo que haya elegido el jugador
	var cfg := ConfigFile.new()
	cfg.load(AJUSTES)
	cfg.set_value("red", "nick", nick)
	cfg.set_value("red", "personaje", personaje)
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
