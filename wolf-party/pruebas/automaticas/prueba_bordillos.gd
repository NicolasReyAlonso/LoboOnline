# Prueba de los bordillos con el elfo, con teclado como el de verdad: agarrarse solo al saltar contra un muro, quedarse
# colgado sin límite, soltarse (Ctrl, tirar hacia atrás), subirse (Espacio, o empujando hacia la pared), que un golpe lo
# suelte (también subiendo), que se caiga si el canto desaparece, encaramarse a un canto bajo, el saltito a un escalón, y
# que no se agarre a lo que no debe (un muro demasiado alto, uno sin sitio encima, con Ctrl mantenido). Los muros los
# pone ella, en un rincón vacío del entorno de pruebas. Guarda fotos y secuencias (<carpeta>/<seccion>_NNN.png, para GIFs)
# y dice qué falla. Sin pantalla (--headless) no saca fotos y va mucho más deprisa.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_bordillos.tscn -- <carpeta de fotos>
extends "res://pruebas/automaticas/prueba_juego.gd"

const Z_PARED := -30.0                   ## los muros, con la cara en z = Z_PARED (mirando a +Z)
const DESDE := 1.6                       ## m de la pared a los que empieza a correr

var v: Elfo
var muros := {}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_bordillos"
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.0)
	for i in 5:
		await boton(JOY_BUTTON_DPAD_DOWN)
	v = juego.personaje as Elfo
	if v == null:
		comprobar("en el menú, el elfo", false, juego.personaje)
		print("FALLOS ", fallos)
		get_tree().quit()
		return
	await boton(JOY_BUTTON_A)
	await seg(1.0)
	comprobar("jugando con el elfo, que sabe agarrarse", v.controlable and v.sabe_trepar(), v._datos_trepar())
	_poner_muros()
	await seg(0.2)

	await _colgarse()
	await _soltarse()
	await _subir()
	await _golpes()
	await _encaramarse()
	await _no_se_agarra()

	print("FALLOS ", fallos)
	get_tree().quit()


# muro de ancho 3 m y fondo 2 m con la cara en z = Z_PARED; "encima": una caja más, apartada "atras" m del borde
func _muro(nombre: String, x: float, alto: float, encima := 0.0, atras := 0.0) -> CSGBox3D:
	var m := CSGBox3D.new()
	m.name = nombre
	m.use_collision = true
	m.size = Vector3(3.0, alto, 2.0)
	m.position = Vector3(x, alto / 2.0, Z_PARED - 1.0)
	juego.add_child(m)
	if encima > 0.0:
		var e := CSGBox3D.new()
		e.use_collision = true
		e.size = Vector3(3.0, encima, 2.0 - atras)
		e.position = Vector3(x, alto + encima / 2.0, Z_PARED - atras - (2.0 - atras) / 2.0)
		juego.add_child(e)
	muros[nombre] = m
	return m


func _poner_muros() -> void:
	_muro("colgar", -30.0, 2.3)
	_muro("encaramarse", -25.0, 1.5)
	_muro("escalon", -20.0, 1.3)
	_muro("alto", -35.0, 4.5)
	_muro("sin_sitio", -40.0, 2.3, 2.0, 0.2)
	_muro("se_rompe", -45.0, 2.3)


# delante del muro (x), mirando a la pared y con la cámara detrás
func _delante(x: float) -> void:
	_soltar_todo()
	v.recolocar(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, Z_PARED + DESDE)))
	v.modelo.rotation.y = PI
	juego.camara.detras(PI)
	await seg(0.4)


func _soltar_todo() -> void:
	for k in [KEY_W, KEY_S, KEY_SPACE, KEY_CTRL]:
		tecla(k, false)


# corre hacia el muro y salta: espera hasta "fase" (o hasta "s" segundos)
func _saltar_contra(x: float, fase: int, s := 2.5, soltar_w := true) -> bool:
	await _delante(x)
	tecla(KEY_W, true)
	await seg(0.25)
	tecla(KEY_SPACE, true)
	await seg(0.1)
	tecla(KEY_SPACE, false)
	var llega := await _esperar(func() -> bool: return v.fase == fase, s)
	if soltar_w:
		tecla(KEY_W, false)
	return llega


func _esperar(que: Callable, s: float) -> bool:
	for i in roundi(s * 60.0):
		if que.call():
			return true
		await get_tree().physics_frame
	return que.call()


# Con pantalla y --fixed-fps bajo hay varios pasos de física por frame dibujado: el cuerpo ya ha subido y el esqueleto
# aún tiene la pose del último frame. Leyendo justo después de dibujar, van a la par. Sin pantalla no hace falta.
func _pose_al_dia() -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw


# dónde están las muñecas (en el mundo)
func _manos() -> Array:
	var sk: Skeleton3D = v.montaje.esqueleto
	var r := []
	for h in ["LeftHand", "RightHand"]:
		r.append(sk.global_transform * sk.get_bone_global_pose(sk.find_bone(h)).origin)
	return r


