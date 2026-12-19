class_name AjustesSonido
extends CanvasLayer
## Los controles de volumen (general, música, efectos y ambiente), encima de lo que haya: se abren igual desde el menú
## principal, el de elegir personaje y el de la partida en red (AjustesSonido.abrir(nodo)). Ratón, dedos, teclado o mando:
## arriba / abajo elige y izquierda / derecha cambia; Esc, B o «Volver» lo cierra. Se oye al momento y se guarda al cerrar.

const FILAS := [[&"Master", "General"], [&"Musica", "Música"], [&"Efectos", "Efectos"], [&"Ambiente", "Ambiente"]]

var barras := {}                    ## bus -> HSlider
var _foco: Control                  # quien tenía el foco al abrir
var _muestra: AudioStreamPlayer


static func abrir(desde: Node) -> AjustesSonido:
	var a := AjustesSonido.new()
	a._foco = desde.get_viewport().gui_get_focus_owner()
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
	panel.custom_minimum_size.x = 480
	panel.add_theme_stylebox_override(&"panel", ReglasPartida.fondo_panel())
	centro.add_child(panel)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override(&"separation", 14)
	panel.add_child(caja)
	caja.add_child(TemaLobo.texto("Sonido", 26, TemaLobo.ACENTO))
	var controles: Array[Control] = []
	for f: Array in FILAS:
		controles.append(_fila(caja, f[0], f[1]))
	var volver := TemaLobo.boton("Volver", 48)
	volver.pressed.connect(cerrar)
	caja.add_child(volver)
	controles.append(volver)
	# el foco da la vuelta aquí dentro: no se va a los botones de debajo
	for i in controles.size():
		var c := controles[i]
		var antes := c.get_path_to(controles[i - 1])
		var despues := c.get_path_to(controles[(i + 1) % controles.size()])
		c.focus_neighbor_top = antes
		c.focus_previous = antes
		c.focus_neighbor_bottom = despues
		c.focus_next = despues
	volver.focus_neighbor_left = ^"."
	volver.focus_neighbor_right = ^"."
	controles[0].grab_focus()
	# en el menú no suena ningún efecto: al mover su barra, uno de muestra
	_muestra = AudioStreamPlayer.new()
	_muestra.bus = Sonidos.BUS
	_muestra.stream = Sonidos.muestra(&"recoger")
	add_child(_muestra)


func _exit_tree() -> void:
	Sonidos.guardar_volumenes()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_volver") or event.is_action_pressed(&"menu"):
		get_viewport().set_input_as_handled()
		cerrar()


func cerrar() -> void:
	if is_instance_valid(_foco) and _foco.is_visible_in_tree():
		_foco.grab_focus()
	queue_free()


func _fila(caja: VBoxContainer, bus: StringName, nombre: String) -> HSlider:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override(&"separation", 16)
	caja.add_child(fila)
	var titulo := TemaLobo.texto(nombre, 20)
	titulo.custom_minimum_size.x = 110
	fila.add_child(titulo)
	var barra := HSlider.new()
	barra.max_value = 1.0
	barra.step = 0.05
	barra.value = Sonidos.volumen(bus)
	barra.custom_minimum_size.y = 40
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(barra)
	var cuanto := TemaLobo.texto("", 18, TemaLobo.APAGADO)
	cuanto.custom_minimum_size.x = 64
	cuanto.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cuanto.text = _texto(barra.value)
	fila.add_child(cuanto)
	barra.mouse_entered.connect(barra.grab_focus)
	barra.focus_entered.connect(func() -> void: titulo.add_theme_color_override(&"font_color", TemaLobo.ACENTO))
	barra.focus_exited.connect(func() -> void: titulo.add_theme_color_override(&"font_color", TemaLobo.TEXTO))
	barra.value_changed.connect(func(v: float) -> void:
		Sonidos.poner_volumen(bus, v)
		cuanto.text = _texto(v)
		if bus == Sonidos.BUS and _muestra.stream and not _muestra.playing:
			_muestra.play())
	barras[bus] = barra
	return barra


func _texto(v: float) -> String:
	return "%d %%" % roundi(v * 100.0)
