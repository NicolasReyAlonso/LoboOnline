# Prueba de la escena de juego con eventos de teclado y de mando como los de verdad: selector, cambio de personaje,
# velocidades, salto, cámara y acciones del lobo. Guarda fotos y dice qué falla.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_juego.tscn -- <carpeta de fotos>
extends Node

var juego: Node3D
var out := "user://prueba_juego"
var fallos := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.5)
	comprobar("hay diez fichas", juego.fichas.size() == 10, juego.fichas.map(func(f): return f.nombre))
	comprobar("arranca en el menú", juego.en_menu and not juego.personaje.controlable and juego.personaje is Lobo)
	await foto("menu_lobo")
	await boton(JOY_BUTTON_DPAD_DOWN)
	await seg(0.5)
	await boton(JOY_BUTTON_DPAD_DOWN)
	await seg(1.5)
	comprobar("cruceta abajo dos veces (hombre lobo, lobo, bruja) enseña la bruja", juego.personaje is Bruja)
	await foto("menu_bruja")
	await boton(JOY_BUTTON_A)
	await seg(1.0)
	var p: Personaje = juego.personaje
	comprobar("A elige la bruja sin saltar", not juego.en_menu and p.controlable and p.is_on_floor() and p.fase == Personaje.Fase.SUELO)
	await foto("bruja_quieta")

	# mando
	eje(JOY_AXIS_LEFT_Y, -0.6)
	await seg(2.0)
	comprobar("stick a medias: camina", p.marcha == &"andar" and absf(p.rapidez - 0.909) < 0.05, p.rapidez)
	await foto("bruja_anda")
	eje(JOY_AXIS_LEFT_Y, -1.0)
	await seg(2.0)
	comprobar("stick a fondo: trota", p.marcha == &"trotar" and absf(p.rapidez - 2.2) < 0.05, p.rapidez)
	await foto("bruja_trota")
	await boton(JOY_BUTTON_LEFT_STICK)
	await seg(2.0)
	comprobar("pulsar el stick: corre y se mantiene", p.marcha == &"correr" and absf(p.rapidez - 3.8) < 0.05, p.rapidez)
	await foto("bruja_corre")
	await boton(JOY_BUTTON_A)
	var alto := 0.0
	for i in 70:
		await get_tree().physics_frame
		alto = maxf(alto, p.global_position.y)
		if i == 30:
			await foto("bruja_salta")
	comprobar("A salta y vuelve a la carrera", alto > 0.5 and p.is_on_floor() and p.estado_anim == &"suelo", alto)
	eje(JOY_AXIS_LEFT_Y, 0.0)
	await seg(1.5)
	comprobar("al soltar el stick se para", p.rapidez < 0.01, p.rapidez)
	eje(JOY_AXIS_LEFT_Y, -1.0)
	await seg(1.5)
	comprobar("y el correr se ha quitado solo", p.marcha == &"trotar", p.marcha)
	eje(JOY_AXIS_LEFT_Y, 0.0)

	# teclado (desde el inicio: en línea recta se acaba contra una columna)
	p.recolocar(juego.inicio.global_transform)
	await seg(0.5)
	tecla(KEY_W, true)
	await seg(2.0)
	comprobar("W: trota", absf(p.rapidez - 2.2) < 0.05, p.rapidez)
	tecla(KEY_CTRL, true)
	await seg(1.5)
	comprobar("Ctrl: camina", absf(p.rapidez - 0.909) < 0.05, p.rapidez)
	tecla(KEY_CTRL, false)
	tecla(KEY_SHIFT, true)
	await seg(1.5)
	comprobar("Mayús: corre", absf(p.rapidez - 3.8) < 0.05, p.rapidez)
	tecla(KEY_SHIFT, false)
	tecla(KEY_W, false)
	await seg(1.5)
	comprobar("antes de saltar está en el suelo", p.is_on_floor() and p.fase == Personaje.Fase.SUELO, [p.global_position.y, p.fase])
	tecla(KEY_SPACE, true)
	await seg(0.1)
	tecla(KEY_SPACE, false)
	await seg(0.4)
	comprobar("Espacio: salta parada", not p.is_on_floor(), p.global_position.y)
	await seg(1.0)

	# cámara con el stick derecho
	var antes: float = juego.camara.global_rotation.y
	eje(JOY_AXIS_RIGHT_X, 1.0)
	await seg(0.5)
	eje(JOY_AXIS_RIGHT_X, 0.0)
	await seg(0.2)
	var giro := absf(angle_difference(antes, juego.camara.global_rotation.y))
	comprobar("stick derecho gira la cámara", giro > 1.0, rad_to_deg(giro))
	await foto("bruja_camara")

	# volver al menú y cancelar: sigue donde estaba
	var sitio := p.global_position
	await boton(JOY_BUTTON_START)
	await seg(0.8)
	comprobar("Start abre el menú", juego.en_menu and not p.controlable)
	await boton(JOY_BUTTON_DPAD_UP)
	await seg(0.8)
	comprobar("en el menú se ve el lobo", juego.personaje is Lobo)
	await boton(JOY_BUTTON_B)
	await seg(1.0)
	p = juego.personaje
	comprobar("B vuelve con la bruja en su sitio", p is Bruja and p.controlable and p.global_position.distance_to(sitio) < 0.2,
		p.global_position - sitio)

	# elegir el lobo con teclado
	tecla(KEY_ESCAPE, true)
	await seg(0.1)
	tecla(KEY_ESCAPE, false)
	await seg(0.5)
	await pulsar_tecla(KEY_UP)
	await seg(0.5)
	await pulsar_tecla(KEY_ENTER)
	await seg(1.0)
	p = juego.personaje
	comprobar("con teclado se elige el lobo", p is Lobo and p.controlable and not juego.en_menu)
	var lobo := p as Lobo
	eje(JOY_AXIS_TRIGGER_RIGHT, 0.6)
	await seg(0.05)
	eje(JOY_AXIS_TRIGGER_RIGHT, 0.8)
	await seg(0.05)
	eje(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await seg(0.4)
	comprobar("RT: un solo zarpazo", lobo.accion == &"zarpazo_der" and lobo._accion_pendiente == &"", [lobo.accion, lobo._accion_pendiente])
	await foto("lobo_zarpazo")
	eje(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await seg(2.0)
	eje(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await seg(0.6)
	comprobar("LT: rugido", lobo.accion == &"rugir", lobo.accion)
	await foto("lobo_rugido")
	eje(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await seg(2.5)
	lobo.recolocar(juego.inicio.global_transform)
	await seg(0.5)
	eje(JOY_AXIS_LEFT_Y, -1.0)
	await seg(2.0)
	comprobar("lobo: stick a fondo trota", absf(lobo.rapidez - lobo.marchas.velocidad(&"trotar")) < 0.05, lobo.rapidez)
	eje(JOY_AXIS_LEFT_Y, 0.0)
	await seg(1.0)
	await boton(JOY_BUTTON_BACK)
	await seg(0.5)
	comprobar("Back: vuelve al inicio", lobo.global_position.length() < 0.3, lobo.global_position)

	print("FALLOS ", fallos)
	get_tree().quit()


func comprobar(que: String, bien: bool, dato = "") -> void:
	if not bien:
		fallos += 1
	print("PRUEBA ", "ok    " if bien else "FALLA ", que, "  ", dato)


func seg(s: float) -> void:
	for i in maxi(1, roundi(s * 60.0)):
		await get_tree().physics_frame


func boton(i: int) -> void:
	for si in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = i
		e.pressed = si
		Input.parse_input_event(e)
		await seg(0.1)


func eje(a: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)


func tecla(k: Key, si: bool) -> void:
	var e := InputEventKey.new()
	e.device = InputEvent.DEVICE_ID_KEYBOARD     # como un teclado de verdad
	e.keycode = k
	e.physical_keycode = k
	e.pressed = si
	Input.parse_input_event(e)


func pulsar_tecla(k: Key) -> void:
	tecla(k, true)
	await seg(0.1)
	tecla(k, false)
	await seg(0.1)


func foto(nombre: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(nombre + ".png"))
