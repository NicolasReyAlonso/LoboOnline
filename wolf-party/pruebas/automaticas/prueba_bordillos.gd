# Prueba de los bordillos con un personaje (el elfo si no se dice otro: la carpeta de personajes/), con teclado como el de
# verdad: agarrarse solo al saltar contra un muro, quedarse colgado sin límite, soltarse (Ctrl, tirar hacia atrás),
# subirse (Espacio, o empujando hacia la pared), que un golpe lo suelte (también subiendo), que se caiga si el canto
# desaparece, encaramarse a un canto bajo, el saltito a un escalón, y que no se agarre a lo que no debe (un muro demasiado
# alto, uno sin sitio encima, con Ctrl mantenido); y, disfrazado de elfo (lo que ven los demás en red), que el elfo
# también se cuelga y se sube con las manos en el canto; y que se agarra al alero de una casa del pueblo, se sube al
# tejado y se queda en el faldón sin resbalar, y anda por él hacia la cumbrera. Los muros los pone ella, en un rincón vacío del entorno de pruebas, a
# la medida del personaje (su salto y sus "bordillos"). Guarda fotos y secuencias (<carpeta>/<seccion>_NNN.png, para
# GIFs) y dice qué falla. Sin pantalla (--headless) no saca fotos y va mucho más deprisa.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_bordillos.tscn -- <carpeta de fotos> [personaje]
extends "res://pruebas/automaticas/prueba_juego.gd"

const Z_PARED := -30.0                   ## los muros, con la cara en z = Z_PARED (mirando a +Z)
const DESDE := 1.6                       ## m de la pared a los que empieza a correr
const CASA := "res://mapas/pueblo/casas/casa_grande_a.tscn"
const X_CASA := -10.0
const Z_CASA := -46.0                    ## girada para que el alero de un lado (a ALERO del centro) mire a +Z, como los muros
const ALERO := 3.6 + 0.42                ## media anchura de grande_a más lo que vuela el tejado (lobo-characters, casas.py)

var v: Personaje
var muros := {}
var d := {}                              ## sus medidas de los cantos (_datos_trepar)
# alturas de los muros, según lo que salta y sus medidas: COLGAR le queda, en lo más alto del salto, a 0,86 de "canto_m"
# (se cuelga); ENCARAMA, a 0,4 m (se encarama); ESCALON, a 0,2 m (con el salto no llega, con el saltito sí)
var COLGAR := 2.3
var ENCARAMA := 1.5
var ESCALON := 1.3


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_bordillos"
	var quien: String = args[1] if args.size() > 1 else "elfo"
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.0)
	var i := -1
	for k in juego.fichas.size():
		if juego.fichas[k].resource_path == "res://personajes/%s/ficha.tres" % quien:
			i = k
	for k in maxi(i, 0):
		await boton(JOY_BUTTON_DPAD_DOWN)
	v = juego.personaje
	if i < 0 or v == null or v.ficha.resource_path.get_base_dir().get_file() != quien:
		comprobar("en el menú, " + quien, false, juego.personaje)
		print("FALLOS ", fallos)
		get_tree().quit()
		return
	await boton(JOY_BUTTON_A)
	await seg(1.0)
	d = v._datos_trepar()
	comprobar("jugando con %s, que sabe agarrarse" % quien, v.controlable and v.sabe_trepar(), d)
	if d.is_empty():
		print("FALLOS ", fallos)
		get_tree().quit()
		return
	COLGAR = snappedf(v.altura_salto + 0.86 * float(d.canto_m), 0.05)
	ENCARAMA = snappedf(v.altura_salto + 0.4, 0.05)
	ESCALON = snappedf(v.altura_salto + 0.2, 0.05)
	print("muros: colgar %.2f, encaramarse %.2f, escalón %.2f" % [COLGAR, ENCARAMA, ESCALON])
	_poner_muros()
	await seg(0.2)

	await _colgarse()
	await _de_lado()
	await _soltarse()
	await _subir()
	await _golpes()
	await _encaramarse()
	await _no_se_agarra()
	await _disfrazado()
	await _tejado()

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
	_muro("colgar", -30.0, COLGAR)
	_muro("encaramarse", -25.0, ENCARAMA)
	_muro("escalon", -20.0, ESCALON)
	_muro("alto", -35.0, 4.5)
	_muro("sin_sitio", -40.0, COLGAR, 2.0, 0.2)
	_muro("se_rompe", -45.0, COLGAR)


