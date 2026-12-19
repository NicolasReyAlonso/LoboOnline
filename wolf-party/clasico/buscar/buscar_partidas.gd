extends Control
## Buscar partidas (modo clásico): las salas públicas que esperan jugadores, las mismas que ve la web. Se actualiza
## sola cada pocos segundos; con la cruceta se elige una y con A se entra (con el nombre puesto en la pantalla anterior).

const INICIO := "res://clasico/inicio/inicio_clasico.tscn"
const SALA := "res://clasico/sala/sala.tscn"
const REFRESCO := 5.0

var _estado: Label
var _lista: VBoxContainer
var _actualizar: Button
var _volver: Button
var _pidiendo := false
var _entrando := false
var _salas: Array = []
var _tiempo := 0.0
var _vio_lista := false          # la primera vez que hay salas, el foco va a la primera


func _ready() -> void:
	theme = TemaLobo.tema()
	add_child(TemaLobo.fondo())

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	centro.add_child(panel)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override(&"separation", 12)
	panel.add_child(caja)

	caja.add_child(TemaLobo.texto("Buscar partidas", 36, TemaLobo.ACENTO))
	_estado = TemaLobo.texto("Buscando…", 15, TemaLobo.APAGADO)
	caja.add_child(_estado)

	var barra := ScrollContainer.new()
	barra.custom_minimum_size.y = 320
	barra.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	barra.follow_focus = true
	caja.add_child(barra)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override(&"separation", 8)
	barra.add_child(_lista)

	var abajo := HBoxContainer.new()
	abajo.add_theme_constant_override(&"separation", 10)
	caja.add_child(abajo)
	_volver = TemaLobo.boton("Volver", 48)
	_volver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volver.pressed.connect(_ir_al_inicio)
	abajo.add_child(_volver)
	_actualizar = TemaLobo.boton("Actualizar", 48)
	_actualizar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_actualizar.pressed.connect(_pedir)
	abajo.add_child(_actualizar)

	ServidorLobo.sala_cambiada.connect(_al_cambiar_sala)
	ServidorLobo.conexion_cambiada.connect(_al_cambiar_conexion)
	ServidorLobo.conectar()
	_volver.grab_focus.call_deferred()
	_pedir()


func _process(delta: float) -> void:
	_tiempo += delta
	if _tiempo >= REFRESCO:
		_pedir()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_volver"):
		get_viewport().set_input_as_handled()
		Sonidos.menu.volver()
		_ir_al_inicio()


## Vuelve a pedir la lista (sola cada REFRESCO segundos, o con «Actualizar»).
func _pedir() -> void:
	_tiempo = 0.0
	if _pidiendo or _entrando:
		return
	if not ServidorLobo.conectado():
		_estado.text = "Conectando con el servidor…"
		return
	_pidiendo = true
	_actualizar.disabled = true
	var res := await ServidorLobo.listar_salas()
	_pidiendo = false
	_actualizar.disabled = false
	if not is_inside_tree():
		return
	if res.ok:
		_pintar(res.get("data", []))
	else:
		_estado.text = res.error


func _pintar(salas: Array) -> void:
	_salas = salas
	var foco := get_viewport().gui_get_focus_owner()
	var codigo_con_foco: String = foco.get_meta(&"codigo", "") if foco and foco.get_parent() == _lista else ""
	var habia_foco_en_lista := foco != null and foco.get_parent() == _lista
	for n in _lista.get_children():
		_lista.remove_child(n)
		n.queue_free()
	if salas.is_empty():
		_estado.text = "Ahora mismo no hay partidas públicas esperando jugadores. ¡Crea una!"
		if habia_foco_en_lista:
			_volver.grab_focus()
		return
	_estado.text = "%d %s. Elige una para entrar." % [salas.size(), "partida" if salas.size() == 1 else "partidas"]
	var a_enfocar: Button
	for s: Dictionary in salas:
		var b := TemaLobo.boton(_texto_sala(s), 64)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.set_meta(&"codigo", s.code)
		b.pressed.connect(_entrar.bind(str(s.code)))
		_lista.add_child(b)
		if s.code == codigo_con_foco or (a_enfocar == null and habia_foco_en_lista):
			a_enfocar = b
	if a_enfocar:
		a_enfocar.grab_focus()
	elif get_viewport().gui_get_focus_owner() == _volver and _lista.get_child_count() > 0 and not _vio_lista:
		_vio_lista = true
		(_lista.get_child(0) as Button).grab_focus()


static func _texto_sala(s: Dictionary) -> String:
	var t := "Sala de %s   ·   %d / %d" % [s.hostName, int(s.players), int(s.maxPlayers)]
	var faltan := int(s.minPlayers) - int(s.players)
	if faltan > 0:
		t += "   ·   faltan %d" % faltan
	return t


func _entrar(codigo: String) -> void:
	if _entrando:
		return
	_entrando = true
	_estado.text = "Entrando en la sala…"
	var res := await ServidorLobo.unirse(codigo, ServidorLobo.nombre)
	_entrando = false
	if is_inside_tree() and not res.ok:
		_estado.text = res.error
		Sonidos.menu.error()
		_pedir()


func _al_cambiar_sala(sala: Dictionary) -> void:
	if not sala.is_empty() and is_inside_tree():
		get_tree().change_scene_to_file(SALA)


func _al_cambiar_conexion(_e: ClienteSocketIO.Estado) -> void:
	_pedir()


func _ir_al_inicio() -> void:
	get_tree().change_scene_to_file(INICIO)
