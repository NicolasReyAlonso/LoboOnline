# Prueba de la poción verde de la bruja (Veneno) y del selector de pociones (PocionesHud): recoge hasta 3, se eligen con la
# rueda y tocándolas saltando las que no tiene, envenena a quien pille menos a ella, quita 30 en 15 s sin cortarle nada,
# otra dosis vuelve a contar sin sumarse, la azul lo quita (lanzada y bebida), con escudo no entra, puede matar, y a la
# pareja de Cupido le duele igual.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_veneno.tscn     # vale con --headless
# Con -- --wp-fotos=CARPETA (y pantalla) guarda fotos del selector y del veneno.
extends Node

const SITIO := Vector3(-6, 0, -14)

var fallos := 0
var juego: Node3D
var v: Bruja
var otro: Personaje
var lejos: Personaje
var fotos := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wp-fotos="):
			fotos = a.trim_prefix("--wp-fotos=")
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await pasos(30)
	for f in FichaPersonaje.todas():
		if f.nombre == "Bruja":
			juego.jugar(f)
	await pasos(20)
	v = juego.personaje as Bruja
	v.recolocar(Transform3D(Basis.IDENTITY, SITIO))
	otro = _poner(SITIO + Vector3(0, 0, 5.0))
	lejos = _poner(SITIO + Vector3(-7.0, 0, 5.0))
	await pasos(30)
	await _selector()
	await _veneno()
	await _cura_y_escudo()
	await _muerte()
	print("FALLOS ", fallos)
	get_tree().quit()


func _selector() -> void:
	var hud: PocionesHud = juego.marcador.get_node_or_null(^"PocionesHud")
	comprobar("la bruja tiene su selector en la pantalla", hud != null and hud.visible)
	if hud == null:
		return
	await pulsar(&"arma_siguiente")
	comprobar("sin más pociones, sigue la roja", v.pocion == "roja" and not v.usa_rueda(), v.pocion)
	v.elegir("verde")
	comprobar("no se puede elegir una que no tiene", v.pocion == "roja", v.pocion)
	await foto("selector_vacio")
	for k in 3:
		comprobar("recoge la verde %d" % (k + 1), v.recoger(&"veneno") and v.venenos == k + 1, v.venenos)
	comprobar("la cuarta no le cabe", not v.puede_recoger(&"veneno") and not v.recoger(&"veneno") and v.venenos == 3, v.venenos)
	comprobar("las azules van aparte", v.puede_recoger(&"vitalidad") and v.vitalidades == 0)
	comprobar("solo la bruja recoge veneno", not otro.puede_recoger(&"veneno"))
	await pulsar(&"arma_siguiente")
	comprobar("la rueda salta la azul, que no tiene", v.pocion == "verde", v.pocion)
	await pulsar(&"arma_siguiente")
	comprobar("y vuelve a la roja", v.pocion == "roja", v.pocion)
	v.recoger(&"vitalidad")
	v.recoger(&"vitalidad")
	var orden := []
	for k in 3:
		await pulsar(&"arma_siguiente")
		orden.append(v.pocion)
	comprobar("con las tres: azul, verde, roja", orden == ["azul", "verde", "roja"], orden)
	await pulsar(&"arma_anterior")
	comprobar("hacia atrás: verde", v.pocion == "verde", v.pocion)
	await pasos(40)
	comprobar("cada botella en su sitio", Bruja.POCIONES.all(func(c: String) -> bool:
		return hud.pocion_en(hud.sitio(Bruja.POCIONES.find(c))[0]) == c))
	comprobar("caben en el panel", Bruja.POCIONES.all(func(c: String) -> bool:
		return Rect2(Vector2.ZERO, hud.size).has_point(hud.sitio(Bruja.POCIONES.find(c))[0])), hud.size)
	var toque := InputEventScreenTouch.new()
	toque.pressed = true
	toque.position = hud.sitio(1)[0]
	hud._gui_input(toque)
	comprobar("tocando la azul, la elige", v.pocion == "azul", v.pocion)
	comprobar("la cuenta de cada una", [hud.cuenta("roja"), hud.cuenta("azul"), hud.cuenta("verde")] == ["sin fin", "2 / 3", "3 / 3"])
	for c in Bruja.POCIONES:
		comprobar("la imagen de la %s" % c, PocionesHud.icono(c) != null and PocionesHud.icono(c).get_size() == Vector2(160, 220))
	v.elegir("verde")
	await pasos(30)
	await foto("selector")