# delante del muro (x), mirando a la pared y con la cámara detrás
func _delante(x: float, z := Z_PARED) -> void:
	_soltar_todo()
	v.recolocar(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, z + DESDE)))
	v.modelo.rotation.y = PI
	juego.camara.detras(PI)
	await seg(0.4)


func _raton(b: MouseButton, si: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = si
	Input.parse_input_event(e)


func _soltar_todo() -> void:
	for k in [KEY_W, KEY_S, KEY_SPACE, KEY_CTRL]:
		tecla(k, false)


# corre hacia el muro y salta: espera hasta "fase" (o hasta "s" segundos)
func _saltar_contra(x: float, fase: int, s := 2.5, soltar_w := true, z := Z_PARED) -> bool:
	await _delante(x, z)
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
	var sk := v.modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D   # (el lobo no tiene montaje)
	var r := []
	for h in ["LeftHand", "RightHand"]:
		r.append(sk.global_transform * sk.get_bone_global_pose(sk.find_bone(h)).origin)
	return r


# ¿las dos muñecas (las suyas, u otras), encima del canto (a "alto"), junto al borde?
## Las muñecas, encima del canto y en su arista (las manos grandes, como las de Baltasar, la agarran con la muñeca
## un poco por delante).
func _manos_en(alto: float, manos := [], z := Z_PARED) -> bool:
	for m: Vector3 in manos if not manos.is_empty() else _manos():
		if absf(m.y - alto - 0.04) > 0.05 or absf(m.z - z) > 0.06:
			return false
	return true


## Espera (hasta "s" segundos de juego) a que las muñecas (las suyas o las del disfraz) lleguen al canto. Mirarlas a un tiempo
## fijo fallaba con pantalla y --fixed-fps bajo: cada frame dibujado son varios pasos de física, y caía uno más tarde.
func _manos_llegan(alto: float, dz: Disfraz = null, s := 0.5) -> bool:
	var fin := Engine.get_physics_frames() + roundi(s * 60.0)
	while true:
		await _pose_al_dia()
		if _manos_en(alto, _manos_de(dz) if dz else []):
			return true
		if Engine.get_physics_frames() >= fin:
			return false
		await get_tree().physics_frame
	return false


func _secuencia(nombre: String, n: int, cada: float) -> void:
	for i in n:
		await foto("%s_%03d" % [nombre, i])
		await seg(cada)


func _colgarse() -> void:
	var cuelga := await _saltar_contra(-30.0, Personaje.Fase.COLGADO)
	comprobar("saltando contra un muro de %.2f m se agarra solo" % COLGAR, cuelga, [Personaje.Fase.keys()[v.fase], v.global_position])
	comprobar("primero agarrarse", v.estado_anim == &"agarrarse", v.estado_anim)
	await seg(0.5)
	var pies := v.global_position
	comprobar("cuelga con los pies %.2f m por debajo del canto" % d.canto_m, absf(pies.y - (COLGAR - d.canto_m)) < 0.01, pies.y)
	comprobar("pegado a la pared (%.2f m)" % d.pared_m, absf(pies.z - (Z_PARED + d.pared_m)) < 0.01, pies.z)
	comprobar("mirando a la pared", absf(angle_difference(v.modelo.rotation.y, PI)) < 0.05, v.modelo.rotation.y)
	comprobar("luego colgado, en bucle", v.estado_anim == &"colgado", v.estado_anim)
	comprobar("con las manos en el canto", _manos_en(COLGAR), _manos())
	comprobar("avisa de cómo subir y soltarse", v.aviso().contains("subir") and v.aviso().contains("soltarse"), v.aviso())
	await foto("colgado")
	await seg(5.0)
	comprobar("5 s después sigue colgado, sin moverse", v.fase == Personaje.Fase.COLGADO and v.global_position.distance_to(pies) < 0.001,
		[Personaje.Fase.keys()[v.fase], v.global_position - pies])
	comprobar("el modelo ya no está apartado del cuerpo", v.modelo.position.length() < 0.005, v.modelo.position)
	await pulsar_tecla(KEY_E)
	comprobar("colgado no hace nada más (E)", v.fase == Personaje.Fase.COLGADO and v.get(&"azada") == null)
	for b in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_LEFT]:      # los botones de las habilidades (el arco, la escoba...): colgado, nada
		_raton(b, true)
		await seg(0.4)
		var ac = v.get(&"accion")
		comprobar("ni con el botón %d del ratón" % b, v.fase == Personaje.Fase.COLGADO and not v.usando_habilidad()
			and (ac == null or String(ac) == ""), [Personaje.Fase.keys()[v.fase], ac])
		_raton(b, false)
		await seg(0.1)


