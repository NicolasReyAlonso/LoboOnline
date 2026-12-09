extends Control
## Wolf Party en red: crear una partida o unirse a una por su dirección, y la sala de espera (quién está, con qué
## personaje, y el anfitrión la empieza). Provisional: el lobby de verdad (salas públicas y privadas, roles, equilibrio)
## llegará en otra fase. La red la lleva el autoload Red.

const AL_AZAR := "Al azar"

var _form: VBoxContainer
var _sala: VBoxContainer
var _nick: LineEdit
var _ip: LineEdit
var _puerto: LineEdit
var _aviso: Label
var _lista: VBoxContainer
var _eleccion: OptionButton
var _empezar: Button
var _direcciones: Label
var _ids: Array[String] = [""]      # índice del OptionButton -> personaje


func _ready() -> void:
	theme = TemaLobo.tema()
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	add_child(TemaLobo.fondo())
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 520
	centro.add_child(panel)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override(&"separation", 12)
	panel.add_child(caja)
	caja.add_child(TemaLobo.texto("Wolf Party en red", 30, TemaLobo.ACENTO))
	_aviso = TemaLobo.texto("", 15, TemaLobo.PELIGRO)
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(_aviso)

	_form = VBoxContainer.new()
	_form.add_theme_constant_override(&"separation", 10)
	caja.add_child(_form)
	_nick = _campo(_form, "Tu nombre", Red.nick, "Cómo te verán los demás")
	_nick.max_length = 16
	_ip = _campo(_form, "Dirección de la partida (para unirse)", "127.0.0.1", "IP del anfitrión")
	_puerto = _campo(_form, "Puerto", str(Red.PUERTO), "")
	var crear := TemaLobo.boton("Crear partida")
	crear.pressed.connect(_crear)
	_form.add_child(crear)
	var unirse := TemaLobo.boton("Unirse")
	unirse.pressed.connect(_unirse)
	_form.add_child(unirse)
	var volver := TemaLobo.boton("Volver")
	volver.pressed.connect(Red.salir)
	_form.add_child(volver)

	_sala = VBoxContainer.new()
	_sala.add_theme_constant_override(&"separation", 10)
	caja.add_child(_sala)
	_direcciones = TemaLobo.texto("", 15, TemaLobo.APAGADO)
	_direcciones.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sala.add_child(_direcciones)
	_lista = VBoxContainer.new()
	_lista.add_theme_constant_override(&"separation", 4)
	_sala.add_child(_lista)
	_sala.add_child(TemaLobo.texto("Tu personaje (de momento, para probar)", 15, TemaLobo.APAGADO))
	_eleccion = OptionButton.new()
	_eleccion.custom_minimum_size.y = 48
	_eleccion.add_item(AL_AZAR)
	for f in FichaPersonaje.todas():
		_eleccion.add_item(f.nombre)
		_ids.append(Red.id_de(f))
	_eleccion.item_selected.connect(func(i: int) -> void: Red.elegir_personaje(_ids[i]))
	_sala.add_child(_eleccion)
	_empezar = TemaLobo.boton("Empezar partida")
	_empezar.pressed.connect(Red.empezar)
	_sala.add_child(_empezar)
	var salir := TemaLobo.boton("Salir de la sala")
	salir.pressed.connect(Red.salir)
	_sala.add_child(salir)

	Red.conectado.connect(_pintar)
	Red.sala_cambiada.connect(_pintar)
	Red.fallo.connect(_al_fallar)
	_aviso.text = Red.ultimo_fallo
	_pintar()
	var foco: Control = _nick if Red.nick == "" else crear
	(func() -> void:
		if foco.is_inside_tree() and foco.is_visible_in_tree():
			foco.grab_focus()).call_deferred()


func _campo(caja: VBoxContainer, titulo: String, valor: String, pista: String) -> LineEdit:
	caja.add_child(TemaLobo.texto(titulo, 15, TemaLobo.APAGADO))
	var e := LineEdit.new()
	e.text = valor
	e.placeholder_text = pista
	e.custom_minimum_size.y = 44
	caja.add_child(e)
	return e


func _crear() -> void:
	_aviso.text = ""
	Red.crear(_nick.text, int(_puerto.text))


func _unirse() -> void:
	_aviso.text = "Conectando…"
	_aviso.add_theme_color_override(&"font_color", TemaLobo.APAGADO)
	Red.unirse(_ip.text, _nick.text, int(_puerto.text))


func _al_fallar(texto: String) -> void:
	_aviso.add_theme_color_override(&"font_color", TemaLobo.PELIGRO)
	_aviso.text = texto
	_pintar()


func _pintar() -> void:
	var dentro := Red.activa() and not Red.jugadores.is_empty()
	_form.visible = not dentro
	_sala.visible = dentro
	if not dentro:
		return
	if _aviso.text == "Conectando…":
		_aviso.text = ""
	var anfitrion := Red.soy_servidor()
	_direcciones.text = ("Eres el anfitrión. Para unirse: %s, puerto %s" % [", ".join(_ips()), _puerto.text]) if anfitrion \
		else "Esperando a que el anfitrión empiece la partida…"
	for n in _lista.get_children():
		n.queue_free()
	var ids := Red.jugadores.keys()
	ids.sort()
	_lista.add_child(TemaLobo.texto("Jugadores (%d)" % ids.size(), 18))
	for id: int in ids:
		var j: Dictionary = Red.jugadores[id]
		var pj := AL_AZAR if j.personaje == "" else Red.ficha(j.personaje).nombre
		var linea := "%s · %s" % [j.nick, pj]
		if id == Red.mi_id():
			linea += "  (tú)"
		if id == 1:
			linea += "  · anfitrión"
		_lista.add_child(TemaLobo.texto(linea, 18, TemaLobo.TEXTO if id != Red.mi_id() else TemaLobo.ACENTO))
	var mio: Dictionary = Red.jugadores.get(Red.mi_id(), {})
	_eleccion.select(maxi(_ids.find(mio.get("personaje", "")), 0))
	_empezar.visible = anfitrion


func _ips() -> Array:
	var r := []
	for ip in IP.get_local_addresses():
		if ip.count(".") == 3 and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			r.append(ip)
	return r if not r.is_empty() else ["127.0.0.1"]
