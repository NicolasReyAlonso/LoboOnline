# Prueba del mazo de la vidente (Mazo, MazoHud): la mano (empieza con 5, hasta 10, cada noche dos más, recoger cartas
# sueltas), elegir con la rueda y tocando el mazo, lanzar gasta la elegida, y lo que hace cada tipo al clavarse: daño
# (12), resbalón (ragdoll 3 s sin perder vida ni levantarse curado, y le siguen dando), aturdir (5 s), revelación (la
# señal inspeccion) y teletransporte (al pie de la pared; a un personaje, se cambian de sitio). Con ventana guarda fotos
# del mazo en la pantalla y de los efectos.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_mazo.tscn -- <carpeta de fotos>     # vale con --headless
extends Node

const SITIO := Vector3(-6, 0, -14)

var out := ""
var fallos := 0
var juego: Node3D
var v: Vidente
var otro: Personaje
var muro: StaticBody3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and DisplayServer.get_name() != "headless":
		out = args[0]
		DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await pasos(30)
	for f in FichaPersonaje.todas():
		if f.nombre == "Vidente":
			juego.jugar(f)
	await pasos(20)
	v = juego.personaje as Vidente
	v.recolocar(Transform3D(Basis.IDENTITY, SITIO))
	await pasos(20)

	await _mano()
	await _hud()
	_poner_muro()
	otro = (load("res://personajes/cazador/cazador.tscn") as PackedScene).instantiate()
	otro.controlable = false
	juego.add_child(otro)
	await _tipos()
	print("FALLOS ", fallos)
	get_tree().quit()


func _mano() -> void:
	comprobar("empieza con 5 cartas, de tipos del mazo", v.cartas == 5 and v.mano.size() == 5
		and v.mano.all(func(t: StringName) -> bool: return Mazo.TIPOS.has(t)), v.mano)
	comprobar("y en el marcador: Cartas 5 / 10", v.municion() == "Cartas  5 / 10", v.municion())
	var cuantas := {}
	var azar := RandomNumberGenerator.new()
	azar.seed = 7
	for i in 4000:
		var t := Mazo.al_azar(azar)
		cuantas[t] = int(cuantas.get(t, 0)) + 1
	var bien := true
	for t: StringName in Mazo.PROBABILIDAD:
		bien = bien and absf(cuantas.get(t, 0) / 40.0 - Mazo.PROBABILIDAD[t]) < 3.0
	comprobar("salen con sus probabilidades", bien, cuantas)
	v.nueva_noche()
	comprobar("al anochecer, dos más", v.cartas == 7, v.cartas)
	comprobar("una suelta se puede recoger", v.puede_recoger(&"carta") and v.recoger(&"carta") and v.cartas == 8, v.cartas)
	v.nueva_noche()
	v.nueva_noche()
	comprobar("como mucho 10", v.cartas == 10 and v.mano.size() == 10, v.cartas)
	comprobar("con 10 ya no recoge", not v.puede_recoger(&"carta") and not v.recoger(&"carta"))
	comprobar("ni la bola de cristal (ya no existe)", not v.puede_recoger(&"bola"))
	# elegir con la rueda
	v.seleccion = 0
	var e := InputEventAction.new()
	e.action = &"arma_siguiente"
	e.pressed = true
	Input.parse_input_event(e)
	await pasos(2)
	comprobar("rueda: la siguiente", v.seleccion == 1, v.seleccion)
	e = InputEventAction.new()
	e.action = &"arma_anterior"
	e.pressed = true
	Input.parse_input_event(e)
	await pasos(2)
	e = InputEventAction.new()
	e.action = &"arma_anterior"
	e.pressed = true
	Input.parse_input_event(e)
	await pasos(2)
	comprobar("y da la vuelta", v.seleccion == 9, v.seleccion)
	# lanzar gasta la elegida
	v.seleccion = 3
	var cual := v.mano[3]
	var antes := v.mano.duplicate()
	v._lanzar()
	antes.remove_at(3)
	comprobar("lanzar gasta la elegida (%s)" % cual, v._lanzando == cual and v.mano == antes and v.cartas == 9, [v._lanzando, v.mano])
	await pasos(40)


