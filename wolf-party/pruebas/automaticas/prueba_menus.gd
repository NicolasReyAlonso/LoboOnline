# Prueba de los sonidos de los menús (SonidosMenu): lo que suena al moverse, pulsar, marcar, volver y equivocarse en el
# menú principal, el de sonido, la sala en red y el modo clásico; que no suena lo que mueve el juego; y quién entra y sale
# de la sala, con otro proceso que se une de verdad. Siempre sin ventana: en ella se cruza el ratón de verdad. No toca los ajustes del jugador ni se conecta al servidor del clásico.
#   godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_menus.tscn
extends Node

const FICHERO := "user://prueba_menus_sonido.cfg"
const FICHERO_CLASICO := "user://prueba_menus_clasico.cfg"

var fallos := 0
var puerto := 20000 + OS.get_process_id() % 10000     # cada pasada, el suyo


func _ready() -> void:
	Sonidos.fichero = FICHERO
	Red.opciones["wp-crear"] = ""                  # así no guarda el nombre ni los roles
	ServidorLobo._fichero = FICHERO_CLASICO
	ServidorLobo.servidor = "http://127.0.0.1:9"   # nadie contesta
	ServidorLobo.sesion = {}
	ServidorLobo.nombre = ""
	Sonidos.registrar = true
	for n in SonidosMenu.ORDEN:
		comprobar("hay %s" % n, Sonidos.hay(n))

	await _menu_principal()
	await _clasico()
	await _sala_red()

	for f in [FICHERO, FICHERO_CLASICO]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("FALLOS ", fallos)
	get_tree().quit()


func _menu_principal() -> void:
	var menu := (load("res://menu/menu_principal.tscn") as PackedScene).instantiate()
	add_child(menu)
	await frames(10)
	suena("al abrirse el menú, nada", [])
	await tecla(KEY_DOWN)
	suena("abajo", ["mover"])
	_boton(menu, "Opciones").grab_focus()
	await frames(3)
	suena("si el foco lo mueve el juego, nada", [])
	await tecla(KEY_ENTER)
	suena("abrir los volúmenes", ["aceptar"])
	var s := menu.find_children("*", "Opciones", true, false)[0] as Opciones
	await tecla(KEY_LEFT)
	suena("bajar una barra", ["mover"])
	await tecla(KEY_ESCAPE)
	suena("Esc", ["volver"])
	comprobar("y se ha cerrado", not is_instance_valid(s))
	await tecla(KEY_ENTER)
	registro()
	_boton(menu, "Volver").grab_focus()
	await tecla(KEY_ENTER)
	suena("el botón «Volver»", ["volver"])
	_boton(menu, "Wolf Party").grab_focus()
	await tecla(KEY_ENTER)
	suena("elegir mapa", ["aceptar"])
	await tecla(KEY_DOWN)
	suena("pasar de un mapa a otro", ["mover"])
	await tecla(KEY_ESCAPE)
	suena("Esc", ["volver"])
	comprobar("y vuelve a los modos, a «Wolf Party»", _boton(menu, "Wolf Party").has_focus())
	var b := _boton(menu, "Wolf Party en red")
	await raton(b, false)
	suena("el ratón por encima de un botón", ["mover"])
	b = _boton(menu, "Opciones")
	await raton(b, true)
	suena("un clic", ["mover", "aceptar"])
	comprobar("ha llegado al botón", menu.find_children("*", "Opciones", true, false).size() == 1)
	menu.free()


func _clasico() -> void:
	var inicio := (load("res://clasico/inicio/inicio_clasico.tscn") as PackedScene).instantiate()
	add_child(inicio)
	await frames(10)
	suena("al abrirse el clásico, nada", [])
	_boton(inicio, "Crear sala").grab_focus()
	await tecla(KEY_ENTER)
	suena("crear sin nombre: solo el error", ["error"])
	inicio.free()
	ServidorLobo.desconectar()

	var ana := {"id": "a", "name": "Ana", "isHost": true, "connected": true}
	var bea := {"id": "b", "name": "Bea", "isHost": false, "connected": true}
	ServidorLobo.sala = {"code": "ABCDE", "status": "lobby", "youId": "a", "players": [ana]}
	var sala := (load("res://clasico/sala/sala.tscn") as PackedScene).instantiate()
	add_child(sala)
	await frames(5)
	suena("entrar en la sala del clásico", ["entra"])
	sala._pintar(ServidorLobo.sala.merged({"players": [ana, bea]}, true))
	await frames(3)
	suena("entra otro", ["entra"])
	sala._pintar(ServidorLobo.sala.merged({"players": [ana, bea]}, true))
	await frames(3)
	suena("repintar sin cambios, nada", [])
	sala._pintar(ServidorLobo.sala)
	await frames(3)
	suena("y se va", ["sale"])
	sala.free()
	ServidorLobo.sala = {}
	ServidorLobo.desconectar()


