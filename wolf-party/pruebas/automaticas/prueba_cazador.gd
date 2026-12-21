# Prueba del cazador en la escena de juego, con ratón, teclado y mando: hachazo, cambiar de arma (rueda y cruceta),
# apuntar y disparar la escopeta y el rifle a las dianas (miras, cámara, daño, empuje), munición finita (sin reserva no
# recarga; las cajas de cartuchos y balas dan una recarga, hasta 3) y recargas (sola al vaciarse, con R, bala a bala,
# hasta que se acaba la reserva), golpes que recibe (vida, empujón, derribo y levantarse) y el zarpazo del lobo (el que más daño
# hace). Guarda fotos y secuencias (<carpeta>/<seccion>_NNN.png, para GIFs) y dice qué falla.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_cazador.tscn -- <carpeta de fotos>
extends "res://pruebas/automaticas/prueba_apuntar.gd"

var c: Cazador
var d1: Diana
var d2: Diana
var d3: Diana


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_cazador"
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.0)
	d1 = juego.get_node("Dianas/Diana1")
	d2 = juego.get_node("Dianas/Diana2")
	d3 = juego.get_node("Dianas/Diana3")
	await boton(JOY_BUTTON_DPAD_DOWN)
	await boton(JOY_BUTTON_DPAD_DOWN)
	await boton(JOY_BUTTON_A)
	await seg(1.0)
	c = juego.personaje as Cazador
	comprobar("jugando con el cazador", c != null and c.controlable)
	comprobar("empieza con el hacha, los cargadores llenos y sin reserva", c.arma == &"hacha" and c.balas[&"escopeta"] == 2
		and c.balas[&"rifle"] == 7 and c.reserva[&"escopeta"] == 0 and c.reserva[&"rifle"] == 0, [c.arma, c.balas, c.reserva])
	comprobar("usa la rueda (la cámara no hace zoom con ella)", c.usa_rueda())
	comprobar("vida llena en el marcador", c.vida == 100.0 and juego.marcador._vida_texto.text == "100 / 100",
		juego.marcador._vida_texto.text)

	# --- hachazo -------------------------------------------------------------------------------------------------
	colocar(Vector3(16, 0, -4.6), 0.0)
	await seg(0.8)
	await foto("hacha_guardia")
	var antes := d1.global_position
	raton(MOUSE_BUTTON_LEFT, true)
	await grabar("hacha", 1.3, func(): raton(MOUSE_BUTTON_LEFT, false))
	comprobar("hachazo: la diana pierde 30", is_equal_approx(d1.vida, 70.0), d1.vida)
	comprobar("hachazo: la diana sale empujada", d1.global_position.distance_to(antes) > 0.5,
		d1.global_position.distance_to(antes))
	await seg(0.3)
	# encadenados: cada uno vuelve a mover el brazo entero (pedir el mismo estado no reiniciaba la animación)
	var recorridos := []
	for k in 3:
		raton(MOUSE_BUTTON_LEFT, true)
		recorridos.append(await recorrido_mano(1.05))
		raton(MOUSE_BUTTON_LEFT, false)
		await get_tree().physics_frame
	comprobar("hachazos encadenados: el brazo se mueve en todos", recorridos.min() > 1.5, recorridos)
	await seg(1.5)
	comprobar("y vuelve a la guardia", c.brazos == "guardia_hacha", c.brazos)

	# --- escopeta ------------------------------------------------------------------------------------------------
	raton(MOUSE_BUTTON_WHEEL_DOWN, true)
	await seg(0.05)
	raton(MOUSE_BUTTON_WHEEL_DOWN, false)
	await seg(0.1)
	comprobar("rueda abajo: coge la escopeta", c.arma == &"escopeta" and c.brazos == "coger_escopeta", [c.arma, c.brazos])
	await grabar("coger", 1.3)
	comprobar("con la escopeta en porte", c.brazos == "porte_escopeta", c.brazos)
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("clic izq. sin apuntar no dispara", c.balas[&"escopeta"] == 2)
	reponer()
	colocar(Vector3(17, 0, -10), 0.0)
	await seg(0.6)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.8)
	var vista: Camera3D = juego.camara.vista()
	comprobar("clic der.: apunta con la escopeta", c.apuntando and c.esta_apuntando() and c.brazos == "apuntar_escopeta",
		c.brazos)
	comprobar("cámara al hombro, fov de la escopeta", absf(vista.fov - 50.0) < 1.5, vista.fov)
	comprobar("mira ancha (círculo)", juego.marcador._forma.visible and juego.marcador._forma.forma == &"circulo"
		and juego.marcador._forma.radio > 20.0, juego.marcador._forma.radio)
	await apuntar_a(d1.global_position + Vector3.UP * 1.1)
	await foto("escopeta_apuntando")
	var golpes := d1.golpes
	var vida := d1.vida
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("dispara: queda 1 cartucho", c.balas[&"escopeta"] == 1, c.balas)
	comprobar("los perdigones dan en la diana (a unos 8 m)", d1.golpes - golpes >= 4, d1.golpes - golpes)
	var dados := d1.golpes - golpes
	comprobar("y le quitan hasta 3,75 por perdigón (a 8 m apenas pierden fuerza)", vida - d1.vida <= 3.75 * dados + 0.01
		and vida - d1.vida > 3.4 * dados, [dados, vida - d1.vida])
	comprobar("marcas de los impactos", get_tree().get_nodes_in_group(&"impactos").size() >= 4)
	await grabar("escopeta", 0.8)
	await apuntar_a(d1.global_position + Vector3.UP * 1.1)
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("segundo tiro: vacía", c.balas[&"escopeta"] == 0, c.balas)
	await seg(0.75)
	comprobar("vacía y sin reserva: no recarga y avisa", not c._recargando() and c.aviso().begins_with("Sin cartuchos"),
		[c.brazos, c.aviso()])
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("disparar en vacío no hace nada", c.balas[&"escopeta"] == 0 and not c._recargando(), c.brazos)
	raton(MOUSE_BUTTON_RIGHT, false)
	await seg(0.5)
	comprobar("caja de cartuchos: una recarga de reserva", c.puede_recoger(&"cartuchos") and c.recoger(&"cartuchos")
		and c.reserva[&"escopeta"] == 2, c.reserva)
	c.recoger(&"cartuchos")
	c.recoger(&"cartuchos")
	comprobar("caben 3 recargas (6 cartuchos): la cuarta caja no", c.reserva[&"escopeta"] == 6
		and not c.puede_recoger(&"cartuchos") and not c.recoger(&"cartuchos"), c.reserva)
	comprobar("las cajas de balas son del rifle; lo demás no lo recoge", c.puede_recoger(&"balas")
		and not c.puede_recoger(&"vitalidad") and not c.puede_recoger(&"flechas"))
	await pulsar_tecla(KEY_R)
	await seg(0.1)
	comprobar("R: recarga", c.brazos == "recargar_escopeta", c.brazos)
	await grabar("recarga_escopeta", 2.3)
	comprobar("recargada: 2 cartuchos de la reserva (quedan 4) y vuelve al porte", c.balas[&"escopeta"] == 2
		and c.reserva[&"escopeta"] == 4 and c.brazos == "porte_escopeta", [c.balas, c.reserva, c.brazos])

	# --- rifle (con mando) ---------------------------------------------------------------------------------------
	await boton(JOY_BUTTON_DPAD_RIGHT)
	comprobar("cruceta der.: coge el rifle", c.arma == &"rifle" and c.brazos.begins_with("coger"), [c.arma, c.brazos])
	await seg(1.3)
	reponer()
	colocar(Vector3(19.5, 0, -8), 0.0)           # con la Diana2 fuera de la línea de la boca a la diana lejana
	await seg(0.5)
	eje(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await seg(0.9)
	comprobar("LT: apunta con el rifle", c.brazos == "apuntar_rifle", c.brazos)
	comprobar("cámara cerrada del rifle", absf(vista.fov - 24.0) < 1.5, vista.fov)
	comprobar("mira fina (cruz)", juego.marcador._forma.forma == &"cruz")
	await apuntar_a(d3.global_position + Vector3.UP * 1.1)
	await foto("rifle_apuntando")
	vida = d3.vida
	eje(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await seg(0.05)
	eje(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	comprobar("RT: dispara el rifle", c.balas[&"rifle"] == 6, c.balas)
	comprobar("da a la diana lejana (46 m) y le quita 10", is_equal_approx(d3.vida, vida - 10.0), [vida, d3.vida])
	await grabar("rifle", 0.8)
	comprobar("acciona la palanca y vuelve a apuntar", c.brazos == "apuntar_rifle", c.brazos)
	await apuntar_a(d3.global_position + Vector3.UP * 1.1)
	eje(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await seg(0.05)
	eje(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await seg(0.8)
	comprobar("segundo tiro: quedan 5", c.balas[&"rifle"] == 5, c.balas)
	eje(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await seg(0.4)
	await boton(JOY_BUTTON_X)
	comprobar("X sin reserva: no recarga", not c._recargando(), c.brazos)
	c.recoger(&"balas")
	comprobar("caja de balas: 7 de reserva", c.reserva[&"rifle"] == 7, c.reserva)
	await boton(JOY_BUTTON_X)
	comprobar("X sin nada delante: recarga", c.brazos.begins_with("recargar_rifle"), c.brazos)
	await grabar("recarga_rifle", 2.4)
	comprobar("bala a bala hasta 7 (de la reserva quedan 5) y vuelve al porte", c.balas[&"rifle"] == 7
		and c.reserva[&"rifle"] == 5 and c.brazos == "porte_rifle", [c.balas, c.reserva, c.brazos])
	# se acaba la reserva a mitad de recarga
	c.balas[&"rifle"] = 3
	c.reserva[&"rifle"] = 1
	await pulsar_tecla(KEY_R)
	await seg(1.8)
	comprobar("mete la única que queda y para", c.balas[&"rifle"] == 4 and c.reserva[&"rifle"] == 0
		and c.brazos == "porte_rifle", [c.balas, c.reserva, c.brazos])
	# cortar la recarga disparando
	c.reserva[&"rifle"] = 7
	c.balas[&"rifle"] = 3
	await pulsar_tecla(KEY_R)
	await seg(0.6)
	eje(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await seg(0.05)
	eje(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await seg(1.6)
	comprobar("R recarga y RT la corta tras la bala que mete", c.balas[&"rifle"] == 4 and c.brazos == "porte_rifle",
		[c.balas, c.brazos])
	raton(MOUSE_BUTTON_WHEEL_UP, true)
	await seg(0.05)
	raton(MOUSE_BUTTON_WHEEL_UP, false)
	await seg(0.1)
	comprobar("rueda arriba: vuelve a la escopeta", c.arma == &"escopeta", c.arma)
	await seg(1.3)

	# --- golpes que recibe ---------------------------------------------------------------------------------------
	colocar(Vector3(-6, 0, -14), 0.0)            # lejos de las dianas (la cámara chocaría con ellas)
	await seg(0.5)
	var donde := c.global_position
	c.recibir_golpe(45.0, Vector3(8, 4, 0))
	await seg(0.1)
	comprobar("un golpe: 45 menos en el marcador", juego.marcador._vida_texto.text == "55 / 100",
		juego.marcador._vida_texto.text)
	await grabar("golpe", 1.0)
	comprobar("y le empuja (más ligero cuanto menos pesa)", c.global_position.distance_to(donde) > 1.0,
		c.global_position.distance_to(donde))
	c.recibir_golpe(60.0, Vector3(-6, 2, 0))
	comprobar("a 0: derribado", c.esta_derribado() and c.vida == 0.0)
	await grabar("derribo", 3.2)
	comprobar("se levanta con la vida llena", not c.esta_derribado() and c.vida == 100.0)
	await grabar("levantarse", 1.4)
	await seg(1.2 + maxf(0.0, c.levantarse_s - 1.4))   # cada forma de levantarse dura distinto
	comprobar("y vuelve a coger el arma", c.brazos == "porte_escopeta" and c.montaje.arma == "Escopeta", c.brazos)

	# --- el lobo, el que más pega --------------------------------------------------------------------------------
	var maximo_cazador := maxf(c.danio_hacha, maxf(float(c.rifle.danio), float(c.escopeta.danio) * int(c.escopeta.perdigones)))
	await boton(JOY_BUTTON_START)
	await boton(JOY_BUTTON_DPAD_UP)
	await boton(JOY_BUTTON_DPAD_UP)
	await boton(JOY_BUTTON_A)
	await seg(1.0)
	var lobo := juego.personaje as Lobo
	comprobar("jugando con el lobo", lobo != null)
	lobo.recolocar(Transform3D(Basis.IDENTITY, d2.global_position - Vector3(0, d2.global_position.y, 1.6)))
	lobo.modelo.rotation.y = 0.0
	await seg(0.5)
	vida = d2.vida
	await boton_raton(MOUSE_BUTTON_LEFT)
	await seg(1.0)
	comprobar("zarpazo: 45 de daño, más que ninguna arma", is_equal_approx(d2.vida, vida - 45.0)
		and lobo.danio_zarpazo > maximo_cazador, [vida, d2.vida, maximo_cazador])

	print("FALLOS ", fallos)
	get_tree().quit()


## Metros que recorre la mano derecha en "s" segundos, respecto al cuerpo.
func recorrido_mano(s: float) -> float:
	var sk: Skeleton3D = c.montaje.esqueleto
	var mano := sk.find_bone("RightHand")
	var antes := sk.get_bone_global_pose(mano).origin
	var total := 0.0
	for k in roundi(s * 60.0):
		await get_tree().physics_frame
		var ahora := sk.get_bone_global_pose(mano).origin
		total += ahora.distance_to(antes)
		antes = ahora
	return total


func colocar(donde: Vector3, giro: float) -> void:
	c.recolocar(Transform3D(Basis.IDENTITY, donde))
	c.modelo.rotation.y = giro
	mirar(giro, -0.12)


## Dianas como al principio (las prueba una a una).
func reponer() -> void:
	for d in [d1, d2, d3]:
		d.vida = d.vida_maxima
		d._actualizar()


## Mueve la cámara hasta que el centro de la pantalla mire a "punto".
func apuntar_a(punto: Vector3) -> void:
	var vista: Camera3D = juego.camara.vista()
	for i in 12:
		var centro := get_viewport().get_visible_rect().size / 2.0
		var desde := vista.project_ray_origin(centro)
		var ahora := vista.project_ray_normal(centro)
		var quiere := (punto - desde).normalized()
		juego.camara._yaw += angle_difference(atan2(-ahora.x, -ahora.z), atan2(-quiere.x, -quiere.z))
		juego.camara._pitch += asin(clampf(quiere.y, -1, 1)) - asin(clampf(ahora.y, -1, 1))
		await seg(0.05)


## Espera "s" segundos guardando una foto cada 4 cuadros (15 por segundo); "antes" se llama tras la primera.
func grabar(seccion: String, s: float, antes = null) -> void:
	var n := 0
	for i in maxi(1, roundi(s * 60.0)):
		if i % 4 == 0:
			await foto("%s_%03d" % [seccion, n])
			n += 1
		if i == 0 and antes is Callable:
			antes.call()
		await get_tree().physics_frame