func _veneno() -> void:
	ReglasPartida.danio = ReglasPartida.DANIO              # como en una partida: el veneno no se rebaja
	var desde := v.vida
	otro._parado_t = 0.0
	_romper("verde", otro.global_position + Vector3(0.5, 0, 0))
	await hasta(func() -> bool: return otro.veneno != null, 2.0)
	await foto("estallido_verde")
	comprobar("envenena a quien pilla", otro.veneno != null)
	comprobar("gasta una", v.venenos == 2, v.venenos)
	comprobar("al que está lejos, no", lejos.veneno == null)
	comprobar("de golpe no quita nada", is_equal_approx(otro.vida, 100.0), otro.vida)
	await hasta(func() -> bool: return otro.veneno.tiempo > 5.05, 6.0)
	comprobar("a los 5 s ha quitado 10", is_equal_approx(otro.vida, 90.0), otro.vida)
	comprobar("ni aturde ni derriba", not otro.esta_aturdido() and not otro.esta_derribado())
	if fotos != "":
		var cam := Camera3D.new()
		add_child(cam)
		cam.look_at_from_position(otro.global_position + Vector3(1.6, 1.5, -3.0), otro.global_position + Vector3.UP)
		cam.make_current()
		await foto("envenenado")
		cam.queue_free()
	await hasta(func() -> bool: return otro.veneno == null, 11.0)
	comprobar("a los 15 s, 30 en total, y se acaba", is_equal_approx(otro.vida, 70.0) and otro.veneno == null, otro.vida)
	await seg(2.0)
	comprobar("y ya no quita más", is_equal_approx(otro.vida, 70.0), otro.vida)
	# a sus pies: a ella no
	_romper("verde", v.global_position + Vector3(0.6, 0, 0.6))
	await seg(1.5)
	comprobar("a la bruja no la envenena la suya", v.veneno == null and is_equal_approx(v.vida, desde), v.vida)
	# otra dosis: vuelve a contar, no se suma
	otro.vida = 100.0
	v.efecto(otro, &"envenenar", [15.0, 30.0])
	await seg(10.1)
	v.efecto(otro, &"envenenar", [15.0, 30.0])
	comprobar("otra dosis vuelve a contar 15 s", otro.veneno.queda() > 14.9 and is_equal_approx(otro.vida, 80.0), [otro.veneno.queda(), otro.vida])
	await seg(5.1)
	comprobar("sin sumarse: 2 por segundo", is_equal_approx(otro.vida, 70.0), otro.vida)
	otro.recolocar(otro.global_transform)
	comprobar("al recolocarlo se le quita", otro.veneno == null)
	ReglasPartida.danio = 1.0


func _cura_y_escudo() -> void:
	otro.vida = 60.0
	v.efecto(otro, &"envenenar", [15.0, 30.0])
	v.vitalidades = 2
	_romper("azul", otro.global_position + Vector3(0.5, 0, 0))
	await hasta(func() -> bool: return otro.veneno == null, 2.0)
	comprobar("la azul lanzada quita el veneno y cura", otro.veneno == null and otro.vida > 95.0, otro.vida)
	otro.vida = otro.vida_maxima
	v.efecto(otro, &"envenenar", [15.0, 30.0])
	_romper("azul", otro.global_position + Vector3(0.5, 0, 0))
	await hasta(func() -> bool: return otro.veneno == null, 0.9)
	comprobar("también con la vida llena", otro.veneno == null)
	# bebida, envenenada por otro
	v.recolocar(v.global_transform)
	await pasos(30)
	v.vitalidades = 1
	otro.efecto(v, &"envenenar", [15.0, 30.0])
	comprobar("envenenada, puede beber aunque tenga la vida llena", v.veneno != null and v.puede_beber())
	juego.marcador.mostrar(v)
	comprobar("el marcador lo avisa", juego.marcador._vida_texto.text.contains("veneno"), juego.marcador._vida_texto.text)
	v.beber()
	await seg(2.0)
	comprobar("bebida lo quita", v.veneno == null and v.vitalidades == 0, [v.veneno, v.vitalidades])
	Escudo.poner(otro, 60.0, 5.0)
	v.efecto(otro, &"envenenar", [15.0, 30.0])
	comprobar("con escudo no entra", otro.veneno == null)
	otro.escudo.quitar()
	# la pareja de Cupido
	otro.vida = 100.0
	lejos.vida = 100.0
	Vinculo.unir(otro, lejos, v)
	v.efecto(otro, &"envenenar", [15.0, 30.0])
	await seg(3.1)
	comprobar("a su pareja le duele igual", is_equal_approx(otro.vida, 94.0) and is_equal_approx(lejos.vida, 94.0), [otro.vida, lejos.vida])
	otro.vinculo.quitar()
	otro.veneno.quitar()


func _muerte() -> void:
	var diana := Diana.new()
	juego.add_child(diana)
	diana.global_position = SITIO + Vector3(4.0, 0.1, 0)
	await pasos(10)
	v.efecto(diana, &"envenenar", [15.0, 30.0])
	await seg(2.1)
	comprobar("a los muñecos también", is_equal_approx(diana.vida, 96.0), diana.vida)
	diana.vida = 1.0
	await seg(1.1)
	comprobar("y los tumba", diana.esta_derribado() and diana.veneno == null, diana.vida)
	ReglasPartida.a_muerte = true
	otro.vida = 3.0
	v.efecto(otro, &"envenenar", [15.0, 30.0])
	await seg(2.2)
	comprobar("puede matar, y cuenta como de la bruja", otro.muerto and otro.asesino == v and otro.veneno == null, [otro.vida, otro.asesino])
	ReglasPartida.a_muerte = false


# la bruja suelta una poción "cual" que cae en "donde"
func _romper(cual: String, donde: Vector3) -> void:
	v._soltar_pocion(donde + Vector3.UP * 1.0, Vector3.DOWN * 3.0, cual)


func _poner(donde: Vector3) -> Personaje:
	var p := (load("res://personajes/cazador/cazador.tscn") as PackedScene).instantiate() as Personaje
	p.controlable = false
	juego.add_child(p)
	p.recolocar(Transform3D(Basis(Vector3.UP, PI), donde))
	return p


func pulsar(accion: StringName) -> void:
	for si: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = accion
		e.pressed = si
		Input.parse_input_event(e)
		await pasos(2)


func foto(nombre: String) -> void:
	if fotos == "" or DisplayServer.get_name() == "headless":
		return
	await pasos(20)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(fotos.path_join(nombre + ".png"))


func hasta(que: Callable, s: float) -> void:
	for i in roundi(s * 60.0):
		if que.call():
			return
		await get_tree().physics_frame


func seg(s: float) -> void:
	await pasos(roundi(s * 60.0))


func pasos(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func comprobar(que: String, ok: bool, dato: Variant = null) -> void:
	if not ok:
		fallos += 1
	print("PRUEBA %s %s%s" % ["ok   " if ok else "FALLA", que, "" if ok or dato == null else "  (%s)" % [dato]])