# colgado, A / D lo llevan por el canto (Personaje.velocidad_lateral): a su velocidad, sin cambiar de altura ni de
# pared, con las manos en el canto, y se para donde se acaba el muro; sin pedir nada, se queda quieto
func _de_lado() -> void:
	var v_lat := v.velocidad_lateral()
	if v_lat <= 0.0:
		return
	await _saltar_contra(-30.0, Personaje.Fase.COLGADO)
	await seg(0.6)
	var ini := v.global_position
	var con_anim := d.has("lateral_anim_m_s")
	tecla(KEY_D, true)
	var f_d := Engine.get_physics_frames()          # cuánto se pulsa D de verdad (con pocos fps, las esperas se alargan)
	await seg(0.4)
	if con_anim:
		comprobar("yendo a la derecha, anima colgado_lateral_der", v.estado_anim == &"colgado_lateral_der", v.estado_anim)
		var sin_mano := 0                              # fotogramas en los que ninguna muñeca está en el canto
		var alta := 0.0
		for i in 30:
			await _pose_al_dia()
			var ms := _manos()
			var en_canto := 0
			for m: Vector3 in ms:
				alta = maxf(alta, m.y - COLGAR - 0.04)
				if absf(m.y - COLGAR - 0.04) < 0.05 and absf(m.z - Z_PARED) < 0.08:
					en_canto += 1
			sin_mano += 1 if en_canto == 0 else 0
			await seg(0.02)
		comprobar("mano sobre mano: siempre una muñeca en el canto (y la otra se levanta hasta %.0f cm)" % (alta * 100.0), sin_mano == 0 and alta > 0.04, [sin_mano, alta])
		await foto("colgado_de_lado_andando")
	tecla(KEY_D, true)
	await seg(0.6)
	tecla(KEY_D, false)
	f_d = Engine.get_physics_frames() - f_d
	await seg(0.4)
	await _pose_al_dia()
	if con_anim:
		comprobar("al parar vuelve a colgado", v.estado_anim == &"colgado", v.estado_anim)
	var dx := v.global_position.x - ini.x
	var t_d := f_d / float(Engine.physics_ticks_per_second)
	comprobar("colgado, D lo lleva a la derecha a %.1f m/s (%.2f m en %.1f s)" % [v_lat, dx, t_d], v.fase == Personaje.Fase.COLGADO
		and absf(dx - v_lat * t_d) < 0.2 * v_lat * t_d + 0.05, [Personaje.Fase.keys()[v.fase], dx])
	comprobar("sin cambiar de altura ni de pared", absf(v.global_position.y - ini.y) < 0.01 and absf(v.global_position.z - ini.z) < 0.01,
		v.global_position - ini)
	comprobar("con las manos en el canto", _manos_en(COLGAR), _manos())
	comprobar("sigue en la pose de colgado y mirando a la pared", v.estado_anim == &"colgado"
		and absf(angle_difference(v.modelo.rotation.y, PI)) < 0.05, [v.estado_anim, v.modelo.rotation.y])
	await seg(0.1)                                      # (la tecla suelta tarda un paso en notarse)
	var quieto := v.global_position
	await seg(0.5)
	comprobar("sin pulsar nada, se queda donde está", v.global_position.distance_to(quieto) < 0.001, v.global_position - quieto)
	await foto("colgado_de_lado")
	tecla(KEY_A, true)                                  # a la izquierda hasta que se acabe el muro (3 m de ancho)
	await seg(0.4)
	if con_anim:
		comprobar("yendo a la izquierda, anima colgado_lateral_izq", v.estado_anim == &"colgado_lateral_izq", v.estado_anim)
	var antes_x := v.global_position.x                  # sigue hasta que se para (los lentos tardan más en llegar al final del muro)
	for i in 40:
		await seg(0.3)
		if absf(v.global_position.x - antes_x) < 0.01:
			break
		antes_x = v.global_position.x
	tecla(KEY_A, false)
	var x_izq := v.global_position.x
	comprobar("A: va a la izquierda y se para antes del final del muro (x %.2f)" % x_izq, v.fase == Personaje.Fase.COLGADO
		and x_izq < ini.x - 0.8 and x_izq > -31.5, x_izq)
	var parado := v.global_position
	tecla(KEY_A, true)
	await seg(0.5)
	tecla(KEY_A, false)
	comprobar("en el extremo no sigue", v.global_position.distance_to(parado) < 0.02, v.global_position - parado)
	comprobar("y las manos siguen en el canto", _manos_en(COLGAR), _manos())
	tecla(KEY_D, true)
	await seg(0.8)
	tecla(KEY_D, false)
	comprobar("vuelve hacia la derecha", v.global_position.x > x_izq + 0.3 and v.fase == Personaje.Fase.COLGADO, v.global_position.x - x_izq)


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
	comprobar("tirando, las manos siguen en el canto", _manos_en(COLGAR), _manos())
	await _secuencia("subir", 8, 0.13)
	var arriba := await _esperar(func() -> bool: return v.fase == Personaje.Fase.SUELO, 1.5)
	await seg(0.3)
	var pies := v.global_position
	comprobar("acaba de pie encima del muro", arriba and absf(pies.y - COLGAR) < 0.02 and v.is_on_floor(), pies)
	comprobar("a %.2f m del borde" % d.arriba_m, absf(pies.z - (Z_PARED - d.arriba_m)) < 0.02, pies.z)
	comprobar("y en reposo", v.estado_anim == &"suelo" and v.modelo.position.length() < 0.01, [v.estado_anim, v.modelo.position])
	await foto("arriba")
	# empujando hacia la pared, sin pulsar nada más
	var subido := await _saltar_contra(-30.0, Personaje.Fase.SUELO, 4.0, false)
	tecla(KEY_W, false)
	comprobar("manteniendo W se agarra y se sube solo", subido and v.global_position.y > COLGAR - 0.1, v.global_position)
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
	comprobar("golpe al empezar a subir: se cae", v.fase == Personaje.Fase.AIRE and v.global_position.y < COLGAR - d.canto_m + 0.2,
		[Personaje.Fase.keys()[v.fase], v.global_position])
	await seg(1.5)
	await _saltar_contra(-30.0, Personaje.Fase.COLGADO)
	await seg(0.6)
	await pulsar_tecla(KEY_SPACE)
	await seg(0.67 * v.anim_player.get_animation(&"subir").length)
	v.recibir_golpe(5.0, Vector3.ZERO)
	await seg(0.1)
	comprobar("golpe casi arriba: acaba arriba", v.fase != Personaje.Fase.SUBIENDO and v.global_position.y > COLGAR - 0.05,
		[Personaje.Fase.keys()[v.fase], v.global_position])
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
	comprobar("a un canto de %.2f m se encarama sin colgarse" % ENCARAMA, sube and v._trepa_anim == &"encaramarse", [Personaje.Fase.keys()[v.fase], v._trepa_anim])
	tecla(KEY_W, false)
	var apoya := await _manos_llegan(ENCARAMA)    # lo que tarda en fundirse con lo que estuviera haciendo
	comprobar("apoya las manos en el canto", apoya, _manos())
	await _secuencia("encaramarse", 5, 0.1)
	var arriba := await _esperar(func() -> bool: return v.fase == Personaje.Fase.SUELO, 1.5)
	await seg(0.3)
	comprobar("y acaba de pie encima", arriba and absf(v.global_position.y - ENCARAMA) < 0.02 and v.is_on_floor(), v.global_position)
	# escalón: con el salto no llega, con el saltito sí
	await _saltar_contra(-20.0, Personaje.Fase.SUELO, 0.3, false)
	await _esperar(func() -> bool: return v.fase == Personaje.Fase.SUELO and v.global_position.y > 0.5, 2.0)
	tecla(KEY_W, false)
	await seg(0.3)
	comprobar("a un escalón de %.2f m sube con un saltito" % ESCALON, absf(v.global_position.y - ESCALON) < 0.03, v.global_position)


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


