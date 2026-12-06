extends Node
## Autoload `ServidorLobo`: la conexión del modo clásico con el servidor de LoboOnline, el mismo que usa la web, así
## que en una sala pueden jugar a la vez jugadores de Godot y del navegador. Hace lo que `GameService` en Angular:
## guarda el último `room:state`, el chat y la sesión para volver a la sala si se corta.
## El contrato de eventos está en `Backend/src/protocol.ts`. Solo conecta al entrar en el modo clásico.

signal conexion_cambiada(estado: ClienteSocketIO.Estado)
signal sala_cambiada(sala: Dictionary)            ## {} al salir de la sala
signal chat_recibido(mensaje: Dictionary)
signal chat_cambiado(mensajes: Array)             ## historial completo (al entrar o al cambiar lo que se lee)
signal aviso(texto: String)                       ## expulsado, sesión abierta en otro sitio, sala perdida…

const SERVIDOR_POR_DEFECTO := "https://lobo-online-backend.onrender.com"
const MAX_MENSAJES := 300

var cliente := ClienteSocketIO.new()
var servidor := SERVIDOR_POR_DEFECTO
var nombre := ""                      ## el último que se usó, para no escribirlo cada vez
var sesion := {}                      ## {code, playerId, token} mientras se está en una sala
var sala := {}                        ## último RoomState
var mensajes: Array = []
var _desfase_ms := 0.0                # serverTime - reloj local
var _fichero := "user://clasico.cfg"
var _servidor_guardado := SERVIDOR_POR_DEFECTO


func _ready() -> void:
	cliente.name = "Cliente"
	add_child(cliente)
	cliente.estado_cambiado.connect(_al_cambiar_conexion)
	cliente.evento.connect(_al_recibir)
	# Para probar: godot … -- --servidor=http://localhost:3000 --perfil=2 (otro jugador en el mismo equipo)
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--perfil="):
			_fichero = "user://clasico_%s.cfg" % arg.get_slice("=", 1).validate_filename()
	_cargar()
	for arg in args:
		if arg.begins_with("--servidor="):
			servidor = arg.get_slice("=", 1)   # solo esta vez: no se guarda


# ---------------------------------------------------------------------------------------------------------------------
# Conexión
# ---------------------------------------------------------------------------------------------------------------------

func conectar() -> void:
	if cliente.estado == ClienteSocketIO.Estado.DESCONECTADO or cliente.url != servidor:
		cliente.conectar(servidor)


func desconectar() -> void:
	cliente.desconectar()


func conectado() -> bool:
	return cliente.estado == ClienteSocketIO.Estado.CONECTADO


func cambiar_servidor(direccion: String) -> void:
	direccion = direccion.strip_edges()
	if direccion.is_empty():
		direccion = SERVIDOR_POR_DEFECTO
	if direccion == servidor:
		return
	servidor = direccion
	_servidor_guardado = direccion
	_guardar()
	if cliente.estado != ClienteSocketIO.Estado.DESCONECTADO:
		cliente.conectar(servidor)


# ---------------------------------------------------------------------------------------------------------------------
# Salas. Todas devuelven {ok: true, data?} o {ok: false, code, error}, como los acks del servidor. Usar con await.
# ---------------------------------------------------------------------------------------------------------------------

## `publica`: que salga en «Buscar partidas» desde el principio.
func crear_sala(con_nombre: String, publica := false) -> Dictionary:
	return await _entrar("room:create", {"name": con_nombre, "isPublic": publica})


func unirse(codigo: String, con_nombre: String) -> Dictionary:
	return await _entrar("room:join", {"code": codigo.strip_edges().to_upper(), "name": con_nombre})


func salir_de_sala() -> void:
	await pedir("room:leave")
	_olvidar_sala()


## Buscar partidas: {ok: true, data: [{code, hostName, hostAvatar, players, minPlayers, maxPlayers}, …]}, las más
## llenas primero. No hace falta estar en una sala.
func listar_salas() -> Dictionary:
	return await pedir("rooms:list")


## El anfitrión hace la sala pública (sale en «Buscar partidas») o privada (solo con el código).
func cambiar_visibilidad(publica: bool) -> Dictionary:
	return await pedir("room:visibility", {"isPublic": publica})


func cambiar_avatar(avatar: String) -> Dictionary:
	return await pedir("room:avatar", {"avatar": avatar})


func expulsar(id_jugador: String) -> Dictionary:
	return await pedir("room:kick", {"playerId": id_jugador})


func cambiar_ajustes(cambios: Dictionary) -> Dictionary:
	return await pedir("room:settings", cambios)


