class_name Marcador
extends CanvasLayer
## Lo que se ve jugando sobre la escena: la mira, el aviso de lo que se puede hacer, la durabilidad del vehículo, la
## vida (barra con números, abajo a la izquierda) con el escudo encima en dorado, la estamina de quien la tenga, la munición y los objetos que se llevan
## (abajo a la derecha).
## La mira es el punto de siempre o la que pida el personaje (Personaje.mira()): una cruz fina o un círculo del
## tamaño de la dispersión del arma.

const VIDA := Color(0.78, 0.13, 0.12)          ## el color de la barra de vida
const ENVENENADA := Color(0.25, 0.60, 0.14)    ## y con el veneno de la bruja

var _mira: Panel
var _forma: Mira
var _aviso: Label
var _barra: ProgressBar
var _espera: ProgressBar
var _vida: ProgressBar
var _vida_texto: Label
var _vida_lleno: StyleBoxFlat
var _escudo: ProgressBar
var _municion: Label
var _objetos: Label
var _estamina: ProgressBar
var _estamina_lleno: StyleBoxFlat
var _estamina_marca: ColorRect
var _panel: Control                    # el de Personaje.panel_hud() de quien se juega


## Cruz o círculo dibujados (el centro del control es el de la pantalla).
class Mira extends Control:
	var forma: StringName = &""
	var radio := 0.0          ## px: hueco de la cruz o radio del círculo

	func _draw() -> void:
		var c := size / 2.0
		var borde := Color(0, 0, 0, 0.6)
		var linea := Color(1, 1, 1, 0.95)
		if forma == &"cruz":
			var hueco := maxf(radio, 4.0)
			var largo := 11.0
			for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				draw_line(c + d * hueco, c + d * (hueco + largo), borde, 3.0)
				draw_line(c + d * hueco, c + d * (hueco + largo), linea, 1.0)
			draw_rect(Rect2(c - Vector2(1, 1), Vector2(2, 2)), linea)
		elif forma == &"circulo":
			draw_arc(c, radio, 0.0, TAU, 64, borde, 3.0, true)
			draw_arc(c, radio, 0.0, TAU, 64, linea, 1.2, true)
			for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				draw_line(c + d * (radio - 5.0), c + d * (radio + 5.0), linea, 1.2)
			draw_circle(c, 1.6, linea)


func _init() -> void:
	_mira = Panel.new()
	var punto := StyleBoxFlat.new()
	punto.bg_color = Color(1, 1, 1, 0.9)
	punto.border_color = Color(0, 0, 0, 0.7)
	punto.set_border_width_all(1)
	punto.set_corner_radius_all(4)
	_mira.add_theme_stylebox_override(&"panel", punto)
	_centrar(_mira, 0.5, -3.0, 6.0, 6.0)
	_forma = Mira.new()
	_centrar(_forma, 0.5, -200.0, 400.0, 400.0)
	_espera = ProgressBar.new()
	_espera.max_value = 1.0
	_espera.step = 0.0
	_espera.show_percentage = false
	_centrar(_espera, 0.5, 16.0, 46.0, 5.0)
	_aviso = Label.new()
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_contorno(_aviso, 18)
	_centrar(_aviso, 0.82, 0.0, 800.0, 28.0)
	_barra = ProgressBar.new()
	_barra.max_value = 1.0
	_barra.step = 0.0
	_barra.show_percentage = false
	_centrar(_barra, 0.9, 0.0, 320.0, 14.0)
	# vida: barra roja con "75 / 100" encima
	_vida = ProgressBar.new()
	_vida.step = 0.0
	_vida.show_percentage = false
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0, 0, 0, 0.55)
	fondo.border_color = Color(0, 0, 0, 0.8)
	fondo.set_border_width_all(2)
	fondo.set_corner_radius_all(3)
	var lleno := StyleBoxFlat.new()
	lleno.bg_color = VIDA
	lleno.set_corner_radius_all(3)
	_vida.add_theme_stylebox_override(&"background", fondo)
	_vida_lleno = lleno
	_vida.add_theme_stylebox_override(&"fill", lleno)
	_esquina(_vida, 0.0, 24.0, -46.0, 260.0, 20.0)
	_vida_texto = Label.new()
	_vida_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vida_texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_contorno(_vida_texto, 15)
	_esquina(_vida_texto, 0.0, 24.0, -48.0, 260.0, 24.0)
	# escudo: raya dorada justo encima de la vida, mientras lo lleve
	_escudo = ProgressBar.new()
	_escudo.max_value = 1.0
	_escudo.step = 0.0
	_escudo.show_percentage = false
	var dorado := StyleBoxFlat.new()
	dorado.bg_color = Color(1.0, 0.76, 0.22)
	_escudo.add_theme_stylebox_override(&"background", fondo)
	_escudo.add_theme_stylebox_override(&"fill", dorado)
	_esquina(_escudo, 0.0, 24.0, -53.0, 260.0, 7.0)
	# estamina (solo quien la tenga): barra verde encima de la vida, con una raya en lo que pide el doble salto
	_estamina = ProgressBar.new()
	_estamina.max_value = 1.0
	_estamina.step = 0.0
	_estamina.show_percentage = false
	_estamina_lleno = StyleBoxFlat.new()
	_estamina_lleno.set_corner_radius_all(3)
	_estamina.add_theme_stylebox_override(&"background", fondo)
	_estamina.add_theme_stylebox_override(&"fill", _estamina_lleno)
	_esquina(_estamina, 0.0, 24.0, -66.0, 260.0, 14.0)
	_estamina_marca = ColorRect.new()
	_estamina_marca.color = Color(1, 1, 1, 0.8)
	_estamina_marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_estamina_marca.size = Vector2(2, 14)
	_estamina.add_child(_estamina_marca)
	_municion = Label.new()
	_municion.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_contorno(_municion, 26)
	_esquina(_municion, 1.0, -724.0, -64.0, 700.0, 40.0)   # Baltasar: maná, escudo y remate
	_objetos = Label.new()
	_objetos.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_objetos.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_contorno(_objetos, 18)
	_esquina(_objetos, 1.0, -524.0, -124.0, 500.0, 56.0)


