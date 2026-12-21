class_name Opciones
extends CanvasLayer
## Las opciones del juego, encima de lo que haya y con pestañas: Sonido (el volumen general, de la música, los efectos y el
## ambiente) y Gráficos (la calidad, la pantalla, la resolución y el contador de fps). Se abren igual desde el menú principal,
## el de elegir personaje y el de la partida en red: Opciones.abrir(nodo).
##
## Ratón, dedos, teclado o mando: arriba / abajo elige y izquierda / derecha cambia; LB / RB (o Re Pág / Av Pág) pasa de
## pestaña; Esc, B o «Volver» lo cierra. Todo se aplica al momento; el sonido se guarda al cerrar y lo demás, al elegirlo.
##
## Una pestaña nueva: su nombre en PESTANAS y su función en _ready(), que llena una caja con _barra() y _lista().

const PESTANAS := {&"sonido": "Sonido", &"graficos": "Gráficos"}
const FILAS_SONIDO := [
	[&"Master", "General", "El volumen de todo el juego."],
	[&"Musica", "Música", "La música de los menús y de la partida."],
	[&"Efectos", "Efectos", "Golpes, pasos, habilidades, avisos y menús."],
	[&"Ambiente", "Ambiente", "El viento, los pájaros y lo que suena de fondo en el pueblo."],
]
const ANCHO := 600.0
const ALTO_FILA := 44.0
const SUJETA_MS := 500               ## al cambiar la pantalla, lo que se queda el foco donde estaba (ver _sujetar)
const FILAS := 4                    ## las de la pestaña que más tiene: así el panel no cambia de tamaño al pasar de una a otra

var barras := {}                    ## bus -> HSlider
var listas := {}                    ## &"calidad", &"pantalla", &"resolucion", &"fps" -> Button
var pestana: StringName = &"sonido"

var _foco: Control                  # quien tenía el foco al abrir
var _botones := {}                  # pestaña -> Button
var _paginas := {}                  # pestaña -> VBoxContainer
var _controles := {}                # pestaña -> Array[Control]: lo que coge el foco, de arriba abajo
var _textos := {}                   # Button de una lista -> Callable que dice su valor
var _sujeto: Control                # el que no suelta el foco, y hasta cuándo (ms)
var _sujeto_hasta := 0
var _descripcion: Label
var _volver: Button


static func abrir(desde: Node, en: StringName = &"sonido") -> Opciones:
	var a := Opciones.new()
	a._foco = desde.get_viewport().gui_get_focus_owner()
	a.pestana = en
	desde.add_child(a)
	return a