# con el disfraz de elfo puesto (lo que ven los demás jugadores), el elfo se cuelga y se sube como él, con las manos en el canto
func _disfrazado() -> void:
	var dz := Disfraz.new(v, PaletaElfo.new())
	v.add_child(dz)
	await seg(0.2)
	await _saltar_contra(-30.0, Personaje.Fase.COLGADO)
	await seg(0.8)
	comprobar("disfrazado: el elfo también se cuelga", dz._estado == "colgado", dz._estado)
	comprobar("con las manos en el canto", _manos_en(COLGAR, _manos_de(dz)), _manos_de(dz))
	await pulsar_tecla(KEY_SPACE)
	await _esperar(func() -> bool: return dz._estado == "subir", 0.5)
	await seg(0.1)
	comprobar("y se sube", dz._estado == "subir", dz._estado)
	var siguen := await _manos_llegan(COLGAR, dz, 0.3)
	comprobar("tirando, sus manos siguen en el canto", siguen, _manos_de(dz))
	await _esperar(func() -> bool: return v.fase == Personaje.Fase.SUELO, 2.0)
	await seg(0.4)
	comprobar("arriba, el elfo de pie donde él", dz._estado == "suelo" and dz.modelo.position.length() < 0.01, [dz._estado, dz.modelo.position])
	await _saltar_contra(-25.0, Personaje.Fase.SUBIENDO, 2.0, false)
	tecla(KEY_W, false)
	await _esperar(func() -> bool: return dz._estado == "encaramarse", 0.5)
	var apoya := await _manos_llegan(ENCARAMA, dz)
	comprobar("encaramándose, el elfo apoya las manos", dz._estado == "encaramarse" and apoya, _manos_de(dz))
	await seg(1.0)
	dz.queue_free()