func _contorno(l: Label, tam: int) -> void:
	l.add_theme_font_size_override(&"font_size", tam)
	l.add_theme_constant_override(&"outline_size", 6)
	l.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))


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


# abajo, pegado a la izquierda (lado 0) o a la derecha (lado 1)
func _esquina(c: Control, lado: float, x: float, y: float, ancho: float, alto: float) -> void:
	c.anchor_left = lado
	c.anchor_right = lado
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = x
	c.offset_right = x + ancho
	c.offset_top = y
	c.offset_bottom = y + alto
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)


func mostrar(quien: Personaje) -> void:
	visible = quien != null
	var panel := quien.panel_hud() if quien else null
	if panel != _panel:
		if _panel and is_instance_valid(_panel) and _panel.get_parent() == self:
			remove_child(_panel)                     # es del personaje: lo quita, no lo borra
		_panel = panel
		if _panel:
			add_child(_panel)
	if quien == null:
		return
	var m := quien.mira() if quien.esta_apuntando() else {}
	_forma.visible = not m.is_empty()
	if _forma.visible:
		_forma.forma = m.forma
		_forma.radio = _px(m.get("abertura", 0.0))
		_forma.queue_redraw()
	_mira.visible = m.is_empty() and (quien.tiene(&"escoba") or quien.apuntado != null or quien.esta_apuntando())
	_mira.scale = Vector2.ONE * (1.6 if quien.esta_apuntando() else 1.0)
	_mira.pivot_offset = Vector2(3, 3)
	_espera.visible = quien.esta_apuntando() and quien.recarga() > 0.0
	_espera.value = 1.0 - quien.recarga()
	_aviso.text = quien.aviso()
	var queda := quien.vehiculo_restante()
	_barra.visible = queda >= 0.0
	_barra.value = queda
	_barra.modulate = Color(1, 0.35, 0.3) if queda < 0.25 else Color.WHITE
	_vida.max_value = quien.vida_maxima
	_vida.value = quien.vida
	_vida_texto.text = "%d / %d" % [ceili(quien.vida), ceili(quien.vida_maxima)]
	_vida_lleno.bg_color = ENVENENADA if quien.veneno else VIDA
	if quien.veneno:
		_vida_texto.text += "   veneno: %d s" % ceili(quien.veneno.queda())
	_escudo.visible = quien.escudo != null
	if quien.escudo:
		_escudo.value = quien.escudo.queda / quien.escudo.aguanta
	_municion.text = quien.municion()
	_objetos.text = quien.objetos()
	var e := quien.barra_estamina()
	_estamina.visible = not e.is_empty()
	if _estamina.visible:
		_estamina.value = e.queda
		if e.has("color"):            # otra barra con la misma forma (el maná de Baltasar)
			_estamina_lleno.bg_color = (e.color as Color).darkened(0.45) if e.agotado else e.color
		else:
			_estamina_lleno.bg_color = Color(0.75, 0.42, 0.12) if e.agotado else Color(0.30, 0.68, 0.24)
		_estamina_marca.position.x = e.marca * 260.0 - 1.0


# semiángulo (rad) -> px en pantalla con la cámara que se ve
func _px(angulo: float) -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null or angulo <= 0.0:
		return 0.0
	var alto := get_viewport().get_visible_rect().size.y
	return tan(angulo) / tan(deg_to_rad(cam.fov) / 2.0) * alto / 2.0