func _sala_red() -> void:
	Red.nick = "Ana"
	Red.ultimo_fallo = ""
	Red.pestana_internet = false
	var sala := (load("res://red/sala_red.tscn") as PackedScene).instantiate()
	add_child(sala)
	await frames(10)
	suena("al abrirse la sala en red, nada", [])
	_boton(sala, "Entrar").grab_focus()
	await tecla(KEY_ENTER)
	suena("entrar sin código: solo el error", ["error"])
	comprobar("se abre la partida", Red.crear("Ana", false, puerto))
	await frames(5)
	suena("crear la partida", ["entra"])
	var casilla: CheckBox = sala._casillas.values()[0]
	casilla.grab_focus()
	var puesta := casilla.button_pressed
	await tecla(KEY_SPACE)
	suena("cambiar un rol", ["desmarcar" if puesta else "marcar"])
	await tecla(KEY_SPACE)
	suena("y dejarlo como estaba", ["marcar" if puesta else "desmarcar"])
	_boton(sala, "+").grab_focus()
	await tecla(KEY_ENTER)
	suena("poner un bot", ["entra"])
	_boton(sala, "−").grab_focus()
	await tecla(KEY_ENTER)
	suena("quitarlo", ["sale"])

	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--",
		"--wp-unirse=127.0.0.1", "--wp-puerto=%d" % puerto, "--wp-codigo=" + str(Red.sala.codigo), "--nick=Bea"])
	comprobar("otro se une por la red", await _cuantos(2, 60.0), Red.jugadores)
	await frames(5)
	suena("y suena", ["entra"])
	comprobar("se cierra el otro", OS.kill(pid) == OK)
	var t := Time.get_ticks_msec()           # ENet tarda unos 30 s en dar a alguien por perdido; con el PC cargado, 60
	comprobar("y la sala lo nota", await _cuantos(1, 120.0), "%.1f s" % ((Time.get_ticks_msec() - t) / 1000.0))
	await frames(5)
	suena("y suena que se va", ["sale"])
	Red._cerrar()
	sala.free()


# espera (en segundos de reloj: con --fixed-fps el juego va más deprisa) a que haya n en la sala
func _cuantos(n: int, s: float) -> bool:
	var fin := Time.get_ticks_msec() + s * 1000.0
	while Red.jugadores.size() != n and Time.get_ticks_msec() < fin:
		OS.delay_msec(5)
		await get_tree().process_frame
	return Red.jugadores.size() == n


func _boton(en: Node, texto: String) -> Button:
	for b: Button in en.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text == texto:
			return b
	comprobar("hay un botón «%s»" % texto, false)
	return null


# los de los menús que han sonado desde la última vez
func registro() -> Array:
	var r := Sonidos.registro.map(func(e: Dictionary) -> String: return e.nombre).filter(
		func(n: String) -> bool: return n.begins_with("menu_")).map(func(n: String) -> String: return n.trim_prefix("menu_"))
	Sonidos.registro.clear()
	return r


func suena(que: String, cuales: Array) -> void:
	var r := registro()
	comprobar(que, r == cuales, r)


func tecla(k: Key) -> void:
	for si: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = si
		Input.parse_input_event(e)
		await frames(1)
	await frames(6)                     # más de REPITE_S


func raton(c: Control, clic: bool) -> void:
	var donde := get_viewport().get_final_transform() * c.get_global_rect().get_center()
	var m := InputEventMouseMotion.new()
	m.position = donde
	m.global_position = donde
	m.relative = Vector2(5, 5)
	Input.parse_input_event(m)
	await frames(6)
	for si: bool in ([true, false] if clic else []):
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = donde
		e.global_position = donde
		e.pressed = si
		Input.parse_input_event(e)
		await frames(6)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func comprobar(que: String, bien: bool, dato: Variant = null) -> void:
	if not bien:
		fallos += 1
	print("PRUEBA %s %s  %s" % ["ok   " if bien else "FALLA", que, dato if dato != null else ""])