func _manos_de(dz: Disfraz) -> Array:
	var sk := dz.modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var r := []
	for h in ["LeftHand", "RightHand"]:
		r.append(sk.global_transform * sk.get_bone_global_pose(sk.find_bone(h)).origin)
	return r


# una casa del pueblo de verdad: se agarra al alero (colgado o encaramándose, según lo que alcance), se sube al tejado, se
# queda quieto en el faldón y anda por él hacia la cumbrera
func _tejado() -> void:
	var casa := (load(CASA) as PackedScene).instantiate() as Node3D
	casa.position = Vector3(X_CASA, 0.0, Z_CASA)
	casa.rotation.y = -PI / 2.0
	juego.add_child(casa)
	await seg(0.3)
	var z_alero := Z_CASA + ALERO
	var q := PhysicsRayQueryParameters3D.create(Vector3(X_CASA, 6.0, z_alero - 0.03), Vector3(X_CASA, 0.5, z_alero - 0.03))
	var r := v.get_world_3d().direct_space_state.intersect_ray(q)
	comprobar("la casa tiene el alero donde se espera", not r.is_empty() and r.normal.y < 0.8, r)
	if r.is_empty():
		return
	var t: float = r.position.y
	print("alero a %.2f m, normal %s" % [t, r.normal])
	var agarrado := await _saltar_contra(X_CASA, -1, 0.1, false, z_alero)
	if v.altura_salto + float(d.canto_m) + Bordillos.HOLGURA < t:     # con un salto no llega: el doble salto (Cupido)
		print("con un salto no llega: doble salto")
		await _esperar(func() -> bool: return v.velocity.y < 0.5, 1.0)
		await pulsar_tecla(KEY_SPACE)
	agarrado = await _esperar(func() -> bool: return v.en_bordillo(), 2.5)
	tecla(KEY_W, false)
	comprobar("saltando contra el alero se agarra", agarrado, [Personaje.Fase.keys()[v.fase], v.global_position])
	if not agarrado:
		return
	var como := "colgado" if v.fase == Personaje.Fase.COLGADO else String(v._trepa_anim)
	print("en el alero: ", como)
	comprobar("mirando al tejado", absf(angle_difference(v.modelo.rotation.y, PI)) < 0.1, v.modelo.rotation.y)
	if v.fase == Personaje.Fase.COLGADO:
		await seg(0.6)
		comprobar("colgado del alero, las manos en el borde", _manos_en(t, [], z_alero), _manos())
		await foto("tejado_colgado")
		tecla(KEY_SPACE, true)
		await _esperar(func() -> bool: return v.fase == Personaje.Fase.SUBIENDO, 0.3)
		tecla(KEY_SPACE, false)
		comprobar("Espacio: se sube al tejado", v.fase == Personaje.Fase.SUBIENDO, Personaje.Fase.keys()[v.fase])
	await _secuencia("tejado_subir", 6, 0.15)
	var arriba := await _esperar(func() -> bool: return v.fase == Personaje.Fase.SUELO, 2.0)
	await seg(0.4)
	var pies := v.global_position
	comprobar("acaba de pie en el tejado", arriba and v.is_on_floor() and pies.y > t + 0.1 and pies.z < z_alero, [Personaje.Fase.keys()[v.fase], pies, v.is_on_floor()])
	await seg(1.5)
	comprobar("y no resbala por el faldón", v.global_position.distance_to(pies) < 0.05 and v.is_on_floor(), v.global_position - pies)
	await foto("tejado_arriba")
	tecla(KEY_W, true)
	await seg(1.2)
	tecla(KEY_W, false)
	await seg(0.3)
	comprobar("anda tejado arriba, hacia la cumbrera", v.global_position.y > pies.y + 0.5 and v.global_position.z < pies.z - 0.5,
		v.global_position - pies)
	await foto("tejado_cumbrera")
	casa.queue_free()
