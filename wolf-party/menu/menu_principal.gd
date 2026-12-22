extends Control
## Menú principal: elegir modo de juego. Se maneja con ratón, táctil, teclado o mando (cruceta / stick y A).
##  - Clásico: el juego del Lobo online, compatible con la web (mismo servidor y mismas salas).
##  - Wolf Party: el modo nuevo, en desarrollo. Al pulsarlo se elige el mapa (Mapas.LISTA); con B o Esc se vuelve.

const CLASICO := "res://clasico/inicio/inicio_clasico.tscn"
const WOLF_PARTY_RED := "res://red/sala_red.tscn"

var _titulo: Label
var _sub: Label
var _descripcion: Label
var _primero: Button
var _wolf_party: Button
var _modos: VBoxContainer                # los botones de elegir modo y, en su sitio, los de elegir mapa
var _mapas: VBoxContainer


func _ready() -> void:
	theme = TemaLobo.tema()
	Sonidos.musica.poner(&"menu")
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	add_child(TemaLobo.fondo())

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var caja := VBoxContainer.new()
	caja.custom_minimum_size.x = 420
	caja.add_theme_constant_override(&"separation", 8)
	centro.add_child(caja)

	_titulo = TemaLobo.texto("LOBO", 72, TemaLobo.ACENTO)
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(_titulo)
	_sub = TemaLobo.texto("Elige cómo jugar", 18, TemaLobo.APAGADO)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(_sub)
	caja.add_child(_hueco(10))
	_modos = _botonera(caja)
	_mapas = _botonera(caja)
	_mapas.visible = false

	_primero = _opcion(_modos, "Clásico", "El juego del Lobo de siempre, online. Puedes jugar en la misma sala que quien entre desde la web.",
		_ir.bind(CLASICO))
	_wolf_party = _opcion(_modos, "Wolf Party", "El modo nuevo, en 3D. Todavía en desarrollo.", _elegir_mapa.bind(true))
	_opcion(_modos, "Wolf Party en red", "Crear una partida o unirse a la de otro equipo (en local o en la misma red).",
		_ir.bind(WOLF_PARTY_RED))
	_opcion(_modos, "Opciones", "Sonido y gráficos: volúmenes, calidad, resolución y pantalla completa." if Graficos.con_ventana()
		else "Sonido y gráficos: volúmenes y calidad.", func() -> void: Opciones.abrir(self))
	if OS.get_name() != "Web":
		_opcion(_modos, "Salir", "Cerrar el juego.", get_tree().quit)

	for m in Mapas.LISTA:
		_opcion(_mapas, m.nombre, m.descripcion, func() -> void: Mapas.ir_a(get_tree(), m.escena))
	_opcion(_mapas, "Volver", "Volver a elegir cómo jugar.", _elegir_mapa.bind(false))

	caja.add_child(_hueco(8))
	_descripcion = TemaLobo.texto("", 17, TemaLobo.APAGADO)
	_descripcion.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_descripcion.custom_minimum_size.y = 56
	caja.add_child(_descripcion)

	var ayuda := TemaLobo.texto("Cruceta o flechas: elegir · A, Intro o clic: aceptar", 14, Color(TemaLobo.APAGADO, 0.7))
	ayuda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ayuda.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	ayuda.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ayuda.offset_top = -44
	ayuda.offset_bottom = -16
	add_child(ayuda)
	if Sonidos.creditos() != "":
		var creditos := TemaLobo.texto(Sonidos.creditos(), 11, Color(TemaLobo.APAGADO, 0.55))
		creditos.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		creditos.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		creditos.grow_vertical = Control.GROW_DIRECTION_BEGIN
		creditos.offset_top = -18
		creditos.offset_bottom = -2
		add_child(creditos)

	(func() -> void:                     # si se entra directo en red (--wp-crear...), ya no está
		if _primero.is_inside_tree():
			_primero.grab_focus()).call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if _mapas.visible and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_volver")):
		get_viewport().set_input_as_handled()
		Sonidos.menu.volver()
		_elegir_mapa(false)


## Pone los botones de los mapas en el sitio de los de los modos, o al revés.
func _elegir_mapa(si: bool) -> void:
	_mapas.custom_minimum_size.y = _modos.size.y     # con menos botones, que no se mueva el título
	_modos.visible = not si
	_mapas.visible = si
	_titulo.text = "Wolf Party" if si else "LOBO"
	_sub.text = "Elige el mapa" if si else "Elige cómo jugar"
	(_mapas.get_child(0) as Button if si else _wolf_party).grab_focus()


func _botonera(caja: VBoxContainer) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override(&"separation", 8)
	caja.add_child(b)
	return b


func _opcion(caja: VBoxContainer, titulo: String, descripcion: String, al_pulsar: Callable) -> Button:
	var b := TemaLobo.boton(titulo, 56)
	b.add_theme_font_size_override(&"font_size", 26)
	b.focus_entered.connect(func() -> void: _descripcion.text = descripcion)
	b.pressed.connect(al_pulsar)
	caja.add_child(b)
	return b


func _ir(escena: String) -> void:
	get_tree().change_scene_to_file(escena)


func _hueco(alto: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = alto
	return c
