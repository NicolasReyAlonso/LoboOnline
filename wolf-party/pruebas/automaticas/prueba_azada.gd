# Prueba de los efectos y la interfaz de la azada del elfo: la azada en la pantalla (AzadaHud: sin ella, con ella y los golpes
# que le quedan), la estela de la chapa al dar el azadazo (sale solo mientras baja y se va), la nube del golpe en el suelo, el
# chispazo en quien recibe y las estrellas del aturdimiento (EstrellasMareo: salen, giran sobre la cabeza y se van al
# acabarse). Guarda fotos y secuencias para mirarlas.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_azada.tscn -- <carpeta de fotos>
# Sin ventana (--headless) comprueba lo mismo, pero sin fotos.
extends "res://pruebas/automaticas/prueba_elfo.gd"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_azada"
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.0)
	a1 = juego.get_node("Azadas/Azada1")
	for i in 5:
		await boton(JOY_BUTTON_DPAD_DOWN)
	await boton(JOY_BUTTON_A)
	await seg(1.0)
	v = juego.personaje as Elfo
	if v == null:
		comprobar("jugando con el elfo", false, juego.personaje)
		print("FALLOS ", fallos)
		get_tree().quit()
		return
	v.azadazo_dado.connect(func(_p, a): dados.append(a))
	await _hud()
	await _estela_y_golpe()
	await _estrellas()
	print("FALLOS ", fallos)
	get_tree().quit()


func _panel() -> AzadaHud:
	return juego.marcador.get_node_or_null(^"AzadaHud") as AzadaHud


func _hud() -> void:
	var h := _panel()
	comprobar("la azada en la pantalla, solo la del elfo", h != null and h.elfo == v and h.is_visible_in_tree())
	if h == null:
		return
	comprobar("sin azada: apagada, abajo y lo que hay que hacer", not h.la_lleva() and h._texto.text == "Sin azada"
		and h._detalle.text.contains("E / X"), [h._texto.text, h._detalle.text])
	await foto("hud_sin_azada")
	var sitio := a1.global_position
	colocar(sitio + Vector3(0, 0, -1.3), 0.0)
	await seg(0.6)
	var d := a1.global_position + Vector3.UP * 0.6 - (v.global_position + Vector3.UP * v.ficha.camara_altura)
	mirar(atan2(d.x, d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await seg(0.8)
	tecla(KEY_E, true)
	await seg(0.1)
	tecla(KEY_E, false)
	await seg(0.12)
	comprobar("cogiéndola, todavía no la lleva", not h.la_lleva() and v.azada == a1, v.accion)
	await seg(1.0)
	await seg(0.3)
	comprobar("con azada: levantada, «Azada», 15 y 1,5 s, tres golpes llenos", h.la_lleva() and h._texto.text == "Azada"
		and h._detalle.text.contains("15") and h._detalle.text.contains("1,5") and h.golpes() == [3, 3]
		and (h._sitio[0] as Vector2).y < (h.sitio()[0] as Vector2).y + 1.0 and h.sitio()[1] > 1.0, [h._detalle.text, h.golpes()])
	await foto("hud_con_azada")


func _estela_y_golpe() -> void:
	var lobo: Lobo = (load("res://personajes/lobo/lobo.tscn") as PackedScene).instantiate()
	lobo.controlable = false
	juego.add_child(lobo)
	colocar_sin_soltar(SITIO, 0.0)
	lobo.recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3(0, 0, 1.5)))
	lobo.modelo.rotation.y = PI
	await seg(0.8)
	comprobar("antes de pegar, sin estela", not v.estela.se_ve())
	dados.clear()
	raton(MOUSE_BUTTON_LEFT, true)
	var vista := false
	var antes_de_bajar := false
	var golpe_suelo := false
	var chispazo := false
	var t := 0.0
	while t < 0.7:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if v.accion == "azadazo" and v._t < EfectosAzada.DESDE - 0.03 and v.estela.se_ve():
			antes_de_bajar = true
		if v.accion == "azadazo" and v._t > EfectosAzada.DESDE + 0.06 and v._t < EfectosAzada.HASTA:
			vista = vista or v.estela.se_ve()
			if v._t > EfectosAzada.HASTA - 0.06 and not out.begins_with("user://"):
				pass
		golpe_suelo = golpe_suelo or juego.find_child("GolpeAzada", true, false) != null
		chispazo = chispazo or juego.find_child("ChispazoAzada", true, false) != null
	raton(MOUSE_BUTTON_LEFT, false)
	comprobar("la estela sale mientras baja la chapa, no antes", vista and not antes_de_bajar, [vista, antes_de_bajar])
	comprobar("al lobo le da", dados == [[lobo]], dados)
	comprobar("nube y terrones donde cae la chapa", golpe_suelo)
	comprobar("chispazo en el lobo", chispazo)
	await seg(0.4)
	comprobar("la estela se va", not v.estela.se_ve())
	await seg(0.6)
	comprobar("y la nube y el chispazo también", juego.find_child("GolpeAzada", true, false) == null
		and juego.find_child("ChispazoAzada", true, false) == null)
	var h := _panel()
	comprobar("en la pantalla, un golpe gastado", h != null and h.golpes() == [2, 3], h.golpes() if h else null)
	# fotos del golpe, de lado
	await seg(2.0)
	raton(MOUSE_BUTTON_LEFT, true)
	await grabar_lado("azadazo_estela", 0.55, lobo)
	raton(MOUSE_BUTTON_LEFT, false)
	await seg(0.2)
	await retrato_de("estrellas_lobo", Vector3(-3.0, 2.0, 1.0))
	lobo.queue_free()
	await seg(0.3)


func _estrellas() -> void:
	var lobo: Lobo = (load("res://personajes/lobo/lobo.tscn") as PackedScene).instantiate()
	lobo.controlable = false
	juego.add_child(lobo)
	lobo.recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3(3, 0, 3)))
	await seg(0.5)
	lobo.aturdir(1.0)
	await seg(0.3)
	var e := lobo.get_node_or_null(^"EstrellasMareo") as EstrellasMareo
	comprobar("aturdido: estrellas sobre la cabeza", e != null and e.se_ven() and e.global_position.y > lobo.global_position.y + 1.6,
		e.global_position - lobo.global_position if e else null)
	if e:
		var p0 := (e.get_child(0) as Node3D).position
		await seg(0.2)
		comprobar("y giran", (e.get_child(0) as Node3D).position.distance_to(p0) > 0.05)
	lobo.aturdir(1.0)
	comprobar("aturdido otra vez: las mismas estrellas", lobo.find_children("EstrellasMareo", "", false, false).size() == 1)
	await seg(1.4)
	comprobar("al acabarse, se van", lobo.get_node_or_null(^"EstrellasMareo") == null)
	# también a cualquiera: Papá Noel por un parry, el elfo...
	v.aturdir(0.6)
	await seg(0.2)
	comprobar("el elfo también", v.has_node(^"EstrellasMareo"))
	await retrato_de("estrellas_elfo", Vector3(-1.2, 1.3, 2.2))
	await seg(0.8)
	comprobar("y se van", not v.has_node(^"EstrellasMareo"))
	lobo.queue_free()
