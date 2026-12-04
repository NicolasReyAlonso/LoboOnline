class_name SelectorPersonaje
extends CanvasLayer
## Menú para elegir personaje: un botón por ficha. Se maneja con ratón, teclado o mando; al pasar por cada uno se
## avisa (resaltado) para enseñarlo en la escena.

signal resaltado(ficha: FichaPersonaje)
signal elegido(ficha: FichaPersonaje)
signal salir                 ## volver al menú principal

var _botones := {}       # ficha -> Button
var _lista: VBoxContainer
var _descripcion: Label
var _ayuda: Label


func _init() -> void:
	layer = 2
	var panel := PanelContainer.new()
	panel.anchor_bottom = 1.0
	panel.offset_right = 380.0
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0.07, 0.07, 0.09, 0.88)
	fondo.set_content_margin_all(28)
	panel.add_theme_stylebox_override(&"panel", fondo)
	add_child(panel)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override(&"separation", 14)
	panel.add_child(caja)
	caja.add_child(_texto("Elige personaje", 30))
	var barra := ScrollContainer.new()   # para cuando haya muchos
	barra.size_flags_vertical = Control.SIZE_EXPAND_FILL
	barra.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	barra.follow_focus = true
	caja.add_child(barra)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override(&"separation", 8)
	barra.add_child(_lista)
	var menu := Button.new()
	menu.text = "Menú principal"
	menu.custom_minimum_size.y = 40
	menu.add_theme_font_size_override(&"font_size", 16)
	menu.mouse_entered.connect(menu.grab_focus)
	menu.focus_entered.connect(func() -> void: _descripcion.text = "Salir de Wolf Party y volver a elegir modo de juego.")
	menu.pressed.connect(func() -> void: salir.emit())
	caja.add_child(menu)
	_descripcion = _texto("", 16)
	_descripcion.custom_minimum_size.y = 90
	caja.add_child(_descripcion)
	_ayuda = _texto("", 13)
	_ayuda.modulate = Color(1, 1, 1, 0.65)
	caja.add_child(_ayuda)


func _texto(t: String, tamano: int) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override(&"font_size", tamano)
	return l


func preparar(fichas: Array[FichaPersonaje]) -> void:
	for f in fichas:
		var b := Button.new()
		b.text = f.nombre
		b.custom_minimum_size.y = 48
		b.add_theme_font_size_override(&"font_size", 20)
		b.focus_entered.connect(_resaltar.bind(f))
		b.mouse_entered.connect(b.grab_focus)
		b.pressed.connect(func() -> void: elegido.emit(f))
		_lista.add_child(b)
		_botones[f] = b


func abrir(actual: FichaPersonaje, se_puede_volver: bool) -> void:
	visible = true
	_ayuda.text = "Cruceta o flechas: cambiar · A, Intro o clic: jugar"
	if se_puede_volver:
		_ayuda.text += "\nB, Start o Esc: volver sin cambiar"
	var b: Button = _botones[actual]
	if b.has_focus():
		_resaltar(actual)
	else:
		b.grab_focus()


func cerrar() -> void:
	var foco := get_viewport().gui_get_focus_owner()
	if foco:
		foco.release_focus()
	visible = false


func _resaltar(f: FichaPersonaje) -> void:
	_descripcion.text = f.descripcion
	resaltado.emit(f)
