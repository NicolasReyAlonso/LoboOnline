# Prueba de elegir mapa, como lo haría un jugador: desde el menú principal, Wolf Party → La mansión; se elige personaje, se
# anda un poco, y con Esc se pasa al pueblo, de ahí otra vez a la mansión y al menú principal. Mira que cada mapa se carga
# (con su pantalla de carga y su nombre), que se juega en él, que el anterior ya no está y que suena la música que toca.
#   godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_mapas.tscn      # con ventana y -- <carpeta>, con fotos
extends Node

const ESPERA_S := 180.0                 ## s de reloj, como mucho, para cargar un mapa (sin tarjeta gráfica, dibujando, tarda más de un minuto)

var fallos := 0
var out := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else ""
	Sonidos.fichero = "user://prueba_mapas_sonido.cfg"
	if get_tree().current_scene == self:         # los menús cambian de escena: esta se queda aparte para verlo
		get_tree().current_scene = null
	await frames(1)
	get_tree().change_scene_to_file("res://menu/menu_principal.tscn")
	await frames(10)

	_boton("Wolf Party").grab_focus()
	await tecla(KEY_ENTER)
	comprobar("se elige entre los mapas que hay", Mapas.LISTA.all(func(m: Dictionary) -> bool: return _boton(m.nombre) != null))
	comprobar("con el foco en el primero", _boton(Mapas.LISTA[0].nombre).has_focus())
	await tecla(KEY_DOWN)
	await foto("menu")
	comprobar("abajo está la mansión", _boton("La mansión").has_focus())
	await tecla(KEY_ENTER)
	await _llega("mansion", "Cargando la mansión")
	await _juega("mansion")
	await _cambia("El pueblo")
	await _llega("pueblo", "Cargando el pueblo")
	await _juega("pueblo")
	await _cambia("La mansión")
	await _llega("mansion", "Cargando la mansión")
	await foto("mansion_otra_vez")
	_boton("Menú principal").grab_focus()
	await tecla(KEY_ENTER)
	await frames(10)
	comprobar("y se vuelve al menú principal", _boton("Clásico") != null and Sonidos.musica.sitio == &"menu", Sonidos.musica.sitio)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Sonidos.fichero))
	print("FALLOS ", fallos)
	get_tree().quit(1 if fallos else 0)


# la pantalla de carga con el nombre del mapa, y el mapa ya puesto con el menú de elegir personaje
func _llega(mapa: String, cargando: String) -> void:
	var t := Time.get_ticks_msec()
	var carga := PantallaCarga.actual
	comprobar("%s: sale la pantalla de carga" % mapa, is_instance_valid(carga) and carga._estado.text.begins_with(cargando),
		carga._estado.text if is_instance_valid(carga) else "no hay")
	await frames(2)
	comprobar("%s: mientras se carga ya no está lo de antes" % mapa, get_tree().current_scene == null or _ruta().contains(mapa), _ruta())
	await foto(mapa + "_carga")
	while not _ruta().contains(mapa) and Time.get_ticks_msec() - t < ESPERA_S * 1000.0:
		await frames(1)
	comprobar("%s: se carga" % mapa, _ruta() == "res://mapas/%s/%s.tscn" % [mapa, mapa], "%.1f s" % ((Time.get_ticks_msec() - t) / 1000.0))
	while is_instance_valid(PantallaCarga.actual) and Time.get_ticks_msec() - t < ESPERA_S * 1000.0:
		await frames(1)
	comprobar("%s: se va la pantalla de carga" % mapa, not is_instance_valid(PantallaCarga.actual), "%.1f s" % ((Time.get_ticks_msec() - t) / 1000.0))
	comprobar("%s: solo hay un mapa" % mapa, get_tree().root.find_children("*", "SelectorPersonaje", true, false).size() == 1)
	comprobar("%s: suena la música de jugar" % mapa, Sonidos.musica.sitio in [&"dia", &"noche"], Sonidos.musica.sitio)
	comprobar("%s: se está eligiendo personaje" % mapa, get_tree().current_scene.en_menu)
	await _se_le_ve("%s: al elegirlo" % mapa)
	await foto(mapa + "_selector")


# se juega con el resaltado: en el suelo, y anda
func _juega(mapa: String) -> void:
	var juego := get_tree().current_scene
	await tecla(KEY_ENTER)
	await frames(60)
	var p: Personaje = juego.personaje
	comprobar("%s: se juega" % mapa, not juego.en_menu and p.controlable and p.is_on_floor(), p.global_position)
	var de := p.global_position
	Input.action_press(&"mover_adelante")
	await frames(90)
	Input.action_release(&"mover_adelante")
	comprobar("%s: y se anda" % mapa, p.global_position.distance_to(de) > 1.0, p.global_position.distance_to(de))
	await foto(mapa + "_jugando")


func _cambia(nombre: String) -> void:
	var juego := get_tree().current_scene
	juego.personaje.recolocar(juego.inicio.global_transform)       # en la mansión, con la puerta detrás de la cámara
	juego.personaje.modelo.rotation.y = 0.0
	await tecla(KEY_ESCAPE)
	await _se_le_ve("con Esc en la entrada")
	var b := _boton("Ir a otro mapa: " + nombre)
	comprobar("jugando, se puede ir a otro mapa", b != null, nombre)
	b.grab_focus()
	await tecla(KEY_ENTER)


# el personaje del menú sale en la pantalla, a la derecha de los botones, y sin nada por medio (la cámara se aparta a un lado y se
# metía detrás de la pared)
func _se_le_ve(que: String) -> void:
	await frames(60)
	var juego := get_tree().current_scene
	var vista: Camera3D = juego.camara.vista()
	var pecho: Vector3 = juego.personaje.global_position + Vector3.UP * 1.2
	var rayo := PhysicsRayQueryParameters3D.create(vista.get_camera_transform().origin, pecho, 1, [juego.personaje.get_rid()])
	rayo.hit_from_inside = true
	var choca: Dictionary = vista.get_world_3d().direct_space_state.intersect_ray(rayo)
	comprobar("%s, se le ve" % que, choca.is_empty() and vista.is_position_in_frustum(pecho), choca.get("collider"))


func _ruta() -> String:
	var e := get_tree().current_scene
	return e.scene_file_path if e else ""


func _boton(texto: String) -> Button:
	for b: Button in get_tree().root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text == texto:
			return b
	return null


func tecla(k: Key) -> void:
	for si: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = si
		Input.parse_input_event(e)
		await frames(1)


func foto(nombre: String) -> void:
	if out == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(nombre + ".png"))


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func comprobar(que: String, bien: bool, dato: Variant = null) -> void:
	if not bien:
		fallos += 1
	print("PRUEBA %s %s  %s" % ["ok   " if bien else "FALLA", que, dato if dato != null else ""])
