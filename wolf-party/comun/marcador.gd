class_name Marcador
extends CanvasLayer
## Lo que se ve jugando sobre la escena: la mira, el aviso de lo que se puede hacer y la durabilidad del vehículo.

var _mira: Panel
var _aviso: Label
var _barra: ProgressBar
var _espera: ProgressBar


func _init() -> void:
	_mira = Panel.new()
	var punto := StyleBoxFlat.new()
	punto.bg_color = Color(1, 1, 1, 0.9)
	punto.border_color = Color(0, 0, 0, 0.7)
	punto.set_border_width_all(1)
	punto.set_corner_radius_all(4)
	_mira.add_theme_stylebox_override(&"panel", punto)
	_centrar(_mira, 0.5, -3.0, 6.0, 6.0)
	_espera = ProgressBar.new()
	_espera.max_value = 1.0
	_espera.step = 0.0
	_espera.show_percentage = false
	_centrar(_espera, 0.5, 16.0, 46.0, 5.0)
	_aviso = Label.new()
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.add_theme_font_size_override(&"font_size", 18)
	_aviso.add_theme_constant_override(&"outline_size", 6)
	_aviso.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
	_centrar(_aviso, 0.82, 0.0, 800.0, 28.0)
	_barra = ProgressBar.new()
	_barra.max_value = 1.0
	_barra.step = 0.0
	_barra.show_percentage = false
	_centrar(_barra, 0.9, 0.0, 320.0, 14.0)


func _centrar(c: Control, alto: float, desvio: float, ancho: float, grosor: float) -> void:
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = alto
	c.anchor_bottom = alto
	c.offset_left = -ancho / 2.0
	c.offset_right = ancho / 2.0
	c.offset_top = desvio
	c.offset_bottom = desvio + grosor
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)


func mostrar(quien: Personaje) -> void:
	visible = quien != null
	if quien == null:
		return
	_mira.visible = quien.tiene(&"escoba") or quien.apuntado != null
	_mira.scale = Vector2.ONE * (1.6 if quien.esta_apuntando() else 1.0)
	_mira.pivot_offset = Vector2(3, 3)
	_espera.visible = quien.esta_apuntando() and quien.recarga() > 0.0
	_espera.value = 1.0 - quien.recarga()
	_aviso.text = quien.aviso()
	var queda := quien.vehiculo_restante()
	_barra.visible = queda >= 0.0
	_barra.value = queda
	_barra.modulate = Color(1, 0.35, 0.3) if queda < 0.25 else Color.WHITE
