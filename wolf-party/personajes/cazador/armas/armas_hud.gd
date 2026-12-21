class_name ArmasHud
extends Control
## Las tres armas del cazador en la pantalla (abajo a la derecha, como las pociones de la bruja y el mazo de la vidente):
## la que lleva en la mano, levantada y más grande; encima, su nombre y lo que hace, y debajo de la escopeta y el rifle,
## «cargador / reserva». El hacha no gasta: sin cuenta. Un arma de fuego sin nada que disparar ni con qué recargar sale
## apagada. Rueda / cruceta cambian de arma (Cazador._unhandled_input) y en el móvil se coge tocándola. Los iconos los
## dibuja hacer_iconos.tscn, en esta carpeta, con las armas del modelo.
##
## Lo pone el Marcador (Personaje.panel_hud) solo para quien lo juega.

const ANCHO := 104.0                  ## px de cada icono (la imagen es de 256 x 192)
const ALTO := ANCHO * 192.0 / 256.0
const PIE := 24.0                     ## px debajo del icono, para la cuenta
const SUBE := 16.0                    ## px que se levanta la elegida
const GRANDE := 1.22                  ## y lo que crece
const HUECO := 112.0                  ## px entre una y la siguiente
const NOMBRES := {&"hacha": "Hacha", &"escopeta": "Escopeta", &"rifle": "Rifle"}
const COLOR := Color(1.0, 0.86, 0.6)

var cazador: Cazador
var _sitios: Array = []               # [posición, escala] dibujados de cada arma, suavizados
var _visto := []                      # con qué se dibujó la última vez
var _texto := Label.new()
var _detalle := Label.new()

static var _iconos := {}


func _init(de: Cazador) -> void:
	cazador = de
	name = "ArmasHud"
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -460.0
	offset_right = -16.0
	offset_top = -ALTO - PIE - SUBE - 150.0
	offset_bottom = -68.0
	mouse_filter = Control.MOUSE_FILTER_PASS
	for l: Label in [_texto, _detalle]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.add_theme_constant_override(&"outline_size", 6)
		l.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.anchor_right = 1.0
		add_child(l)
	_texto.add_theme_font_size_override(&"font_size", 22)
	_texto.add_theme_color_override(&"font_color", COLOR)
	_detalle.add_theme_font_size_override(&"font_size", 16)
	_texto.offset_bottom = 28.0
	_detalle.offset_top = 26.0
	_detalle.offset_bottom = 48.0


static func icono(cual: StringName) -> Texture2D:
	if not _iconos.has(cual):
		_iconos[cual] = load("res://personajes/cazador/armas/%s.png" % cual)
	return _iconos[cual]


## Lo que hace "cual", con los números del cazador.
func detalle(cual: StringName) -> String:
	match cual:
		&"escopeta":
			var e := cazador.escopeta
			return "Hasta %d de cerca, si dan los %d perdigones" % [roundi(float(e.danio) * int(e.perdigones)), int(e.perdigones)]
		&"rifle":
			return "Quita %d, desde muy lejos" % roundi(float(cazador.rifle.danio))
	return "Golpea y empuja a los que tenga delante"


## Lo que pone debajo del arma: «cargador / reserva»; nada en el hacha.
func cuenta(cual: StringName) -> String:
	if cual == &"hacha":
		return ""
	return "%d / %d" % [cazador.balas[cual], cazador.reserva[cual]]


## ¿Le queda algo que disparar o con qué recargar?
func tiene(cual: StringName) -> bool:
	return cual == &"hacha" or cazador.balas[cual] + cazador.reserva[cual] > 0


## Dónde va el arma "i": [centro, escala].
func sitio(i: int) -> Array:
	var donde := Vector2(size.x - ANCHO / 2.0 - 14.0 - (Cazador.ARMAS.size() - 1 - i) * HUECO, size.y - PIE - ALTO / 2.0)
	return [donde - Vector2(0, SUBE), GRANDE] if Cazador.ARMAS[i] == cazador.arma else [donde, 1.0]


func _process(delta: float) -> void:
	if not is_instance_valid(cazador):
		queue_free()
		return
	var ahora := [cazador.arma, cazador.balas.duplicate(), cazador.reserva.duplicate()]
	var pintar := ahora != _visto
	if pintar:
		_visto = ahora
		_texto.text = NOMBRES[cazador.arma]
		_detalle.text = detalle(cazador.arma)
	var suave := 1.0 - exp(-16.0 * delta)
	_sitios.resize(Cazador.ARMAS.size())
	for i in _sitios.size():
		var quiere := sitio(i)
		if _sitios[i] == null:
			_sitios[i] = quiere
			pintar = true
		var s: Array = _sitios[i]
		var antes: Vector2 = s[0]
		s[0] = antes.lerp(quiere[0], suave)
		s[1] = lerpf(s[1], quiere[1], suave)
		pintar = pintar or antes.distance_squared_to(s[0]) > 0.01
	if pintar:
		queue_redraw()


func _draw() -> void:
	var letra := get_theme_default_font()
	for i in _sitios.size():
		var cual: StringName = Cazador.ARMAS[i]
		var elegida := cual == cazador.arma
		var hay := tiene(cual)
		var tam: Vector2 = Vector2(ANCHO, ALTO) * _sitios[i][1]
		var centro: Vector2 = _sitios[i][0]
		draw_texture_rect(icono(cual), Rect2(centro - tam / 2.0, tam), false,
			(Color.WHITE if elegida else Color(0.80, 0.80, 0.84)) if hay else Color(0.45, 0.45, 0.50, 0.75 if elegida else 0.55))
		var texto := cuenta(cual)
		if texto == "":
			continue
		var pie := Vector2(centro.x - HUECO / 2.0, centro.y + tam.y / 2.0 + 16.0)
		var t := 18 if elegida else 15
		draw_string_outline(letra, pie, texto, HORIZONTAL_ALIGNMENT_CENTER, HUECO, t, 6, Color(0, 0, 0, 0.85))
		var color := Color.WHITE if cazador.balas[cual] > 0 else (Color(1.0, 0.72, 0.45) if hay else Color(0.65, 0.65, 0.70))
		draw_string(letra, pie, texto, HORIZONTAL_ALIGNMENT_CENTER, HUECO, t, color)


## El arma que hay en "punto" (coordenadas del control); &"" si ninguna.
func arma_en(punto: Vector2) -> StringName:
	for i in _sitios.size():
		var tam: Vector2 = Vector2(ANCHO, ALTO) * _sitios[i][1]
		if Rect2((_sitios[i][0] as Vector2) - tam / 2.0, tam + Vector2(0, PIE)).has_point(punto):
			return Cazador.ARMAS[i]
	return &""


## Como PocionesHud: solo se queda los clics que caen en un arma, y ninguno con el ratón capturado.
func _has_point(punto: Vector2) -> bool:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or not is_instance_valid(cazador):
		return false
	return arma_en(punto) != &""


func _gui_input(event: InputEvent) -> void:
	var toca: bool = (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if not toca:
		return
	var cual := arma_en(event.position)
	if cual != &"":
		cazador.elegir(cual)
		accept_event()
