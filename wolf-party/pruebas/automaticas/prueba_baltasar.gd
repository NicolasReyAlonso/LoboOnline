# Prueba de Baltasar en la escena de juego, con ratón, teclado y mando: montaje (físicas, bastón, corona), marchas y salto,
# los bastonazos (sin daño, aparta y aturde, encadenar los tres, en marcha; el remate: 10 de vida, 3 s en el suelo y 5 s de
# recarga; con uno parado o fallado no hay remate), apuntar el escudo (señalar, ponérselo a un aliado
# o a sí mismo, maná), lo que para el escudo (daño, aturdir, empujón, romperse, caducar), beber pociones (maná) y el
# derribo. Guarda fotos y secuencias
# (<carpeta>/<seccion>_NNN.png, para GIFs) y dice qué falla.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_baltasar.tscn -- <carpeta de fotos>
extends "res://pruebas/automaticas/prueba_apuntar.gd"

const SITIO := Vector3(-6, 0, -14)

var v: Baltasar
var d1: Diana
var d2: Diana
var dados := []                     # [cual, alcanzados]
var puestos := []
var acabados := []
var sujetos := {}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_baltasar"
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.0)
	d1 = juego.get_node("Dianas/Diana1")
	d2 = juego.get_node("Dianas/Diana2")
	for i in 6:
		await boton(JOY_BUTTON_DPAD_DOWN)
	v = juego.personaje as Baltasar
	if v == null:
		comprobar("en el menú, Baltasar", false, juego.personaje)
		print("FALLOS ", fallos)
		get_tree().quit()
		return
	await seg(0.4)
	comprobar("de entrada, con corona", v.skin == &"base" and _malla("Corona").visible and _malla("Velo").visible and not _malla("Pelo").visible, v.skin)
	await foto("menu")
	await boton(JOY_BUTTON_DPAD_RIGHT)
	await seg(0.3)
	comprobar("en el menú, sin corona", v.skin == &"sin_corona" and not _malla("Corona").visible and not _malla("Velo").visible and _malla("Pelo").visible, v.skin)
	await foto("menu_sin_corona")
	await boton(JOY_BUTTON_DPAD_LEFT)
	await boton(JOY_BUTTON_A)
	await seg(1.0)
	comprobar("jugando con Baltasar", v.controlable and v.skin == &"base")
	await pulsar_tecla(KEY_F1)
	v.bastonazo_dado.connect(func(cual, _p, a): dados.append([cual, a]))
	v.escudo_puesto.connect(func(e: Escudo) -> void:
		puestos.append(e.quien)
		e.acabado.connect(func(roto): acabados.append(roto)))

	# --- montaje ---------------------------------------------------------------------------------------------------
	var n_cadenas := {}
	for g in v.montaje.fisicas:
		n_cadenas[g] = (v.montaje.fisicas[g] as SpringBoneSimulator3D).setting_count
	comprobar("físicas: falda (12) y capa (9)", n_cadenas == {"falda": 12, "capa": 9} and v.montaje.cadenas_sin_huesos.is_empty(),
		[n_cadenas, v.montaje.cadenas_sin_huesos])
	colocar(SITIO, 0.0)
	for h in ["Falda_00_fin", "Capa_4_fin", "Capa_1_fin", "Capa_4", "Falda_00", "Baston", "RightHand", "LeftHand"]:
		_pintado(h)
	await seg(1.5)
	for c in [["Falda_00_fin", "Falda_00"], ["Capa_4_fin", "Capa_4"]]:
		var d := _desvio(c[0], c[1])
		comprobar("en reposo %s está en su sitio" % c[0], d < 0.07, d)
	comprobar("la punta del bastón, en el suelo", absf(_punta().y - v.global_position.y) < 0.02, _punta())
	for s: StringName in [&"base", &"sin_corona"]:
		v.skin = s
		await seg(0.3)
		await retrato_de("reposo_%s_frente" % s, Vector3(0.0, 1.3, 3.4))
		await retrato_de("reposo_%s_34" % s, Vector3(-2.3, 1.4, 2.5))
		await retrato_de("reposo_%s_espalda" % s, Vector3(0.9, 1.4, -3.3))
		await retrato_punto("cara_" + s, v.global_position + Vector3.UP * 1.62, 1.1)
	v.skin = &"base"

	# --- marchas y salto -------------------------------------------------------------------------------------------
	eje(JOY_AXIS_LEFT_Y, -0.5)
	await seg(1.5)
	comprobar("stick a medias: anda a 1 m/s", absf(v.rapidez - 0.997) < 0.06, v.rapidez)
	await grabar_lado("andar", 1.2)
	eje(JOY_AXIS_LEFT_Y, 0.0)
	await seg(0.8)
	colocar(Vector3(-6, 0, -24), 0.0)
	await seg(0.5)
	tecla(KEY_W, true)
	await seg(1.2)
	comprobar("W: trota a 2,3 m/s", absf(v.rapidez - 2.3) < 0.06, v.rapidez)
	await grabar_lado("trotar", 0.8)
	tecla(KEY_SHIFT, true)
	await seg(1.0)
	comprobar("Mayús: corre a 4 m/s", absf(v.rapidez - 4.0) < 0.08, v.rapidez)
	await grabar_lado("correr", 0.8)
	comprobar("corriendo, la capa vuela", _desvio("Capa_4_fin", "Capa_4") > 0.03, _desvio("Capa_4_fin", "Capa_4"))
	tecla(KEY_SHIFT, false)
	tecla(KEY_W, false)
	await grabar_lado("parar", 1.0)
	colocar(SITIO, 0.0)
	await seg(0.8)
	await pulsar_tecla(KEY_SPACE)
	comprobar("Espacio: salta", v.fase != Personaje.Fase.SUELO or v.estado_anim == &"saltar", v.fase)
	await grabar_lado("salto", 1.5)
	comprobar("vuelve al suelo", v.is_on_floor())
	await seg(0.6)

	# --- bastonazos ------------------------------------------------------------------------------------------------
	reponer()
	colocar(d1.global_position + Vector3(0.3, 0, -1.7), 0.0)
	await seg(0.8)
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("clic: bastonazo", v.accion == "bastonazo", v.accion)
	await seg(0.25)
	comprobar("aún no ha llegado", is_equal_approx(d1.vida, 100.0), d1.vida)
	await seg(0.2)
	comprobar("le da, pero no hace daño", is_equal_approx(d1.vida, 100.0) and dados.size() == 1 and dados[0][1].has(d1), [d1.vida, dados])
	await foto("bastonazo_camara")
	await seg(1.2)
	comprobar("sin encadenar vuelve al reposo", v.accion == "" and dados.size() == 1, [v.accion, dados])
	reponer()
	d2.global_position = d1.global_position + Vector3(1.2, 0, 0.2)
	colocar(d1.global_position + Vector3(0.5, 0, -1.6), 0.0)
	await seg(0.8)
	dados.clear()
	var antes := d1.global_position
	machacar(MOUSE_BUTTON_LEFT, 1.0)
	await grabar_lado("combo", 2.4, d1)
	comprobar("pulsando seguido: ida, vuelta y remate", dados.map(func(d): return d[0]) == [1, 2, 3], dados)
	comprobar("los tres dan a los dos", dados.all(func(d): return d[1].size() == 2), dados)
	comprobar("el tercero les quita 10", is_equal_approx(d1.vida, 90.0) and is_equal_approx(d2.vida, 90.0), [d1.vida, d2.vida])
	comprobar("los aparta", antes.distance_to(d1.global_position) > 1.0, antes.distance_to(d1.global_position))
	reponer()
	colocar(SITIO, 0.0)
	for g: String in Baltasar.IMPACTO:
		await seg(1.2)
		v._pegar(true, Baltasar.GOLPES.find(g) + 1)
		await seg(Baltasar.IMPACTO[g])
		await retrato_de(g + "_34", Vector3(-2.6, 1.5, 2.0))
		await retrato_de(g + "_frente", Vector3(0.5, 1.6, 3.6))
	await seg(1.2)
	colocar(Vector3(-6, 0, -24), 0.0)
	await seg(0.4)
	tecla(KEY_W, true)
	await seg(1.0)
	await boton_raton(MOUSE_BUTTON_LEFT)
	await seg(0.1)
	comprobar("pega sin dejar de trotar", v.accion == "bastonazo" and absf(v.rapidez - 2.3) < 0.1, [v.accion, v.rapidez])
	await grabar_lado("marcha_golpe", 1.0)
	tecla(KEY_W, false)
	await seg(1.0)

	# --- escudo ----------------------------------------------------------------------------------------------------
	var lobo: Lobo = (load("res://personajes/lobo/lobo.tscn") as PackedScene).instantiate()
	lobo.ficha = load("res://personajes/lobo/ficha.tres")
	lobo.controlable = false
	juego.add_child(lobo)
	lobo.recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3(0, 0, 8)))
	colocar(SITIO, 0.0)
	await seg(0.6)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.8)
	comprobar("clic der. mantenido: apunta", v.apuntando and v.esta_apuntando() and v.accion == "apuntar_escudo", v.accion)
	mirar_a(lobo)
	await seg(0.4)
	comprobar("con el lobo en la mira, lo señala", v.senalado == lobo and v._marca.visible, v.senalado)
	comprobar("y lo dice", v.aviso() == "Escudo para Lobo", v.aviso())
	comprobar("la palma, delante y en alto", _en_modelo("LeftHand").z > 0.3 and _en_modelo("LeftHand").y > 1.2, _en_modelo("LeftHand"))
	await foto("apunta_al_lobo")
	await retrato_de("apuntar_34", Vector3(-2.3, 1.5, 2.2))
	await retrato_de("apuntar_frente", Vector3(0.5, 1.5, 3.2))
	mirar(0.8, -0.1)
	await seg(0.4)
	comprobar("mirando a otro lado, a nadie", v.senalado == null, v.senalado)
	mirar_a(lobo)
	await seg(0.4)
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("clic izq.: lo lanza", v.accion == "lanzar_escudo", v.accion)
	for i in 6:
		await foto("lanza_%d" % i)
		await seg(0.11)
	comprobar("el lobo tiene el escudo", puestos == [lobo] and lobo.escudo != null and v.escudo == null, puestos)
	await seg(0.4)
	await foto("lobo_con_escudo")
	comprobar("dárselo a otro gasta 40 de maná", is_equal_approx(v.mana, 60.0) and v.municion().begins_with("Maná  60"), v.municion())
	await seg(1.2)
	v.mana = 25.0
	mirar_a(lobo)
	await seg(0.3)
	comprobar("sin maná bastante, avisa", v.aviso().contains("maná"), v.aviso())
	await boton_raton(MOUSE_BUTTON_LEFT)
	await seg(0.5)
	comprobar("y el clic no hace nada", puestos.size() == 1 and v.accion == "apuntar_escudo" and v.mana == 25.0, [v.accion, v.mana])
	v.mana = 100.0
	var rumbo: float = juego.camara.global_rotation.y + PI
	for caso in [["derecha", KEY_D, -80.0, false], ["atras", KEY_S, 0.0, true], ["adelante", KEY_W, 0.0, false]]:
		tecla(caso[1], true)
		await seg(1.2)
		var desvio := rad_to_deg(angle_difference(rumbo, v.modelo.rotation.y))
		comprobar("apuntando hacia %s: anda, piernas y sentido" % caso[0], absf(v.rapidez - 0.997) < 0.06
			and absf(desvio - caso[2]) < 6.0 and v._de_espaldas == caso[3], [v.rapidez, desvio, v._de_espaldas])
		await retrato_de("apunta_anda_" + caso[0], Basis(Vector3.UP, rumbo - v.modelo.rotation.y) * Vector3(0.9, 1.5, 3.4))
		tecla(caso[1], false)
		await seg(0.4)
	raton(MOUSE_BUTTON_RIGHT, false)
	await seg(0.5)
	comprobar("al soltar, deja de apuntar", not v.apuntando and v.accion == "", v.accion)
	comprobar("a los 6 s se le pasa", lobo.escudo == null and acabados == [false], [lobo.escudo, acabados])

	# lo que para
	v._espera = 0.0
	lobo.recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3(12, 0, 0)))
	colocar(SITIO, 0.0)
	mirar(2.5, -0.1)
	await seg(0.4)
	eje(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await seg(0.6)
	comprobar("LT, sin nadie en la mira: para él", v.senalado == null and v.aviso().begins_with("Escudo para ti"), v.aviso())
	eje(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await seg(0.05)
	eje(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await grabar_lado("escudo_propio", 0.9)
	eje(JOY_AXIS_TRIGGER_LEFT, 0.0)
	comprobar("RT: se lo pone él, por 30 de maná", v.escudo != null and puestos.size() == 2 and is_equal_approx(v.mana, 70.0), [v.escudo, v.mana])
	await seg(0.6)
	await foto("escudo_propio_camara")
	await retrato_de("escudo_propio_34", Vector3(-2.6, 1.5, 2.8))
	var donde := v.global_position
	v.recibir_golpe(45.0, Vector3(0, 4.5, -9), lobo, 1.0)
	await grabar_lado("escudo_golpe", 0.5)
	comprobar("un zarpazo: ni daño ni aturdido, y casi no lo mueve", v.vida == 100.0 and not v.esta_aturdido() and donde.distance_to(v.global_position) < 0.8
		and is_equal_approx(v.escudo.queda, 15.0), [v.vida, v.escudo.queda, donde.distance_to(v.global_position)])
	v.recibir_golpe(45.0, Vector3(0, 0, -4), lobo)
	comprobar("el segundo lo rompe y pasa lo que sobra (30)", is_equal_approx(v.vida, 70.0) and v.escudo == null and acabados == [false, true], [v.vida, acabados])
	await grabar_lado("escudo_roto", 0.5)
	v.recibir_golpe(10.0, Vector3(0, 0, -2), lobo)
	comprobar("ya sin él, entra entero", is_equal_approx(v.vida, 60.0), v.vida)
	Escudo.poner(d1, 60.0, 6.0, v)
	d1.recibir_golpe(20.0, Vector3.ZERO, v)
	comprobar("las dianas también lo llevan", d1.vida == 100.0 and is_equal_approx(d1.escudo.queda, 40.0), d1.vida)

	# --- el bastonazo aturde sin hacer daño; las pociones le dan maná ------------------------------------------------
	await seg(0.6)
	lobo.recolocar(Transform3D(Basis(Vector3.UP, PI), v.global_position + v.modelo.global_basis.z * 1.6))
	lobo.vida = 100.0
	await seg(0.6)
	await boton_raton(MOUSE_BUTTON_LEFT)
	await seg(0.6)
	comprobar("el bastonazo deja al lobo aturdido, sin quitarle vida", lobo.esta_aturdido() and lobo.vida == 100.0, [lobo.vida, lobo._aturdido_t])
	await seg(0.6)
	comprobar("medio segundo, más o menos", not lobo.esta_aturdido())
	await _remate(lobo)
	await seg(0.8)
	v.mana = 20.0
	comprobar("recoge pociones de vitalidad", v.recoger(&"vitalidad") and v.bebedor.cuantas == 1)
	await pulsar_tecla(KEY_R)
	comprobar("R: se la bebe y guarda el bastón", v.bebedor.bebiendo())
	await seg(0.4)
	comprobar("sin el bastón en la mano, con la botella", not v.montaje.baston.visible and v.bebedor.botella.visible)
	await retrato_de("bebe", Vector3(-0.9, 1.6, 2.0))
	await seg(1.8)
	comprobar("le da 50 de maná y no le cura", is_equal_approx(v.mana, 70.0) and is_equal_approx(v.vida, 60.0) and v.bebedor.cuantas == 0
		and v.montaje.baston.visible, [v.mana, v.vida])
	var bruja := (load("res://personajes/bruja/bruja.tscn") as PackedScene).instantiate() as Personaje
	juego.add_child(bruja)
	bruja.controlable = false
	bruja.recolocar(Transform3D(Basis.IDENTITY, v.global_position + Vector3(6, 0, 0)))
	await seg(0.3)
	bruja.call(&"_estallido_azul", "azul", v.global_position + Vector3.UP * 0.5, Vector3.UP)
	await seg(0.1)
	comprobar("la poción azul de la bruja le da 30 de maná (y le cura)", is_equal_approx(v.mana, 100.0) and v.vida > 60.0, [v.mana, v.vida])
	bruja.queue_free()
	lobo.queue_free()

	# --- cortar lo que hace y derribo --------------------------------------------------------------------------------
	colocar(SITIO, 0.0)
	v.vida = 100.0
	await seg(0.6)
	dados.clear()
	await boton_raton(MOUSE_BUTTON_LEFT)
	await seg(0.1)
	v.aturdir(1.0)
	await seg(0.8)
	comprobar("aturdido a medio golpe: no llega", dados.is_empty() and v.accion == "", dados)
	await retrato_de("aturdido", Vector3(-2.3, 1.4, 2.5))
	await seg(0.8)
	v.recibir_golpe(120.0, Vector3(0, 0, -4))
	comprobar("a 0: derribado", v.esta_derribado() and v.vida == 0.0)
	await grabar_lado("derribo", 3.1)
	comprobar("se levanta con la vida llena", not v.esta_derribado() and v.vida == 100.0)
	await grabar_lado("levantarse", 1.8)
	await seg(maxf(0.0, v.levantarse_s - 1.7))   # cada forma de levantarse dura distinto
	await boton_raton(MOUSE_BUTTON_LEFT)
	comprobar("y vuelve a pegar", v.accion == "bastonazo", v.accion)
	await seg(0.5)
	await boton(JOY_BUTTON_DPAD_RIGHT)
	comprobar("cruceta: se quita la corona", v.skin == &"sin_corona" and _malla("Pelo").visible, v.skin)
	print("FALLOS ", fallos)
	get_tree().quit()


func colocar(donde: Vector3, giro: float) -> void:
	v.recolocar(Transform3D(Basis.IDENTITY, donde))
	v.modelo.rotation.y = giro
	mirar(giro, -0.12)


# pone la mira en alguien (la cámara va al hombro: se corrige dos veces)
func mirar_a(n: Node3D) -> void:
	for i in 4:
		var vista: Camera3D = juego.camara.vista()
		var d := n.global_position + Vector3.UP * 1.2 - vista.global_position
		mirar(atan2(d.x, d.z), asin(d.normalized().y))
		await seg(0.05)


func reponer() -> void:
	for d in [d1, d2]:
		d.vida = d.vida_maxima
		d.velocity = Vector3.ZERO
		d._actualizar()
	d1.global_position = Vector3(16, 0, -3)
	d2.global_position = Vector3(18.5, 0, -1)


func machacar(i: int, s: float) -> void:
	for k in int(s / 0.13):
		await boton_raton(i)


func _malla(nombre: String) -> MeshInstance3D:
	return v.modelo.find_child("Baltasar_" + nombre, true, false)


func _punta() -> Vector3:
	return _pintado("Baston") * Vector3(0, -v.montaje.datos.baston.agarre_m, 0)


func _en_modelo(hueso: String) -> Vector3:
	return Basis(Vector3.UP, -(v.modelo.global_rotation.y - v._piernas)) * (_pintado(hueso).origin - v.global_position)


# el hueso como se ve, con la física y el tronco (get_bone_global_pose da la pose de la animación, sin ellos)
func _pintado(nombre: String) -> Transform3D:
	if not sujetos.has(nombre):
		var s := BoneAttachment3D.new()
		s.bone_name = nombre
		v.montaje.esqueleto.add_child(s)
		sujetos[nombre] = s
	return (sujetos[nombre] as BoneAttachment3D).global_transform


# lo que la física aparta la punta de una cadena de donde la pone su guía
func _desvio(nombre: String, guia: String) -> float:
	var sk: Skeleton3D = v.montaje.esqueleto
	var rigida := (sk.get_bone_global_rest(sk.find_bone(guia)).affine_inverse() * sk.get_bone_global_rest(sk.find_bone(nombre))).origin
	return (_pintado(guia).affine_inverse() * _pintado(nombre).origin).distance_to(rigida)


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
		var centro := v.global_position + Vector3.UP * 1.0
		if otro:
			centro = centro.lerp(otro.global_position + Vector3.UP * 1.0, 0.5)
		otra.look_at_from_position(centro + Basis(Vector3.UP, giro) * Vector3(-4.0, 0.45, 1.6), centro, Vector3.UP)
		if i % 4 == 0:
			await foto("%s_%03d" % [seccion, n])
			n += 1
		await get_tree().physics_frame
	antes.make_current()
	otra.queue_free()


## Foto desde otra cámara, colocada respecto al modelo (+Z delante).
func retrato_de(nombre: String, desde: Vector3) -> void:
	await retrato_punto(nombre, v.global_position + Vector3.UP * 1.0, 0.0,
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


# el combo de tres sobre un lobo
func _remate(lobo: Lobo) -> void:
	await _combo(lobo, 1.0)
	comprobar("tres seguidos al lobo: 10 de vida menos y al suelo", dados.map(func(d): return d[0]) == [1, 2, 3]
		and is_equal_approx(lobo.vida, 90.0) and lobo.esta_derribado(), [dados, lobo.vida, lobo.esta_derribado()])
	comprobar("el remate se recarga en 5 s, y lo dice", v._remate_espera > 3.5 and v._remate_espera <= 5.0
		and v.municion().contains("Remate"), [v._remate_espera, v.municion()])
	await foto("remate")
	var caido := 0.0
	while lobo.esta_derribado() and caido < 6.0:
		await get_tree().physics_frame
		caido += 1.0 / 60.0
	comprobar("tres segundos en el suelo", absf(caido + _desde_remate - 3.0) < 0.15, caido + _desde_remate)
	comprobar("se levanta con la vida que tenía", is_equal_approx(lobo.vida, 90.0), lobo.vida)
	# a los más ligeros, y no tan de cerca, también les llega el tercero
	for nombre: String in ["elfo", "cupido"]:
		var otro := (load("res://personajes/%s/%s.tscn" % [nombre, nombre]) as PackedScene).instantiate() as Personaje
		otro.ficha = load("res://personajes/%s/ficha.tres" % nombre)
		otro.controlable = false
		juego.add_child(otro)
		lobo.recolocar(Transform3D(Basis.IDENTITY, v.global_position - v.modelo.global_basis.z * 9.0))
		v._remate_espera = 0.0
		await _combo(otro, 1.0, 2.1)
		comprobar("a 2,1 m, tres seguidos a %s" % nombre, dados.size() == 3 and is_equal_approx(otro.vida, 90.0)
			and otro.esta_derribado(), [dados, otro.vida, otro.global_position.distance_to(v.global_position)])
		otro.queue_free()
	v._remate_espera = 5.0
	await _combo(lobo, 1.0)
	comprobar("recargándose, el combo es de dos y no quita vida", dados.slice(0, 2).map(func(d): return d[0]) == [1, 2]
		and not dados.any(func(d): return d[0] == 3) and lobo.vida == 100.0 and not lobo.esta_derribado(), [dados, lobo.vida])
	v._remate_espera = 0.0
	# el primero no le da: aunque le den los otros dos, no hay remate
	lobo.recolocar(Transform3D(Basis.IDENTITY, v.global_position + v.modelo.global_basis.z * 8.0))
	lobo.vida = 100.0
	dados.clear()
	await seg(1.0)
	machacar(MOUSE_BUTTON_LEFT, 1.0)
	await seg(0.42)
	lobo.recolocar(Transform3D(Basis.IDENTITY, v.global_position + v.modelo.global_basis.z * 1.6))
	await seg(1.2)
	comprobar("con solo dos de los tres, ni daño ni suelo", dados.size() == 3 and dados[0][1].is_empty() and dados[2][1].has(lobo)
		and lobo.vida == 100.0 and not lobo.esta_derribado() and v._remate_espera == 0.0, [dados, lobo.vida, v._remate_espera])
	await seg(1.5)
	# la guardia de Papá Noel lo para
	var papa: PapaNoel = (load("res://personajes/papanoel/papanoel.tscn") as PackedScene).instantiate()
	papa.ficha = load("res://personajes/papanoel/ficha.tres")
	papa.controlable = false
	juego.add_child(papa)
	lobo.recolocar(Transform3D(Basis.IDENTITY, v.global_position - v.modelo.global_basis.z * 9.0))
	papa.recolocar(Transform3D(Basis(Vector3.UP, v.modelo.global_rotation.y + PI), v.global_position + v.modelo.global_basis.z * 1.5))
	await seg(0.5)
	var empuje := v._frente() * 2.5
	comprobar("sin cubrirse, Papá Noel no para nada", not papa.para_golpe(empuje, v))
	papa.pelea = PapaNoel.EN_GUARDIA[0]
	comprobar("cubierto y de frente, para el golpe", papa.para_golpe(empuje, v))
	comprobar("cubierto y de espaldas, no", not papa.para_golpe(-empuje, v))
	papa.queue_free()
	lobo.recolocar(Transform3D(Basis(Vector3.UP, PI), SITIO + Vector3(0, 0, 8)))
	await seg(1.5)


var _desde_remate := 0.0             # s entre que llega el remate y se acaba de mirar


# "lobo" (o quien sea) delante, a "lejos" m, y clics "s" segundos
func _combo(lobo: Personaje, s: float, lejos := 1.6) -> void:
	lobo.recolocar(Transform3D(Basis(Vector3.UP, PI), v.global_position + v.modelo.global_basis.z * lejos))
	lobo.vida = 100.0
	dados.clear()
	await seg(0.8)
	machacar(MOUSE_BUTTON_LEFT, s)
	_desde_remate = 0.0
	for i in 100:
		await get_tree().physics_frame
		if lobo.esta_derribado():
			_desde_remate += 1.0 / 60.0
