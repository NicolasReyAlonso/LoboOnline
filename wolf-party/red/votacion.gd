class_name Votacion
extends Node
## La votación del campanario. La abre el servidor cuando un elfo da con la azada a la campana de la torre del reloj
## (ReglasPartida): durante DURA_S segundos, o hasta que hayan votado todos los vivos, el reloj se para, nadie se mueve y
## sale un panel con un chat para hablar y acusar y la lista de los vivos para votar a quién se echa del pueblo (o a
## nadie). Al acabar, el más votado muere; con empate, o si gana «Nadie», no se echa a nadie.
## Solo de día y una vez al día. Escriben y votan solo los vivos; los muertos lo ven.
##
## Lo lleva el servidor: los demás le mandan lo que dicen y lo que votan (_decir, _votar) y él, después de comprobarlo,
## se lo manda a todos (_dicho, _poner_recuento). Va dentro de ReglasPartida, con el mismo nombre en todos los equipos.

signal abierta_cambiada(si: bool)

const DURA_S := 60.0
const MAX_TEXTO := 160                ## caracteres de cada mensaje del chat
const CIERRE_S := 1.5                 ## s que se espera tras el último voto, para que se vea
const CUENTA := 10                    ## los últimos s suenan uno a uno
const NADIE := 0                      ## el voto de no echar a nadie

var reglas: ReglasPartida
var abierta := false
var hoy := false                      ## (servidor) hoy ya ha habido una (lo pone a false el amanecer)
var queda := 0.0                      ## s que le quedan

var _votos := {}                      # (servidor) peer -> peer votado (NADIE: nadie)
var _recuento := {}                   # peer votado -> votos (lo manda el servidor)
var _mio := -1                        # lo que he votado yo (-1: nada aún)
var _tic := -1                        # el último segundo de la cuenta atrás que ha sonado
var _cierre := -1.0                   # (servidor) >= 0: han votado todos, se cierra en tanto
var _capa: CanvasLayer
var _tiempo: Label
var _chat: RichTextLabel
var _escribir: LineEdit
var _enviar: Button
var _lista: VBoxContainer


func _init() -> void:
	name = "Votacion"


# --- en el servidor ----------------------------------------------------------------------------------------------------

## (servidor) Por qué no puede abrir ahora una votación "quien" ("" si puede).
func por_que_no(quien: Personaje) -> String:
	if abierta:
		return "Ya se está votando."
	if reglas.terminada:
		return "La partida ha acabado."
	if ReglasPartida.noche:
		return "De noche no se vota."
	if hoy:
		return "Hoy ya se ha votado: hasta mañana no se puede otra vez."
	if quien == null or quien.muerto:
		return "Los muertos no tocan campanas."
	return ""


## (servidor) Abre la votación en todos; la ha pedido "quien" (su peer).
func abrir(quien: int) -> void:
	if abierta or not multiplayer.is_server():
		return
	hoy = true
	_votos.clear()
	_cierre = -1.0
	if reglas.ciclo:
		reglas.ciclo.parar(true)
	if Red.activa():
		_abrir.rpc(quien, DURA_S)
	_abrir(quien, DURA_S)


func _process(delta: float) -> void:
	if not abierta:
		return
	queda = maxf(queda - delta, 0.0)
	var s := ceili(queda)
	if s != _tic:
		_tic = s
		if s > 0 and s <= CUENTA:
			Sonidos.avisar(&"partida_cuenta")
	if _tiempo:
		_tiempo.text = "%d s" % ceili(queda)
	_congelar(true)                   # por si algo lo ha soltado (el menú de Esc)
	if not multiplayer.is_server():
		return
	if _cierre >= 0.0:
		_cierre -= delta
		if _cierre <= 0.0:
			_terminar()
			return
	if queda <= 0.0:
		_terminar()


# el que más votos tiene, si no hay empate (NADIE si no se echa a nadie)
func _echado() -> int:
	var mas := 0
	var quien := NADIE
	var empate := false
	for votado: int in _recuento:
		var n: int = _recuento[votado]
		if n > mas:
			mas = n
			quien = votado
			empate = false
		elif n == mas:
			empate = true
	return NADIE if empate or mas == 0 else quien


func _terminar() -> void:
	_cierre = -1.0
	var echado := _echado()
	if Red.activa():
		_cerrar.rpc(echado)
	_cerrar(echado)
	if reglas.ciclo:
		reglas.ciclo.parar(false)
	var p := reglas.partida.personaje_de(echado)
	if p and not p.muerto:
		reglas.echar(p)


func _puede_hablar(peer: int) -> bool:
	var p := reglas.partida.personaje_de(peer)
	return p != null and not p.muerto


func _oir(peer: int, texto: String) -> void:
	texto = texto.strip_edges().left(MAX_TEXTO)
	if not abierta or texto == "" or not _puede_hablar(peer):
		return
	if Red.activa():
		_dicho.rpc(peer, texto)
	_dicho(peer, texto)


