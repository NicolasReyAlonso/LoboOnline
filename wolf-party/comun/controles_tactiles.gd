extends CanvasLayer
## Controles táctiles (autoload "Tactil"): en pantallas táctiles (Android), mientras se juega con la cámara en tercera
## persona, pinta y maneja:
##  - un joystick en la mitad izquierda (aparece donde se pone el dedo): mover_*, como el stick del mando;
##  - arrastrar en el resto de la pantalla: girar la cámara (CamaraTerceraPersona.girar);
##  - botones a la derecha: Acción (accion_principal), Acción 2 (accion_secundaria, se mantiene), Saltar, Usar
##    (interactuar), Correr (correr_fijo, se queda puesto) y Menú (y en red, Chat y Mapa); el cazador tiene además Arma y Recargar, y la bruja
##    Bajar (descender, en la escoba).
## Los botones mandan InputEventAction (Input.parse_input_event): el juego los ve igual que una tecla.
## Mientras están activos no se emula el ratón con el dedo (si no, cada toque sería un clic: un golpe). Fuera del juego
## (menús, sala, votación, pantalla final) se esconden y el dedo vuelve a ser un ratón para los botones.
## En el escritorio se pueden probar con --wp-tactil.

const ZONA_JOYSTICK := 0.4              ## fracción del ancho, desde la izquierda, en la que un dedo es el joystick
const RADIO_JOYSTICK := 0.11            ## del alto de la pantalla
const SENSIBILIDAD := 1.4               ## giro de cámara por píxel arrastrado, respecto al ratón
const COLOR := Color(1, 1, 1, 0.22)
const COLOR_PULSADO := Color(1, 0.82, 0.35, 0.55)
const COLOR_TEXTO := Color(1, 1, 1, 0.85)

# nombre, acción, posición (fracción de la pantalla desde la esquina inferior derecha), radio (del alto), modo
# modo: "pulsar" (mientras está el dedo), "alternar" (cada toque cambia)
const BOTONES := [
	["Acción", &"accion_principal", Vector2(0.11, 0.2), 0.1, "pulsar"],
	["Saltar", &"saltar", Vector2(0.27, 0.13), 0.075, "pulsar"],
	["Acción 2", &"accion_secundaria", Vector2(0.07, 0.47), 0.07, "pulsar"],
	["Usar", &"interactuar", Vector2(0.22, 0.38), 0.065, "pulsar"],
	["Correr", &"correr_fijo", Vector2(0.37, 0.27), 0.06, "alternar"],
	["Menú", &"menu", Vector2(0.05, 0.8), 0.045, "pulsar"],
]
const BOTONES_RED := [                  # solo en una partida en red
	["Chat", &"chat", Vector2(0.05, 0.66), 0.045, "pulsar"],
	["Mapa", &"mapa", Vector2(0.17, 0.8), 0.045, "pulsar"],
]
const BOTONES_CAZADOR := [
	["Arma", &"arma_siguiente", Vector2(0.35, 0.47), 0.05, "pulsar"],
	["Recargar", &"recargar", Vector2(0.47, 0.13), 0.05, "pulsar"],
]
const BOTONES_BRUJA := [
	["Bajar", &"descender", Vector2(0.47, 0.13), 0.055, "pulsar"],
]

var activo := false
var _forzado := false                   # --wp-tactil
var _lienzo: Control
var _fuente: Font
var _camara: CamaraTerceraPersona
var _botones: Array = []                # los de ahora: [nombre, acción, centro (px), radio (px), modo]
var _dedos := {}                        # índice del dedo -> "joystick" | "mirar" | índice de botón
var _joy_centro := Vector2.ZERO
var _joy := Vector2.ZERO                # -1..1
var _corriendo := false


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_forzado = "--wp-tactil" in OS.get_cmdline_user_args()
	_lienzo = Control.new()
	_lienzo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lienzo.draw.connect(_pintar)
	add_child(_lienzo)
	_fuente = ThemeDB.fallback_font
	visible = false


# el botón "atrás" de Android: en el juego abre el menú; en los menús, vuelve
func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_GO_BACK_REQUEST:
		_mandar(&"menu" if activo else &"ui_cancel", true)
		_mandar(&"menu" if activo else &"ui_cancel", false)


## ¿Se juega con los dedos? (pantalla táctil, o --wp-tactil para probar)
func hay_tactil() -> bool:
	return _forzado or OS.has_feature("mobile")     # no en un portátil con pantalla táctil: ahí hay ratón


func _process(_delta: float) -> void:
	var cam := _camara_activa()
	var ahora := cam != null and hay_tactil()
	if ahora != activo:
		_activar(ahora)
	_camara = cam
	if activo:
		_poner_botones()
		_lienzo.queue_redraw()