func _hud() -> void:
	var hud: MazoHud = juego.marcador.get_node_or_null(^"MazoHud")
	comprobar("el mazo está en la pantalla", hud != null and hud.is_visible_in_tree())
	if hud == null:
		return
	await pasos(30)
	v.seleccion = 2
	v.mano_cambiada.emit()
	await pasos(30)
	var s: Array = hud.sitio(2, v.mano.size())
	var c4: Array = hud.sitio(4, v.mano.size())
	comprobar("la elegida va levantada y más grande", (s[0] as Vector2).y < (c4[0] as Vector2).y - 20.0 and s[2] > 1.0, [s, c4])
	comprobar("y dice cuál es", hud._texto.text == Mazo.nombre(v.elegida()), hud._texto.text)
	await foto("mazo")
	# tocar una carta la elige
	var toque := InputEventScreenTouch.new()
	toque.pressed = true
	toque.position = hud.get_global_transform() * ((hud._sitios[6][0] as Vector2) + Vector2(0, 20))
	hud._gui_input(_local(hud, toque))
	await pasos(20)
	comprobar("tocándola se elige", v.seleccion == 6, v.seleccion)
	await foto("mazo_tocada")
	v.mano.clear()
	v._dar_cartas(1)
	v.seleccion = 0
	await pasos(20)
	await foto("mazo_una")


func _local(c: Control, e: InputEventScreenTouch) -> InputEventScreenTouch:
	var l := e.duplicate() as InputEventScreenTouch
	l.position = c.get_global_transform().affine_inverse() * e.position
	return l


func _poner_muro() -> void:
	muro = StaticBody3D.new()
	muro.name = "Muro"
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(4, 3, 0.3)
	forma.shape = caja
	muro.add_child(forma)
	var malla := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = caja.size
	malla.mesh = bm
	muro.add_child(malla)
	juego.add_child(muro)
	muro.global_position = SITIO + Vector3(3.0, 1.5, 8.15)


# lanza una carta de "tipo" desde la vidente hacia "hacia" y espera a que se clave
func _tirar(tipo: StringName, hacia: Vector3) -> void:
	v._lanzando = tipo
	var desde := v.global_position + Vector3(0.0, 1.35, 0.3)
	v._soltar_carta(desde, (hacia - desde).normalized())
	await pasos(25)


func _colocar_otro(donde: Vector3) -> void:
	otro.recolocar(Transform3D(Basis(Vector3.UP, PI), donde))
	await pasos(15)


func _tipos() -> void:
	v.recolocar(Transform3D(Basis.IDENTITY, SITIO))
	await pasos(15)
	var delante := SITIO + Vector3(0, 0, 3.0)
	# daño
	await _colocar_otro(delante)
	otro.vida = otro.vida_maxima
	await _tirar(&"danio", otro.global_position + Vector3.UP * 1.2)
	comprobar("daño: le quita 12", is_equal_approx(otro.vida, otro.vida_maxima - 12.0 * ReglasPartida.danio), otro.vida)
	await pasos(60)
	# aturdir
	await _colocar_otro(delante)
	await _tirar(&"aturdir", otro.global_position + Vector3.UP * 1.2)
	comprobar("aturdir: aturdido y sin daño", otro.esta_aturdido() and is_equal_approx(otro.vida, otro.vida_maxima - 12.0 * ReglasPartida.danio), otro.vida)
	await seg(4.5)
	comprobar("a los 4,5 s sigue aturdido", otro.esta_aturdido())
	await seg(0.8)
	comprobar("a los 5,3 s ya no", not otro.esta_aturdido())
	# resbalón
	await _colocar_otro(delante)
	otro.vida = 60.0
	await _tirar(&"resbalo", otro.global_position + Vector3.UP * 1.0)
	comprobar("resbalón: al suelo (ragdoll), sin perder vida", otro.esta_resbalado() and otro.esta_derribado() and is_equal_approx(otro.vida, 60.0), [otro.esta_resbalado(), otro.vida])
	await pasos(10)
	await foto("resbalon")
	otro.recibir_golpe(10.0, Vector3.ZERO, v)
	comprobar("tirado, le siguen dando", is_equal_approx(otro.vida, 60.0 - 10.0 * ReglasPartida.danio), otro.vida)
	await seg(2.0)
	comprobar("a los 2 s sigue en el suelo", otro.esta_derribado())
	await seg(1.4)
	comprobar("a los 3 s se levanta, sin curarse", not otro.esta_derribado() and not otro.esta_resbalado()
		and is_equal_approx(otro.vida, 60.0 - 10.0 * ReglasPartida.danio), [otro.esta_derribado(), otro.vida])
	await seg(2.5)
	otro.vida = otro.vida_maxima
	# revelación
	await _colocar_otro(delante)
	var vistos: Array = []
	v.inspeccion.connect(func(o: Personaje) -> void: vistos.append(o))
	await _tirar(&"revelar", otro.global_position + Vector3.UP * 1.2)
	comprobar("revelación: lo enseña (inspeccion), sin daño", vistos == [otro] and is_equal_approx(otro.vida, otro.vida_maxima), [vistos, otro.vida])
	await pasos(30)
	# teletransporte a la pared
	var pared := Vector3(SITIO.x + 3.0, 1.2, muro.global_position.z - 0.15)
	var clavo: Array = []
	var f := func(p: Vector3, n: Vector3, _q: Node) -> void: clavo.append_array([p, n])
	v.carta_clavada.connect(f)
	await _tirar(&"teleporte", pared)
	v.carta_clavada.disconnect(f)
	await pasos(2)
	var pie := Vector3.INF
	if clavo.size() == 2:
		pie = clavo[0] as Vector3
		pie.y = 0.0
	var lejos := Vector2(v.global_position.x - pie.x, v.global_position.z - pie.z)
	comprobar("teletransporte: aparece al pie de donde da, de su lado (a %.2f m)" % lejos.length(), clavo.size() == 2
		and lejos.length() > 0.3 and lejos.length() < 0.7 and lejos.dot(Vector2(clavo[1].x, clavo[1].z)) > 0.0
		and v.global_position.y < 0.3, [v.global_position, clavo])
	await pasos(4)
	await foto("teleporte_pared")
	await pasos(40)
	comprobar("y se queda de pie en el suelo", v.fase == Personaje.Fase.SUELO and v.global_position.y < 0.1, [Personaje.Fase.keys()[v.fase], v.global_position])
	# teletransporte a un personaje: se cambian
	v.recolocar(Transform3D(Basis.IDENTITY, SITIO))
	await _colocar_otro(SITIO + Vector3(-2.0, 0, 4.0))
	var mia := v.global_position
	var suya := otro.global_position
	await _tirar(&"teleporte", otro.global_position + Vector3.UP * 1.2)
	await pasos(3)
	comprobar("teletransporte a un personaje: se cambian de sitio", v.global_position.distance_to(suya) < 0.3
		and otro.global_position.distance_to(mia) < 0.3, [v.global_position, suya, otro.global_position, mia])
	await pasos(60)
	await _teleporte_tejado()


