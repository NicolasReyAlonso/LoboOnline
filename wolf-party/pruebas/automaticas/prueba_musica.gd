# Prueba de la música (Musica) y de los volúmenes (Sonidos, AjustesSonido): cada sitio con su tema, uno solo a la vez
# después del cambio; las barras se mueven con el teclado, se guardan y se cierran con Esc sin cerrar lo de debajo, en el
# menú principal, el de elegir personaje y el de la partida en red. Y los avisos (Sonidos.avisar). No toca los volúmenes guardados del jugador.
#   godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_musica.tscn -- <carpeta de fotos>   # fotos: sin --headless
extends Node

const FICHERO := "user://prueba_sonido.cfg"

var fallos := 0
var out := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FICHERO))
	Sonidos.fichero = FICHERO
	Sonidos.cargar_volumenes()
	comprobar("sin nada guardado, todo al máximo", Sonidos.BUSES.all(func(b: StringName) -> bool: return Sonidos.volumen(b) == 1.0))

	var menu := (load("res://menu/menu_principal.tscn") as PackedScene).instantiate()
	add_child(menu)
	await seg(3.5)
	comprobar("en el menú suena la suya", _suena() == [&"pinos"] and is_equal_approx(_db(&"pinos"), Musica.SITIOS[&"menu"][1]), [_suena(), _db(&"pinos")])
	await foto("menu")
	await _barras(menu, "menú principal")
	menu.free()
	comprobar("la sala en red carga", (load("res://red/sala_red.gd") as Script).can_instantiate())

	var juego: Node = (load("res://mapas/pueblo/pueblo.tscn") as PackedScene).instantiate()
	add_child(juego)
	var ciclo := juego.get_node("CicloDia") as CicloDia
	ciclo.avanza = false
	ciclo.hora = 12.0
	var iba: float = Sonidos.musica._tocan[&"pinos"].get_playback_position()
	await seg(2.0)
	comprobar("de día, la misma, más floja y sin cortarse", _suena() == [&"pinos"] and is_equal_approx(_db(&"pinos"), Musica.SITIOS[&"dia"][1])
		and Sonidos.musica._tocan[&"pinos"].get_playback_position() >= iba, [_suena(), _db(&"pinos")])
	await _barras(juego.selector, "elegir personaje")
	comprobar("cerrar el sonido no cierra el menú de debajo", juego.en_menu and juego.selector.visible)
	ciclo.hora = 1.0
	await seg(0.5)
	comprobar("al anochecer se cruzan las dos", _suena().size() == 2, _suena())
	await seg(4.0)
	comprobar("de noche, solo la de noche", _suena() == [&"norte"] and is_equal_approx(_db(&"norte"), Musica.SITIOS[&"noche"][1]), [_suena(), _db(&"norte")])
	ciclo.hora = 12.0
	await seg(4.0)
	comprobar("y al amanecer vuelve la de día", _suena() == [&"pinos"], _suena())
	ciclo.hora = 1.0
	await seg(4.0)
	comprobar("otra noche, otra vez la de noche", _suena() == [&"norte"] and Sonidos.musica._tocan[&"norte"].playing, _suena())

	Sonidos.musica.callar(4.0)
	await seg(3.5)
	comprobar("al acabar la partida se calla", _db(&"norte") <= Musica.SILENCIO_DB, _db(&"norte"))
	await seg(3.5)
	comprobar("y luego vuelve", is_equal_approx(_db(&"norte"), Musica.SITIOS[&"noche"][1]), _db(&"norte"))

	Sonidos.registrar = true
	var suenan := Sonidos.get_child_count()
	for i in 3:
		Sonidos.avisar(&"partida_muerte")
	comprobar("tres muertes a la vez suenan una", Sonidos.registro.size() == 1 and Sonidos.get_child_count() == suenan + 1, Sonidos.registro)
	await seg(0.5)
	Sonidos.avisar(&"partida_muerte")
	comprobar("otra más tarde, otra vez", Sonidos.registro.size() == 2)
	for n in ["empieza", "aviso", "aviso_noche", "cuenta", "anochecer", "amanecer", "delatado", "descubres", "muerte",
			"votacion", "voto", "echado", "nadie", "ganar", "perder"]:
		if not Sonidos.hay("partida_" + n):
			comprobar("hay partida_" + n, false)

	juego.jugar(juego.fichas[0])
	await seg(0.5)
	await _menu_suena("Esc abre el menú de la partida", &"menu_aceptar", KEY_ESCAPE)
	comprobar("y está abierto", juego.en_menu)
	Sonidos.registro.clear()
	juego.selector.cambiar_skin(1)
	await seg(0.1)
	comprobar("cambiar de skin suena", Sonidos.registro.any(func(e: Dictionary) -> bool: return e.nombre == &"menu_mover"))
	await _menu_suena("Esc lo cierra", &"menu_volver", KEY_ESCAPE)
	comprobar("y está cerrado", not juego.en_menu)
	juego._abrir_menu_red(true)
	await seg(0.2)
	await _barras(juego._menu_red, "partida en red")
	comprobar("y el de la partida sigue abierto", juego._menu_red != null)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FICHERO))
	print("FALLOS ", fallos)
	get_tree().quit()