# la cámara con la que se está jugando, si se puede jugar (no bloqueada por un menú, la votación o el final)
func _camara_activa() -> CamaraTerceraPersona:
	var c := get_viewport().get_camera_3d()
	var n: Node = c
	while n and not n is CamaraTerceraPersona:
		n = n.get_parent()
	var cam := n as CamaraTerceraPersona
	# el objetivo puede estar ya borrado (al empezar una partida en red se cambia de personaje)
	if cam == null or cam.bloqueada or not is_instance_valid(cam.objetivo) or not cam.objetivo is Personaje:
		return null
	return cam


func _activar(si: bool) -> void:
	activo = si
	visible = si
	if not _forzado:
		Input.emulate_mouse_from_touch = not si
	if not si:
		_soltar_todo()


func _soltar_todo() -> void:
	for d: int in _dedos.keys():
		_soltar_dedo(d)
	_dedos.clear()
	_poner_joystick(Vector2.ZERO)


func _poner_botones() -> void:
	var tam := _lienzo.size
	var lista: Array = BOTONES.duplicate()
	if Red.en_partida:
		lista += BOTONES_RED
	var yo := _camara.objetivo
	if yo is Cazador:
		lista += BOTONES_CAZADOR
	elif yo is Bruja:
		lista += BOTONES_BRUJA
	_botones.clear()
	for b: Array in lista:
		var centro := Vector2(tam.x - b[2].x * tam.y * 1.5, tam.y - b[2].y * tam.y)
		_botones.append([b[0], b[1], centro, b[3] * tam.y, b[4]])


func _input(event: InputEvent) -> void:
	if not activo:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_tocar(event.index, event.position)
		else:
			_soltar_dedo(event.index)
			_dedos.erase(event.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		match _dedos.get(event.index):
			"joystick":
				var radio := RADIO_JOYSTICK * _lienzo.size.y
				_poner_joystick(((event.position - _joy_centro) / radio).limit_length(1.0))
			"mirar":
				if is_instance_valid(_camara):
					_camara.girar(event.relative * SENSIBILIDAD)
		get_viewport().set_input_as_handled()


func _tocar(dedo: int, donde: Vector2) -> void:
	for i in _botones.size():
		var b: Array = _botones[i]
		if donde.distance_to(b[2]) <= b[3] * 1.15:
			_dedos[dedo] = i
			if b[4] == "alternar":
				_corriendo = not _corriendo
				_mandar(b[1], true)
				_mandar(b[1], false)
			else:
				_mandar(b[1], true)
			return
	if donde.x < _lienzo.size.x * ZONA_JOYSTICK and not _dedos.values().has("joystick"):
		_dedos[dedo] = "joystick"
		_joy_centro = donde
		_poner_joystick(Vector2.ZERO)
	else:
		_dedos[dedo] = "mirar"


func _soltar_dedo(dedo: int) -> void:
	var que: Variant = _dedos.get(dedo)
	if que is int and que < _botones.size():
		var b: Array = _botones[que]
		if b[4] == "pulsar":
			_mandar(b[1], false)
	elif que == "joystick":
		_poner_joystick(Vector2.ZERO)


func _mandar(accion: StringName, pulsada: bool) -> void:
	var e := InputEventAction.new()
	e.action = accion
	e.pressed = pulsada
	e.strength = 1.0 if pulsada else 0.0
	Input.parse_input_event(e)


func _poner_joystick(v: Vector2) -> void:
	_joy = v
	for par: Array in [[&"mover_izquierda", -v.x], [&"mover_derecha", v.x], [&"mover_adelante", -v.y],
			[&"mover_atras", v.y]]:
		if par[1] > 0.05:
			Input.action_press(par[0], par[1])
		else:
			Input.action_release(par[0])


func _pintar() -> void:
	var alto := _lienzo.size.y
	var radio := RADIO_JOYSTICK * alto
	if _dedos.values().has("joystick"):
		_lienzo.draw_circle(_joy_centro, radio, COLOR, false, 3.0)
		_lienzo.draw_circle(_joy_centro + _joy * radio, radio * 0.45, COLOR_PULSADO)
	else:
		var sitio := Vector2(alto * 0.22, alto * 0.75)
		_lienzo.draw_circle(sitio, radio, COLOR, false, 3.0)
		_lienzo.draw_circle(sitio, radio * 0.45, COLOR)
	var pulsados: Array = _dedos.values()
	for i in _botones.size():
		var b: Array = _botones[i]
		var encendido: bool = pulsados.has(i) or (b[4] == "alternar" and _corriendo)
		_lienzo.draw_circle(b[2], b[3], COLOR_PULSADO if encendido else COLOR)
		_lienzo.draw_circle(b[2], b[3], Color(1, 1, 1, 0.45), false, 2.0)
		var tam_letra := int(clampf(b[3] * 0.42, 12, 30))
		var ancho := _fuente.get_string_size(b[0], HORIZONTAL_ALIGNMENT_CENTER, -1, tam_letra).x
		_lienzo.draw_string(_fuente, b[2] + Vector2(-ancho / 2.0, tam_letra * 0.35), b[0],
			HORIZONTAL_ALIGNMENT_LEFT, -1, tam_letra, COLOR_TEXTO)
