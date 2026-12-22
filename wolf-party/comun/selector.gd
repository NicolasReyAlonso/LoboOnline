class_name SelectorPersonaje
extends CanvasLayer
## Menú para elegir personaje: un botón por ficha. Se maneja con ratón, teclado o mando; al pasar por cada uno se
## avisa (resaltado) para enseñarlo en la escena. Si el resaltado tiene skins (FichaPersonaje.skins), sale debajo una
## fila ◀ skin ▶: se cambia con la cruceta o las flechas izquierda / derecha, o con clic en las flechas, y se avisa
## (skin_cambiada) para ponérsela en la escena. Se recuerda la de cada personaje.

signal resaltado(ficha: FichaPersonaje)
signal elegido(ficha: FichaPersonaje)
signal salir                 ## volver al menú principal
signal skin_cambiada(ficha: FichaPersonaje, skin: StringName)
signal mapa_elegido(escena: String)   ## irse a otro mapa (preparar_mapas)

var _botones := {}       # ficha -> Button
var _lista: VBoxContainer
var _descripcion: Label
var _ayuda: Label
var _fila_skin: HBoxContainer
var _nombre_skin: Label
var _actual: FichaPersonaje      # el resaltado
var _skins := {}                 # ficha -> skin elegida
var _se_puede_volver := false
var _mapas: VBoxContainer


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
	_fila_skin = HBoxContainer.new()
	_fila_skin.add_theme_constant_override(&"separation", 8)
	caja.add_child(_fila_skin)
	_fila_skin.add_child(_flecha("◀", -1))
	_nombre_skin = _texto("", 18)
	_nombre_skin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nombre_skin.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_nombre_skin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fila_skin.add_child(_nombre_skin)
	_fila_skin.add_child(_flecha("▶", 1))
	_mapas = VBoxContainer.new()
	_mapas.add_theme_constant_override(&"separation", 14)
	_mapas.visible = false
	caja.add_child(_mapas)
	var opciones := Button.new()
	opciones.text = "Opciones"
	opciones.custom_minimum_size.y = 40
	opciones.add_theme_font_size_override(&"font_size", 16)
	opciones.mouse_entered.connect(opciones.grab_focus)
	opciones.focus_entered.connect(func() -> void: _descripcion.text = "El sonido y los gráficos.")
	opciones.pressed.connect(func() -> void: Opciones.abrir(self))
	caja.add_child(opciones)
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


## Botón de flecha de la fila de skins: no coge el foco, que se queda en el personaje.
func _flecha(t: String, paso: int) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(48, 44)
	b.add_theme_font_size_override(&"font_size", 18)
	b.pressed.connect(cambiar_skin.bind(paso))
	b.set_meta(&"son", &"")                 # ya suena cambiar_skin
	return b


func preparar(fichas: Array[FichaPersonaje]) -> void:
	for f in fichas:
		var b := Button.new()
		b.text = f.nombre
		b.custom_minimum_size.y = 48
		b.add_theme_font_size_override(&"font_size", 20)
		b.focus_entered.connect(_resaltar.bind(f))
		b.mouse_entered.connect(b.grab_focus)
		b.pressed.connect(func() -> void: elegido.emit(f))
		b.gui_input.connect(_en_boton.bind(b))
		_lista.add_child(b)
		_botones[f] = b


## Un botón para irse a cada uno de los demás mapas (Mapas.LISTA). "actual": la escena de este.
func preparar_mapas(actual: String) -> void:
	for m in Mapas.LISTA:
		if m.escena == actual:
			continue
		var b := Button.new()
		b.text = "Ir a otro mapa: %s" % m.nombre
		b.custom_minimum_size.y = 40
		b.add_theme_font_size_override(&"font_size", 16)
		b.mouse_entered.connect(b.grab_focus)
		b.focus_entered.connect(func() -> void: _descripcion.text = m.descripcion)
		b.pressed.connect(func() -> void: mapa_elegido.emit(m.escena))
		_mapas.add_child(b)
		_mapas.visible = true


func abrir(actual: FichaPersonaje, se_puede_volver: bool) -> void:
	visible = true
	_se_puede_volver = se_puede_volver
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


## La skin elegida para ese personaje (la de por defecto si aún no se ha cambiado).
func skin_de(f: FichaPersonaje) -> StringName:
	return _skins.get(f, f.skin_por_defecto())


## Apunta la skin que lleva un personaje (p. ej. si se ha cambiado jugando), sin avisar.
func poner_skin(f: FichaPersonaje, s: StringName) -> void:
	if f.skins.has(s):
		_skins[f] = s
	if f == _actual:
		_pintar_skin()


## Pasa el personaje resaltado a la skin siguiente (1) o anterior (-1).
func cambiar_skin(paso: int) -> void:
	if _actual == null or _actual.skins.size() < 2:
		return
	_skins[_actual] = _actual.skin_vecina(skin_de(_actual), paso)
	Sonidos.menu.tocar(&"menu_mover")
	_pintar_skin()
	skin_cambiada.emit(_actual, _skins[_actual])


func _en_boton(event: InputEvent, b: Button) -> void:
	for par in [[&"ui_left", -1], [&"ui_right", 1]]:
		if event.is_action_pressed(par[0], true):
			b.accept_event()      # izquierda / derecha no mueven el foco: cambian la skin
			cambiar_skin(par[1])


func _resaltar(f: FichaPersonaje) -> void:
	_actual = f
	_descripcion.text = f.descripcion
	resaltado.emit(f)
	_pintar_skin()


func _pintar_skin() -> void:
	var hay := _actual != null and _actual.skins.size() > 1
	_fila_skin.visible = hay
	if hay:
		var ids := _actual.skins.keys()
		var s := skin_de(_actual)
		_nombre_skin.text = "%s  (%d/%d)" % [_actual.skins[s], ids.find(s) + 1, ids.size()]
	_ayuda.text = "Cruceta o flechas ↑↓: personaje"
	if hay:
		_ayuda.text += " · ←→: skin"
	_ayuda.text += "\nA, Intro o clic: jugar"
	if _se_puede_volver:
		_ayuda.text += " · B, Start o Esc: volver sin cambiar"
