class_name Minimapa
extends Control
## El minimapa de la partida en red (lo pone ReglasPartida): el pueblo visto desde arriba y un punto por jugador vivo,
## del color de su nombre; el propio es una flecha hacia donde mira la cámara. M (o el botón «Mapa» en el móvil) lo
## agranda en el centro de la pantalla.
##
## Los lobos (y el lobo albino) ven además quién es lobo: a los que se les ve como lobos les sale un aro rojo. Es lo
## mismo que se ve en el pueblo (ReglasPartida.parece_lobo_aqui): los lobos se ven entre ellos y al albino como a uno
## más, y él a ellos; los demás no lo saben, salvo de quien se haya delatado ante ellos o les haya dado la carta de revelación de la vidente.
##
## El fondo es una foto del pueblo desde arriba que se hace una vez, al cargar el mapa (antes de que aparezca nadie),
## con una cámara ortogonal en un SubViewport que comparte el mundo del mapa.
##
## Un mapa con pisos trae sus planos ya hechos, uno por piso (pisos_minimapa(), la mansión): sale el del piso en el que se
## está, y los que andan por otro, apagados y con una flechita hacia arriba o hacia abajo.

const LADO := 170.0                     ## px del minimapa (esquina de arriba a la izquierda)
const LADO_GRANDE := 0.82               ## del alto de la pantalla, agrandado
const MARGEN := Vector2(16.0, 16.0)
const AREA := 132.0                     ## m de lado del cuadrado que se ve (el bosque cierra a 63 m del árbol del centro)
const CENTRO := Vector2.ZERO            ## x, z del centro del mapa
const FOTO := 512                       ## px de la foto del pueblo
const ALTURA_FOTO := 80.0               ## m: desde donde se hace (por debajo de las nubes)
const ACCION := &"mapa"
const FUERA_DE_PISO := 0.5              ## lo que se ven los que están en otro piso
const COLOR_LOBO := Color(0.93, 0.18, 0.16)
const COLOR_BORDE := Color(1.0, 1.0, 1.0, 0.35)

var reglas: ReglasPartida
var grande := false

var _foto: Texture2D
var _leyenda: Label
var _area := AREA
var _centro := CENTRO
var _pisos: Array = []                  ## [{"desde": y a partir de la que se está en él, "nombre", "plano"}], de abajo arriba; vacío: sin pisos
var _nombre_piso: Label


func _init() -> void:
	name = "Minimapa"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not InputMap.has_action(ACCION):
		InputMap.add_action(ACCION)
		var m := InputEventKey.new()
		m.physical_keycode = KEY_M
		InputMap.action_add_event(ACCION, m)
	_leyenda = Label.new()
	_leyenda.text = "Aro rojo: lobo"
	_leyenda.add_theme_font_size_override(&"font_size", 14)
	_leyenda.add_theme_color_override(&"font_color", COLOR_LOBO.lightened(0.35))
	_leyenda.add_theme_constant_override(&"outline_size", 6)
	_leyenda.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_leyenda.visible = false
	add_child(_leyenda)
	var mapa := reglas.partida.entorno
	if mapa and mapa.has_method(&"pisos_minimapa"):
		var d: Dictionary = mapa.pisos_minimapa()
		_area = d.area
		_centro = d.centro
		_pisos = d.pisos
		_nombre_piso = _leyenda.duplicate()
		_nombre_piso.add_theme_color_override(&"font_color", Color.WHITE)
		_nombre_piso.visible = true
		add_child(_nombre_piso)
	else:
		_hacer_foto()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACCION) and not event.is_echo():
		grande = not grande
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	# durmiendo (o muerto) de noche no se ve nada (ReglasPartida); al final de la partida, tampoco hace falta
	visible = not reglas.terminada and not reglas._a_oscuras()
	if not visible:
		return
	var r := _rect()
	_leyenda.visible = ReglasPartida.rol(Red.mi_id()) in ReglasPartida.PARECEN_LOBOS
	_leyenda.position = Vector2(r.position.x + 4.0, r.end.y + 4.0)
	if _nombre_piso:
		_nombre_piso.text = _pisos[_mi_piso()].nombre
		_nombre_piso.position = Vector2(r.position.x + 6.0, r.end.y - 24.0)       # dentro, abajo: debajo pisaría los avisos
	queue_redraw()


## El cuadrado en el que se pinta, en la pantalla.
func _rect() -> Rect2:
	if grande:
		var lado := size.y * LADO_GRANDE
		return Rect2((size - Vector2(lado, lado)) / 2.0, Vector2(lado, lado))
	return Rect2(MARGEN, Vector2(LADO, LADO))