# ¿las dos muñecas, encima del canto (a "alto"), junto al borde?
func _manos_en(alto: float) -> bool:
	for m: Vector3 in _manos():
		if absf(m.y - alto - 0.035) > 0.04 or absf(m.z - (Z_PARED - 0.02)) > 0.05:
			return false
	return true


func _secuencia(nombre: String, n: int, cada: float) -> void:
	for i in n:
		await foto("%s_%03d" % [nombre, i])
		await seg(cada)


func _colgarse() -> void:
	var cuelga := await _saltar_contra(-30.0, Personaje.Fase.COLGADO)
	comprobar("saltando contra un muro de 2,3 m se agarra solo", cuelga, [Personaje.Fase.keys()[v.fase], v.global_position])
	comprobar("primero agarrarse", v.estado_anim == &"agarrarse", v.estado_anim)
	await seg(0.5)
	var pies := v.global_position
	comprobar("cuelga con los pies 1,5 m por debajo del canto", absf(pies.y - (2.3 - 1.5)) < 0.01, pies.y)
	comprobar("pegado a la pared (0,26 m)", absf(pies.z - (Z_PARED + 0.26)) < 0.01, pies.z)
	comprobar("mirando a la pared", absf(angle_difference(v.modelo.rotation.y, PI)) < 0.05, v.modelo.rotation.y)
	comprobar("luego colgado, en bucle", v.estado_anim == &"colgado", v.estado_anim)
	comprobar("con las manos en el canto", _manos_en(2.3), _manos())
	comprobar("avisa de cómo subir y soltarse", v.aviso().contains("subir") and v.aviso().contains("soltarse"), v.aviso())
	await foto("colgado")
	await seg(5.0)
	comprobar("5 s después sigue colgado, sin moverse", v.fase == Personaje.Fase.COLGADO and v.global_position.distance_to(pies) < 0.001,
		[Personaje.Fase.keys()[v.fase], v.global_position - pies])
	comprobar("el modelo ya no está apartado del cuerpo", v.modelo.position.length() < 0.005, v.modelo.position)
	await pulsar_tecla(KEY_E)
	comprobar("colgado no hace nada más (E)", v.fase == Personaje.Fase.COLGADO and v.azada == null)


func _soltarse() -> void:
	# Ctrl
	tecla(KEY_CTRL, true)
	await seg(0.1)
	comprobar("Ctrl: se suelta", v.fase == Personaje.Fase.AIRE, Personaje.Fase.keys()[v.fase])
	var en_suelo := await _esperar(func() -> bool: return v.fase == Personaje.Fase.SUELO, 2.0)
	comprobar("y cae al suelo sin volver a agarrarse", en_suelo and v.global_position.y < 0.05, v.global_position)
	tecla(KEY_CTRL, false)
	# tirando hacia atrás
	await _saltar_contra(-30.0, Personaje.Fase.COLGADO)
	await seg(0.5)
	tecla(KEY_S, true)
	await seg(0.1)
	comprobar("tirando hacia atrás (S): se suelta", v.fase == Personaje.Fase.AIRE, Personaje.Fase.keys()[v.fase])
	tecla(KEY_S, false)
	await seg(1.5)


func _subir() -> void:
	# con Espacio
	await _saltar_contra(-30.0, Personaje.Fase.COLGADO)
	await seg(0.6)
	# se espera a que pase, en vez de contar frames: con pantalla y --fixed-fps bajo, la tecla llega unos frames tarde
	tecla(KEY_SPACE, true)
	await _esperar(func() -> bool: return v.fase == Personaje.Fase.SUBIENDO, 0.3)
	tecla(KEY_SPACE, false)
	comprobar("Espacio: se sube", v.fase == Personaje.Fase.SUBIENDO and v.estado_anim == &"subir", [Personaje.Fase.keys()[v.fase], v.estado_anim])
	await seg(0.3)
	await _pose_al_dia()
	comprobar("tirando, las manos siguen en el canto", _manos_en(2.3), _manos())
	await _secuencia("subir", 8, 0.13)
	var arriba := await _esperar(func() -> bool: return v.fase == Personaje.Fase.SUELO, 1.5)
	await seg(0.3)
	var pies := v.global_position
	comprobar("acaba de pie encima del muro", arriba and absf(pies.y - 2.3) < 0.02 and v.is_on_floor(), pies)
	comprobar("a 0,36 m del borde", absf(pies.z - (Z_PARED - 0.36)) < 0.02, pies.z)
	comprobar("y en reposo", v.estado_anim == &"suelo" and v.modelo.position.length() < 0.01, [v.estado_anim, v.modelo.position])
	await foto("arriba")
	# empujando hacia la pared, sin pulsar nada más
	var subido := await _saltar_contra(-30.0, Personaje.Fase.SUELO, 4.0, false)
	tecla(KEY_W, false)
	comprobar("manteniendo W se agarra y se sube solo", subido and v.global_position.y > 2.2, v.global_position)
	await seg(0.5)


