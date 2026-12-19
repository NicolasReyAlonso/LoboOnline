class_name ChatPartida
extends Node
## El chat de la partida, abierto todo el rato (aparte del de la votación). Dos canales:
##  - General: lo leen todos; escriben los vivos.
##  - Lobos: solo los de la manada (ReglasPartida.PARECEN_LOBOS: los lobos y el lobo albino, que para ellos es uno más;
##    si no estuviera, se notaría quién es). Los muertos de la manada lo leen pero no escriben.
## Cerrado, se ven a la izquierda los últimos mensajes un rato (los de la manada, con «[Lobos]» en rojo). Se abre con
## Intro / Select (acción "chat"), y se cierra con Esc / B o con Intro / Select otra vez. Abierto, el personaje se queda
## quieto y el ratón suelto (la partida sigue). Con el mando, las frases rápidas se eligen con la cruceta.
##
## Lo lleva el servidor: los demás le mandan lo que dicen (_decir) y él, después de comprobarlo, se lo manda a quien
## lo tenga que leer (_dicho). Va dentro de ReglasPartida, con el mismo nombre en todos los equipos.

const MAX_TEXTO := 160                ## caracteres de cada mensaje
const MAX_LINEAS := 80                ## las que se guardan
const VISIBLE_S := 10.0               ## cerrado: s que se ven los mensajes después del último
const ANCHO := 470.0
const GENERAL := 0
const LOBOS := 1
const FRASES: Array[String] = ["Sí", "No", "¡Ayuda!", "¡Sospechoso!", "Sígueme", "¡Cuidado!"]
const COLOR_LOBOS := Color("#ef6b73")

var reglas: ReglasPartida
var abierto := false

var _canal := GENERAL
var _desde_ultimo := 999.0            # s desde el último mensaje
var _capa: CanvasLayer
var _panel: PanelContainer
var _cabeza: HBoxContainer
var _boton_canal: Button
var _chat: RichTextLabel
var _fila: HBoxContainer
var _escribir: LineEdit
var _frases: HBoxContainer
var _pista: Label
var _fondo_abierto: StyleBoxFlat


func _init() -> void:
	name = "Chat"


func _ready() -> void:
	_hacer_panel()
	_pintar_abierto()


## ¿Es "peer" de la manada (lee y escribe en el canal de los lobos)?
static func en_manada(peer: int) -> bool:
	return ReglasPartida.rol(peer) in ReglasPartida.PARECEN_LOBOS


# --- en el servidor ----------------------------------------------------------------------------------------------------

func _puede_hablar(peer: int) -> bool:
	var p := reglas.partida.personaje_de(peer)
	return p != null and not p.muerto


func _oir(peer: int, canal: int, texto: String) -> void:
	texto = texto.strip_edges().left(MAX_TEXTO)
	if texto == "" or reglas.terminada or not _puede_hablar(peer):
		return
	if canal == LOBOS and not en_manada(peer):
		return
	var conectados := multiplayer.get_peers()
	for destino: int in Red.reparto.keys():
		if Red.es_bot(destino) or (canal == LOBOS and not en_manada(destino)):
			continue
		if destino == Red.mi_id():
			_dicho(peer, canal, texto)
		elif Red.activa() and destino in conectados:
			_dicho.rpc_id(destino, peer, canal, texto)


# --- lo que manda cada uno -------------------------------------------------------------------------------------------

## Dice algo en el canal "canal" (lo comprueba el servidor y se lo manda a quien lo lea).
func decir(canal: int, texto: String) -> void:
	if multiplayer.is_server():
		_oir(1, canal, texto)
	else:
		_decir.rpc_id(1, canal, texto.left(MAX_TEXTO * 2))


@rpc("any_peer", "call_remote", "reliable")
func _decir(canal: int, texto: String) -> void:
	if multiplayer.is_server():
		_oir(multiplayer.get_remote_sender_id(), canal, texto)


@rpc("authority", "call_remote", "reliable")
func _dicho(peer: int, canal: int, texto: String) -> void:
	_linea(peer, canal, texto)
	if Red.opciones.has("wp-prueba"):
		print("CHAT_PARTIDA %d %s %d: %s" % [Red.mi_id(), "lobos" if canal == LOBOS else "general", peer, texto])


