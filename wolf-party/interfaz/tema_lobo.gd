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

	t.set_color(&"font_color", &"Label", TEXTO)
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
