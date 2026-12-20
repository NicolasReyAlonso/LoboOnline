class_name PocionesHud
extends Control
## Las tres pociones de la bruja en la pantalla (abajo a la derecha, como el mazo de la vidente): la elegida para lanzar,
## levantada y más grande; encima, su nombre y lo que hace, y debajo de cada botella, cuántas lleva. Las que no tiene salen
## apagadas. Mientras a la roja le falta alguna, una barrita bajo su cuenta enseña lo que le queda a la siguiente. Rueda / cruceta cambian la elegida (Bruja._unhandled_input) y en el móvil se elige tocándola. Las botellas las
## dibuja hacer_pociones.py, en esta carpeta.
##
## Lo pone el Marcador (Personaje.panel_hud) solo para quien la juega.

const ANCHO := 80.0                   ## px de cada botella (la imagen es de 160 x 220)
const ALTO := ANCHO * 220.0 / 160.0
const PIE := 24.0                     ## px debajo de la botella, para la cuenta
const SUBE := 18.0                    ## px que se levanta la elegida
const GRANDE := 1.25                  ## y lo que crece
const HUECO := 92.0                   ## px entre una y la siguiente
const BARRA := Vector2(52.0, 5.0)     ## px de la barrita de la roja que se está recuperando
const COLORES := {"roja": Color(0.91, 0.19, 0.22), "azul": Color(0.25, 0.55, 1.0), "verde": Color(0.41, 0.84, 0.20)}
const NOMBRES := {"roja": "Poción explosiva", "azul": "Poción de vitalidad", "verde": "Poción de veneno"}

var bruja: Bruja
var _sitios: Array = []               # [posición, escala] dibujados de cada botella, suavizados
var _visto := []                      # con qué se dibujó la última vez
var _texto := Label.new()
var _detalle := Label.new()

static var _iconos := {}


func _init(de: Bruja) -> void:
	bruja = de
	name = "PocionesHud"
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -440.0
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
	_detalle.add_theme_font_size_override(&"font_size", 16)
	_texto.offset_bottom = 28.0
	_detalle.offset_top = 26.0
	_detalle.offset_bottom = 48.0


static func icono(cual: String) -> Texture2D:
	if not _iconos.has(cual):
		_iconos[cual] = load("res://personajes/bruja/pociones/%s.svg" % cual)
	return _iconos[cual]


## Lo que hace "cual", con los números de la bruja.
func detalle(cual: String) -> String:
	match cual:
		"azul": return "Cura %d al que pille, y quita el veneno" % roundi(bruja.cura_vitalidad)
		"verde": return "Quita %d de vida en %d s al que pille" % [roundi(bruja.danio_veneno), roundi(bruja.dura_veneno)]
	return "Hace daño y empuja al que pille"


## Lo que pone debajo de la botella.
func cuenta(cual: String) -> String:
	return "%d / %d" % [bruja.cuantas(cual), bruja.caben(cual)]


## Dónde va la botella "i": [centro, escala].
func sitio(i: int) -> Array:
	var donde := Vector2(size.x - ANCHO / 2.0 - 14.0 - (Bruja.POCIONES.size() - 1 - i) * HUECO, size.y - PIE - ALTO / 2.0)
	return [donde - Vector2(0, SUBE), GRANDE] if Bruja.POCIONES[i] == bruja.pocion else [donde, 1.0]


func _process(delta: float) -> void:
	if not is_instance_valid(bruja):
		queue_free()
		return
	var ahora := [bruja.pocion, bruja.rojas, bruja.vitalidades, bruja.venenos]
	var pintar := ahora != _visto or bruja.rellenando() > 0.0     # la barrita de la roja se mueve
	if pintar:
		_visto = ahora
		_texto.text = NOMBRES[bruja.pocion]
		_texto.add_theme_color_override(&"font_color", (COLORES[bruja.pocion] as Color).lightened(0.35))
		_detalle.text = detalle(bruja.pocion)
	var suave := 1.0 - exp(-16.0 * delta)
	_sitios.resize(Bruja.POCIONES.size())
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
		var cual: String = Bruja.POCIONES[i]
		var elegida := cual == bruja.pocion
		var hay := bruja.cuantas(cual) > 0
		var tam: Vector2 = Vector2(ANCHO, ALTO) * _sitios[i][1]
		var centro: Vector2 = _sitios[i][0]
		draw_texture_rect(icono(cual), Rect2(centro - tam / 2.0, tam), false,
			(Color.WHITE if elegida else Color(0.82, 0.82, 0.86)) if hay else Color(0.45, 0.45, 0.50, 0.75 if elegida else 0.55))
		var pie := Vector2(centro.x - HUECO / 2.0, centro.y + tam.y / 2.0 + 18.0)
		var t := 18 if elegida else 15
		draw_string_outline(letra, pie, cuenta(cual), HORIZONTAL_ALIGNMENT_CENTER, HUECO, t, 6, Color(0, 0, 0, 0.85))
		draw_string(letra, pie, cuenta(cual), HORIZONTAL_ALIGNMENT_CENTER, HUECO, t, Color.WHITE if hay else Color(0.65, 0.65, 0.70))
		if cual == "roja" and bruja.rellenando() > 0.0:
			var barra := Rect2(centro.x - BARRA.x / 2.0, pie.y + 6.0, BARRA.x, BARRA.y)
			draw_rect(barra.grow(1.0), Color(0, 0, 0, 0.7))
			draw_rect(Rect2(barra.position, Vector2(barra.size.x * bruja.rellenando(), barra.size.y)), (COLORES[cual] as Color).lightened(0.2))


## La poción que hay en "punto" (coordenadas del control); "" si ninguna.
func pocion_en(punto: Vector2) -> String:
	for i in _sitios.size():
		var tam: Vector2 = Vector2(ANCHO, ALTO) * _sitios[i][1]
		if Rect2((_sitios[i][0] as Vector2) - tam / 2.0, tam + Vector2(0, PIE)).has_point(punto):
			return Bruja.POCIONES[i]
	return ""


## Como MazoHud: solo se queda los clics que caen en una botella, y ninguno con el ratón capturado.
func _has_point(punto: Vector2) -> bool:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or not is_instance_valid(bruja):
		return false
	return pocion_en(punto) != ""


func _gui_input(event: InputEvent) -> void:
	var toca: bool = (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if not toca:
		return
	var cual := pocion_en(event.position)
	if cual != "":
		bruja.elegir(cual)
		accept_event()