func empezar_partida() -> Dictionary:
	return await pedir("game:start")


func volver_al_lobby() -> Dictionary:
	return await pedir("room:lobby")


## `accion` es un GameAction: {"type": "vote", "target": id}, {"type": "witch", "heal": true, "poison": null}…
func actuar(accion: Dictionary) -> Dictionary:
	return await pedir("game:action", accion)


func enviar_chat(canal: String, texto: String) -> Dictionary:
	return await pedir("chat:send", {"channel": canal, "text": texto})


func pedir(evento: String, datos: Variant = null) -> Dictionary:
	var res := await cliente.pedir(evento, datos)
	if res.is_empty() or not res[0] is Dictionary:
		return {"ok": false, "code": "sin_conexion", "error": "No hay conexión con el servidor. Inténtalo de nuevo."}
	return res[0]


# ---------------------------------------------------------------------------------------------------------------------
# Consultas
# ---------------------------------------------------------------------------------------------------------------------

## Se guarda para no tener que escribirlo cada vez.
func recordar_nombre(con_nombre: String) -> void:
	nombre = con_nombre.strip_edges()
	_guardar()


func en_sala() -> bool:
	return not sala.is_empty()


func soy_anfitrion() -> bool:
	return en_sala() and sala.get("hostId") == sala.get("youId")


## Hora del servidor en ms, para las cuentas atrás (el reloj del móvil puede ir desfasado).
func ahora_servidor() -> float:
	return Time.get_unix_time_from_system() * 1000.0 + _desfase_ms


func nombre_de(id_jugador: String) -> String:
	for p in sala.get("players", []):
		if p.id == id_jugador:
			return p.name
	var partida: Variant = sala.get("game")
	if partida is Dictionary:
		for p in partida.get("players", []):
			if p.id == id_jugador:
				return p.name
	return "¿?"


# ---------------------------------------------------------------------------------------------------------------------
# Internos
# ---------------------------------------------------------------------------------------------------------------------

func _entrar(evento: String, datos: Dictionary) -> Dictionary:
	nombre = str(datos.name)
	var res := await pedir(evento, datos)
	if res.ok:
		sesion = res.data
	_guardar()
	return res


func _al_cambiar_conexion(estado: ClienteSocketIO.Estado) -> void:
	conexion_cambiada.emit(estado)
	if estado == ClienteSocketIO.Estado.CONECTADO and not sesion.is_empty():
		_volver_a_la_sala()


## Tras (re)conectar, recupera la sala guardada.
func _volver_a_la_sala() -> void:
	var res := await pedir("room:rejoin", {"code": sesion.code, "token": sesion.token})
	if res.ok:
		sesion = res.data
		_guardar()
	elif res.code != "sin_conexion":
		_olvidar_sala(res.error)   # la sala ya no existe o nos han echado


func _al_recibir(evento: String, datos: Array) -> void:
	var dato: Variant = datos[0] if not datos.is_empty() else null
	match evento:
		"room:state":
			if dato is Dictionary:
				_desfase_ms = float(dato.get("serverTime", 0.0)) - Time.get_unix_time_from_system() * 1000.0
				sala = dato
				sala_cambiada.emit(sala)
		"chat:message":
			if dato is Dictionary:
				mensajes.append(dato)
				if mensajes.size() > MAX_MENSAJES:
					mensajes = mensajes.slice(-MAX_MENSAJES)
				chat_recibido.emit(dato)
		"chat:history":
			if dato is Array:
				mensajes = dato
				chat_cambiado.emit(mensajes)
		"room:kicked":
			_olvidar_sala("El anfitrión te ha expulsado de la sala.")
		"room:replaced":
			_olvidar_sala("Has abierto esta partida en otro dispositivo.")


func _olvidar_sala(texto := "") -> void:
	sesion = {}
	sala = {}
	mensajes = []
	_guardar()
	sala_cambiada.emit(sala)
	if not texto.is_empty():
		aviso.emit(texto)


func _cargar() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_fichero) != OK:
		return
	_servidor_guardado = cfg.get_value("clasico", "servidor", SERVIDOR_POR_DEFECTO)
	servidor = _servidor_guardado
	nombre = cfg.get_value("clasico", "nombre", "")
	var s: Variant = cfg.get_value("clasico", "sesion", {})
	sesion = s if s is Dictionary and s.has("code") and s.has("token") else {}


func _guardar() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("clasico", "servidor", _servidor_guardado)
	cfg.set_value("clasico", "nombre", nombre)
	cfg.set_value("clasico", "sesion", sesion)
	cfg.save(_fichero)