# --- abrir y cerrar --------------------------------------------------------------------------------------------------

## ¿Se puede abrir ahora? No con la votación (tiene su chat), el menú de Esc o la partida acabada.
func _se_puede_abrir() -> bool:
	if reglas.terminada or reglas.votacion.abierta:
		return false
	var entorno: Node = reglas.partida.entorno
	return entorno.get(&"_menu_red") == null


func abrir(si: bool) -> void:
	if si == abierto or (si and not _se_puede_abrir()):
		return
	abierto = si
	# al cerrar por la votación o el final, ellos ya mandan en el personaje y la cámara: no se sueltan
	if si or _se_puede_abrir():
		var yo := reglas.partida.personaje_de(Red.mi_id())
		if yo:
			yo.controlable = not si
		var camara: Node = reglas.partida.entorno.camara
		camara.bloqueada = si
	if not en_manada(Red.mi_id()):
		_canal = GENERAL
	_pintar_abierto()


func _input(event: InputEvent) -> void:
	if not abierto:
		return
	# cerrar: Esc / B, o la tecla del chat otra vez (Intro, si no se está escribiendo nada: Intro con texto lo manda)
	var cerrar := event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_volver") \
		or event.is_action_pressed(&"menu")
	if event.is_action_pressed(&"chat") and not (event is InputEventKey and _escribir.has_focus() and _escribir.text != ""):
		cerrar = true
	if cerrar:
		get_viewport().set_input_as_handled()
		Sonidos.menu.volver()
		abrir(false)


func _unhandled_input(event: InputEvent) -> void:
	if not abierto and event.is_action_pressed(&"chat") and _se_puede_abrir():
		get_viewport().set_input_as_handled()
		abrir(true)


func _process(delta: float) -> void:
	if abierto and not _se_puede_abrir():
		abrir(false)                  # ha empezado una votación, o se ha acabado la partida
	_desde_ultimo += delta
	if not abierto and _chat:
		var resto := VISIBLE_S - _desde_ultimo
		_chat.modulate.a = clampf(resto, 0.0, 1.0)


# --- el panel ----------------------------------------------------------------------------------------------------------

func _hacer_panel() -> void:
	_capa = CanvasLayer.new()
	_capa.layer = 3
	add_child(_capa)
	_panel = PanelContainer.new()
	_panel.theme = TemaLobo.tema()
	_panel.anchor_top = 0.3
	_panel.anchor_bottom = 0.3
	_panel.offset_left = 16.0
	_panel.offset_right = 16.0 + ANCHO
	_panel.grow_vertical = Control.GROW_DIRECTION_END
	_capa.add_child(_panel)
	_fondo_abierto = ReglasPartida.fondo_panel()
	_fondo_abierto.bg_color = Color(TemaLobo.FONDO, 0.9)
	_fondo_abierto.set_content_margin_all(14)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override(&"separation", 8)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE      # cerrado no tapa los clics del juego
	_panel.add_child(caja)

	_cabeza = HBoxContainer.new()
	_cabeza.add_theme_constant_override(&"separation", 8)
	caja.add_child(_cabeza)
	var titulo := TemaLobo.texto("Chat", 20, TemaLobo.ACENTO)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cabeza.add_child(titulo)
	_boton_canal = TemaLobo.boton("", 36)
	_boton_canal.pressed.connect(_cambiar_canal)
	_cabeza.add_child(_boton_canal)
	var cerrar := TemaLobo.boton("✕", 36)
	cerrar.pressed.connect(abrir.bind(false))
	_cabeza.add_child(cerrar)

	_chat = RichTextLabel.new()
	_chat.scroll_following = true
	_chat.custom_minimum_size = Vector2(ANCHO - 28.0, 200.0)
	_chat.add_theme_font_size_override(&"normal_font_size", 16)
	_chat.add_theme_font_size_override(&"bold_font_size", 16)
	_chat.add_theme_constant_override(&"outline_size", 6)
	_chat.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	caja.add_child(_chat)

	_fila = HBoxContainer.new()
	caja.add_child(_fila)
	_escribir = LineEdit.new()
	_escribir.max_length = MAX_TEXTO
	_escribir.custom_minimum_size.y = 40
	_escribir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_escribir.text_submitted.connect(func(_t: String) -> void: _mandar(_escribir.text))
	_fila.add_child(_escribir)
	var enviar := TemaLobo.boton("Enviar", 40)
	enviar.pressed.connect(func() -> void: _mandar(_escribir.text))
	_fila.add_child(enviar)

	_frases = HBoxContainer.new()
	_frases.add_theme_constant_override(&"separation", 4)
	caja.add_child(_frases)
	for f in FRASES:
		var b := TemaLobo.boton(f, 32)
		b.add_theme_font_size_override(&"font_size", 13)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_mandar.bind(f))
		_frases.add_child(b)

	_pista = TemaLobo.texto("", 14, TemaLobo.APAGADO)
	_pista.add_theme_constant_override(&"outline_size", 6)
	_pista.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	caja.add_child(_pista)


