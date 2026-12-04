class_name ClienteSocketIO
extends Node
## Cliente mínimo de Socket.IO sobre WebSocket, para hablar con el servidor de LoboOnline igual que la web
## (socket.io-client). Implementa lo que usa ese servidor: Engine.IO 4 solo por WebSocket, el espacio de nombres "/",
## eventos en JSON y respuestas (acks). No hace falta tocar el servidor.
##
## Paquetes de texto: el primer carácter es el tipo de Engine.IO (0 abrir, 1 cerrar, 2 ping, 3 pong, 4 mensaje) y,
## en los mensajes, el segundo el de Socket.IO (0 conectar, 1 desconectar, 2 evento, 3 respuesta, 4 error al conectar),
## seguido del id de respuesta si lo hay y del JSON:  42["room:state",{...}] · 425["room:join",{...}] · 435[{"ok":true}]

signal estado_cambiado(estado: Estado)
signal evento(nombre: String, datos: Array)

enum Estado { DESCONECTADO, CONECTANDO, CONECTADO }

const ESPERA_RESPUESTA := 8.0       ## segundos para que el servidor conteste a una petición
const ESPERA_CONEXION := 75.0       ## el servidor gratuito de Render tarda en despertar
const REINTENTO_MIN := 1.0
const REINTENTO_MAX := 10.0
const TAMANO_MAXIMO := 1 << 20      ## como `maxHttpBufferSize` del servidor (1 MB)

var estado := Estado.DESCONECTADO
var url := ""                        ## la del servidor tal cual (https://… o http://localhost:3000)
var reconectar := true               ## si se cae, vuelve a intentarlo solo
var motivo := ""                     ## por qué se cortó la última vez

var _ws: WebSocketPeer
var _desde := 0.0                    # cuándo se abrió el WebSocket o llegó lo último del servidor (s)
var _silencio_maximo := 45.0         # pingInterval + pingTimeout que manda el servidor
var _siguiente_id := 0
var _pendientes := {}                # id -> Respuesta
var _cola: PackedStringArray = []    # lo que se manda mientras se conecta
var _reintento_en := -1.0
var _espera := REINTENTO_MIN


class Respuesta:
	signal lista(datos: Array)
	var limite := 0.0


## Empieza a conectar (y a reconectar si se cae, mientras `reconectar` esté a true).
func conectar(direccion: String) -> void:
	url = direccion
	reconectar = true
	_espera = REINTENTO_MIN
	if _ws:
		_cerrar("", false)
	_abrir()


## Cierra la conexión y deja de reintentar.
func desconectar() -> void:
	reconectar = false
	if _ws:
		if estado == Estado.CONECTADO:
			_enviar("41")
		_cerrar("", false)
	_reintento_en = -1.0
	_poner_estado(Estado.DESCONECTADO)


## Manda un evento sin esperar respuesta. `datos` null = sin argumentos.
func emitir(nombre: String, datos: Variant = null) -> void:
	_enviar_o_guardar("42" + _json(nombre, datos))


## Manda un evento y espera la respuesta del servidor: los argumentos del ack, o [] si no llega (sin conexión o
## tiempo agotado). Usar con await.
func pedir(nombre: String, datos: Variant = null) -> Array:
	if estado == Estado.DESCONECTADO and _reintento_en < 0.0:
		return []
	var id := _siguiente_id
	_siguiente_id += 1
	var r := Respuesta.new()
	r.limite = _ahora() + ESPERA_RESPUESTA
	_pendientes[id] = r
	_enviar_o_guardar("42%d%s" % [id, _json(nombre, datos)])
	return await r.lista


## ws(s)://…/socket.io/?EIO=4&transport=websocket a partir de la dirección del servidor.
static func url_websocket(direccion: String) -> String:
	var u := direccion.strip_edges().trim_suffix("/")
	if u.begins_with("https://"):
		u = "wss://" + u.substr(8)
	elif u.begins_with("http://"):
		u = "ws://" + u.substr(7)
	elif not (u.begins_with("ws://") or u.begins_with("wss://")):
		var local := u.begins_with("localhost") or u.begins_with("127.") or u.begins_with("192.168.") or u.begins_with("10.")
		u = ("ws://" if local else "wss://") + u
	return u + "/socket.io/?EIO=4&transport=websocket"


