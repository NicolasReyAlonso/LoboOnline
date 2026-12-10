class_name SalasInternet
extends Node
## La lista de salas públicas de Wolf Party por internet: se la pide cada CADA s al Backend (GET /wolf-party/salas)
## mientras se está en la pantalla de la sala. El Backend, en el plan gratis de Render, se duerme si nadie lo usa: la
## primera vez puede tardar casi un minuto en contestar ("despertando").

signal cambiadas                      ## han llegado salas nuevas o ha cambiado el estado

const CADA := 4.0                     ## s entre peticiones
const DESPERTANDO_TRAS := 2.5         ## s sin respuesta a partir de los que se dice que se está despertando

enum Estado { PARADO, BUSCANDO, DESPERTANDO, LISTO, SIN_SERVIDOR }

## Las públicas: [{"codigo", "nombre", "jugadores", "max", "en_partida"}], de la más llena a la más vacía.
var salas: Array = []
var estado := Estado.PARADO

var _http := HTTPRequest.new()
var _buscando := false
var _esperando := false
var _desde := 0.0                     # s desde la última petición (o desde que se mandó la que se espera)


func _ready() -> void:
	_http.timeout = 90.0              # lo que puede tardar en despertarse
	_http.request_completed.connect(_al_llegar)
	add_child(_http)


func buscar(si: bool) -> void:
	if si == _buscando:
		return
	_buscando = si
	if si:
		_desde = CADA
		if estado == Estado.PARADO:
			_poner(Estado.BUSCANDO)
	elif not _esperando:
		_poner(Estado.PARADO)


func _process(delta: float) -> void:
	if not _buscando:
		return
	_desde += delta
	if _esperando:
		if _desde > DESPERTANDO_TRAS and estado == Estado.BUSCANDO:
			_poner(Estado.DESPERTANDO)
		return
	if _desde >= CADA:
		_desde = 0.0
		var url := ServidorLobo.servidor.strip_edges().trim_suffix("/") + PeerRepetidor.RUTA + "/salas"
		_esperando = _http.request(url) == OK
		if not _esperando:
			_poner(Estado.SIN_SERVIDOR)


func _al_llegar(resultado: int, codigo: int, _cabeceras: PackedStringArray, cuerpo: PackedByteArray) -> void:
	_esperando = false
	_desde = 0.0
	if not _buscando:
		_poner(Estado.PARADO)
		return
	var d: Variant = JSON.parse_string(cuerpo.get_string_from_utf8()) if codigo == 200 else null
	if resultado != HTTPRequest.RESULT_SUCCESS or not (d is Dictionary) or not (d.get("salas") is Array):
		salas = []
		_poner(Estado.SIN_SERVIDOR)
		return
	var nuevas: Array = []
	for s: Variant in d.salas:
		if s is Dictionary:
			nuevas.append({"codigo": String(s.get("codigo", "")), "nombre": String(s.get("nombre", "")).left(40),
				"jugadores": int(s.get("jugadores", 0)), "max": int(s.get("max", Red.MAX_JUGADORES)),
				"en_partida": bool(s.get("en_partida", false))})
	var cambio := nuevas != salas or estado != Estado.LISTO
	salas = nuevas
	estado = Estado.LISTO
	if cambio:
		cambiadas.emit()


func _poner(e: Estado) -> void:
	if e != estado:
		estado = e
		cambiadas.emit()
