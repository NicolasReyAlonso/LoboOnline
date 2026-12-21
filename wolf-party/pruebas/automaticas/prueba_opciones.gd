# Prueba de las opciones (Opciones) y de la pantalla (Graficos): se abren desde el menú principal, se pasa de pestaña con
# RB / LB y Av Pág / Re Pág, las listas cambian con izquierda / derecha, Intro y el ratón, y lo elegido se guarda. Con
# ventana, además, pone de verdad cada modo (ventana, sin bordes y pantalla completa) y cada resolución, y mira que la
# ventana y la resolución del 3D son las que tocan. No toca los ajustes guardados del jugador.
#   godot --path . res://pruebas/automaticas/prueba_opciones.tscn -- <carpeta de fotos>     # con --headless, sin la ventana
extends Node

const FICHERO := "user://prueba_opciones.cfg"

var fallos := 0
var out := ""
var menu: Control


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else ""
	Sonidos.fichero = "user://prueba_opciones_sonido.cfg"
	comprobar("en las pruebas no se toca la ventana", not Graficos.toca_ventana)
	Graficos.fichero = FICHERO
	Graficos.modo = &"auto"
	Graficos.pantalla = &"ventana"
	Graficos.tam_ventana = Vector2i.ZERO
	Graficos.alto_3d = 0
	Graficos.aplicar()
	menu = (load("res://menu/menu_principal.tscn") as PackedScene).instantiate()
	add_child(menu)
	await frames(10)
	await foto("menu")
	await _pestanas()
	if DisplayServer.get_name() != "headless":
		await _pantalla()
	await _guardado()
	Graficos.poner_fps(false)
	for f: String in [FICHERO, Sonidos.fichero]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("FALLOS ", fallos)
	get_tree().quit(1 if fallos else 0)


func _pestanas() -> void:
	var boton: Button = menu.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Opciones")[0]
	boton.grab_focus()
	await tecla(KEY_ENTER)
	var o := _opciones()
	comprobar("el menú principal abre las opciones por el sonido", o != null and o.pestana == &"sonido" and o.barras[&"Master"].has_focus())
	await foto("sonido")
	await mando(JOY_BUTTON_RIGHT_SHOULDER)
	comprobar("RB: gráficos, con el foco en la calidad", o.pestana == &"graficos" and o.listas[&"calidad"].has_focus()
		and o.listas[&"calidad"].is_visible_in_tree() and not o.barras[&"Master"].is_visible_in_tree())
	await foto("graficos")
	await mando(JOY_BUTTON_LEFT_SHOULDER)
	comprobar("LB: otra vez el sonido", o.pestana == &"sonido")
	await tecla(KEY_PAGEDOWN)
	comprobar("Av Pág: gráficos", o.pestana == &"graficos")
	var alto := (o.listas[&"calidad"] as Button).get_global_rect().position.y

	comprobar("de entrada, automático", Graficos.modo == &"auto" and o.listas[&"calidad"].text.contains("Automático"), o.listas[&"calidad"].text)
	await tecla(KEY_RIGHT)
	comprobar("derecha: alta", Graficos.modo == &"alta" and o.listas[&"calidad"].text.contains("Alta"), Graficos.modo)
	await tecla(KEY_ENTER)
	comprobar("Intro: la siguiente, media", Graficos.modo == &"media" and Graficos.nivel == Graficos.Nivel.MEDIA, Graficos.modo)
	await tecla(KEY_LEFT)
	await tecla(KEY_LEFT)
	await tecla(KEY_LEFT)
	comprobar("izquierda tres veces: da la vuelta hasta baja", Graficos.modo == &"baja", Graficos.modo)
	comprobar("y el panel no se mueve", is_equal_approx(alto, (o.listas[&"calidad"] as Button).get_global_rect().position.y))
	if DisplayServer.get_name() == "headless":       # con ventana se cruza el ratón de verdad
		await clic(o.listas[&"calidad"], 0.8)
		comprobar("clic a la derecha: la siguiente, automático", Graficos.modo == &"auto", Graficos.modo)
		await clic(o.listas[&"calidad"], 0.2)
		comprobar("clic a la izquierda: la anterior", Graficos.modo == &"baja", Graficos.modo)
		await tecla(KEY_ENTER)
		comprobar("y con Intro, otra vez la siguiente", Graficos.modo == &"auto", Graficos.modo)
	Graficos.elegir(&"alta")
	(o.listas[&"fps"] as Button).grab_focus()
	await tecla(KEY_RIGHT)
	comprobar("el contador de fps se pone", Graficos.mostrar_fps and o.listas[&"fps"].text.contains("Sí"), o.listas[&"fps"].text)
	await tecla(KEY_ESCAPE)
	comprobar("Esc las cierra y el foco vuelve al botón", _opciones() == null and boton.has_focus())


