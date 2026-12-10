class_name PeerRepetidor
extends MultiplayerPeerExtension
## La conexión de una partida por internet: en vez de ENet entre equipos, todos por WebSocket al repetidor del Backend
## (Backend/src/wolfparty/relay.ts), que reenvía los paquetes. Para el resto del juego es un MultiplayerPeer más: el
## anfitrión es el servidor (peer 1) y los demás solo hablan con él (Godot reenvía lo que vaya de uno a otro).
## Todo va por TCP: lo "unreliable" también llega, y en orden.

signal sala_lista(codigo: String)     ## ya está la sala creada (anfitrión) o ya estoy dentro
signal fallo_sala(texto: String)      ## el repetidor no deja (no existe, llena...)

const RUTA := "/wolf-party"

var codigo := ""
var texto_error := ""                 ## por qué se ha cerrado, si se sabe

var _ws := WebSocketPeer.new()
var _anfitrion := false
var _id := 0
var _estado := MultiplayerPeer.CONNECTION_DISCONNECTED
var _pedido := {}                     # lo que se manda al abrirse (crear o unirse)
var _pedido_hecho := false
var _entrada: Array = []              # [de quién, PackedByteArray]
var _destino := 0
var _modo := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _canal := 0
var _rechazar := false
var _otros := {}                      # (anfitrión) los que están conectados


## La dirección del WebSocket a partir de la del Backend (https://... → wss://.../wolf-party).
static func url_de(servidor: String) -> String:
	var u := servidor.strip_edges().trim_suffix("/")
	if u.begins_with("https://"):
		u = "wss://" + u.substr(8)
	elif u.begins_with("http://"):
		u = "ws://" + u.substr(7)
	elif not u.begins_with("ws"):
		u = "wss://" + u
	return u + RUTA


## Crea una sala en el repetidor: este equipo será el anfitrión.
func crear(servidor: String, publica: bool, nombre: String) -> Error:
	_anfitrion = true
	_id = 1
	_pedido = {"t": "crear", "publica": publica, "nombre": nombre}
	return _abrir(servidor)


## Entra en la sala "su_codigo" del repetidor.
func unirse(servidor: String, su_codigo: String) -> Error:
	_anfitrion = false
	_id = randi_range(2, 0x7fffffff)   # hasta que el repetidor dé el de verdad
	_pedido = {"t": "unirse", "codigo": su_codigo}
	return _abrir(servidor)


## (anfitrión) Lo que sale en la lista de salas públicas.
func mandar_estado(jugadores: int, en_partida: bool, nombre: String) -> void:
	if _anfitrion and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify({"t": "estado", "jugadores": jugadores, "en_partida": en_partida, "nombre": nombre}))


func _abrir(servidor: String) -> Error:
	_ws.inbound_buffer_size = 4 << 20
	_ws.outbound_buffer_size = 4 << 20
	_ws.max_queued_packets = 16384
	var err := _ws.connect_to_url(url_de(servidor))
	_estado = MultiplayerPeer.CONNECTION_CONNECTING if err == OK else MultiplayerPeer.CONNECTION_DISCONNECTED
	return err


# --- MultiplayerPeer -------------------------------------------------------------------------------------------------

func _poll() -> void:
	if _estado == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	_ws.poll()
	var estado_ws := _ws.get_ready_state()
	if estado_ws == WebSocketPeer.STATE_OPEN and not _pedido_hecho:
		_pedido_hecho = true
		_ws.send_text(JSON.stringify(_pedido))
	while _ws.get_available_packet_count() > 0:     # también lo que llegó justo antes de cerrarse (el porqué)
		var p := _ws.get_packet()
		if _ws.was_string_packet():
			_control(p.get_string_from_utf8())
		elif p.size() >= 4 and _estado == MultiplayerPeer.CONNECTION_CONNECTED:
			_entrada.append([p.decode_s32(0), p.slice(4)])
	if estado_ws == WebSocketPeer.STATE_CLOSED:
		_se_cierra()


func _control(texto: String) -> void:
	var m: Variant = JSON.parse_string(texto)
	if not (m is Dictionary):
		return
	match m.get("t"):
		"creada":
			codigo = String(m.get("codigo", ""))
			_estado = MultiplayerPeer.CONNECTION_CONNECTED
			sala_lista.emit(codigo)
		"unido":
			codigo = String(m.get("codigo", ""))
			_id = int(m.get("id", 0))
			_estado = MultiplayerPeer.CONNECTION_CONNECTED
			sala_lista.emit(codigo)
			peer_connected.emit(1)
		"error":
			texto_error = String(m.get("texto", "El servidor no deja."))
			fallo_sala.emit(texto_error)
		"entra":
			var id := int(m.get("id", 0))
			if _rechazar:
				_ws.send_text(JSON.stringify({"t": "echar", "id": id}))
			elif id > 1:
				_otros[id] = true
				peer_connected.emit(id)
		"sale":
			var id := int(m.get("id", 0))
			if _otros.erase(id):
				peer_disconnected.emit(id)


func _se_cierra() -> void:
	if _estado == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	if texto_error == "":
		match _ws.get_close_code():
			4000: texto_error = "El anfitrión ha cerrado la partida."
			4001: texto_error = "El servidor está lleno de partidas. Prueba en un rato."
			4002: texto_error = "No hay ninguna partida con ese código."
			4003: texto_error = "La partida está llena."
			4004: texto_error = "El anfitrión te ha echado de la partida."
			-1: texto_error = "No se ha podido conectar con el servidor de internet."
			_: texto_error = "Se ha cortado la conexión con el servidor de internet."
	var estaba := _estado
	_estado = MultiplayerPeer.CONNECTION_DISCONNECTED
	_entrada.clear()
	if estaba == MultiplayerPeer.CONNECTION_CONNECTED:
		if _anfitrion:
			for id: int in _otros.keys():
				peer_disconnected.emit(id)
		else:
			peer_disconnected.emit(1)
	_otros.clear()


func _close() -> void:
	_ws.close(1000, "fuera")
	_estado = MultiplayerPeer.CONNECTION_DISCONNECTED
	_entrada.clear()
	_otros.clear()


func _disconnect_peer(peer: int, _force: bool) -> void:
	if _anfitrion and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify({"t": "echar", "id": peer}))


func _get_available_packet_count() -> int:
	return _entrada.size()


func _get_packet_script() -> PackedByteArray:
	if _entrada.is_empty():
		return PackedByteArray()
	return _entrada.pop_front()[1]


func _get_packet_peer() -> int:
	return _entrada[0][0] if not _entrada.is_empty() else 0


func _get_packet_channel() -> int:
	return 0


func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _put_packet_script(datos: PackedByteArray) -> Error:
	if _estado != MultiplayerPeer.CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	var p := PackedByteArray()
	p.resize(4)
	p.encode_s32(0, _destino if _anfitrion else 1)
	p.append_array(datos)
	return _ws.put_packet(p)


func _get_max_packet_size() -> int:
	return 256 * 1024


func _set_target_peer(peer: int) -> void:
	_destino = peer


func _get_unique_id() -> int:
	return _id


func _is_server() -> bool:
	return _anfitrion


func _is_server_relay_supported() -> bool:
	return true


func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _estado


func _set_transfer_channel(c: int) -> void:
	_canal = c


func _get_transfer_channel() -> int:
	return _canal


func _set_transfer_mode(m: MultiplayerPeer.TransferMode) -> void:
	_modo = m


func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _modo


func _set_refuse_new_connections(si: bool) -> void:
	_rechazar = si


func _is_refusing_new_connections() -> bool:
	return _rechazar
