# Prueba de apuntar y lanzar pociones en la escena de juego, con ratón y con mando: cámara al hombro, moverse apuntando,
# parábola, estallido, espera, lanzar desde la escoba y saltar de ella. Guarda fotos y dice qué falla.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_apuntar.tscn -- <carpeta de fotos>
extends "res://pruebas/automaticas/prueba_escoba.gd"

var roturas: Array[Vector3] = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_apuntar"
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.0)
	e1 = juego.get_node("Escobas/Escoba1")
	await boton(JOY_BUTTON_DPAD_DOWN)
	await boton(JOY_BUTTON_A)
	await seg(1.0)
	p = juego.personaje as Bruja
	comprobar("jugando con la bruja", p != null and p.controlable)
	p.pocion_rota.connect(func(pos, _n): roturas.append(pos))
	var brazo: SpringArm3D = juego.camara.get_node("Inclinacion/Brazo")
	var vista: Camera3D = brazo.get_node("Camara")
	p.recolocar(Transform3D(Basis.IDENTITY, Vector3(-24, 0, -20)))
	mirar(0.0, -0.1)
	await seg(1.0)
	var lejos := brazo.spring_length

	# sin apuntar no se lanza
	await boton_raton(MOUSE_BUTTON_LEFT)
	await seg(0.5)
	comprobar("clic izq. sin apuntar no lanza", pociones().is_empty() and not p.apuntando)

	# apuntar con el ratón
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(1.0)
	comprobar("clic der. mantenido: apunta", p.apuntando and p.esta_apuntando())
	comprobar("la cámara se acerca", brazo.spring_length < 2.5 and lejos > 3.5 and vista.fov < 52.0, [lejos, brazo.spring_length, vista.fov])
	var en_pantalla := vista.unproject_position(p.global_position + Vector3.UP * 1.2)
	var ancho := get_viewport().get_visible_rect().size.x
	comprobar("la bruja queda a la izquierda", en_pantalla.x < ancho * 0.42, en_pantalla.x / ancho)
	comprobar("mira hacia donde la cámara", absf(angle_difference(p.modelo.rotation.y, juego.camara.global_rotation.y + PI)) < 0.05)
	comprobar("botella en la mano y parábola", p.animador.botellas.roja.nodo.visible and p.trayectoria.visible
		and p.trayectoria.impacto != Vector3.INF, p.trayectoria.impacto)
	comprobar("pose de apuntar: la mano arriba", mano().y > 1.3, mano())
	await foto("apuntando")

	# lanzar
	var previsto := p.trayectoria.impacto
	raton(MOUSE_BUTTON_LEFT, true)
	await seg(0.06)
	await foto("tiro_0")
	raton(MOUSE_BUTTON_LEFT, false)
	await seg(0.14)
	comprobar("clic izq.: sale una poción", pociones().size() == 1, pociones().size())
	await foto("tiro_1")
	comprobar("sin botella en la mano mientras recarga", not p.animador.botellas.roja.nodo.visible and p.recarga() > 0.5, p.recarga())
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("otro clic enseguida no lanza", pociones().size() <= 1, pociones().size())
	await seg(0.15)
	await foto("tiro_2")
	await seg(0.9)
	comprobar("se rompe donde marcaba la parábola", roturas.size() == 1 and roturas[0].distance_to(previsto) < 0.35,
		[roturas, previsto])
	comprobar("deja la mancha", get_tree().get_nodes_in_group(&"manchas").size() == 1)
	await foto("mancha")
	await seg(0.8)
	comprobar("pasada la espera vuelve a tener botella", p.recarga() == 0.0 and p.animador.botellas.roja.nodo.visible)

	# moverse apuntando
	var rumbo: float = juego.camara.global_rotation.y + PI
	for caso in [["adelante", KEY_W, 0.0, false], ["derecha", KEY_D, -80.0, false], ["izquierda", KEY_A, 80.0, false], ["atras", KEY_S, 0.0, true]]:
		var desde := p.global_position
		tecla(caso[1], true)
		await seg(1.2)
		var v := Vector2(p.velocity.x, p.velocity.z)
		var desvio := rad_to_deg(angle_difference(rumbo, p.modelo.rotation.y))
		comprobar("apuntando hacia %s: anda, piernas y sentido" % caso[0], absf(p.rapidez - 0.909) < 0.05
			and absf(desvio - caso[2]) < 6.0 and p._de_espaldas == caso[3] and desde.distance_to(p.global_position) > 0.6,
			[v, desvio, p._de_espaldas])
		await foto("anda_" + caso[0])
		await seg(0.23)
		# desde el frente de la puntería, para ver piernas y tronco
		var fijo := Basis(Vector3.UP, rumbo - p.modelo.rotation.y) * Vector3(0.9, 1.5, 3.4)
		await retrato("piernas_" + caso[0], p, fijo)
		tecla(caso[1], false)
		await seg(0.7)
	tecla(KEY_SHIFT, true)
	tecla(KEY_W, true)
	await seg(1.0)
	comprobar("apuntando no corre", absf(p.rapidez - 0.909) < 0.05, p.rapidez)
	tecla(KEY_SHIFT, false)
	tecla(KEY_W, false)
	await seg(0.6)

	# arriba y abajo
	mirar(0.0, 0.7)
	await seg(0.8)
	await foto("apunta_arriba")
	mirar(0.0, -0.65)
	await seg(0.8)
	await foto("apunta_abajo")
	mirar(0.0, -0.1)

	# de lado, para ver la pose
	await seg(0.5)
	await retrato("pose", p, Vector3(-2.4, 1.3, 0.8))
	await retrato("pose_frente", p, Vector3(-0.8, 1.4, 2.4))
	await boton_raton(MOUSE_BUTTON_LEFT)
	await retrato("pose_tiro", p, Vector3(-2.4, 1.3, 0.8))
	await seg(1.6)

	# soltar
	raton(MOUSE_BUTTON_RIGHT, false)
	juego.camara.bloqueada = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await seg(1.0)
	comprobar("al soltar vuelve la cámara", not p.apuntando and brazo.spring_length > 3.5 and vista.fov > 55.0 and not p.trayectoria.visible
		and not p.animador.botellas.roja.nodo.visible, [brazo.spring_length, vista.fov])
	tecla(KEY_W, true)
	await seg(1.2)
	comprobar("y vuelve a trotar", absf(p.rapidez - 2.2) < 0.05 and not p._de_espaldas, p.rapidez)
	tecla(KEY_W, false)
	await seg(1.0)

	# mando y cajas
	var caja: RigidBody3D = get_tree().get_nodes_in_group(&"empujable")[0]
	var sitio_caja := caja.global_position
	p.recolocar(Transform3D(Basis.IDENTITY, Vector3(sitio_caja.x, 0, sitio_caja.z - 6.0)))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	mirar(0.0, -0.1)
	await seg(0.8)
	eje(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await seg(0.8)
	comprobar("LT: apunta", p.apuntando)
	# sube o baja la mira hasta que la parábola cae junto a la caja
	var mejor := -0.1
	var error := INF
	for i in 25:
		var pitch := -0.5 + i * 0.03
		mirar(0.0, pitch)
		await seg(0.12)
		var d := p.trayectoria.impacto.distance_to(sitio_caja)
		if d < error:
			error = d
			mejor = pitch
	mirar(0.0, mejor)
	await seg(0.5)
	await foto("apunta_caja")
	roturas.clear()
	eje(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await seg(0.1)
	eje(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await seg(1.2)
	comprobar("RT: lanza y la caja sale empujada", roturas.size() == 1 and caja.global_position.distance_to(sitio_caja) > 0.3,
		[error, roturas, caja.global_position - sitio_caja])
	await foto("caja_empujada")

	# saltar o abrir el menú cortan la puntería
	await boton(JOY_BUTTON_A)
	await seg(0.35)
	comprobar("saltando no apunta", not p.apuntando and not p.trayectoria.visible)
	await seg(1.5)
	comprobar("al aterrizar con LT vuelve a apuntar", p.apuntando)
	await boton(JOY_BUTTON_START)
	await seg(0.8)
	comprobar("en el menú no apunta", not p.apuntando and not p.trayectoria.visible)
	eje(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await boton(JOY_BUTTON_B)
	await seg(0.8)

	# desde la escoba
	await junto_a(e1)
	await pulsar_tecla(KEY_E)
	await seg(1.8)
	tecla(KEY_SPACE, true)
	await seg(1.2)
	tecla(KEY_SPACE, false)
	await seg(0.5)
	p.global_position = Vector3(-24.0, p.global_position.y, -20.0)
	mirar(0.0, -0.45)
	await seg(0.8)
	eje(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await seg(0.8)
	comprobar("volando: apunta", p.apuntando and p.modo == Bruja.Modo.VOLANDO and p.trayectoria.impacto != Vector3.INF)
	comprobar("volando: también la mano arriba", mano().y > 1.3, mano())
	await foto("volando_apunta")
	await retrato("volando_pose", p, Vector3(-2.8, 1.3, 1.0))
	roturas.clear()
	previsto = p.trayectoria.impacto
	eje(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await seg(0.1)
	eje(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await seg(0.12)
	await retrato("volando_tiro", p, Vector3(-2.8, 1.3, 1.0))
	await seg(1.5)
	comprobar("volando: la poción cae donde marcaba", roturas.size() == 1 and roturas[0].distance_to(previsto) < 0.5, [roturas, previsto])
	tecla(KEY_W, true)
	await seg(1.2)
	comprobar("volando y apuntando va a media velocidad", absf(p.rapidez - 3.0) < 0.2, p.rapidez)
	await foto("volando_apunta_avanza")
	tecla(KEY_W, false)
	eje(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await seg(1.5)

	# saltar de la escoba
	p.global_position = Vector3(-24.0, maxf(p.global_position.y, 4.0), -20.0)
	mirar(0.0, -0.15)
	await seg(1.0)
	var alto := p.global_position.y
	await retrato("salta_0", p, Vector3(-1.0, 1.2, 3.6))
	var escoba_antes := p._pose_escoba().origin
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_X
	e.pressed = true
	Input.parse_input_event(e)
	var arriba := 0.0
	for i in 7:
		await seg(0.07)
		arriba = maxf(arriba, p.global_position.y)
		await retrato("salta_%d" % (i + 1), p, Vector3(-1.0, 1.2, 3.6), false)
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	comprobar("saltito al bajarse en alto", arriba > alto + 0.05, arriba - alto)
	await seg(1.8)
	comprobar("cae y aterriza", p.is_on_floor() and p.estado_anim == &"suelo" and p.animador.actual == "suelo", [p.global_position.y, p.animador.actual])
	var corrida := Vector2(e1.cuerpo.global_position.x - escoba_antes.x, e1.cuerpo.global_position.z - escoba_antes.z).length()
	comprobar("la escoba se ha apartado", corrida > 0.35 and corrida < 1.0, corrida)

	print("FALLOS ", fallos)
	get_tree().quit()


## Dónde está la mano derecha respecto al modelo, como se ha pintado.
func mano() -> Vector3:
	var gancho: BoneAttachment3D = p.animador.mano
	return p.modelo.global_transform.affine_inverse() * gancho.global_position


func raton(i: int, si: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = i
	e.pressed = si
	# con el ratón suelto la cámara se queda el primer clic para capturarlo; bloqueada no, y así el ratón de verdad
	# tampoco la mueve (y la prueba vale sin ventana)
	juego.camara.bloqueada = true
	Input.parse_input_event(e)


func boton_raton(i: int) -> void:
	raton(i, true)
	await seg(0.08)
	raton(i, false)
	await seg(0.05)


func mirar(yaw: float, pitch: float) -> void:
	juego.camara._yaw = yaw + PI
	juego.camara._pitch = pitch


func pociones() -> Array:
	return juego.get_children().filter(func(n): return n.get_script() == Bruja.Pocion)


## Foto desde otra cámara, colocada respecto al modelo (+Z delante).
func retrato(nombre: String, quien: Bruja, desde: Vector3, esperar := true) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var otra := Camera3D.new()
	add_child(otra)
	otra.fov = 38.0
	var centro := quien.global_position + Vector3.UP * 1.0
	otra.look_at_from_position(quien.global_position + Basis(Vector3.UP, quien.modelo.rotation.y) * desde, centro, Vector3.UP)
	var antes := get_viewport().get_camera_3d()
	otra.make_current()
	if esperar:
		await get_tree().process_frame
	await foto(nombre)
	antes.make_current()
	otra.queue_free()