func _pantalla() -> void:
	Graficos.toca_ventana = true
	Opciones.abrir(menu, &"graficos")
	await frames(3)
	var o := _opciones()
	var raiz := get_tree().root
	var toda := DisplayServer.screen_get_size()
	comprobar("se pueden abrir por los gráficos", o.pestana == &"graficos")
	var tamanos := Graficos.resoluciones()
	comprobar("hay varios tamaños de ventana, y todos caben", tamanos.size() >= 3
		and tamanos.all(func(t: Vector2i) -> bool: return t.x <= toda.x and t.y <= toda.y), tamanos)
	for t: Vector2i in Graficos.TAMANOS:
		if not t in tamanos:
			continue
		Graficos.elegir_resolucion(t)
		await seg(0.3)
		var marco := Rect2i(raiz.get_position_with_decorations(), raiz.get_size_with_decorations())
		comprobar("en ventana, a %s: la ventana mide eso y cabe en la pantalla" % t, raiz.size == t and raiz.mode == Window.MODE_WINDOWED
			and DisplayServer.screen_get_usable_rect().grow(12).encloses(marco) and raiz.scaling_3d_scale == 1.0, [raiz.size, raiz.mode, marco])
		comprobar("  y lo dice", o.listas[&"resolucion"].text.contains("%d × %d" % [t.x, t.y]), o.listas[&"resolucion"].text)
	await foto("ventana")
	Graficos.elegir_resolucion(Vector2i(1280, 720))
	(o.listas[&"pantalla"] as Button).grab_focus()
	for par: Array in [[&"sin_bordes", Window.MODE_FULLSCREEN], [&"completa", Window.MODE_EXCLUSIVE_FULLSCREEN]]:
		await tecla(KEY_RIGHT)
		(o.listas[&"resolucion"] as Button).mouse_entered.emit()      # el menú se mueve y le cae el ratón encima
		await seg(0.6)
		comprobar("  el foco no se va con el ratón quieto", o.listas[&"pantalla"].has_focus())
		comprobar("derecha: %s, y ocupa la pantalla" % par[0], Graficos.pantalla == par[0] and raiz.mode == par[1] and raiz.size == toda,
			[Graficos.pantalla, raiz.mode, raiz.size])
		var todas := Graficos.resoluciones()
		comprobar("  hay varias resoluciones, hasta la de la pantalla", todas.size() >= 3 and todas[-1] == toda, todas)
		for r in todas:
			Graficos.elegir_resolucion(r)
			await seg(0.1)
			comprobar("  a %s: el 3D a esa y la ventana igual" % r, is_equal_approx(raiz.scaling_3d_scale, float(r.y) / toda.y)
				and raiz.size == toda and Graficos.resolucion() == r, [raiz.scaling_3d_scale, raiz.size])
		await foto(String(par[0]))
	Graficos.elegir_resolucion(Graficos.resoluciones()[0])
	Graficos.elegir(&"media")
	comprobar("con la calidad media se juntan las dos", raiz.scaling_3d_scale < float(Graficos.alto_3d) / toda.y, raiz.scaling_3d_scale)
	Graficos.elegir(&"alta")
	await tecla(KEY_RIGHT)
	await seg(0.6)
	comprobar("otra vez en ventana, como estaba", raiz.mode == Window.MODE_WINDOWED and raiz.size == Vector2i(1280, 720)
		and raiz.scaling_3d_scale == 1.0, [raiz.mode, raiz.size, raiz.scaling_3d_scale])
	raiz.size = Vector2i(1111, 640)              # como si la estirara el jugador
	await seg(0.3)
	comprobar("si se estira a mano, sale ese tamaño y está en la lista", o.listas[&"resolucion"].text.contains("1111 × 640")
		and Vector2i(1111, 640) in Graficos.resoluciones(), o.listas[&"resolucion"].text)
	o.cerrar()
	await frames(3)
	Graficos.toca_ventana = false


func _guardado() -> void:
	Graficos.elegir(&"media")
	Graficos.elegir_pantalla(&"sin_bordes")
	Graficos.alto_3d = 720
	Graficos.tam_ventana = Vector2i(1600, 900)
	Graficos._guardar()
	Graficos.modo = &"auto"
	Graficos.pantalla = &"ventana"
	Graficos.alto_3d = 0
	Graficos.tam_ventana = Vector2i.ZERO
	Graficos._cargar()
	comprobar("lo elegido se guarda", Graficos.modo == &"media" and Graficos.pantalla == &"sin_bordes" and Graficos.alto_3d == 720
		and Graficos.tam_ventana == Vector2i(1600, 900), [Graficos.modo, Graficos.pantalla, Graficos.alto_3d, Graficos.tam_ventana])
	Graficos._movil_forzado = true
	var o := Opciones.abrir(menu, &"graficos")
	await frames(3)
	comprobar("en un móvil no salen la pantalla ni la resolución", not o.listas.has(&"pantalla") and not o.listas.has(&"resolucion")
		and o.listas.has(&"calidad"))
	o.cerrar()
	Graficos._movil_forzado = false
	await frames(3)


func _opciones() -> Opciones:
	for o in menu.find_children("*", "Opciones", true, false):
		if not o.is_queued_for_deletion():
			return o as Opciones
	return null


func tecla(k: Key) -> void:
	for si: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = si
		Input.parse_input_event(e)
		await frames(2)


func mando(b: JoyButton) -> void:
	for si: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = si
		Input.parse_input_event(e)
		await frames(2)


func clic(c: Control, parte: float) -> void:
	var r := c.get_global_rect()
	var donde := get_viewport().get_final_transform() * (r.position + r.size * Vector2(parte, 0.5))
	for si: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = donde
		e.global_position = donde
		e.pressed = si
		Input.parse_input_event(e)
		await frames(2)


func foto(nombre: String) -> void:
	if out == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("opciones_%s.png" % nombre))


func seg(s: float) -> void:
	await get_tree().create_timer(s).timeout


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func comprobar(que: String, bien: bool, dato: Variant = null) -> void:
	if not bien:
		fallos += 1
	print("PRUEBA %s %s  %s" % ["ok   " if bien else "FALLA", que, dato if dato != null else ""])