func _pintar_abierto() -> void:
	if _panel == null:
		return
	var vivo := _puede_hablar(Red.mi_id())
	var manada := en_manada(Red.mi_id())
	_panel.add_theme_stylebox_override(&"panel", _fondo_abierto if abierto else StyleBoxEmpty.new())
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP if abierto else Control.MOUSE_FILTER_IGNORE
	_chat.mouse_filter = Control.MOUSE_FILTER_STOP if abierto else Control.MOUSE_FILTER_IGNORE
	_chat.modulate.a = 1.0
	_cabeza.visible = abierto
	_fila.visible = abierto
	_frases.visible = abierto and vivo
	_boton_canal.visible = manada
	_boton_canal.text = "Canal: Lobos" if _canal == LOBOS else "Canal: General"
	_boton_canal.add_theme_color_override(&"font_color", COLOR_LOBOS if _canal == LOBOS else TemaLobo.TEXTO)
	_escribir.editable = vivo
	_escribir.placeholder_text = ("Escribe a %s y pulsa Intro…" % ("la manada" if _canal == LOBOS else "todos")) \
		if vivo else "Los muertos no hablan: solo leen"
	_pista.text = ("Esc / B: cerrar" + (" · Canal: cambiar a quién hablas" if manada else "")) if abierto \
		else "Intro / Select: chat"
	if abierto:
		_desde_ultimo = 0.0
		if vivo:
			_escribir.grab_focus.call_deferred()
		elif manada:
			_boton_canal.grab_focus.call_deferred()
	else:
		_escribir.release_focus()
		var foco: Control = _panel.get_viewport().gui_get_focus_owner() if _panel.is_inside_tree() else null
		if foco and _panel.is_ancestor_of(foco):
			foco.release_focus()


func _cambiar_canal() -> void:
	if en_manada(Red.mi_id()):
		_canal = LOBOS if _canal == GENERAL else GENERAL
		_pintar_abierto()


func _mandar(texto: String) -> void:
	texto = texto.strip_edges()
	_escribir.clear()
	if texto != "":
		decir(_canal, texto)
	if abierto and _puede_hablar(Red.mi_id()):
		_escribir.grab_focus.call_deferred()


# una línea: "peer" ha dicho "texto" en "canal"
func _linea(peer: int, canal: int, texto: String) -> void:
	if _chat == null:
		return
	if _chat.get_paragraph_count() > MAX_LINEAS:
		_chat.remove_paragraph(0)
	if canal == LOBOS:
		_chat.push_color(COLOR_LOBOS)
		_chat.add_text("[Lobos] ")
		_chat.pop()
	_chat.push_bold()
	_chat.push_color(Red.reparto.get(peer, {}).get("color", TemaLobo.TEXTO))
	_chat.add_text(Red.reparto.get(peer, {}).get("nick", "?") + ": ")
	_chat.pop()
	_chat.pop()
	_chat.add_text(texto)
	_chat.newline()
	_desde_ultimo = 0.0
	_chat.modulate.a = 1.0
