extends Control
## Menú principal: elegir modo de juego. Se maneja con ratón, táctil, teclado o mando (cruceta / stick y A).
##  - Clásico: el juego del Lobo online, compatible con la web (mismo servidor y mismas salas).
##  - Wolf Party: el modo nuevo, en desarrollo.

const CLASICO := "res://clasico/inicio/inicio_clasico.tscn"
const WOLF_PARTY := "res://mapas/pueblo/pueblo.tscn"
const WOLF_PARTY_RED := "res://red/sala_red.tscn"

var _descripcion: Label
var _primero: Button
var _red: Button                      # «Wolf Party en red»: la última de las grandes de arriba
var _graficos: Button
var _fps: Button
var _sonido: Button
var _salir: Button                    # (no está en la web)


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

	var titulo := TemaLobo.texto("LOBO", 72, TemaLobo.ACENTO)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(titulo)
	var sub := TemaLobo.texto("Elige cómo jugar", 18, TemaLobo.APAGADO)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(sub)
	caja.add_child(_hueco(10))

	_primero = _opcion(caja, "Clásico", "El juego del Lobo de siempre, online. Puedes jugar en la misma sala que quien entre desde la web.",
		_ir.bind(CLASICO))
	_opcion(caja, "Wolf Party", "El modo nuevo, en 3D. Todavía en desarrollo.", _ir.bind(WOLF_PARTY))
	_red = _opcion(caja, "Wolf Party en red", "Crear una partida o unirse a la de otro equipo (en local o en la misma red).",
		_ir.bind(WOLF_PARTY_RED))
	_ajustes_graficos(caja)
	if OS.get_name() != "Web":
		_salir = _opcion(caja, "Salir", "Cerrar el juego.", get_tree().quit)
	# la fila de botones pequeños, a mano: con la cruceta, los grandes de encima y debajo le ganan a los de al lado
	TemaLobo.unir_fila([_graficos, _fps, _sonido], _red, _salir)
	TemaLobo.vecino(_red, SIDE_BOTTOM, _graficos)
	if _salir:
		TemaLobo.vecino(_salir, SIDE_TOP, _graficos)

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


func _opcion(caja: VBoxContainer, titulo: String, descripcion: String, al_pulsar: Callable) -> Button:
	var b := TemaLobo.boton(titulo, 64)
	b.add_theme_font_size_override(&"font_size", 26)
	b.focus_entered.connect(func() -> void: _descripcion.text = descripcion)
	b.pressed.connect(al_pulsar)
	caja.add_child(b)
	return b


## Los botones pequeños: la calidad de los gráficos (Automático: el móvil va más ligero), el contador de fps y el sonido.
func _ajustes_graficos(caja: VBoxContainer) -> void:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override(&"separation", 10)
	_graficos = TemaLobo.boton("", 44)
	_graficos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_graficos.focus_entered.connect(func() -> void: _descripcion.text = "Calidad de los gráficos. Automático: en el móvil baja la resolución y los efectos para ir más fluido; en el ordenador, todo al máximo.")
	_graficos.pressed.connect(func() -> void:
		Graficos.siguiente_modo()
		_poner_textos_graficos())
	fila.add_child(_graficos)
	_fps = TemaLobo.boton("", 44)
	_fps.focus_entered.connect(func() -> void: _descripcion.text = "Enseña los fotogramas por segundo arriba a la derecha (para ver si va fluido).")
	_fps.pressed.connect(func() -> void:
		Graficos.poner_fps(not Graficos.mostrar_fps)
		_poner_textos_graficos())
	fila.add_child(_fps)
	_sonido = TemaLobo.boton("Sonido", 44)
	_sonido.focus_entered.connect(func() -> void: _descripcion.text = "El volumen de la música, los efectos y el ambiente.")
	_sonido.pressed.connect(func() -> void: AjustesSonido.abrir(self))
	fila.add_child(_sonido)
	for b: Button in [_graficos, _fps, _sonido]:
		b.add_theme_font_size_override(&"font_size", 17)
	caja.add_child(fila)
	_poner_textos_graficos()


func _poner_textos_graficos() -> void:
	_graficos.text = "Gráficos: %s" % Graficos.texto_modo()
	_fps.text = "FPS: %s" % ("sí" if Graficos.mostrar_fps else "no")


func _ir(escena: String) -> void:
	if escena == WOLF_PARTY:              # el mapa tarda: con pantalla de carga
		PantallaCarga.ir_a(get_tree(), escena)
	else:
		get_tree().change_scene_to_file(escena)


func _hueco(alto: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = alto
	return c