## Dónde sale en el minimapa (rect "r") el punto del mundo "p": arriba es -Z y a la derecha, +X (como la foto).
func _en_mapa(p: Vector3, r: Rect2) -> Vector2:
	var u := (Vector2(p.x, p.z) - _centro) / _area + Vector2(0.5, 0.5)
	return r.position + u.clamp(Vector2.ZERO, Vector2.ONE) * r.size


# en qué piso está lo que tiene los pies a la altura "y" (en un mapa sin pisos, siempre en el 0)
func _piso(y: float) -> int:
	var k := 0
	for i in range(1, _pisos.size()):
		if y >= _pisos[i].desde:
			k = i
	return k


# el que se enseña: el de mi personaje o, si no tengo, el de la cámara
func _mi_piso() -> int:
	for p in reglas.partida.personajes():
		if ReglasPartida.es_mio(p) and not p.muerto:
			return _piso(p.global_position.y)
	var cam := get_viewport().get_camera_3d()
	return _piso(cam.global_position.y - 1.5) if cam else 0


func _draw() -> void:
	var r := _rect()
	var piso := _mi_piso() if _pisos else 0
	if _pisos:
		_foto = _pisos[piso].plano
	draw_rect(r.grow(3.0), Color(0.02, 0.03, 0.08, 0.75))
	if _foto:
		draw_texture_rect(_foto, r, false, Color(1.0, 1.0, 1.0, 0.92))
	draw_rect(r.grow(3.0), COLOR_BORDE, false, 2.0)
	var escala := r.size.x / LADO
	var yo: Personaje
	for p in reglas.partida.personajes():
		if ReglasPartida.es_mio(p):
			yo = p
			continue
		if p.muerto:
			continue
		var c := _en_mapa(p.global_position, r)
		var color: Color = Red.reparto.get(ReglasPartida.peer_de(p), {}).get("color", Color.WHITE)
		var otro := _piso(p.global_position.y) - piso
		var a := 1.0 if otro == 0 else FUERA_DE_PISO
		color.a = a
		if reglas.parece_lobo_aqui(p):
			draw_circle(c, 7.5 * escala, Color(COLOR_LOBO, a), false, 2.5 * escala, true)
		if otro != 0:                          # arriba o abajo: una punta de flecha en vez del punto
			var s := -signf(otro) * escala
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, 6.5 * s), c + Vector2(6.5, -4.5 * signf(s)) * Vector2(escala, escala),
				c + Vector2(-6.5, -4.5 * signf(s)) * Vector2(escala, escala)]), Color(0.0, 0.0, 0.0, 0.7 * a))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, 4.6 * s), c + Vector2(4.6, -3.3 * signf(s)) * Vector2(escala, escala),
				c + Vector2(-4.6, -3.3 * signf(s)) * Vector2(escala, escala)]), color)
			continue
		draw_circle(c, 4.5 * escala, Color(0.0, 0.0, 0.0, 0.8), true, -1.0, true)
		draw_circle(c, 3.5 * escala, color, true, -1.0, true)
	if yo and not yo.muerto:
		_flecha(_en_mapa(yo.global_position, r), escala)


# el propio: una flecha blanca hacia donde mira la cámara
func _flecha(c: Vector2, escala: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var giro := 0.0
	if cam:
		var delante := -cam.global_basis.z
		giro = atan2(delante.x, -delante.z)
	var puntas := PackedVector2Array([Vector2(0, -8), Vector2(5.5, 6), Vector2(0, 3), Vector2(-5.5, 6)])
	for i in puntas.size():
		puntas[i] = c + puntas[i].rotated(giro) * escala
	draw_colored_polygon(puntas, Color.WHITE)
	puntas.append(puntas[0])
	draw_polyline(puntas, Color(0.0, 0.0, 0.0, 0.85), 1.5 * escala, true)


# --- la foto del pueblo ----------------------------------------------------------------------------------------------

func _hacer_foto() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(FOTO, FOTO)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = AREA
	cam.near = 1.0
	cam.far = ALTURA_FOTO + 40.0
	cam.position = Vector3(CENTRO.x, ALTURA_FOTO, CENTRO.y)
	cam.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	var mundo := reglas.partida.entorno.find_children("*", "WorldEnvironment", false, false)
	if not mundo.is_empty() and (mundo[0] as WorldEnvironment).environment:
		var env := (mundo[0] as WorldEnvironment).environment.duplicate() as Environment
		env.fog_enabled = false             # desde arriba, la niebla lo taparía todo
		env.glow_enabled = false
		cam.environment = env
	vp.add_child(cam)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return
	_foto = ImageTexture.create_from_image(vp.get_texture().get_image())
	vp.queue_free()
