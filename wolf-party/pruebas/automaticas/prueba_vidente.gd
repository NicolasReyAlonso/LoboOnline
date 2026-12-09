# Prueba de la vidente en la escena de juego, con ratón, teclado y mando: montaje (físicas, ropa, carta, bola y vela),
# marchas y salto, la ropa que flota, apuntar y lanzar cartas a las dianas (cámara, daño, se clavan, cargador que se
# repone solo), moverse apuntando, golpes que recibe (vida, empujón, derribo y levantarse) y la bola de cristal. Guarda fotos y secuencias
# (<carpeta>/<seccion>_NNN.png, para GIFs) y dice qué falla.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_vidente.tscn -- <carpeta de fotos>
extends "res://pruebas/automaticas/prueba_apuntar.gd"

const Montaje = preload("res://personajes/vidente/montaje.gd")

var v: Vidente
var d1: Diana
var d2: Diana
var d3: Diana
var clavadas: Array = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_vidente"
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.0)
	d1 = juego.get_node("Dianas/Diana1")
	d2 = juego.get_node("Dianas/Diana2")
	d3 = juego.get_node("Dianas/Diana3")
	for i in 3:
		await boton(JOY_BUTTON_DPAD_DOWN)
	v = juego.personaje as Vidente
	if v == null:
		comprobar("en el menú, la vidente", false, juego.personaje)
		print("FALLOS ", fallos)
		get_tree().quit()
		return
	await seg(0.2)
	comprobar("en el menú está en reposo, no en pose T", _brazo_bajado(), _brazo_bajado())
	await foto("menu")
	await boton(JOY_BUTTON_A)
	await seg(1.0)
	comprobar("jugando con la vidente", v.controlable)
	v.carta_clavada.connect(func(pos, _n, quien): clavadas.append([pos, quien]))

	# --- montaje ---------------------------------------------------------------------------------------------------
	var sim: SpringBoneSimulator3D = v.montaje.fisicas[0].fisica
	var n_cadenas := 0
	for f in v.montaje.fisicas:
		n_cadenas += (f.fisica as SpringBoneSimulator3D).setting_count
	comprobar("físicas: 41 cadenas en 3 simuladores, ninguna sin huesos", n_cadenas == 41 and v.montaje.fisicas.size() == 3
		and v.montaje.cadenas_sin_huesos.is_empty(), [n_cadenas, v.montaje.cadenas_sin_huesos])
	comprobar("ropa que flota: poca gravedad", sim.get_gravity(0) < 0.05 and sim.get_drag(0) < 0.2,
		[sim.get_gravity(0), sim.get_drag(0)])
	comprobar("empieza con 5 cartas y sin apuntar", v.cartas == 5 and not v.apuntando and v.municion() == "Cartas  5 / 5",
		v.municion())
	comprobar("sin carta en la mano ni bola ni vela", not _carta_mano().visible and not v.montaje.accesorios.bola.visible
		and not v.montaje.accesorios.vela.visible)
	comprobar("pies ocultos bajo las botas", not _malla("Vidente_Pie_Izq").visible and _malla("Vidente_Botas").visible)
	colocar(Vector3(-6, 0, -14), 0.0)
	await seg(1.5)
	await foto("reposo")
	await retrato_de("reposo_frente", Vector3(0.0, 1.2, 3.2))
	await retrato_de("reposo_34", Vector3(-2.2, 1.3, 2.4))
	await retrato_de("reposo_espalda", Vector3(0.6, 1.3, -3.2))

	# --- marchas y salto -------------------------------------------------------------------------------------------
	eje(JOY_AXIS_LEFT_Y, -0.5)
	await seg(1.5)
	comprobar("stick a medias: anda a 0,92 m/s", absf(v.rapidez - 0.917) < 0.06, v.rapidez)
	await grabar_lado("andar", 1.2)
	eje(JOY_AXIS_LEFT_Y, 0.0)
	await seg(0.8)
	colocar(Vector3(-6, 0, -24), 0.0)
	await seg(0.5)
	tecla(KEY_W, true)
	await seg(1.2)
	comprobar("W: trota a 2,2 m/s", absf(v.rapidez - 2.2) < 0.06, v.rapidez)
	await grabar_lado("trotar", 1.0)
	tecla(KEY_SHIFT, true)
	await seg(1.0)
	comprobar("Mayús: corre a 3,8 m/s", absf(v.rapidez - 3.8) < 0.08, v.rapidez)
	var capa := _hueso_global("Capa_05_fin")
	var quieta := _rest_global("Capa_05_fin")
	await grabar_lado("correr", 1.0)
	comprobar("corriendo, la capa vuela hacia atrás", (capa - quieta).z < -0.08 or _hueso_global("Capa_05_fin").distance_to(
		_rest_global("Capa_05_fin")) > 0.1, [capa, quieta])
	tecla(KEY_SHIFT, false)
	tecla(KEY_W, false)
	# al pararse la ropa tarda en asentarse: flota
	await seg(0.25)
	var movida := _hueso_global("Falda_03_fin").distance_to(_rest_global("Falda_03_fin"))
	await grabar_lado("parar", 1.6)
	comprobar("al pararse la falda sigue moviéndose un rato", movida > 0.02, movida)
	colocar(Vector3(-6, 0, -14), 0.0)
	await seg(0.8)
	await pulsar_tecla(KEY_SPACE)
	comprobar("Espacio: salta", v.fase != Personaje.Fase.SUELO or v.estado_anim == &"saltar", v.fase)
	await grabar_lado("salto", 1.4)
	comprobar("vuelve al suelo", v.is_on_floor())
	await seg(0.6)
	tecla(KEY_W, true)
	tecla(KEY_SHIFT, true)
	await seg(1.0)
	await pulsar_tecla(KEY_SPACE)
	await grabar_lado("salto_corriendo", 1.4)
	tecla(KEY_SHIFT, false)
	tecla(KEY_W, false)
	await seg(1.0)

	# --- lanzar cartas -------------------------------------------------------------------------------------------
	colocar(Vector3(16, 0, -11), 0.0)           # la diana 1, a 8 m delante
	await seg(0.8)
	await boton_raton(MOUSE_BUTTON_LEFT)
	await seg(0.4)
	comprobar("clic izq. sin apuntar no lanza", v.cartas == 5 and cartas_en_vuelo().is_empty())
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.12)
	comprobar("clic der.: encara la carta", v.brazos == "encarar_carta", v.brazos)
	await seg(0.6)
	var vista: Camera3D = juego.camara.vista()
	comprobar("apunta: cámara al hombro y fov cerrado", v.apuntando and v.esta_apuntando() and v.brazos == "apuntar_carta"
		and absf(vista.fov - v.fov_apuntar) < 1.5, [v.brazos, vista.fov])
	comprobar("la carta en la mano, junto a la cara", _carta_mano().visible and _carta_en_modelo().y > 1.25,
		_carta_en_modelo())
	comprobar("mira en cruz", juego.marcador._forma.visible and juego.marcador._forma.forma == &"cruz")
	await apuntar_a(d1.global_position + Vector3.UP * 1.1)
	await foto("apuntando")
	await retrato_de("apuntando_lado", Vector3(-2.4, 1.3, 0.8))
	await retrato_de("apuntando_frente", Vector3(-0.8, 1.4, 2.4))
	var vida := d1.vida
	var golpes := d1.golpes
	raton(MOUSE_BUTTON_LEFT, true)
	await seg(0.05)
	raton(MOUSE_BUTTON_LEFT, false)
	comprobar("clic izq.: lanza (quedan 4)", v.cartas == 4 and v.brazos == "lanzar_carta", [v.cartas, v.brazos])
	await seg(0.12)
	comprobar("la carta sale de la mano", cartas_en_vuelo().size() == 1, cartas_en_vuelo().size())
	await grabar("lanzar", 0.6)
	comprobar("da en la diana: 18 de daño", d1.golpes == golpes + 1 and is_equal_approx(d1.vida, vida - 18.0),
		[d1.golpes - golpes, vida, d1.vida])
	comprobar("y se queda clavada en ella", clavadas.size() == 1 and clavadas[0][1] == d1
		and get_tree().get_nodes_in_group(&"cartas_clavadas").size() == 1, clavadas)
	comprobar("vuelve a apuntar con otra carta en la mano", v.brazos == "apuntar_carta" and _carta_mano().visible, v.brazos)
	await retrato_diana("clavada", d1)

	# ráfaga: lanza más deprisa de lo que se repone (una cada 0,42 s frente a una cada 0,8 s) hasta vaciar el cargador
	var clics := 0
	while v.cartas > 0 and clics < 16:
		await boton_raton(MOUSE_BUTTON_LEFT)
		clics += 1
		await seg(0.32)
	comprobar("lanzando seguido se vacía el cargador (%d clics)" % clics, v.cartas == 0 and clics >= 6, [v.cartas, clics])
	await seg(0.25)
	comprobar("sin cartas: la mano vacía, aviso y espera en el marcador", v.cartas == 0 and not _carta_mano().visible
		and v.aviso() != "" and v.recarga() > 0.0, [v.cartas, v.aviso(), v.recarga()])
	await foto("sin_cartas")
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("sin cartas no lanza", v.brazos == "apuntar_carta" and cartas_en_vuelo().is_empty(), v.brazos)
	await seg(0.9)
	comprobar("se repone una carta en 0,8 s", v.cartas >= 1 and _carta_mano().visible, v.cartas)
	await seg(3.4)
	comprobar("y el cargador entero en 4 s", v.cartas == 5 and v.municion() == "Cartas  5 / 5", v.cartas)
	comprobar("todas las cartas dieron en la diana", d1.golpes - golpes == clavadas.size() and clavadas.size() >= 7,
		[d1.golpes - golpes, clavadas.size()])

	# moverse apuntando
	var rumbo: float = juego.camara.global_rotation.y + PI
	for caso in [["derecha", KEY_D, -80.0, false], ["atras", KEY_S, 0.0, true]]:
		tecla(caso[1], true)
		await seg(1.2)
		var desvio := rad_to_deg(angle_difference(rumbo, v.modelo.rotation.y))
		comprobar("apuntando hacia %s: anda, piernas y sentido" % caso[0], absf(v.rapidez - 0.917) < 0.06
			and absf(desvio - caso[2]) < 6.0 and v._de_espaldas == caso[3], [v.rapidez, desvio, v._de_espaldas])
		await foto("anda_apuntando_" + caso[0])
		tecla(caso[1], false)
		await seg(0.6)

	# soltar
	raton(MOUSE_BUTTON_RIGHT, false)
	await seg(0.8)
	comprobar("al soltar: deja de apuntar y guarda la carta", not v.apuntando and not _carta_mano().visible
		and vista.fov > 55.0, vista.fov)
	juego.camara.bloqueada = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# con mando, contra el suelo y la diana lejana
	reponer()
	colocar(Vector3(18, 0, 20), 0.0)            # la diana 3, a 18 m
	await seg(0.6)
	eje(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await seg(0.8)
	comprobar("LT: apunta", v.apuntando and v.brazos == "apuntar_carta", v.brazos)
	await apuntar_a(d3.global_position + Vector3.UP * 1.1)
	vida = d3.vida
	eje(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await seg(0.05)
	eje(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await seg(1.0)
	comprobar("RT: lanza y da a 18 m", is_equal_approx(d3.vida, vida - 18.0), [vida, d3.vida])
	var lanzadas := clavadas.size()
	await apuntar_a(v.global_position + v.modelo.global_basis.z * 5.0)
	eje(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await seg(0.05)
	eje(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await seg(0.8)
	comprobar("al suelo: se clava en él", clavadas.size() == lanzadas + 1 and absf(clavadas[-1][0].y) < 0.05, clavadas[-1])
	await retrato_punto("clavada_suelo", clavadas[-1][0])
	eje(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await seg(0.6)

	# --- ropa, bola y vela -----------------------------------------------------------------------------------------
	colocar(Vector3(-6, 0, -14), 0.0)
	await seg(0.8)
	Montaje.ropa(v.montaje, "Capucha", false)
	await seg(0.3)
	await retrato_de("sin_capucha", Vector3(-1.2, 1.5, 2.2))
	comprobar("sin capucha: se quita la malla", not _malla("Vidente_Capucha").visible)
	Montaje.ropa(v.montaje, "Capucha", true)
	Montaje.ropa(v.montaje, "Botas", false)
	await seg(0.2)
	comprobar("sin botas: pies descalzos", _malla("Vidente_Pie_Izq").visible and not _malla("Vidente_Botas").visible)
	await retrato_punto("descalza", v.global_position + Vector3.UP * 0.2, 1.4)
	Montaje.ropa(v.montaje, "Botas", true)
	v.accesorio("bola", true)
	v.accesorio("vela", true)
	raton(MOUSE_BUTTON_RIGHT, true)               # apuntando: la mano izquierda delante, se ve la bola
	await seg(0.9)
	var bola := v.punto_efecto("bola")
	var vela := v.punto_efecto("vela")
	comprobar("bola y vela en las manos, con sus puntos de efecto", bola != null and vela != null
		and bola.global_position.distance_to(_mano("LeftHand")) < 0.3 and vela.global_position.distance_to(_mano("RightHand")) < 0.3,
		[bola, vela])
	await retrato_de("bola_vela", Vector3(-0.6, 1.4, 2.4))
	await retrato_punto("bola_cerca", _mano("LeftHand"), 0.9)
	await retrato_punto("vela_cerca", _mano("RightHand"), 0.9)
	raton(MOUSE_BUTTON_RIGHT, false)
	await seg(0.6)
	await retrato_de("bola_vela_reposo", Vector3(-0.6, 1.4, 2.4))
	v.accesorio("bola", false)
	v.accesorio("vela", false)

	# --- golpes que recibe -----------------------------------------------------------------------------------------
	await seg(0.3)
	var donde := v.global_position
	v.recibir_golpe(45.0, Vector3(8, 4, 0))
	await seg(0.1)
	comprobar("un golpe: 45 menos en el marcador", juego.marcador._vida_texto.text == "55 / 100",
		juego.marcador._vida_texto.text)
	await grabar("golpe", 1.0)
	comprobar("y la empuja", v.global_position.distance_to(donde) > 1.0, v.global_position.distance_to(donde))
	v.recibir_golpe(60.0, Vector3(-6, 2, 0))
	comprobar("a 0: derribada", v.esta_derribado() and v.vida == 0.0)
	await grabar_lado("derribo", 3.2)
	comprobar("se levanta con la vida llena", not v.esta_derribado() and v.vida == 100.0)
	await grabar_lado("levantarse", 1.5)
	await seg(0.5)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.8)
	comprobar("y vuelve a apuntar", v.apuntando and v.brazos == "apuntar_carta", v.brazos)
	raton(MOUSE_BUTTON_RIGHT, false)
	await seg(0.4)

	# --- la bola de cristal: mirar lo que es el de delante, una vez al día -------------------------------------------
	colocar(Vector3(-6, 0, -24), 0.0)
	var lobo := (load("res://personajes/lobo/lobo.tscn") as PackedScene).instantiate() as Personaje
	juego.add_child(lobo)
	lobo.controlable = false
	lobo.recolocar(Transform3D(Basis(Vector3.UP, PI), Vector3(-6, 0, -22.2)))
	var vistos := []
	v.inspeccion.connect(func(o: Personaje) -> void: vistos.append(o))
	await seg(0.6)
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("sin bola no mira a nadie", vistos.is_empty() and not v.inspeccion_hoy)
	v.recoger(&"bola")
	comprobar("con la bola, el aviso", v.aviso().contains("bola"), v.aviso())
	await boton_raton(MOUSE_BUTTON_LEFT)
	await seg(0.4)
	comprobar("clic izq. sin apuntar: mira al lobo, que echa humo, y enseña la bola", vistos == [lobo] and lobo.has_node(^"Humo")
		and v.inspeccion_hoy and (v.montaje.accesorios["bola"] as Node3D).visible and v.objetos().contains("usada hoy"), [vistos, v.objetos()])
	await retrato_punto("bola_humo", lobo.global_position + Vector3.UP * 1.4, 0.0, v.global_position + Vector3(-2.2, 2.2, -1.0))
	await seg(1.6)
	comprobar("guarda la bola", not (v.montaje.accesorios["bola"] as Node3D).visible)
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("una vez al día", vistos.size() == 1)
	v.nuevo_dia()
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("al día siguiente, otra", vistos.size() == 2)
	lobo.recolocar(Transform3D(Basis.IDENTITY, Vector3(-6, 0, -27)))
	v.nuevo_dia()
	await seg(2.0)
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("detrás de ella no hay nadie a quien mirar", vistos.size() == 2 and not v.inspeccion_hoy)
	lobo.queue_free()

	print("FALLOS ", fallos)
	get_tree().quit()


func colocar(donde: Vector3, giro: float) -> void:
	v.recolocar(Transform3D(Basis.IDENTITY, donde))
	v.modelo.rotation.y = giro
	mirar(giro, -0.12)


func reponer() -> void:
	for d in [d1, d2, d3]:
		d.vida = d.vida_maxima
		d._actualizar()


func cartas_en_vuelo() -> Array:
	return juego.get_children().filter(func(n): return n.get_script() == Vidente.Carta and not n.esta_clavada)


# el brazo izquierdo, lejos de su reposo (en pose T, horizontal): está animada
func _brazo_bajado() -> bool:
	var sk: Skeleton3D = v.montaje.esqueleto
	var b := sk.find_bone("LeftUpperArm")
	return sk.get_bone_pose_rotation(b).angle_to(sk.get_bone_rest(b).basis.get_rotation_quaternion()) > 0.6


func _malla(nombre: String) -> MeshInstance3D:
	return v.modelo.find_child(nombre, true, false)


func _carta_mano() -> MeshInstance3D:
	return _malla("Vidente_Carta")


func _hueso_global(nombre: String) -> Vector3:
	var sk: Skeleton3D = v.montaje.esqueleto
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(nombre))).origin


# dónde estaría el hueso sin física (con la pose de reposo, en el sitio del personaje)
func _rest_global(nombre: String) -> Vector3:
	var sk: Skeleton3D = v.montaje.esqueleto
	return (sk.global_transform * sk.get_bone_global_rest(sk.find_bone(nombre))).origin


func _mano(nombre: String) -> Vector3:
	return _hueso_global(nombre)


# la carta de la mano respecto al modelo
func _carta_en_modelo() -> Vector3:
	return v.modelo.global_transform.affine_inverse() * _hueso_global("Carta")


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


## Espera "s" segundos guardando una foto cada 4 cuadros (15 por segundo).
func grabar(seccion: String, s: float) -> void:
	var n := 0
	for i in maxi(1, roundi(s * 60.0)):
		if i % 4 == 0:
			await foto("%s_%03d" % [seccion, n])
			n += 1
		await get_tree().physics_frame


## Como grabar, pero desde una cámara que la sigue de lado (para ver piernas y ropa).
func grabar_lado(seccion: String, s: float) -> void:
	var otra := Camera3D.new()
	add_child(otra)
	otra.fov = 40.0
	var antes := get_viewport().get_camera_3d()
	otra.make_current()
	var n := 0
	for i in maxi(1, roundi(s * 60.0)):
		var centro := v.global_position + Vector3.UP * 0.95
		otra.look_at_from_position(centro + Basis(Vector3.UP, v.modelo.rotation.y) * Vector3(-3.6, 0.35, 1.0), centro,
			Vector3.UP)
		if i % 4 == 0:
			await foto("%s_%03d" % [seccion, n])
			n += 1
		await get_tree().physics_frame
	antes.make_current()
	otra.queue_free()


## Foto desde otra cámara, colocada respecto al modelo (+Z delante).
func retrato_de(nombre: String, desde: Vector3) -> void:
	await retrato_punto(nombre, v.global_position + Vector3.UP * 1.0,
		0.0, v.global_position + Basis(Vector3.UP, v.modelo.rotation.y) * desde)


## Foto de cerca de un punto (desde delante de la vidente, a "lejos" m) o desde "camara".
func retrato_punto(nombre: String, punto: Vector3, lejos := 1.6, camara := Vector3.INF) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var otra := Camera3D.new()
	add_child(otra)
	otra.fov = 38.0
	if camara == Vector3.INF:
		camara = punto + Basis(Vector3.UP, v.modelo.rotation.y) * Vector3(-0.5, 0.45, 1.0).normalized() * lejos
	otra.look_at_from_position(camara, punto, Vector3.UP)
	var antes := get_viewport().get_camera_3d()
	otra.make_current()
	await get_tree().process_frame
	await foto(nombre)
	antes.make_current()
	otra.queue_free()


func retrato_diana(nombre: String, d: Diana) -> void:
	var p := d.global_position + Vector3.UP * 1.1
	await retrato_punto(nombre, p, 0.0, p + (v.global_position - d.global_position).normalized() * 2.2 + Vector3(0.8, 0.3, 0))