# abre el sonido con su botón, mueve la música con el teclado, se sale con Esc y mira que se ha guardado
func _barras(menu: Node, donde: String) -> void:
	var boton: Button = menu.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Sonido")[0]
	boton.grab_focus()
	await _tecla(KEY_ENTER)
	var a := menu.find_children("*", "AjustesSonido", true, false)
	comprobar("%s: el botón abre los volúmenes" % donde, a.size() == 1)
	if a.is_empty():
		return
	var s := a[0] as AjustesSonido
	for b in Sonidos.BUSES:
		s.barras[b].value = 1.0
	await _tecla(KEY_DOWN)
	comprobar("%s: abajo, la música" % donde, s.barras[&"Musica"].has_focus())
	for i in 10:
		await _tecla(KEY_LEFT)
	var i_bus := AudioServer.get_bus_index(&"Musica")
	comprobar("%s: a la mitad, la música baja y lo demás no" % donde, is_equal_approx(Sonidos.volumen(&"Musica"), 0.5)
		and absf(AudioServer.get_bus_volume_db(i_bus) + 12.0) < 0.1 and Sonidos.volumen(&"Efectos") == 1.0, Sonidos._volumenes)
	await foto("sonido_" + donde.replace(" ", "_"))
	s.barras[&"Ambiente"].value = 0.0
	comprobar("%s: a cero, callado del todo" % donde, AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Ambiente")))
	for i in 7:                                  # da la vuelta entera: el foco no se escapa a lo de debajo
		await _tecla(KEY_DOWN)
		if not s.is_ancestor_of(get_viewport().gui_get_focus_owner()):
			comprobar("%s: el foco se queda dentro" % donde, false, get_viewport().gui_get_focus_owner())
	await _tecla(KEY_ESCAPE)
	comprobar("%s: Esc lo cierra y el foco vuelve al botón" % donde, not is_instance_valid(s) and boton.has_focus())
	for b in Sonidos.BUSES:
		Sonidos.poner_volumen(b, 1.0)
	Sonidos.cargar_volumenes()
	comprobar("%s: se ha guardado" % donde, is_equal_approx(Sonidos.volumen(&"Musica"), 0.5) and Sonidos.volumen(&"Ambiente") == 0.0, Sonidos._volumenes)


func _menu_suena(que: String, cual: StringName, k: Key) -> void:
	Sonidos.registro.clear()
	await _tecla(k)
	var r := Sonidos.registro.map(func(e: Dictionary) -> StringName: return e.nombre).filter(
		func(n: StringName) -> bool: return n.begins_with("menu_"))
	comprobar(que, r == [cual], r)


func _suena() -> Array:
	return Sonidos.musica._tocan.keys().filter(func(t: StringName) -> bool: return not Sonidos.musica._tocan[t].stream_paused)


func _db(t: StringName) -> float:
	return Sonidos.musica._tocan[t].volume_db


func _tecla(k: Key) -> void:
	for si: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = si
		Input.parse_input_event(e)
		await get_tree().process_frame
	await get_tree().process_frame


func foto(nombre: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(nombre + ".png"))


func comprobar(que: String, bien: bool, dato: Variant = null) -> void:
	if not bien:
		fallos += 1
	print("PRUEBA %s %s  %s" % ["ok   " if bien else "FALLA", que, dato if dato != null else ""])


func seg(s: float) -> void:
	await get_tree().create_timer(s).timeout
