# Prueba de Papá Noel en la escena de juego, con ratón, teclado y mando: montaje (físicas, skins, piel bajo la ropa),
# marchas y salto, el combo de tres puñetazos (daño, encadenar, no encadenar, en marcha), cubrirse (daño que pasa, de
# espaldas, andar de lado), el parry (a tiempo, tarde, machacando el botón, de lejos), el derribo y beberse pociones. Guarda fotos y
# secuencias (<carpeta>/<seccion>_NNN.png, para GIFs) y dice qué falla.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_papanoel.tscn -- <carpeta de fotos>
extends "res://pruebas/automaticas/prueba_apuntar.gd"

const Montaje = preload("res://personajes/papanoel/montaje.gd")

var v: PapaNoel
var d1: Diana
var d2: Diana
var sparring: DianaQuePega
var dados := []                     # [cual, alcanzados]
var parados := 0
var parrys := []
var sujetos := {}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_papanoel"
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.0)
	d1 = juego.get_node("Dianas/Diana1")
	d2 = juego.get_node("Dianas/Diana2")
	sparring = juego.get_node("Dianas/Sparring")
	for i in 4:
		await boton(JOY_BUTTON_DPAD_DOWN)
	v = juego.personaje as PapaNoel
	if v == null:
		comprobar("en el menú, Papá Noel", false, juego.personaje)
		print("FALLOS ", fallos)
		get_tree().quit()
		return
	await seg(0.2)
	comprobar("en el menú está en reposo, no en pose T", _brazo_bajado())
	comprobar("de entrada, sin camisa", v.skin == &"base" and _malla("Tirantes").visible and not _malla("Chaqueta").visible, v.skin)
	await foto("menu")
	await boton(JOY_BUTTON_DPAD_RIGHT)
	await seg(0.3)
	comprobar("en el menú, la chaqueta", v.skin == &"chaqueta" and _malla("Chaqueta").visible and not _malla("Tirantes").visible, v.skin)
	await foto("menu_chaqueta")
	await boton(JOY_BUTTON_DPAD_LEFT)
	await boton(JOY_BUTTON_A)
	await seg(1.0)
	comprobar("jugando con Papá Noel", v.controlable and v.skin == &"base")
	v.punetazo.connect(func(cual, _p, a): dados.append([cual, a]))
	v.golpe_parado.connect(func(_p, _a): parados += 1)
	v.parry_hecho.connect(func(_p, a): parrys.append(a))

	# --- montaje ---------------------------------------------------------------------------------------------------
	var n_cadenas := {}
	for g in v.montaje.fisicas:
		n_cadenas[g] = (v.montaje.fisicas[g].fisica as SpringBoneSimulator3D).setting_count
	comprobar("físicas: faldón (12), barba (5) y gorro (1)", n_cadenas == {"faldon": 12, "barba": 5, "gorro": 1}
		and v.montaje.cadenas_sin_huesos.is_empty(), [n_cadenas, v.montaje.cadenas_sin_huesos])
	comprobar("pies ocultos bajo las botas", not _malla("Pie_Izq").visible and _malla("Bota_Izq").visible)
	colocar(Vector3(-6, 0, -14), 0.0)
	for h in ["Barba_C_fin", "Gorro_fin", "Faldon_05_fin", "Head", "Hips", "LeftHand", "RightHand"]:
		_pintado(h)
	await seg(1.5)
	var reposo := {}
	for h in ["Barba_C_fin", "Gorro_fin", "Faldon_05_fin"]:
		reposo[h] = _respecto_al_padre(h)
		comprobar("en reposo %s está en su sitio" % h, reposo[h].distance_to(_respecto_al_padre(h, true)) < 0.06,
			reposo[h].distance_to(_respecto_al_padre(h, true)))
	for s: StringName in [&"base", &"chaqueta"]:
		v.skin = s
		await seg(0.6)
		await foto("reposo_" + s)
		await retrato_de("reposo_%s_frente" % s, Vector3(0.0, 1.3, 3.4))
		await retrato_de("reposo_%s_34" % s, Vector3(-2.3, 1.4, 2.5))
		await retrato_de("reposo_%s_espalda" % s, Vector3(0.9, 1.4, -3.3))
		await retrato_punto("cara_" + s, v.global_position + Vector3.UP * 1.8, 1.1)

	# --- marchas y salto -------------------------------------------------------------------------------------------
	eje(JOY_AXIS_LEFT_Y, -0.5)
	await seg(1.5)
	comprobar("stick a medias: anda a 0,98 m/s", absf(v.rapidez - 0.983) < 0.06, v.rapidez)
	await grabar_lado("andar", 1.2)
	eje(JOY_AXIS_LEFT_Y, 0.0)
	await seg(0.8)
	v.skin = &"base"
	colocar(Vector3(-6, 0, -24), 0.0)
	await seg(0.5)
	tecla(KEY_W, true)
	await seg(1.2)
	comprobar("W: trota a 2,3 m/s", absf(v.rapidez - 2.3) < 0.06, v.rapidez)
	await grabar_lado("trotar", 0.8)
	tecla(KEY_SHIFT, true)
	await seg(1.0)
	comprobar("Mayús: corre a 3,9 m/s", absf(v.rapidez - 3.9) < 0.08, v.rapidez)
	await grabar_lado("correr", 0.8)
	comprobar("corriendo, la punta del gorro se mueve", _respecto_al_padre("Gorro_fin").distance_to(reposo.Gorro_fin) > 0.03,
		_respecto_al_padre("Gorro_fin").distance_to(reposo.Gorro_fin))
	tecla(KEY_SHIFT, false)
	tecla(KEY_W, false)
	await grabar_lado("parar", 1.0)
	colocar(Vector3(-6, 0, -14), 0.0)
	await seg(0.8)
	await pulsar_tecla(KEY_SPACE)
	comprobar("Espacio: salta", v.fase != Personaje.Fase.SUELO or v.estado_anim == &"saltar", v.fase)
	await grabar_lado("salto", 1.5)
	comprobar("vuelve al suelo", v.is_on_floor())
	await seg(0.6)

	# --- combo -----------------------------------------------------------------------------------------------------
	colocar(d1.global_position + Vector3(0, 0, -1.35), 0.0)
	await seg(0.8)
	var vida := d1.vida
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("clic: directo de izquierda", v.pelea == "golpe_1" and v.golpe_n == 1, v.pelea)
	await seg(0.12)
	comprobar("le da: 14 de daño", is_equal_approx(d1.vida, vida - 14.0), [vida, d1.vida])
	await foto("golpe_1_camara")
	await seg(1.2)
	comprobar("sin encadenar vuelve al reposo", v.pelea == "" and v.golpe_n == 0 and dados.size() == 1, [v.pelea, dados])
	reponer()
	colocar(d1.global_position + Vector3(0, 0, -1.35), 0.0)
	await seg(0.8)
	dados.clear()
	var antes := d1.global_position
	machacar(MOUSE_BUTTON_LEFT, 0.95)
	await grabar_lado("combo", 1.9, d1)
	comprobar("pulsando seguido: izquierda, derecha, izquierda", dados.slice(0, 3).map(func(d): return d[0]) == [1, 2, 3], dados)
	comprobar("los tres dan: 56 de daño", is_equal_approx(d1.vida, 100.0 - 56.0), d1.vida)
	comprobar("el gancho lo manda lejos", antes.distance_to(d1.global_position) > 1.0, antes.distance_to(d1.global_position))
	reponer()

	# retratos en el impacto (sin nadie delante)
	colocar(Vector3(-6, 0, -14), 0.0)
	v.skin = &"base"
	await seg(0.8)
	await golpes_de_cerca("base")
	v.skin = &"chaqueta"
	await golpes_de_cerca("chaqueta")
	v.skin = &"base"

	# en marcha: de cintura para arriba, y el puño va al frente
	colocar(Vector3(-6, 0, -24), 0.0)
	await seg(0.4)
	tecla(KEY_W, true)
	await seg(1.0)
	await boton_raton(MOUSE_BUTTON_LEFT)
	machacar(MOUSE_BUTTON_LEFT, 0.8)
	comprobar("pega sin dejar de trotar", v.pelea == "golpe_1" and absf(v.rapidez - 2.3) < 0.1, [v.pelea, v.rapidez])
	var desvios := []
	for k in 45:
		await get_tree().physics_frame
		for i in 3:
			if v.pelea == PapaNoel.GOLPES[i] and absf(v._t - PapaNoel.IMPACTO[v.pelea] - 0.03) < 0.009 and i < 2:
				var puno := v.modelo.global_transform.affine_inverse() * _hueso("LeftHand" if i == 0 else "RightHand")
				desvios.append([i + 1, puno])
				await retrato_de("marcha_golpe_%d" % (i + 1), Vector3(-2.6, 1.4, 2.0))
	var al_frente := desvios.all(func(d): return d[1].z > 0.6 and absf(d[1].x) < 0.3)
	comprobar("y el puño llega delante, no de lado", desvios.size() >= 2 and al_frente, desvios)
	tecla(KEY_W, false)
	await seg(1.2)

	# --- guardia ---------------------------------------------------------------------------------------------------
	colocar(Vector3(-6, 0, -14), 0.0)
	await seg(0.6)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.6)
	comprobar("clic der. mantenido: cubierto", v.esta_cubierto() and v.pelea == "guardia", v.pelea)
	var cabeza := _hueso("Head")
	comprobar("los puños, a la altura de la cara", absf(_hueso("LeftHand").y - cabeza.y) < 0.2 and absf(_hueso("RightHand").y - cabeza.y) < 0.2,
		[_hueso("LeftHand").y, _hueso("RightHand").y, cabeza.y])
	await foto("guardia_camara")
	for s: StringName in [&"base", &"chaqueta"]:
		v.skin = s
		await seg(0.3)
		await retrato_de("guardia_%s_frente" % s, Vector3(0.3, 1.5, 3.0))
		await retrato_de("guardia_%s_34" % s, Vector3(-2.3, 1.5, 2.2))
	v.skin = &"base"
	v.recibir_golpe(45.0, Vector3(0, 4.5, -9))          # un zarpazo del lobo, de frente
	await grabar_lado("encaja", 0.6)
	comprobar("de frente pasa la quinta parte (9) y sigue en pie y cubierto", is_equal_approx(v.vida, 91.0) and parados == 1
		and v.is_on_floor() and v.esta_cubierto(), [v.vida, parados])
	v.recibir_golpe(45.0, Vector3(0, 0, 4))
	await seg(0.1)
	comprobar("por la espalda entra entero", is_equal_approx(v.vida, 46.0), v.vida)
	v.vida = 100.0
	await seg(0.6)
	var rumbo: float = juego.camara.global_rotation.y + PI
	for caso in [["derecha", KEY_D, -80.0, false], ["atras", KEY_S, 0.0, true], ["adelante", KEY_W, 0.0, false]]:
		tecla(caso[1], true)
		await seg(1.2)
		var desvio := rad_to_deg(angle_difference(rumbo, v.modelo.rotation.y))
		comprobar("cubierto hacia %s: anda, piernas y sentido" % caso[0], absf(v.rapidez - 0.983) < 0.06
			and absf(desvio - caso[2]) < 6.0 and v._de_espaldas == caso[3], [v.rapidez, desvio, v._de_espaldas])
		var fijo := Basis(Vector3.UP, rumbo - v.modelo.rotation.y) * Vector3(0.9, 1.5, 3.4)
		await retrato_de("guardia_anda_" + caso[0], fijo)
		tecla(caso[1], false)
		await seg(0.6)
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("desde la guardia también pega", v.pelea == "golpe_1", v.pelea)
	await seg(0.9)
	comprobar("y vuelve a cubrirse", v.esta_cubierto(), v.pelea)
	raton(MOUSE_BUTTON_RIGHT, false)
	await seg(0.7)
	comprobar("al soltar, reposo", v.pelea == "" and not v.esta_cubierto(), v.pelea)

	# --- parry -----------------------------------------------------------------------------------------------------
	var lobo: Lobo = (load("res://personajes/lobo/lobo.tscn") as PackedScene).instantiate()
	lobo.controlable = false
	juego.add_child(lobo)
	lobo.recolocar(Transform3D(Basis.IDENTITY, v.global_position + Vector3(0, 0, 2.0)))
	lobo.modelo.rotation.y = PI
	await seg(0.6)
	lobo._pedir_accion(&"zarpazo_der")
	await seg(Lobo.ZARPAZO_GOLPE_S - 0.10)
	raton(MOUSE_BUTTON_RIGHT, true)
	var desde := lobo.global_position
	await grabar_lado("parry", 0.5, lobo)
	comprobar("cubrirse justo antes del zarpazo: parry, sin daño", parrys == [lobo] and v.vida == 100.0, [parrys, v.vida])
	comprobar("el lobo sale empujado y aturdido", lobo.esta_aturdido() and lobo.global_position.distance_to(desde) > 0.2,
		[lobo.esta_aturdido(), lobo.global_position.distance_to(desde)])
	await seg(1.0)
	comprobar("y se le pasa", not lobo.esta_aturdido())
	lobo.recolocar(Transform3D(Basis.IDENTITY, v.global_position + Vector3(0, 0, 2.0)))
	lobo._pedir_accion(&"zarpazo_izq")
	await seg(0.8)
	comprobar("cubierto desde antes: lo encaja, no es parry", parrys.size() == 1 and is_equal_approx(v.vida, 91.0), [parrys, v.vida])
	raton(MOUSE_BUTTON_RIGHT, false)
	await seg(0.3)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.1)
	raton(MOUSE_BUTTON_RIGHT, false)
	await seg(0.1)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.08)
	v.recibir_golpe(10.0, Vector3(0, 0, -4), lobo)
	comprobar("machacando el botón no hay parry", parrys.size() == 1 and is_equal_approx(v.vida, 89.0), [parrys, v.vida])
	raton(MOUSE_BUTTON_RIGHT, false)
	lobo.queue_free()
	await seg(0.8)

	# la azada del elfo (15 de daño y aturde) también se para
	v.vida = 100.0
	var elfo: Elfo = (load("res://personajes/elfo/elfo.tscn") as PackedScene).instantiate()
	elfo.controlable = false
	juego.add_child(elfo)
	elfo.recolocar(Transform3D(Basis.IDENTITY, v.global_position + Vector3(0, 0, 1.4)))
	elfo.modelo.rotation.y = PI
	elfo.azada = (load("res://objetos/azada/azada.tscn") as PackedScene).instantiate()
	juego.add_child(elfo.azada)
	elfo.azada.ocupar()
	await seg(0.4)
	elfo._dar()
	comprobar("sin cubrirse, la azada lo aturde y le quita 15", v.esta_aturdido() and is_equal_approx(v.vida, 100.0 - elfo.danio_azada), v.vida)
	await seg(elfo.aturdimiento + 0.2)
	v.vida = 100.0
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.5)
	parados = 0
	elfo._dar()
	comprobar("cubierto, para el azadazo: no lo aturde y solo pasa el 20 % del daño", not v.esta_aturdido() and v.esta_cubierto() and parados == 1
		and is_equal_approx(v.vida, 100.0 - elfo.danio_azada * v.guardia_danio),
		[v.esta_aturdido(), parados, v.vida])
	raton(MOUSE_BUTTON_RIGHT, false)
	await seg(0.8)
	elfo.global_position = v.global_position + Vector3(0, 0, 1.4)
	elfo.modelo.rotation.y = PI
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.08)
	elfo._dar()
	comprobar("a tiempo, parry al azadazo: el aturdido es el elfo", parrys.size() == 2 and elfo.esta_aturdido() and not v.esta_aturdido(),
		[parrys.size(), elfo.esta_aturdido(), v.esta_aturdido()])
	raton(MOUSE_BUTTON_RIGHT, false)
	parrys.clear()
	parrys.append(null)
	elfo.soltar_azada()
	elfo.queue_free()
	await seg(0.8)

	# el muñeco que pega, con mando
	v.vida = 100.0
	colocar(sparring.global_position + Vector3(0, 0, -1.6), 0.0)
	for i in 400:
		await get_tree().physics_frame
		if sparring._aviso_t > sparring.aviso_s - 0.12:
			break
	await foto("sparring_avisa")
	eje(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await seg(0.25)
	comprobar("LT a tiempo contra el sparring: parry", parrys.size() == 2 and sparring.esta_aturdido() and v.vida == 100.0, [parrys, v.vida])
	await foto("parry_camara")
	eje(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await seg(0.5)
	eje(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await seg(0.05)
	eje(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	comprobar("RT: puñetazo", v.pelea == "golpe_1", v.pelea)
	await seg(1.0)

	# --- derribo ---------------------------------------------------------------------------------------------------
	colocar(Vector3(-6, 0, -14), 0.0)
	v.vida = 100.0
	await seg(0.8)
	var donde := v.global_position
	v.recibir_golpe(45.0, Vector3(8, 4, 0))
	await seg(0.9)
	comprobar("sin cubrirse: 45 menos y lo empuja", v.vida == 55.0 and v.global_position.distance_to(donde) > 0.5,
		[v.vida, v.global_position.distance_to(donde)])
	v.recibir_golpe(60.0, Vector3(0, 0, -4))
	comprobar("a 0: derribado", v.esta_derribado() and v.vida == 0.0)
	await grabar_lado("derribo", 3.1)
	comprobar("se levanta con la vida llena", not v.esta_derribado() and v.vida == 100.0)
	await grabar_lado("levantarse", 1.5)
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("y vuelve a pegar", v.pelea == "golpe_1", v.pelea)
	await seg(0.5)

	# pociones de vitalidad: las recoge como la bruja y se las bebe con R
	await seg(1.2)
	v.vida = 40.0
	comprobar("recoge pociones de vitalidad", v.recoger(&"vitalidad") and v.bebedor.cuantas == 1, v.bebedor.cuantas)
	await pulsar_tecla(KEY_R)
	comprobar("R: bebe", v.bebedor.bebiendo() and v.pelea == "")
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("bebiendo no pega", v.pelea == "", v.pelea)
	await seg(0.4)
	comprobar("con la botella en la mano", v.bebedor.botella.visible)
	var cara := v.global_position + Vector3.UP * 1.95
	await retrato_punto("bebe", cara, 0.0, v.global_position + Basis(Vector3.UP, v.modelo.rotation.y) * Vector3(-0.9, 2.2, 1.5))
	await seg(0.3)
	await retrato_punto("bebe_empina", cara, 0.0, v.global_position + Basis(Vector3.UP, v.modelo.rotation.y) * Vector3(-1.5, 2.0, 0.4))
	await seg(0.3)
	comprobar("se cura 50 y la gasta", is_equal_approx(v.vida, 90.0) and v.bebedor.cuantas == 0, [v.vida, v.bebedor.cuantas])
	await seg(0.8)
	comprobar("acaba y suelta la botella", not v.bebedor.bebiendo() and not v.bebedor.botella.visible)
	v.recoger(&"vitalidad")
	await pulsar_tecla(KEY_R)
	await seg(0.3)
	v.recibir_golpe(5.0, Vector3.ZERO, null, 0.6)
	await seg(1.0)
	comprobar("aturdido a medias, no se la gasta", not v.bebedor.bebiendo() and v.bebedor.cuantas == 1 and v.vida == 85.0,
		[v.bebedor.cuantas, v.vida])
	v.bebedor.cuantas = 0
	comprobar("recoge la vela (una)", v.recoger(&"vela") and v.tiene_vela() and not v.puede_recoger(&"vela")
		and v.objetos() == "Vela" and not v.puede_recoger(&"bola"), v.objetos())

	# skins jugando y prendas sueltas
	await boton(JOY_BUTTON_DPAD_RIGHT)
	comprobar("cruceta: cambia de skin", v.skin == &"chaqueta", v.skin)
	Montaje.ropa(v.montaje, "Gorro", false)
	Montaje.ropa(v.montaje, "Botas", false)
	await seg(0.2)
	comprobar("sin gorro ni botas: se ven los pies", _malla("Pie_Izq").visible and not _malla("Gorro").visible)
	await retrato_de("sin_gorro_ni_botas", Vector3(-1.6, 1.4, 2.8))

	print("FALLOS ", fallos)
	get_tree().quit()


func colocar(donde: Vector3, giro: float) -> void:
	v.recolocar(Transform3D(Basis.IDENTITY, donde))
	v.modelo.rotation.y = giro
	mirar(giro, -0.12)


func reponer() -> void:
	for d in [d1, d2]:
		d.vida = d.vida_maxima
		d._actualizar()
	d1.global_position = Vector3(16, 0, -3)
	d1.velocity = Vector3.ZERO


# pulsa el botón muchas veces durante "s" segundos, a la vez que sigue lo demás
func machacar(i: int, s: float) -> void:
	for k in int(s / 0.13):
		await boton_raton(i)


# los tres golpes en el momento del impacto, desde dos sitios
func golpes_de_cerca(cual: String) -> void:
	for n in 3:
		await seg(1.2)
		v.golpe_n = 0
		v._cuerpo_entero = true
		v._golpeado_ya = true
		v._poner_pelea(PapaNoel.GOLPES[n])
		await seg(PapaNoel.IMPACTO[PapaNoel.GOLPES[n]] + 0.02)
		await retrato_de("golpe_%d_%s" % [n + 1, cual], Vector3(-2.6, 1.5, 2.0))
		await retrato_de("golpe_%d_%s_frente" % [n + 1, cual], Vector3(0.5, 1.6, 3.4))


func _malla(nombre: String) -> MeshInstance3D:
	return v.modelo.find_child("PapaNoel_" + nombre, true, false)


func _hueso(nombre: String) -> Vector3:
	return _pintado(nombre).origin


# el hueso como se ve, con la física y el tronco (get_bone_global_pose da la pose de la animación, sin ellos)
func _pintado(nombre: String) -> Transform3D:
	if not sujetos.has(nombre):
		var s := BoneAttachment3D.new()
		s.bone_name = nombre
		v.montaje.esqueleto.add_child(s)
		sujetos[nombre] = s
	return (sujetos[nombre] as BoneAttachment3D).global_transform


# el hueso visto desde donde nace su cadena (Head o Hips), como se ve o (quieto) como lo trae el modelo
func _respecto_al_padre(nombre: String, quieto := false) -> Vector3:
	var sk: Skeleton3D = v.montaje.esqueleto
	var b := sk.find_bone(nombre)
	var padre := b
	while not sk.get_bone_name(padre) in ["Head", "Hips"]:
		padre = sk.get_bone_parent(padre)
	if quieto:
		return (sk.get_bone_global_rest(padre).affine_inverse() * sk.get_bone_global_rest(b)).origin
	return (_pintado(sk.get_bone_name(padre)).affine_inverse() * _pintado(nombre)).origin


# el brazo izquierdo, lejos de su reposo (en pose T, horizontal): está animado
func _brazo_bajado() -> bool:
	var sk: Skeleton3D = v.montaje.esqueleto
	var b := sk.find_bone("LeftUpperArm")
	return sk.get_bone_pose_rotation(b).angle_to(sk.get_bone_rest(b).basis.get_rotation_quaternion()) > 0.6


## Espera "s" segundos guardando una foto cada 4 cuadros (15 por segundo) desde una cámara que lo sigue de lado (o que
## encuadra también a "otro").
func grabar_lado(seccion: String, s: float, otro: Node3D = null) -> void:
	var otra := Camera3D.new()
	add_child(otra)
	otra.fov = 40.0
	var antes := get_viewport().get_camera_3d()
	otra.make_current()
	var n := 0
	var giro := v.modelo.rotation.y
	for i in maxi(1, roundi(s * 60.0)):
		var centro := v.global_position + Vector3.UP * 1.05
		if otro:
			centro = centro.lerp(otro.global_position + Vector3.UP * 1.05, 0.5)
		otra.look_at_from_position(centro + Basis(Vector3.UP, giro) * Vector3(-4.0, 0.45, 1.2 if otro == null else 0.2), centro, Vector3.UP)
		if i % 4 == 0:
			await foto("%s_%03d" % [seccion, n])
			n += 1
		await get_tree().physics_frame
	antes.make_current()
	otra.queue_free()


## Foto desde otra cámara, colocada respecto al modelo (+Z delante).
func retrato_de(nombre: String, desde: Vector3) -> void:
	await retrato_punto(nombre, v.global_position + Vector3.UP * 1.05, 0.0,
		v.global_position + Basis(Vector3.UP, v.modelo.rotation.y) * desde)


## Foto de cerca de un punto (desde delante, a "lejos" m) o desde "camara".
func retrato_punto(nombre: String, punto: Vector3, lejos := 1.6, camara := Vector3.INF) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var otra := Camera3D.new()
	add_child(otra)
	otra.fov = 38.0
	if camara == Vector3.INF:
		camara = punto + Basis(Vector3.UP, v.modelo.rotation.y) * Vector3(-0.5, 0.15, 1.0).normalized() * lejos
	otra.look_at_from_position(camara, punto, Vector3.UP)
	var antes := get_viewport().get_camera_3d()
	otra.make_current()
	await get_tree().process_frame
	await foto(nombre)
	antes.make_current()
	otra.queue_free()
