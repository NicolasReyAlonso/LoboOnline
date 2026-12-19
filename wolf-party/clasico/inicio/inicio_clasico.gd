extends Control
## Entrada al modo clásico: conectar con el servidor, poner nombre y crear una sala o unirse con su código.
## Como en la web, al volver a abrir el juego se recupera la sala en la que se estaba.

const SALA := "res://clasico/sala/sala.tscn"
const BUSCAR := "res://clasico/buscar/buscar_partidas.tscn"
const MENU := "res://menu/menu_principal.tscn"

var _estado: Label
var _nombre: LineEdit
var _codigo: LineEdit
var _crear: Button
var _unirse: Button
var _publica: CheckBox
var _buscar: Button
var _servidor: LineEdit
var _caja_servidor: HBoxContainer
var _ocupado := false


func _ready() -> void:
	theme = TemaLobo.tema()
	add_child(TemaLobo.fondo())

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 480
	centro.add_child(panel)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override(&"separation", 12)
	panel.add_child(caja)

	caja.add_child(TemaLobo.texto("Clásico", 40, TemaLobo.ACENTO))
	_estado = TemaLobo.texto("", 15, TemaLobo.APAGADO)
	caja.add_child(_estado)

	caja.add_child(TemaLobo.texto("Tu nombre", 16, TemaLobo.APAGADO))
	_nombre = LineEdit.new()
	_nombre.max_length = 20
	_nombre.placeholder_text = "¿Cómo te llamas?"
	_nombre.text = ServidorLobo.nombre
	_nombre.custom_minimum_size.y = 52
	_nombre.text_submitted.connect(func(_t: String) -> void: _crear_sala())
	caja.add_child(_nombre)

	_crear = TemaLobo.boton("Crear sala")
	_crear.pressed.connect(_crear_sala)
	caja.add_child(_crear)
	_publica = CheckBox.new()
	_publica.text = "Sala pública (sale en «Buscar partidas»)"
	_publica.add_theme_font_size_override(&"font_size", 16)
	caja.add_child(_publica)

	_buscar = TemaLobo.boton("Buscar partidas")
	_buscar.pressed.connect(_buscar_partidas)
	caja.add_child(_buscar)

	caja.add_child(TemaLobo.texto("¿Te han pasado un código?", 16, TemaLobo.APAGADO))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override(&"separation", 10)
	caja.add_child(fila)
	_codigo = LineEdit.new()
	_codigo.max_length = 5
	_codigo.placeholder_text = "CÓDIGO"
	_codigo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codigo.custom_minimum_size.y = 52
	_codigo.add_theme_font_size_override(&"font_size", 24)
	_codigo.text_changed.connect(func(t: String) -> void:
		var c := _codigo.caret_column
		_codigo.text = t.to_upper()
		_codigo.caret_column = c)
	_codigo.text_submitted.connect(func(_t: String) -> void: _unirse_a_sala())
	fila.add_child(_codigo)
	_unirse = TemaLobo.boton("Unirse")
	_unirse.custom_minimum_size.x = 140
	_unirse.pressed.connect(_unirse_a_sala)
	fila.add_child(_unirse)

	var abajo := HBoxContainer.new()
	abajo.add_theme_constant_override(&"separation", 10)
	caja.add_child(abajo)
	var volver := TemaLobo.boton("Volver", 48)
	volver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volver.pressed.connect(_volver)
	abajo.add_child(volver)
	var opciones := TemaLobo.boton("Servidor…", 48)
	opciones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opciones.pressed.connect(func() -> void:
		_caja_servidor.visible = not _caja_servidor.visible
		if _caja_servidor.visible:
			_servidor.grab_focus())
	abajo.add_child(opciones)

	_caja_servidor = HBoxContainer.new()
	_caja_servidor.visible = false
	_caja_servidor.add_theme_constant_override(&"separation", 10)
	caja.add_child(_caja_servidor)
	_servidor = LineEdit.new()
	_servidor.text = ServidorLobo.servidor
	_servidor.placeholder_text = ServidorLobo.SERVIDOR_POR_DEFECTO
	_servidor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_servidor.add_theme_font_size_override(&"font_size", 15)
	_servidor.text_submitted.connect(func(_t: String) -> void: _cambiar_servidor())
	_caja_servidor.add_child(_servidor)
	var usar := TemaLobo.boton("Usar", 44)
	usar.pressed.connect(_cambiar_servidor)
	_caja_servidor.add_child(usar)

	ServidorLobo.conexion_cambiada.connect(_al_cambiar_conexion)
	ServidorLobo.sala_cambiada.connect(_al_cambiar_sala)
	ServidorLobo.aviso.connect(_avisar)
	ServidorLobo.conectar()
	_actualizar()
	if ServidorLobo.en_sala():
		_al_cambiar_sala.call_deferred(ServidorLobo.sala)
	else:
		_crear.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_volver"):
		get_viewport().set_input_as_handled()
		Sonidos.menu.volver()
		_volver()


