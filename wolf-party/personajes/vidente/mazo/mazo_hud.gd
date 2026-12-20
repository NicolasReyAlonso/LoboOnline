class_name MazoHud
extends Control
## El mazo de la vidente en la pantalla (abajo a la derecha, encima de la munición): sus cartas en abanico, con su cara,
## y la elegida para lanzar levantada, más grande y con un borde de su color; encima, su nombre y lo que hace. Rueda /
## cruceta cambian la elegida (Vidente._unhandled_input) y en el móvil se elige tocándola.
##
## Lo pone el Marcador (Personaje.panel_hud) solo para quien la juega: a los demás no se les enseña la mano.

const ANCHO := 74.0                   ## px de cada carta (la cara es de 256 x 452)
const ALTO := ANCHO * 452.0 / 256.0
const SUBE := 30.0                    ## px que se levanta la elegida
const GRANDE := 1.14                  ## y lo que crece
const HUECO_MAX := 52.0               ## px entre cartas, como mucho (con muchas se juntan)
const ANCHO_MANO := 430.0             ## px que puede ocupar el abanico
const GIRO := 3.5                     ## grados entre una carta y la siguiente

var vidente: Vidente
var _sitios: Array = []               # [posición, giro, escala] dibujados de cada carta, suavizados
var _texto: Label
var _detalle: Label


func _init(de: Vidente) -> void:
	vidente = de
	name = "MazoHud"
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -ANCHO_MANO - 40.0
	offset_right = -16.0
	offset_top = -ALTO - SUBE - 150.0
	offset_bottom = -78.0
	mouse_filter = Control.MOUSE_FILTER_PASS
	_texto = Label.new()
	_detalle = Label.new()
	for l: Label in [_texto, _detalle]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.add_theme_constant_override(&"outline_size", 6)
		l.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.anchor_right = 1.0
		add_child(l)
	_texto.add_theme_font_size_override(&"font_size", 22)
	_detalle.add_theme_font_size_override(&"font_size", 16)
	_texto.offset_top = 0.0
	_texto.offset_bottom = 28.0
	_detalle.offset_top = 26.0
	_detalle.offset_bottom = 48.0


func _ready() -> void:
	vidente.mano_cambiada.connect(_cambio)
	_cambio()


func _cambio() -> void:
	var t := vidente.elegida()
	_texto.text = Mazo.nombre(t) if t != &"" else "Sin cartas"
	_texto.add_theme_color_override(&"font_color", Mazo.TIPOS[t].color.lightened(0.35) if t != &"" else Color(0.8, 0.8, 0.85))
	_detalle.text = Mazo.TIPOS[t].texto if t != &"" else "Se encuentran por las casas, y cada noche llegan dos"
	queue_redraw()


## Dónde va la carta "i" de "n" (la esquina de abajo a la derecha del abanico es la de la última): [centro, giro, escala].
func sitio(i: int, n: int) -> Array:
	var hueco := minf(HUECO_MAX, (ANCHO_MANO - ANCHO) / maxf(n - 1, 1))
	var derecha := size.x - ANCHO / 2.0 - 6.0
	var x := derecha - (n - 1 - i) * hueco
	var medio := (n - 1) / 2.0
	var giro := deg_to_rad((i - medio) * GIRO)
	var y := size.y - ALTO / 2.0 - 4.0 + absf(i - medio) * absf(i - medio) * 0.9       # el abanico baja hacia los lados
	var escala := 1.0
	if i == vidente.seleccion:
		y -= SUBE
		escala = GRANDE
		giro *= 0.3
	return [Vector2(x, y), giro, escala]


func _process(delta: float) -> void:
	if not is_instance_valid(vidente):
		queue_free()
		return
	var n := vidente.mano.size()
	if _sitios.size() != n:
		_sitios.resize(n)
	var suave := 1.0 - exp(-16.0 * delta)
	var moviendo := false
	for i in n:
		var quiere := sitio(i, n)
		if _sitios[i] == null:
			_sitios[i] = quiere.duplicate()
			_sitios[i][0] += Vector2(0, 40)          # las nuevas entran desde abajo
		var s: Array = _sitios[i]
		var antes: Vector2 = s[0]
		s[0] = (s[0] as Vector2).lerp(quiere[0], suave)
		s[1] = lerpf(s[1], quiere[1], suave)
		s[2] = lerpf(s[2], quiere[2], suave)
		moviendo = moviendo or antes.distance_squared_to(s[0]) > 0.01
	if moviendo:
		queue_redraw()


func _draw() -> void:
	var n := vidente.mano.size()
	var orden := range(n)
	if vidente.seleccion < n:                     # la elegida, encima de todas
		orden.erase(vidente.seleccion)
		orden.append(vidente.seleccion)
	for i: int in orden:
		var s: Array = _sitios[i] if i < _sitios.size() and _sitios[i] != null else sitio(i, n)
		var t: StringName = vidente.mano[i]
		var elegida := i == vidente.seleccion
		draw_set_transform(s[0], s[1], Vector2.ONE * s[2])
		var r := Rect2(Vector2(-ANCHO, -ALTO) / 2.0, Vector2(ANCHO, ALTO))
		draw_rect(r.grow(2.0), Color(0, 0, 0, 0.55))                         # sombra / borde oscuro
		if elegida:
			var c: Color = Mazo.TIPOS[t].color
			draw_rect(r.grow(6.0), Color(c, 0.35))
			draw_rect(r.grow(3.5), c, false, 3.0)
		var cara := Mazo.cara(t)
		if cara:
			draw_texture_rect(cara, r, false, Color.WHITE if elegida else Color(0.78, 0.78, 0.84))
		else:
			draw_rect(r, Color(0.08, 0.1, 0.2))
	draw_set_transform(Vector2.ZERO)


## La carta que hay en "punto" (coordenadas del control), la de encima; -1 si ninguna.
func carta_en(punto: Vector2) -> int:
	var n := vidente.mano.size()
	var orden := range(n)
	if vidente.seleccion < n:
		orden.erase(vidente.seleccion)
		orden.append(vidente.seleccion)
	orden.reverse()
	for i: int in orden:
		var s: Array = _sitios[i] if i < _sitios.size() and _sitios[i] != null else sitio(i, n)
		var local := (Transform2D(s[1], Vector2.ONE * s[2], 0.0, s[0]).affine_inverse() * punto)
		if absf(local.x) <= ANCHO / 2.0 and absf(local.y) <= ALTO / 2.0:
			return i
	return -1


## Solo se queda los clics que caen en una carta, y ninguno con el ratón capturado (apuntando o mirando): el resto
## sigue al juego (lanzar, la cámara).
func _has_point(punto: Vector2) -> bool:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or not is_instance_valid(vidente):
		return false
	return carta_en(punto) >= 0


func _gui_input(event: InputEvent) -> void:
	var donde := Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		donde = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		donde = event.position
	if donde == Vector2.INF:
		return
	var i := carta_en(donde)
	if i >= 0:
		vidente.elegir(i)
		accept_event()
