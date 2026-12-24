# Prueba de las skins en el selector de personaje, con mando, teclado y ratón: la fila ◀ skin ▶ sale solo con los
# personajes que tienen skins, cambia el modelo en directo, se juega con la elegida y el menú recuerda la que se lleva
# (también si se ha cambiado jugando). Guarda fotos y dice qué falla.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_skins.tscn -- <carpeta de fotos>
extends Node

var juego: Node3D
var out := "user://prueba_skins"
var fallos := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.5)
	await boton(JOY_BUTTON_DPAD_DOWN)      # el primero es el hombre lobo; esta prueba es la de las skins del Lobo
	await seg(0.5)
	var selector: SelectorPersonaje = juego.selector
	var lobo: Personaje = juego.personaje
	comprobar("arranca en el menú con el lobo", juego.en_menu and lobo is Lobo)
	comprobar("el lobo empieza con el pantalón de Papá Noel", lobo.skin == &"noel" and prenda(lobo) == "Lobo_Noel", [lobo.skin, prenda(lobo)])
	comprobar("sale la fila de skins", selector._fila_skin.visible and selector._nombre_skin.text.begins_with("Pantalón de Papá Noel"),
		selector._nombre_skin.text)
	await foto("menu_noel")

	await boton(JOY_BUTTON_DPAD_RIGHT)
	comprobar("cruceta derecha: muñecos de nieve", lobo.skin == &"nieve" and prenda(lobo) == "Lobo_Nieve", [lobo.skin, prenda(lobo)])
	comprobar("cruceta derecha no cambia de personaje", juego.personaje == lobo)
	comprobar("el menú pone Bóxer", selector._nombre_skin.text.begins_with("Bóxer de muñecos"), selector._nombre_skin.text)
	await foto("menu_nieve")
	await boton(JOY_BUTTON_DPAD_LEFT)
	await boton(JOY_BUTTON_DPAD_LEFT)
	comprobar("cruceta izquierda da la vuelta: regalo", lobo.skin == &"regalo" and prenda(lobo) == "Lobo_Regalo",
		[lobo.skin, prenda(lobo)])
	await foto("menu_regalo")

	# las nueve, en orden: se ve solo su prenda, la física de las patas anchas solo va con el bóxer ancho
	comprobar("el lobo tiene nueve skins", lobo.ficha.skins.size() == 9 and LoboSkins.SKINS.size() == 9, lobo.ficha.skins.keys())
	for id in lobo.ficha.skins:
		await boton(JOY_BUTTON_DPAD_RIGHT)
		comprobar("skin %s" % id, lobo.skin == id and LoboSkins.SKINS.has(id) and visibles(lobo) == [LoboSkins.SKINS[id]]
			and selector._nombre_skin.text.begins_with(lobo.ficha.skins[id]), [lobo.skin, visibles(lobo), selector._nombre_skin.text])
		comprobar("  patas anchas %s" % ("sí" if id == &"nieve" else "no"), (lobo as Lobo).fisica_perneras.active == (id == &"nieve"))
		await seg(0.5)
		await foto("skin_%s" % id)

	await boton(JOY_BUTTON_A)
	await seg(0.5)
	comprobar("A: juega con el de regalo", not juego.en_menu and juego.personaje == lobo and lobo.skin == &"regalo")

	await boton(JOY_BUTTON_DPAD_RIGHT)   # jugando, la cruceta sigue cambiando la skin del lobo
	comprobar("jugando, cruceta derecha: Papá Noel", lobo.skin == &"noel", lobo.skin)
	await boton(JOY_BUTTON_START)
	await seg(0.5)
	comprobar("el menú recuerda la que se lleva", juego.en_menu and selector._nombre_skin.text.begins_with("Pantalón de Papá Noel"),
		selector._nombre_skin.text)

	await pulsar_tecla(KEY_RIGHT)
	comprobar("flecha derecha del teclado: muñecos de nieve", lobo.skin == &"nieve", lobo.skin)
	await boton(JOY_BUTTON_DPAD_DOWN)
	await seg(1.0)
	var otro: Personaje = juego.personaje
	comprobar("cruceta abajo: otro personaje, sin skins", not otro is Lobo and otro.skin == &"" and not selector._fila_skin.visible,
		[otro.ficha.nombre, otro.skin])
	await pulsar_tecla(KEY_RIGHT)
	comprobar("sin skins, derecha no hace nada", juego.personaje == otro and otro.skin == &"")
	await foto("menu_sin_skins")
	await boton(JOY_BUTTON_DPAD_UP)
	await seg(1.0)
	comprobar("vuelve el mismo lobo, con el bóxer", juego.personaje == lobo and lobo.skin == &"nieve" and prenda(lobo) == "Lobo_Nieve",
		[lobo.skin, prenda(lobo)])

	var flecha_der: Button = selector._fila_skin.get_child(2)
	flecha_der.pressed.emit()            # clic en ▶
	comprobar("clic en ▶: galletas", lobo.skin == &"galletas", lobo.skin)
	comprobar("la flecha no se queda el foco", flecha_der.focus_mode == Control.FOCUS_NONE)
	await boton(JOY_BUTTON_B)
	await seg(0.5)
	comprobar("B: vuelve a jugar con las bermudas", not juego.en_menu and juego.personaje == lobo and lobo.skin == &"galletas")
	await foto("jugando_galletas")

	print("FALLOS %d" % fallos)
	get_tree().quit(1 if fallos else 0)


## Las prendas que se ven (tiene que ser una).
func visibles(p: Personaje) -> Array:
	return LoboSkins.SKINS.values().filter(func(n: String) -> bool:
		var m := p.modelo.find_child(n, true, false) as MeshInstance3D
		return m != null and m.visible)


## La prenda que se ve ("" si ninguna).
func prenda(p: Personaje) -> String:
	for n in LoboSkins.SKINS.values():
		var m := p.modelo.find_child(n, true, false) as MeshInstance3D
		if m and m.visible:
			return n
	return ""


func comprobar(que: String, ok: bool, detalle: Variant = "") -> void:
	if ok:
		print("OK   ", que)
	else:
		fallos += 1
		print("MAL  ", que, "  ", detalle)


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


func tecla(k: Key, si: bool) -> void:
	var e := InputEventKey.new()
	e.device = InputEvent.DEVICE_ID_KEYBOARD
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
