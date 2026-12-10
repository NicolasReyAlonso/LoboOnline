class_name SalasLan
extends Node
## Las partidas de Wolf Party en la red local, sin servidor de por medio: el anfitrión anuncia la suya cada segundo por
## UDP (a toda la red y a este mismo equipo) y los demás lo escuchan.
##  - Una sala pública sale en la lista de "Partidas en tu red".
##  - Una privada no sale: solo se anuncia la huella de su código (no el código), para que quien lo escriba la encuentre
##    sin tener que saber la IP. Desde fuera de la red hace falta la IP del anfitrión, y el código igual.
## El código lo comprueba de verdad el servidor al presentarse cada uno (Red._presentarse).

signal cambiadas                      ## ha aparecido, cambiado o desaparecido alguna sala

const PUERTO := 7778                  ## el primero de los anuncios (el de la partida es Red.PUERTO)
const PUERTOS := 8                    ## se anuncia en PUERTO..PUERTO+7: varios juegos en un equipo no oyen en el mismo
const CADA := 1.0                     ## s entre anuncios
const CADUCA := 3.5                   ## s sin oír a una sala para quitarla de la lista
const LETRAS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"   # sin 0/O ni 1/I, que se confunden
const LARGO := 6

## Las que se oyen: "ip:puerto" -> {"ip", "puerto", "nombre", "jugadores", "max", "publica", "huella", "en_partida", "visto"}.
var salas := {}

var _oido := PacketPeerUDP.new()
var _voz := PacketPeerUDP.new()
var _escuchando := false
var _anunciar := false
var _desde_anuncio := 0.0


## Un código nuevo para una sala.
static func codigo_nuevo() -> String:
	var r := ""
	for _i in LARGO:
		r += LETRAS[randi() % LETRAS.length()]
	return r


## El código como lo escribe la gente: en mayúsculas y sin espacios ni guiones.
static func limpiar(c: String) -> String:
	return c.strip_edges().to_upper().replace(" ", "").replace("-", "").left(LARGO)


## Lo que se anuncia de un código: se reconoce, pero no se puede sacar el código de ahí.
static func huella(c: String) -> String:
	return ("wolf-party:" + limpiar(c)).sha256_text().left(16)


func _ready() -> void:
	_voz.set_broadcast_enabled(true)


## Empieza o deja de oír los anuncios (en la pantalla de la sala, mientras no se está en una).
func escuchar(si: bool) -> void:
	if si == _escuchando:
		return
	_escuchando = si
	if si:
		_escuchando = false
		for k in PUERTOS:
			if _oido.bind(PUERTO + k, "0.0.0.0") == OK:
				_escuchando = true
				break
		if not _escuchando:
			push_warning("SalasLan: no se puede escuchar en los puertos %d-%d" % [PUERTO, PUERTO + PUERTOS - 1])
	else:
		_oido.close()
		salas.clear()
		cambiadas.emit()


## (anfitrión) Empieza o deja de anunciar la sala de este equipo.
func anunciar(si: bool) -> void:
	_anunciar = si
	_desde_anuncio = CADA


## La sala pública o privada cuyo código es "c", si se oye: {} si no.
func buscar_codigo(c: String) -> Dictionary:
	var h := huella(c)
	for s: Dictionary in salas.values():
		if s.huella == h:
			return s
	return {}


## Las públicas, de la más llena a la más vacía.
func publicas() -> Array:
	var r := salas.values().filter(func(s: Dictionary) -> bool: return s.publica)
	r.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.jugadores > b.jugadores)
	return r


func _process(delta: float) -> void:
	if _anunciar:
		_desde_anuncio += delta
		if _desde_anuncio >= CADA:
			_desde_anuncio = 0.0
			_mandar_anuncio()
	if _escuchando:
		_oir()


func _mandar_anuncio() -> void:
	var anfitrion: Dictionary = Red.jugadores.get(1, {})
	var datos := {"wp": "sala", "v": 1, "nombre": "Sala de %s" % anfitrion.get("nick", "?"),
		"jugadores": Red.jugadores.size(), "max": Red.MAX_JUGADORES, "puerto": Red.puerto_abierto,
		"publica": Red.sala.get("publica", true), "huella": huella(Red.sala.get("codigo", "")), "en_partida": Red.en_partida}
	if not Red.sala.get("publica", true):
		datos.nombre = ""             # una privada no dice de quién es
	var bytes := JSON.stringify(datos).to_utf8_buffer()
	for destino: String in ["255.255.255.255", "127.0.0.1"]:
		for k in PUERTOS:
			_voz.set_dest_address(destino, PUERTO + k)
			_voz.put_packet(bytes)


func _oir() -> void:
	var ahora := Time.get_ticks_msec() / 1000.0
	var cambio := false
	while _oido.get_available_packet_count() > 0:
		var bytes := _oido.get_packet()
		var ip := _oido.get_packet_ip()
		var d: Variant = JSON.parse_string(bytes.get_string_from_utf8())
		if not (d is Dictionary) or d.get("wp") != "sala" or int(d.get("v", 0)) != 1:
			continue
		var clave := "%s:%d" % [ip, int(d.get("puerto", 0))]
		var s := {"ip": ip, "puerto": int(d.get("puerto", Red.PUERTO)), "nombre": String(d.get("nombre", "")).left(40),
			"jugadores": int(d.get("jugadores", 0)), "max": int(d.get("max", Red.MAX_JUGADORES)),
			"publica": bool(d.get("publica", false)), "huella": String(d.get("huella", "")),
			"en_partida": bool(d.get("en_partida", false))}
		# la misma sala oída por la red y por 127.0.0.1: una sola
		for otra: String in salas.keys():
			if otra != clave and salas[otra].huella == s.huella and salas[otra].puerto == s.puerto:
				if ip.begins_with("127."):
					clave = otra
					s.ip = salas[otra].ip
				else:
					salas.erase(otra)
		var antes: Dictionary = salas.get(clave, {})
		s.visto = ahora
		salas[clave] = s
		var sin_visto := antes.duplicate()
		sin_visto.erase("visto")
		var nuevo := s.duplicate()
		nuevo.erase("visto")
		if sin_visto != nuevo:
			cambio = true
	for clave: String in salas.keys():
		if ahora - float(salas[clave].visto) > CADUCA:
			salas.erase(clave)
			cambio = true
	if cambio:
		cambiadas.emit()