func _anotar(peer: int, votado: int) -> void:
	if not abierta or not _puede_hablar(peer) or votado == peer:
		return
	if votado != NADIE and not _puede_hablar(votado):
		return                        # solo a los vivos
	_votos[peer] = votado
	var cuenta := {}
	for v: int in _votos.values():
		cuenta[v] = cuenta.get(v, 0) + 1
	if Red.activa():
		_poner_recuento.rpc(cuenta)
	_poner_recuento(cuenta)
	var vivos := reglas.partida.personajes().filter(func(o: Personaje) -> bool: return not o.muerto)
	if vivos.all(func(o: Personaje) -> bool: return _votos.has(ReglasPartida.peer_de(o))):
		_cierre = CIERRE_S


# --- lo que manda cada uno -------------------------------------------------------------------------------------------

## Dice algo en el chat (lo comprueba el servidor y se lo manda a todos).
func decir(texto: String) -> void:
	if multiplayer.is_server():
		_oir(1, texto)
	else:
		_decir.rpc_id(1, texto.left(MAX_TEXTO * 2))


## Vota a "votado" (su peer; NADIE: que no se eche a nadie). Se puede cambiar mientras dure.
func votar(votado: int) -> void:
	_mio = votado
	if multiplayer.is_server():
		_anotar(1, votado)
	else:
		_votar.rpc_id(1, votado)
	_pintar_lista()


@rpc("any_peer", "call_remote", "reliable")
func _decir(texto: String) -> void:
	if multiplayer.is_server():
		_oir(multiplayer.get_remote_sender_id(), texto)


@rpc("any_peer", "call_remote", "reliable")
func _votar(votado: int) -> void:
	if multiplayer.is_server():
		_anotar(multiplayer.get_remote_sender_id(), votado)


# --- en todos ----------------------------------------------------------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _abrir(quien: int, segundos: float) -> void:
	abierta = true
	queda = segundos
	_recuento = {}
	_mio = -1
	Sonidos.avisar(&"partida_votacion")
	_hacer_panel()
	_pintar_lista()
	_linea(-1, "%s ha tocado la campana: ¡a votar! Tenéis %d s." % [_nick(quien), roundi(segundos)])
	_congelar(true)
	if Red.opciones.has("wp-prueba"):
		print("VOTACION %d abierta por %d" % [Red.mi_id(), quien])
	abierta_cambiada.emit(true)


@rpc("authority", "call_remote", "reliable")
func _dicho(peer: int, texto: String) -> void:
	_linea(peer, texto)
	if Red.opciones.has("wp-prueba"):
		print("CHAT %d %d: %s" % [Red.mi_id(), peer, texto])


@rpc("authority", "call_remote", "reliable")
func _poner_recuento(cuenta: Dictionary) -> void:
	_recuento = cuenta
	Sonidos.avisar(&"partida_voto")
	_pintar_lista()
	if Red.opciones.has("wp-prueba"):
		print("VOTOS %d %s" % [Red.mi_id(), cuenta])


@rpc("authority", "call_remote", "reliable")
func _cerrar(echado: int) -> void:
	abierta = false
	if _capa:
		_capa.queue_free()
		_capa = null
	_congelar(false)
	reglas.avisar("La votación ha acabado: %s." % ("%s queda fuera del pueblo" % _nick(echado) if echado != NADIE
		else "no se echa a nadie"), &"partida_echado" if echado != NADIE else &"partida_nadie")
	if Red.opciones.has("wp-prueba"):
		print("VOTACION %d cerrada echado=%d" % [Red.mi_id(), echado])
	abierta_cambiada.emit(false)


# quieto y con el ratón suelto mientras se vota (los muertos siguen mirando, pero sin mover la cámara)
func _congelar(si: bool) -> void:
	var yo := reglas.partida.personaje_de(Red.mi_id())
	if yo:
		yo.controlable = not si
	var camara: Node = reglas.partida.entorno.camara
	if camara.bloqueada != si:
		camara.bloqueada = si


# --- el panel ----------------------------------------------------------------------------------------------------------

