class_name TemaLobo
## Aspecto común de los menús (menú principal y modo clásico), con los colores de noche de la web
## (`Frontend/src/styles.scss`). Los controles con foco se ven bien marcados para poder usarlos con el mando.

const FONDO := Color("#0b0e21")
const SUPERFICIE := Color(1, 1, 1, 0.06)
const SUPERFICIE_FUERTE := Color(1, 1, 1, 0.11)
const BORDE := Color(1, 1, 1, 0.12)
const TEXTO := Color("#ecebf5")
const APAGADO := Color("#a6a4c2")
const ACENTO := Color("#f2c66d")
const TEXTO_ACENTO := Color("#1c1606")
const PELIGRO := Color("#ef6b73")
const BIEN := Color("#63c39a")

static var _tema: Theme


static func tema() -> Theme:
	if _tema:
		return _tema
	var t := Theme.new()
	t.default_font_size = 20

	t.set_stylebox(&"normal", &"Button", _caja(SUPERFICIE_FUERTE, BORDE))
	t.set_stylebox(&"hover", &"Button", _caja(Color(1, 1, 1, 0.16), BORDE))
	t.set_stylebox(&"pressed", &"Button", _caja(ACENTO.darkened(0.15), ACENTO))
	t.set_stylebox(&"focus", &"Button", _caja(Color.TRANSPARENT, ACENTO, 3))
	t.set_stylebox(&"disabled", &"Button", _caja(SUPERFICIE, Color(1, 1, 1, 0.05)))
	t.set_color(&"font_color", &"Button", TEXTO)
	t.set_color(&"font_hover_color", &"Button", TEXTO)
	t.set_color(&"font_focus_color", &"Button", ACENTO)
	t.set_color(&"font_hover_pressed_color", &"Button", TEXTO_ACENTO)
	t.set_color(&"font_pressed_color", &"Button", TEXTO_ACENTO)
	t.set_color(&"font_disabled_color", &"Button", Color(TEXTO, 0.35))

	t.set_stylebox(&"normal", &"LineEdit", _caja(Color(0, 0, 0, 0.35), BORDE))
	t.set_stylebox(&"focus", &"LineEdit", _caja(Color.TRANSPARENT, ACENTO, 3))
	t.set_stylebox(&"read_only", &"LineEdit", _caja(SUPERFICIE, BORDE))
	t.set_color(&"font_color", &"LineEdit", TEXTO)
	t.set_color(&"font_placeholder_color", &"LineEdit", Color(APAGADO, 0.7))
	t.set_color(&"caret_color", &"LineEdit", ACENTO)

	var carril := _caja(Color(1, 1, 1, 0.16), Color.TRANSPARENT, 0, 4, 0)
	carril.content_margin_top = 4
	carril.content_margin_bottom = 4
	var lleno := carril.duplicate() as StyleBoxFlat
	lleno.bg_color = ACENTO.darkened(0.25)
	var lleno_foco := carril.duplicate() as StyleBoxFlat
	lleno_foco.bg_color = ACENTO
	t.set_stylebox(&"slider", &"HSlider", carril)
	t.set_stylebox(&"grabber_area", &"HSlider", lleno)
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", lleno_foco)
	t.set_icon(&"grabber", &"HSlider", _bolita(TEXTO))
	t.set_icon(&"grabber_highlight", &"HSlider", _bolita(ACENTO))

	t.set_color(&"font_color", &"Label", TEXTO)
	t.set_stylebox(&"normal", &"CheckBox", _caja(Color.TRANSPARENT, Color.TRANSPARENT, 0, 8, 8))
	t.set_stylebox(&"hover", &"CheckBox", _caja(SUPERFICIE, Color.TRANSPARENT, 0, 8, 8))
	t.set_stylebox(&"pressed", &"CheckBox", _caja(Color.TRANSPARENT, Color.TRANSPARENT, 0, 8, 8))
	t.set_stylebox(&"hover_pressed", &"CheckBox", _caja(SUPERFICIE, Color.TRANSPARENT, 0, 8, 8))
	t.set_stylebox(&"focus", &"CheckBox", _caja(Color.TRANSPARENT, ACENTO, 3, 8, 8))
	for estado in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		t.set_color(estado, &"CheckBox", TEXTO)
	t.set_icon(&"unchecked", &"CheckBox", _casilla(false))
	t.set_icon(&"checked", &"CheckBox", _casilla(true))
	t.set_constant(&"h_separation", &"CheckBox", 10)
	t.set_stylebox(&"panel", &"PanelContainer", _caja(SUPERFICIE, BORDE, 1, 16, 24))
	return t


## Etiqueta con tamaño y color.
static func texto(t: String, tamano := 20, color := TEXTO) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override(&"font_size", tamano)
	l.add_theme_color_override(&"font_color", color)
	return l