func _process(_delta: float) -> void:
	if _ws == null:
		if _reintento_en >= 0.0 and _ahora() >= _reintento_en:
			_abrir()
	else:
		_ws.poll()
		match _ws.get_ready_state():
			WebSocketPeer.STATE_OPEN:
				while _ws and _ws.get_available_packet_count() > 0:
					_recibir(_ws.get_packet().get_string_from_utf8())
				if _ws and _ahora() - _desde > (_silencio_maximo if estado == Estado.CONECTADO else ESPERA_CONEXION):
					_cerrar("El servidor no responde.")
			WebSocketPeer.STATE_CONNECTING:
				if _ahora() - _desde > ESPERA_CONEXION:
					_cerrar("No se ha podido conectar con el servidor.")
			WebSocketPeer.STATE_CLOSED:
				_cerrar("No se ha podido conectar con el servidor." if estado == Estado.CONECTANDO
					else "Se ha perdido la conexión (%d)." % _ws.get_close_code())
	_caducar()


func _abrir() -> void:
	_reintento_en = -1.0
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = TAMANO_MAXIMO
	_ws.outbound_buffer_size = TAMANO_MAXIMO
	_ws.max_queued_packets = 4096
	_desde = _ahora()
	_poner_estado(Estado.CONECTANDO)
	var error := _ws.connect_to_url(url_websocket(url))
	if error != OK:
		_cerrar("Dirección del servidor no válida.")


func _recibir(texto: String) -> void:
	if texto.is_empty():
		return
	_desde = _ahora()
	match texto[0]:
		"0":   # abierto: {"sid", "pingInterval", "pingTimeout", "maxPayload"}
			var datos: Variant = JSON.parse_string(texto.substr(1))
			if datos is Dictionary:
				_silencio_maximo = (float(datos.get("pingInterval", 25000)) + float(datos.get("pingTimeout", 20000))) / 1000.0
			_enviar("40")   # entrar en el espacio de nombres "/"
		"1":
			_cerrar("El servidor ha cerrado la conexión.")
		"2":
			_enviar("3")
		"4":
			if texto.length() >= 2:
				_mensaje(texto[1], texto.substr(2))


func _mensaje(tipo: String, resto: String) -> void:
	match tipo:
		"0":
			_poner_estado(Estado.CONECTADO)
			_espera = REINTENTO_MIN
			motivo = ""
			for p in _cola:
				_enviar(p)
			_cola.clear()
		"1":
			_cerrar("El servidor ha cerrado la sesión.")
		"4":
			var datos: Variant = JSON.parse_string(resto)
			_cerrar(str(datos.get("message", "Conexión rechazada.")) if datos is Dictionary else "Conexión rechazada.")
		"2", "3":
			var i := 0
			while i < resto.length() and resto[i] >= "0" and resto[i] <= "9":
				i += 1
			var id := int(resto.substr(0, i)) if i > 0 else -1
			var lista: Variant = JSON.parse_string(resto.substr(i))
			if not lista is Array:
				return
			if tipo == "3":
				var r: Respuesta = _pendientes.get(id)
				if r:
					_pendientes.erase(id)
					r.lista.emit(lista)
			elif not lista.is_empty():
				evento.emit(str(lista[0]), lista.slice(1))


func _cerrar(por: String, reintentar := true) -> void:
	if _ws:
		_ws.close()
		_ws = null
	motivo = por
	_cola.clear()
	var antes := _pendientes
	_pendientes = {}
	for r: Respuesta in antes.values():
		r.lista.emit([])
	if reintentar and reconectar:
		_reintento_en = _ahora() + _espera
		_espera = minf(_espera * 2.0, REINTENTO_MAX)
		_poner_estado(Estado.CONECTANDO)
	else:
		_poner_estado(Estado.DESCONECTADO)


func _caducar() -> void:
	if _pendientes.is_empty():
		return
	var ahora := _ahora()
	for id in _pendientes.keys():
		var r: Respuesta = _pendientes[id]
		if ahora >= r.limite:
			_pendientes.erase(id)
			r.lista.emit([])


func _enviar_o_guardar(paquete: String) -> void:
	if estado == Estado.CONECTADO:
		_enviar(paquete)
	else:
		_cola.append(paquete)


func _enviar(paquete: String) -> void:
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(paquete)


func _poner_estado(nuevo: Estado) -> void:
	if nuevo != estado:
		estado = nuevo
		estado_cambiado.emit(nuevo)


static func _json(nombre: String, datos: Variant) -> String:
	return JSON.stringify([nombre] if datos == null else [nombre, datos])


static func _ahora() -> float:
	return Time.get_ticks_msec() / 1000.0