func _hacer_panel() -> void:
	if _capa:
		_capa.queue_free()
	_capa = CanvasLayer.new()
	_capa.layer = 4
	add_child(_capa)
	var fondo := ColorRect.new()
	fondo.color = Color(0.02, 0.03, 0.08, 0.55)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_capa.add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.theme = TemaLobo.tema()
	_capa.add_child(centro)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(900, 520)
	panel.add_theme_stylebox_override(&"panel", ReglasPartida.fondo_panel())
	centro.add_child(panel)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override(&"separation", 12)
	panel.add_child(caja)
	var cabeza := HBoxContainer.new()
	caja.add_child(cabeza)
	var titulo := TemaLobo.texto("Votación en el campanario", 28, TemaLobo.ACENTO)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabeza.add_child(titulo)
	_tiempo = TemaLobo.texto("", 28, TemaLobo.TEXTO)
	_tiempo.autowrap_mode = TextServer.AUTOWRAP_OFF
	cabeza.add_child(_tiempo)
	var vivo := _puede_hablar(Red.mi_id())
	caja.add_child(TemaLobo.texto("Hablad y votad a quién echar del pueblo. Con empate, o si gana «Nadie», no se echa a nadie."
		if vivo else "Estás muerto: puedes leer lo que dicen, pero no hablar ni votar.", 16, TemaLobo.APAGADO))
	var cuerpo := HBoxContainer.new()
	cuerpo.add_theme_constant_override(&"separation", 18)
	cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	caja.add_child(cuerpo)
	var izq := VBoxContainer.new()
	izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	izq.size_flags_stretch_ratio = 1.7
	cuerpo.add_child(izq)
	_chat = RichTextLabel.new()
	_chat.scroll_following = true
	_chat.selection_enabled = true
	_chat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat.add_theme_font_size_override(&"normal_font_size", 17)
	izq.add_child(_chat)
	var fila := HBoxContainer.new()
	izq.add_child(fila)
	_escribir = LineEdit.new()
	_escribir.placeholder_text = "Escribe y pulsa Intro…" if vivo else "Los muertos no hablan"
	_escribir.max_length = MAX_TEXTO
	_escribir.editable = vivo
	_escribir.custom_minimum_size.y = 44
	_escribir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_escribir.text_submitted.connect(func(_t: String) -> void: _mandar())
	fila.add_child(_escribir)
	_enviar = TemaLobo.boton("Enviar", 44)
	_enviar.disabled = not vivo
	_enviar.pressed.connect(_mandar)
	fila.add_child(_enviar)
	var der := VBoxContainer.new()
	der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	der.add_theme_constant_override(&"separation", 6)
	cuerpo.add_child(der)
	der.add_child(TemaLobo.texto("Echar a…", 18, TemaLobo.APAGADO))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	der.add_child(scroll)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override(&"separation", 6)
	scroll.add_child(_lista)
	if vivo:
		_escribir.grab_focus.call_deferred()


func _mandar() -> void:
	var t := _escribir.text.strip_edges()
	_escribir.clear()
	if t != "":
		decir(t)
	_escribir.grab_focus.call_deferred()


func _pintar_lista() -> void:
	if _lista == null or not is_instance_valid(_lista):
		return
	# se rehace entera con cada voto: el foco, si estaba en uno de ellos, se queda en el mismo (con el mando no se pierde)
	var foco := _lista.get_viewport().gui_get_focus_owner()
	var con_foco: int = foco.get_meta(&"peer", -2) if foco and foco.get_parent() == _lista else -2
	for n in _lista.get_children():
		_lista.remove_child(n)
		n.queue_free()
	var primero: Button = null
	var vivo := _puede_hablar(Red.mi_id())
	var ids: Array = []
	for p in reglas.partida.personajes():
		if not p.muerto:
			ids.append(ReglasPartida.peer_de(p))
	ids.sort()
	ids.append(NADIE)
	for peer: int in ids:
		var n: int = _recuento.get(peer, 0)
		var b := TemaLobo.boton("%s%s   %s" % ["Nadie" if peer == NADIE else _nick(peer), "  (tú)" if peer == Red.mi_id()
			else "", "●".repeat(n) if n > 0 else ""], 44)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.button_pressed = peer == _mio
		b.disabled = not vivo or peer == Red.mi_id()
		if peer != NADIE:
			b.add_theme_color_override(&"font_color", _color(peer))
		b.pressed.connect(votar.bind(peer))
		b.set_meta(&"peer", peer)
		_lista.add_child(b)
		if not b.disabled:
			if primero == null:
				primero = b
			if peer == con_foco:
				b.grab_focus()
			if _escribir and is_instance_valid(_escribir):
				TemaLobo.vecino(b, SIDE_LEFT, _escribir)      # del chat a la lista y de la lista al chat, con la cruceta
	if primero and _enviar and is_instance_valid(_enviar):
		TemaLobo.vecino(_enviar, SIDE_RIGHT, primero)
		TemaLobo.vecino(_escribir, SIDE_RIGHT, primero)


# una línea del chat: "peer" ha dicho "texto" (-1: lo dice el juego)
func _linea(peer: int, texto: String) -> void:
	if _chat == null or not is_instance_valid(_chat):
		return
	if peer < 0:
		_chat.push_color(TemaLobo.ACENTO)
		_chat.add_text(texto)
		_chat.pop()
	else:
		_chat.push_bold()
		_chat.push_color(_color(peer))
		_chat.add_text(_nick(peer) + ": ")
		_chat.pop()
		_chat.pop()
		_chat.add_text(texto)
	_chat.newline()


func _nick(peer: int) -> String:
	return Red.reparto.get(peer, {}).get("nick", "?")


func _color(peer: int) -> Color:
	return Red.reparto.get(peer, {}).get("color", TemaLobo.TEXTO)