static func boton(t: String, alto := 56.0) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size.y = alto
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			b.grab_focus())
	return b


## A dónde va el foco desde "c" al pulsar "lado" (SIDE_*): a "otro", o se queda donde está si es null. Hay que usarlo con
## los dos en el árbol. Godot elige solo el control más cercano por rectángulos, y un botón ancho justo encima o debajo de
## una fila de botones pequeños le gana a los de al lado (con el mando no se llega a ellos): por eso se cablea a mano.
static func vecino(c: Control, lado: Side, otro: Control) -> void:
	c.set_focus_neighbor(lado, c.get_path_to(otro if otro else c))


## Une "arriba" y "abajo" en vertical (arriba va a abajo con la cruceta hacia abajo, y al revés).
static func unir_vertical(arriba: Control, abajo: Control) -> void:
	vecino(arriba, SIDE_BOTTOM, abajo)
	vecino(abajo, SIDE_TOP, arriba)


## Une en una fila los controles que van uno al lado del otro (izquierda / derecha, sin dar la vuelta). Los de la fila
## suben a "arriba" y bajan a "abajo" (null: se quedan).
static func unir_fila(fila: Array, arriba: Control = null, abajo: Control = null) -> void:
	for i in fila.size():
		var c: Control = fila[i]
		vecino(c, SIDE_LEFT, fila[i - 1] if i > 0 else null)
		vecino(c, SIDE_RIGHT, fila[i + 1] if i < fila.size() - 1 else null)
		vecino(c, SIDE_TOP, arriba)
		vecino(c, SIDE_BOTTOM, abajo)


## Fondo de pantalla completa: azul de noche con un par de manchas de luz, como la web.
static func fondo() -> Control:
	var f := ColorRect.new()
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform vec4 base : source_color = vec4(0.043, 0.055, 0.129, 1.0);
void fragment() {
	vec2 uv = UV;
	vec3 c = base.rgb;
	c += vec3(0.36, 0.41, 0.84) * 0.35 * smoothstep(0.75, 0.0, distance(uv * vec2(1.6, 1.0), vec2(1.45, -0.05)));
	c += vec3(0.55, 0.24, 0.63) * 0.25 * smoothstep(0.6, 0.0, distance(uv * vec2(1.6, 1.0), vec2(-0.1, 1.05)));
	COLOR = vec4(c, 1.0);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	f.material = m
	return f


## El tirador de las barras: un círculo de 22 px.
static func _bolita(color: Color) -> ImageTexture:
	const N := 22
	var img := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var d := Vector2(x + 0.5 - N / 2.0, y + 0.5 - N / 2.0).length()
			img.set_pixel(x, y, Color(color, clampf(N / 2.0 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


## Icono de casilla de 24 px: borde claro; marcada, rellena de dorado con la marca oscura.
static func _casilla(marcada: bool) -> ImageTexture:
	const N := 24
	var img := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	var c := Vector2(N, N) / 2.0
	for y in N:
		for x in N:
			# rectángulo redondeado (radio 5) con antialias barato
			var q := (Vector2(x + 0.5, y + 0.5) - c).abs() - Vector2(N / 2.0 - 1.5 - 5.0, N / 2.0 - 1.5 - 5.0)
			var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - 5.0
			var dentro := clampf(0.5 - d, 0.0, 1.0)
			var borde := clampf(0.5 - absf(d + 1.0) + 1.0, 0.0, 1.0)
			var col := Color(ACENTO, dentro) if marcada else Color(TEXTO, borde * 0.75)
			img.set_pixel(x, y, col)
	if marcada:   # la marca: dos trazos gruesos
		for punto in [[Vector2(6, 12.5), Vector2(10, 16.5)], [Vector2(10, 16.5), Vector2(18, 7.5)]]:
			var p0: Vector2 = punto[0]
			var p1: Vector2 = punto[1]
			for y in N:
				for x in N:
					var v := Vector2(x + 0.5, y + 0.5)
					var t := clampf((v - p0).dot(p1 - p0) / (p1 - p0).length_squared(), 0.0, 1.0)
					var a := clampf(2.2 - v.distance_to(p0.lerp(p1, t)), 0.0, 1.0)
					if a > 0.0:
						img.set_pixel(x, y, img.get_pixel(x, y).lerp(TEXTO_ACENTO, a))
	return ImageTexture.create_from_image(img)


static func _caja(color: Color, borde: Color, ancho_borde := 1, radio := 12, margen := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = borde
	s.set_border_width_all(ancho_borde)
	s.set_corner_radius_all(radio)
	s.content_margin_left = margen + 4
	s.content_margin_right = margen + 4
	s.content_margin_top = margen * 0.6
	s.content_margin_bottom = margen * 0.6
	s.corner_detail = 6
	return s