func _crear_sala() -> void:
	if not _listo():
		return
	_ocupar(true)
	var res := await ServidorLobo.crear_sala(_nombre.text.strip_edges(), _publica.button_pressed)
	_ocupar(false)
	if not res.ok:
		_avisar(res.error)


func _unirse_a_sala() -> void:
	if not _listo():
		return
	if _codigo.text.strip_edges().length() != 5:
		_avisar("El código tiene 5 letras o números.")
		_codigo.grab_focus()
		return
	_ocupar(true)
	var res := await ServidorLobo.unirse(_codigo.text, _nombre.text.strip_edges())
	_ocupar(false)
	if not res.ok:
		_avisar(res.error)


func _buscar_partidas() -> void:
	if not _listo():
		return
	ServidorLobo.recordar_nombre(_nombre.text)
	get_tree().change_scene_to_file(BUSCAR)


func _listo() -> bool:
	if _ocupado:
		return false
	if _nombre.text.strip_edges().is_empty():
		_avisar("Escribe tu nombre.")
		_nombre.grab_focus()
		return false
	return true


func _cambiar_servidor() -> void:
	ServidorLobo.cambiar_servidor(_servidor.text)
	_servidor.text = ServidorLobo.servidor
	_caja_servidor.visible = false
	_crear.grab_focus()
	_actualizar()


func _al_cambiar_sala(sala: Dictionary) -> void:
	if not sala.is_empty() and is_inside_tree():
		get_tree().change_scene_to_file(SALA)


func _volver() -> void:
	if not ServidorLobo.en_sala():
		ServidorLobo.desconectar()
	get_tree().change_scene_to_file(MENU)


func _al_cambiar_conexion(_e: ClienteSocketIO.Estado) -> void:
	_actualizar()


func _ocupar(si: bool) -> void:
	_ocupado = si
	_actualizar()


func _actualizar() -> void:
	var c := ServidorLobo.cliente
	match c.estado:
		ClienteSocketIO.Estado.CONECTADO:
			_estado.text = "● Conectado"
			_estado.add_theme_color_override(&"font_color", TemaLobo.BIEN)
		ClienteSocketIO.Estado.CONECTANDO:
			_estado.text = "● Conectando con el servidor…" + ("\n" + c.motivo if c.motivo else "\n(si estaba dormido puede tardar un minuto)")
			_estado.add_theme_color_override(&"font_color", TemaLobo.ACENTO)
		_:
			_estado.text = "● Sin conexión" + ("\n" + c.motivo if c.motivo else "")
			_estado.add_theme_color_override(&"font_color", TemaLobo.PELIGRO)
	_crear.disabled = _ocupado
	_unirse.disabled = _ocupado
	_buscar.disabled = _ocupado


func _avisar(texto: String) -> void:
	Sonidos.menu.error()
	_estado.text = texto
	_estado.add_theme_color_override(&"font_color", TemaLobo.PELIGRO)