func _ready() -> void:
	layer = 10
	var velo := ColorRect.new()          # tapa lo de debajo, también para el ratón
	velo.color = Color(0, 0, 0, 0.6)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.theme = TemaLobo.tema()
	add_child(velo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.add_child(centro)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = ANCHO
	panel.add_theme_stylebox_override(&"panel", ReglasPartida.fondo_panel())
	centro.add_child(panel)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override(&"separation", 14)
	panel.add_child(caja)
	caja.add_child(TemaLobo.texto("Opciones", 26, TemaLobo.ACENTO))

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override(&"separation", 8)
	caja.add_child(fila)
	var grupo := ButtonGroup.new()
	for p: StringName in PESTANAS:
		var b := TemaLobo.boton(PESTANAS[p], ALTO_FILA)
		b.toggle_mode = true
		b.button_group = grupo
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(poner_pestana.bind(p))
		b.focus_entered.connect(func() -> void: _descripcion.text = "")
		fila.add_child(b)
		_botones[p] = b
	for p: StringName in PESTANAS:
		var pagina := VBoxContainer.new()
		pagina.add_theme_constant_override(&"separation", 10)
		pagina.custom_minimum_size.y = FILAS * ALTO_FILA + (FILAS - 1) * 10.0
		caja.add_child(pagina)
		_paginas[p] = pagina
		_controles[p] = []
	_sonido()
	_graficos()

	_descripcion = TemaLobo.texto("", 15, TemaLobo.APAGADO)
	_descripcion.custom_minimum_size = Vector2(ANCHO - 48.0, 66.0)
	caja.add_child(_descripcion)
	_volver = TemaLobo.boton("Volver", 48)
	_volver.pressed.connect(cerrar)
	_volver.focus_entered.connect(func() -> void: _descripcion.text = "")
	caja.add_child(_volver)
	Graficos.pantalla_cambiada.connect(_pintar)
	get_viewport().gui_focus_changed.connect(_sujetar)
	_pintar()
	poner_pestana(pestana)


func _exit_tree() -> void:
	Sonidos.guardar_volumenes()


func _input(event: InputEvent) -> void:
	if event.is_pressed():
		_sujeto_hasta = 0                    # si pulsa algo, el foco ya va adonde diga
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_volver") or event.is_action_pressed(&"menu"):
		get_viewport().set_input_as_handled()
		Sonidos.menu.volver()
		cerrar()
		return
	var paso := 0
	var mando := event as InputEventJoypadButton
	if mando and mando.pressed:
		paso = 1 if mando.button_index == JOY_BUTTON_RIGHT_SHOULDER else (-1 if mando.button_index == JOY_BUTTON_LEFT_SHOULDER else 0)
	elif event.is_action_pressed(&"ui_page_down"):
		paso = 1
	elif event.is_action_pressed(&"ui_page_up"):
		paso = -1
	if paso != 0:
		get_viewport().set_input_as_handled()
		var todas := PESTANAS.keys()
		Sonidos.menu.tocar(&"menu_mover")
		poner_pestana(todas[posmod(todas.find(pestana) + paso, todas.size())])


# Al cambiar la ventana, el menú se mueve debajo del ratón quieto, y el botón que le cae debajo cogería el foco: con el teclado
# o el mando, la siguiente pulsación cambiaría otra cosa.
func _sujetar(nuevo: Control) -> void:
	if Time.get_ticks_msec() < _sujeto_hasta and nuevo != _sujeto and _sujeto.is_visible_in_tree():
		_sujeto.grab_focus.call_deferred()


func cerrar() -> void:
	_sujeto_hasta = 0
	if is_instance_valid(_foco) and _foco.is_visible_in_tree():
		_foco.grab_focus()
	queue_free()


## Enseña una pestaña (PESTANAS) y pone el foco en lo primero que tiene.
func poner_pestana(cual: StringName) -> void:
	pestana = cual
	for p: StringName in PESTANAS:
		_paginas[p].visible = p == cual
	(_botones[cual] as Button).button_pressed = true
	# el foco da la vuelta aquí dentro: no se va a los botones de debajo
	var suyos: Array = _controles[cual]
	var orden: Array = [_botones[cual]] + suyos + [_volver]
	for i in orden.size():
		var c: Control = orden[i]
		var antes: Control = orden[i - 1]
		var despues: Control = orden[(i + 1) % orden.size()]
		TemaLobo.vecino(c, SIDE_TOP, antes)
		TemaLobo.vecino(c, SIDE_BOTTOM, despues)
		TemaLobo.vecino(c, SIDE_LEFT, null)
		TemaLobo.vecino(c, SIDE_RIGHT, null)
		c.focus_previous = c.get_path_to(antes)
		c.focus_next = c.get_path_to(despues)
	TemaLobo.unir_fila(_botones.values(), _volver, suyos[0])
	(suyos[0] as Control).grab_focus()


# --- las pestañas ------------------------------------------------------------------------------------------------------

func _sonido() -> void:
	for f: Array in FILAS_SONIDO:
		_barra(&"sonido", f[0], f[1], f[2])


func _graficos() -> void:
	_lista(&"graficos", &"calidad", "Calidad", "Automático: todo al máximo en el ordenador y más ligero en el móvil. "
		+ "En mitad de una partida, la hierba, la nieve y las luces no cambian hasta la siguiente.",
		Graficos.texto_modo, func(paso: int) -> void:
			Graficos.elegir(_vecino(Graficos.MODOS, Graficos.modo, paso)))
	if Graficos.con_ventana():
		var fija := "\nAhora no cambia: el juego está metido en el editor." if Engine.is_embedded_in_editor() else ""
		_lista(&"graficos", &"pantalla", "Pantalla", "Sin bordes ocupa la pantalla entera y deja cambiar de programa al momento; "
			+ "a pantalla completa puede ir algo más fluido." + fija,
			func() -> String: return Graficos.NOMBRES_PANTALLA[Graficos.pantalla], func(paso: int) -> void:
				Graficos.elegir_pantalla(_vecino(Graficos.PANTALLAS, Graficos.pantalla, paso)))
		_lista(&"graficos", &"resolucion", "Resolución", "En ventana, lo que mide. Con la pantalla entera, a la que se pinta el 3D: "
			+ "más baja va más fluido, y los textos se siguen viendo nítidos." + fija,
			Graficos.texto_resolucion, func(paso: int) -> void:
				Graficos.elegir_resolucion(_vecino(Graficos.resoluciones(), Graficos.resolucion(), paso)))
	_lista(&"graficos", &"fps", "Contador de FPS", "Enseña los fotogramas por segundo arriba a la derecha, para ver si va fluido.",
		func() -> String: return "Sí" if Graficos.mostrar_fps else "No", func(_paso: int) -> void:
			Graficos.poner_fps(not Graficos.mostrar_fps))


# el siguiente (1) o el anterior (-1) de "todos", dando la vuelta
func _vecino(todos: Array, actual: Variant, paso: int) -> Variant:
	return todos[posmod(todos.find(actual) + paso, todos.size())]


# --- las filas ---------------------------------------------------------------------------------------------------------

# una fila con su nombre: "control" es lo que coge el foco (el nombre se ilumina y abajo sale lo que hace)
func _fila(en: StringName, nombre: String, descripcion: String, control: Control) -> HBoxContainer:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override(&"separation", 16)
	fila.custom_minimum_size.y = ALTO_FILA
	_paginas[en].add_child(fila)
	var titulo := TemaLobo.texto(nombre, 20)
	titulo.custom_minimum_size.x = 170
	titulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	titulo.size_flags_vertical = Control.SIZE_FILL
	fila.add_child(titulo)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(control)
	_controles[en].append(control)
	control.focus_entered.connect(func() -> void:
		titulo.add_theme_color_override(&"font_color", TemaLobo.ACENTO)
		_descripcion.text = descripcion)
	control.focus_exited.connect(func() -> void: titulo.add_theme_color_override(&"font_color", TemaLobo.TEXTO))
	return fila


# el volumen de un bus
func _barra(en: StringName, bus: StringName, nombre: String, descripcion: String) -> void:
	var barra := HSlider.new()
	barra.max_value = 1.0
	barra.step = 0.05
	barra.value = Sonidos.volumen(bus)
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fila := _fila(en, nombre, descripcion, barra)
	var cuanto := TemaLobo.texto(_tanto(barra.value), 18, TemaLobo.APAGADO)
	cuanto.custom_minimum_size.x = 64
	cuanto.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cuanto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cuanto.size_flags_vertical = Control.SIZE_FILL
	fila.add_child(cuanto)
	barra.mouse_entered.connect(barra.grab_focus)
	barra.value_changed.connect(func(v: float) -> void:
		Sonidos.poner_volumen(bus, v)
		cuanto.text = _tanto(v))             # (cada paso suena, SonidosMenu: así se oye cómo queda el de los efectos)
	barras[bus] = barra


func _tanto(v: float) -> String:
	return "%d %%" % roundi(v * 100.0)


# ◀ valor ▶: izquierda / derecha, o un clic en ese lado, pasan al anterior o al siguiente; A o Intro, al siguiente.
# "texto" dice el valor de ahora y "cambiar" recibe el paso (1 o -1)
func _lista(en: StringName, id: StringName, nombre: String, descripcion: String, texto: Callable, cambiar: Callable) -> void:
	var b := TemaLobo.boton("", ALTO_FILA)
	b.set_meta(&"son", &"")                  # suena como una barra, aquí abajo
	b.clip_text = true
	var paso := func(cuanto: int) -> void:
		Sonidos.menu.tocar(&"menu_mover")
		if id in [&"pantalla", &"resolucion"]:
			_sujeto = b
			_sujeto_hasta = Time.get_ticks_msec() + 10000       # cambiar de modo puede tardar: cuenta desde que acaba
			cambiar.call(cuanto)
			_sujeto_hasta = Time.get_ticks_msec() + SUJETA_MS
		else:
			cambiar.call(cuanto)
		_pintar()
	b.gui_input.connect(func(e: InputEvent) -> void:
		for par: Array in [[&"ui_left", -1], [&"ui_right", 1]]:
			if e.is_action_pressed(par[0], true):
				b.accept_event()
				paso.call(par[1])
		if e is InputEventMouseButton:           # con el ratón cuenta el lado; con A o Intro, siempre el siguiente
			b.set_meta(&"lado", -1 if e.position.x < b.size.x * 0.4 else 1)
		elif e.is_action(&"ui_accept"):
			b.set_meta(&"lado", 1))
	b.pressed.connect(func() -> void: paso.call(b.get_meta(&"lado", 1)))
	_fila(en, nombre, descripcion, b)
	listas[id] = b
	_textos[b] = texto


func _pintar() -> void:
	for b: Button in _textos:
		b.text = "◀   %s   ▶" % (_textos[b] as Callable).call()
