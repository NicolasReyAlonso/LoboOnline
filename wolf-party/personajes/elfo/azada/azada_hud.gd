class_name AzadaHud
extends Control
## La azada del elfo en la pantalla (abajo a la derecha, como las armas del cazador, las pociones de la bruja y el mazo de la
## vidente). Con la azada en la mano sale levantada, a todo color y con una muesca por cada golpe que aguanta (llena los que le
## quedan); sin ella, apagada y más pequeña, con lo que hay que hacer para tener una. Encima, su nombre y lo que hace.
## El icono lo dibuja hacer_icono.tscn, en esta carpeta, con la azada del juego.
##
## Lo pone el Marcador (Personaje.panel_hud) solo para quien lo juega.

const LADO := 112.0                   ## px del icono (la imagen es cuadrada, 192 x 192)
const PIE := 26.0                     ## px debajo del icono, para las muescas
const SUBE := 16.0                    ## px que se levanta con la azada en la mano
const GRANDE := 1.18                  ## y lo que crece
const MUESCA := Vector2(18.0, 9.0)    ## px de cada muesca
const COLOR := Color(0.78, 0.95, 0.55)
const LLENA := Color(1.0, 0.86, 0.45)
const GASTADA := Color(0.30, 0.30, 0.34, 0.85)

var elfo: Elfo
var _sitio := []                      # [centro, escala] dibujado, suavizado
var _visto := []
var _texto := Label.new()
var _detalle := Label.new()

static var _icono: Texture2D


func _init(de: Elfo) -> void:
	elfo = de
	name = "AzadaHud"
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -460.0
	offset_right = -16.0
	offset_top = -LADO - PIE - SUBE - 150.0
	offset_bottom = -68.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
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


static func icono() -> Texture2D:
	if _icono == null:
		_icono = load("res://personajes/elfo/azada/azada.png")
	return _icono


## ¿La lleva ya en la mano? (mientras la coge, todavía no)
func la_lleva() -> bool:
	return elfo.azada != null and elfo.montaje.azada.visible


## [golpes que le quedan, los que aguanta]; [0, 0] sin azada.
func golpes() -> Array:
	return [elfo.azada.quedan, elfo.azada.golpes] if la_lleva() else [0, 0]


func titulo() -> String:
	return "Azada" if la_lleva() else "Sin azada"


func detalle() -> String:
	if la_lleva():
		var q: int = elfo.azada.quedan
		return "Quita %d y aturde %s s · le queda%s %d golpe%s" % [roundi(elfo.danio_azada),
			String.num(elfo.aturdimiento, 1).replace(".", ","), "" if q == 1 else "n", q, "" if q == 1 else "s"]
	return "Hay azadas por las casas: E / X para cogerla"


## Dónde va el icono: [centro, escala].
func sitio() -> Array:
	var donde := Vector2(size.x - LADO / 2.0 - 14.0, size.y - PIE - LADO / 2.0)
	return [donde - Vector2(0, SUBE), GRANDE] if la_lleva() else [donde, 0.86]


func _process(delta: float) -> void:
	if not is_instance_valid(elfo):
		queue_free()
		return
	var ahora := [la_lleva(), golpes()]
	var pintar := ahora != _visto
	if pintar:
		_visto = ahora
		_texto.text = titulo()
		_texto.add_theme_color_override(&"font_color", COLOR if la_lleva() else Color(0.75, 0.75, 0.8))
		_detalle.text = detalle()
	var quiere := sitio()
	if _sitio.is_empty():
		_sitio = quiere
		pintar = true
	var antes: Vector2 = _sitio[0]
	var suave := 1.0 - exp(-16.0 * delta)
	_sitio[0] = antes.lerp(quiere[0], suave)
	_sitio[1] = lerpf(_sitio[1], quiere[1], suave)
	if pintar or antes.distance_squared_to(_sitio[0]) > 0.01:
		queue_redraw()


func _draw() -> void:
	if _sitio.is_empty():
		return
	var lleva := la_lleva()
	var tam := Vector2.ONE * LADO * float(_sitio[1])
	var centro: Vector2 = _sitio[0]
	# un fondo redondo y oscuro, para que se vea sobre la nieve
	draw_circle(centro, tam.x * 0.47, Color(0.05, 0.07, 0.06, 0.45 if lleva else 0.30))
	draw_arc(centro, tam.x * 0.47, 0.0, TAU, 48, Color(COLOR, 0.8) if lleva else Color(0.7, 0.7, 0.75, 0.35), 2.0, true)
	draw_texture_rect(icono(), Rect2(centro - tam / 2.0 * 0.92, tam * 0.92), false,
		Color.WHITE if lleva else Color(0.62, 0.62, 0.68, 0.8))
	var g := golpes()
	var n: int = g[1]
	if n <= 0:
		return
	var y := centro.y + tam.y / 2.0 + 6.0
	var x0 := centro.x - (n * MUESCA.x + (n - 1) * 6.0) / 2.0
	for i in n:
		var r := Rect2(Vector2(x0 + i * (MUESCA.x + 6.0), y), MUESCA)
		draw_rect(r.grow(2.0), Color(0, 0, 0, 0.8))
		draw_rect(r, LLENA if i < int(g[0]) else GASTADA)