# teletransporte a un tejado (una cubierta a 45°, como las del pueblo): aparece encima, de pie, sin resbalar ni quedarse fuera
func _teleporte_tejado() -> void:
	v.recolocar(Transform3D(Basis.IDENTITY, SITIO))
	await pasos(20)
	var tejado := StaticBody3D.new()
	tejado.name = "Tejado"
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(6, 0.3, 6)
	forma.shape = caja
	tejado.add_child(forma)
	juego.add_child(tejado)
	tejado.global_transform = Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(45.0)), SITIO + Vector3(-4.0, 2.2, 6.0))
	await pasos(5)
	var normal := tejado.global_basis * Vector3.UP
	var clavo: Array = []
	var f := func(p: Vector3, n: Vector3, _q: Node) -> void: clavo.append_array([p, n])
	v.carta_clavada.connect(f)
	await _tirar(&"teleporte", tejado.global_position + normal * 0.15)
	v.carta_clavada.disconnect(f)
	comprobar("la carta se clava en el tejado", clavo.size() == 2 and (clavo[1] as Vector3).y > 0.5, clavo)
	await pasos(4)
	var cerca: bool = clavo.size() == 2 and v.global_position.distance_to(clavo[0] as Vector3) < 1.0
	comprobar("teletransporte a un tejado: aparece encima, junto a la carta", cerca and v.global_position.y > 1.0, [v.global_position, clavo])
	await foto("teleporte_tejado")
	await pasos(60)
	comprobar("y se queda de pie en el tejado", v.fase == Personaje.Fase.SUELO and v.global_position.y > 1.0 and v.is_on_floor(),
		[Personaje.Fase.keys()[v.fase], v.global_position, v.is_on_floor()])
	tejado.queue_free()
	await pasos(2)


func foto(nombre: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(nombre + ".png"))


func seg(s: float) -> void:
	await pasos(roundi(s * 60.0))


func pasos(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func comprobar(que: String, ok: bool, dato: Variant = null) -> void:
	if not ok:
		fallos += 1
	print("  %s  %s%s" % ["ok   " if ok else "FALLA", que, "" if ok or dato == null else "  (%s)" % [dato]])
