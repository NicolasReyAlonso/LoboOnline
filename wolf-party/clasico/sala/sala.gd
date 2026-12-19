extends Control
## Sala del modo clásico (provisional): código, jugadores y salir. El lobby completo (avatares, ajustes, empezar) y la
## partida vienen en los siguientes pasos.

const INICIO := "res://clasico/inicio/inicio_clasico.tscn"

var _codigo: Label
var _conexion: Label
var _jugadores: VBoxContainer
var _estado: Label
var _salir: Button
var _visibilidad: Button
var _estaban: Array = []              # los que había (para el sonido de entrar y salir)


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

	caja.add_child(TemaLobo.texto("Sala", 18, TemaLobo.APAGADO))
	_codigo = TemaLobo.texto("", 48, TemaLobo.ACENTO)
	caja.add_child(_codigo)
	_conexion = TemaLobo.texto("", 15, TemaLobo.PELIGRO)
	caja.add_child(_conexion)
	_estado = TemaLobo.texto("", 16, TemaLobo.APAGADO)
	caja.add_child(_estado)
	_visibilidad = TemaLobo.boton("", 48)
	_visibilidad.pressed.connect(_cambiar_visibilidad)
	caja.add_child(_visibilidad)
	_jugadores = VBoxContainer.new()
	_jugadores.add_theme_constant_override(&"separation", 6)
	caja.add_child(_jugadores)
	_salir = TemaLobo.boton("Salir de la sala")
	_salir.pressed.connect(_salir_de_sala)
	caja.add_child(_salir)

	ServidorLobo.sala_cambiada.connect(_pintar)
	ServidorLobo.conexion_cambiada.connect(_al_cambiar_conexion)
	ServidorLobo.conectar()
	_pintar(ServidorLobo.sala)
	_salir.grab_focus.call_deferred()


func _pintar(sala: Dictionary) -> void:
	if sala.is_empty():
		if is_inside_tree():
			get_tree().change_scene_to_file(INICIO)
		return
	_codigo.text = str(sala.code)
	_conexion.text = "" if ServidorLobo.conectado() else "Reconectando…"
	var publica: bool = sala.get("isPublic", false)
	var anfitrion := ServidorLobo.soy_anfitrion()
	_visibilidad.text = ("Pública: sale en «Buscar partidas»" if publica else "Privada: solo con el código") \
		+ ("  (cambiar)" if anfitrion else "")
	_visibilidad.disabled = not anfitrion
	var limites: Dictionary = sala.get("limits", {})
	var jugadores: Array = sala.get("players", [])
	_estado.text = "%d jugadores (de %d a %d) · %s" % [jugadores.size(), limites.get("minPlayers", 0),
		limites.get("maxPlayers", 0), {"lobby": "esperando", "playing": "en partida", "ended": "terminada"}.get(sala.status, sala.status)]
	var estan := jugadores.map(func(p: Dictionary) -> Variant: return p.id)
	Sonidos.menu.sala(_estaban, estan)
	_estaban = estan
	for n in _jugadores.get_children():
		n.queue_free()
	for p: Dictionary in jugadores:
		var linea := str(p.name)
		if p.id == sala.get("youId"):
			linea += " (tú)"
		if p.isHost:
			linea += " · anfitrión"
		var l := TemaLobo.texto(linea, 20, TemaLobo.TEXTO if p.connected else TemaLobo.APAGADO)
		if not p.connected:
			l.text += " · desconectado"
		_jugadores.add_child(l)


func _al_cambiar_conexion(_e: ClienteSocketIO.Estado) -> void:
	_pintar(ServidorLobo.sala)


func _cambiar_visibilidad() -> void:
	_visibilidad.disabled = true
	var res := await ServidorLobo.cambiar_visibilidad(not ServidorLobo.sala.get("isPublic", false))
	if not res.ok:
		_conexion.text = res.error
		Sonidos.menu.error()
	_pintar(ServidorLobo.sala)


func _salir_de_sala() -> void:
	_salir.disabled = true
	await ServidorLobo.salir_de_sala()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_volver"):
		get_viewport().set_input_as_handled()
		_salir.grab_focus()