func _golpes() -> void:
	await _saltar_contra(-30.0, Personaje.Fase.COLGADO)
	await seg(0.6)
	var vida := v.vida
	v.recibir_golpe(10.0, Vector3(0, 0, 3))
	await seg(0.05)
	comprobar("un golpe lo suelta", v.fase == Personaje.Fase.AIRE and v.vida < vida, [Personaje.Fase.keys()[v.fase], v.vida])
	await seg(1.5)
	await _saltar_contra(-30.0, Personaje.Fase.COLGADO)
	await seg(0.6)
	v.aturdir(0.5)
	await seg(0.05)
	comprobar("aturdido (azadazo, sin daño) también", v.fase == Personaje.Fase.AIRE, Personaje.Fase.keys()[v.fase])
	await seg(1.5)
	# subiendo: al principio se cae, al final acaba arriba
	await _saltar_contra(-30.0, Personaje.Fase.COLGADO)
	await seg(0.6)
	await pulsar_tecla(KEY_SPACE)
	await seg(0.2)
	v.recibir_golpe(5.0, Vector3.ZERO)
	await seg(0.05)
	comprobar("golpe al empezar a subir: se cae", v.fase == Personaje.Fase.AIRE and v.global_position.y < 1.0, [Personaje.Fase.keys()[v.fase], v.global_position])
	await seg(1.5)
	await _saltar_contra(-30.0, Personaje.Fase.COLGADO)
	await seg(0.6)
	await pulsar_tecla(KEY_SPACE)
	await seg(0.8)
	v.recibir_golpe(5.0, Vector3.ZERO)
	await seg(0.1)
	comprobar("golpe casi arriba: acaba arriba", v.fase != Personaje.Fase.SUBIENDO and v.global_position.y > 2.25, [Personaje.Fase.keys()[v.fase], v.global_position])
	v.curar(100.0)
	await seg(0.5)
	# el canto desaparece
	var cuelga := await _saltar_contra(-45.0, Personaje.Fase.COLGADO)
	await seg(0.5)
	muros.se_rompe.queue_free()
	await seg(0.1)
	comprobar("si el canto desaparece, se cae", cuelga and v.fase == Personaje.Fase.AIRE, [cuelga, Personaje.Fase.keys()[v.fase]])
	await seg(1.5)


func _encaramarse() -> void:
	var sube := await _saltar_contra(-25.0, Personaje.Fase.SUBIENDO, 2.0, false)
	comprobar("a un canto de 1,5 m se encarama sin colgarse", sube and v._trepa_anim == &"encaramarse", [Personaje.Fase.keys()[v.fase], v._trepa_anim])
	tecla(KEY_W, false)
	await seg(0.12)                              # lo que tarda en fundirse con lo que estuviera haciendo
	await _pose_al_dia()
	comprobar("apoya las manos en el canto", _manos_en(1.5), _manos())
	await _secuencia("encaramarse", 5, 0.1)
	var arriba := await _esperar(func() -> bool: return v.fase == Personaje.Fase.SUELO, 1.5)
	await seg(0.3)
	comprobar("y acaba de pie encima", arriba and absf(v.global_position.y - 1.5) < 0.02 and v.is_on_floor(), v.global_position)
	# escalón de 1,3 m: con el salto (1,1 m) no llega, con el saltito sí
	await _saltar_contra(-20.0, Personaje.Fase.SUELO, 0.3, false)
	await _esperar(func() -> bool: return v.fase == Personaje.Fase.SUELO and v.global_position.y > 0.5, 2.0)
	tecla(KEY_W, false)
	await seg(0.3)
	comprobar("a un escalón de 1,3 m sube con un saltito", absf(v.global_position.y - 1.3) < 0.03, v.global_position)


func _no_se_agarra() -> void:
	var cuelga := await _saltar_contra(-35.0, Personaje.Fase.COLGADO, 2.0)
	comprobar("a un muro de 4,5 m no llega", not cuelga and v.fase != Personaje.Fase.SUBIENDO, Personaje.Fase.keys()[v.fase])
	await seg(1.0)
	cuelga = await _saltar_contra(-40.0, Personaje.Fase.COLGADO, 2.0)
	comprobar("sin sitio encima no se agarra", not cuelga and v.fase != Personaje.Fase.SUBIENDO, Personaje.Fase.keys()[v.fase])
	await seg(1.0)
	await _delante(-30.0)
	tecla(KEY_CTRL, true)
	tecla(KEY_W, true)
	await seg(0.25)
	await pulsar_tecla(KEY_SPACE)
	cuelga = await _esperar(func() -> bool: return v.en_bordillo(), 2.0)
	comprobar("con Ctrl mantenido no se agarra", not cuelga, Personaje.Fase.keys()[v.fase])
	_soltar_todo()
	await seg(1.0)
