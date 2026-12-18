# Prueba de la escoba en la escena de juego: apuntar, montar, volar, bajarse en alto y en el suelo, durabilidad, rotura y
# reaparición, el menú volando y reiniciar. Guarda fotos y dice qué falla.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_escoba.tscn -- <carpeta de fotos>
extends "res://pruebas/automaticas/prueba_juego.gd"

var p: Bruja
var e1: Escoba
var _n := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_escoba"
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.0)
	var escobas := get_tree().get_nodes_in_group(&"escobas")
	comprobar("hay tres escobas en el mapa", escobas.size() == 3)
	e1 = juego.get_node("Escobas/Escoba1")

	# el lobo la ve pero no puede
	await pulsar_tecla(KEY_ENTER)
	await seg(0.5)
	await junto_a(e1)
	var lobo: Personaje = juego.personaje
	comprobar("lobo apuntando: avisa de que es de la bruja", lobo is Lobo and lobo.aviso().contains("solo la bruja"), lobo.aviso())
	await pulsar_tecla(KEY_E)
	await seg(0.3)
	comprobar("el lobo no monta", e1.estado == Escoba.Estado.LIBRE)

	await boton(JOY_BUTTON_START)
	await boton(JOY_BUTTON_DPAD_DOWN)
	await boton(JOY_BUTTON_A)
	await seg(0.5)
	p = juego.personaje as Bruja
	comprobar("jugando con la bruja", p != null and p.controlable)

	# sin apuntar no hay aviso ni se monta
	await junto_a(e1)
	juego.camara._yaw += PI
	await seg(0.3)
	comprobar("mirando a otro lado no hay aviso", p.aviso() == "", p.aviso())
	await pulsar_tecla(KEY_E)
	await seg(0.2)
	comprobar("ni se monta", p.modo == Bruja.Modo.A_PIE)

	await junto_a(e1)
	comprobar("apuntando: aviso de montar", p.aviso().contains("montar"), p.aviso())
	await foto("apunta")
	await pulsar_tecla(KEY_E)
	comprobar("E: empieza a montar", p.modo == Bruja.Modo.MONTANDO and e1.estado == Escoba.Estado.OCUPADA, p.modo)
	var salto := 0.0
	var antes := p._pose_escoba().origin
	var visto := e1.cuerpo.global_position
	for i in 18:
		await seg(0.1)
		var ahora: Vector3 = e1.cuerpo.global_position if e1.cuerpo.visible else p.animador.escoba.global_transform * Escoba.PIVOTE
		salto = maxf(salto, ahora.distance_to(visto))
		visto = ahora
		if i in [1, 3, 5, 7, 10, 13]:
			await foto("monta_%02d" % i)
	comprobar("la escoba llega sin saltos (m en 0,1 s)", salto < 0.75, salto)
	comprobar("montada: volando", p.modo == Bruja.Modo.VOLANDO and p.animador.escoba.visible and not e1.cuerpo.visible, p.modo)
	var y0 := p.global_position.y
	var d0 := e1.durabilidad

	tecla(KEY_SPACE, true)
	await seg(1.5)
	tecla(KEY_SPACE, false)
	comprobar("Espacio sube", p.global_position.y > y0 + 4.0, p.global_position.y)
	await foto("sube")
	await seg(0.4)
	var arriba := p.global_position.y
	tecla(KEY_CTRL, true)
	await seg(0.5)
	tecla(KEY_CTRL, false)
	await seg(0.6)
	var y1 := p.global_position.y
	comprobar("Ctrl baja", y1 < arriba - 0.4 and y1 > 2.0, [arriba, y1])
	tecla(KEY_W, true)
	await seg(1.2)
	comprobar("W: vuela a 6 m/s sin perder altura", absf(p.rapidez - 6.0) < 0.1 and absf(p.global_position.y - y1) < 0.1, [p.rapidez, p.global_position.y])
	await foto("vuela")
	tecla(KEY_SHIFT, true)
	await seg(1.0)
	comprobar("Mayús: a 10 m/s", absf(p.rapidez - 10.0) < 0.1, p.rapidez)
	tecla(KEY_SHIFT, false)
	eje(JOY_AXIS_RIGHT_X, 1.0)
	await seg(0.4)
	await foto("gira")
	eje(JOY_AXIS_RIGHT_X, 0.0)
	tecla(KEY_W, false)
	await seg(1.2)
	comprobar("gasta durabilidad según el tiempo volado", d0 - e1.durabilidad > 5.0 and d0 - e1.durabilidad < 8.0, d0 - e1.durabilidad)
	await foto("quieta_en_el_aire")

	# bajarse en alto (sobre suelo llano: la escoba bajará hasta lo que tenga debajo)
	p.global_position = Vector3(-24.0, maxf(p.global_position.y, 9.0), -20.0)       # a 9 m, para que la caída duela
	await seg(0.5)
	var alto := p.global_position.y
	var queda := e1.durabilidad
	await boton(JOY_BUTTON_X)
	comprobar("X en alto: salta de la escoba", p.modo == Bruja.Modo.A_PIE and p.fase == Personaje.Fase.AIRE and e1.estado == Escoba.Estado.LIBRE)
	await seg(0.35)
	await foto("salta_de_la_escoba")
	await seg(1.5)
	comprobar("cae y aterriza", p.is_on_floor() and p.estado_anim == &"suelo" and p.modo == Bruja.Modo.A_PIE, [p.global_position.y, p.estado_anim])
	var caida := alto - p.global_position.y
	var esperada := maxf(100.0 * clampf((caida - Personaje.CAIDA_SEGURA) / (Personaje.CAIDA_MORTAL - Personaje.CAIDA_SEGURA), 0.0, 1.0), 0.0)
	comprobar("volando no se ha hecho daño, y al saltar desde %.1f m pierde lo de una caída de esa altura (%.0f)" % [caida, esperada],
		absf((100.0 - p.vida) - esperada) < 3.0, [p.vida, esperada])
	p.vida = p.vida_maxima                    # (que no la tumbe para lo que sigue)
	var flota := e1.cuerpo.global_position.y
	comprobar("la escoba se queda flotando en alto", flota > alto, flota)
	await seg(22.0)
	comprobar("pasado un rato ha bajado", absf(e1.cuerpo.global_position.y - Escoba.ALTURA) < 0.15, e1.cuerpo.global_position.y)
	comprobar("y conserva lo que le quedaba", absf(e1.durabilidad - queda) < 0.1, [queda, e1.durabilidad])

	# volver a montar, bajar al suelo y desmontar
	await junto_a(e1)
	await boton(JOY_BUTTON_X)
	await seg(1.8)
	comprobar("vuelve a montar con X", p.modo == Bruja.Modo.VOLANDO, p.modo)
	eje_boton(JOY_BUTTON_A, true)
	await seg(0.25)
	eje_boton(JOY_BUTTON_A, false)
	await seg(0.6)
	comprobar("A sube", p.global_position.y > 0.2, p.global_position.y)
	eje_boton(JOY_BUTTON_B, true)
	await seg(1.0)
	eje_boton(JOY_BUTTON_B, false)
	await seg(0.3)
	comprobar("B baja hasta el suelo", p.global_position.y < 0.05, p.global_position.y)
	await boton(JOY_BUTTON_X)
	for i in 16:
		await seg(0.1)
		if i in [1, 4, 6, 8, 11]:
			await foto("desmonta_%02d" % i)
	comprobar("bajar volando hasta el suelo con B no hace daño", p.vida == p.vida_maxima, p.vida)
	comprobar("desmonta y queda a pie", p.modo == Bruja.Modo.A_PIE and p.estado_anim == &"suelo" and p.animador.actual == "suelo", [p.modo, p.animador.actual])
	comprobar("la escoba queda a su lado", e1.estado == Escoba.Estado.LIBRE and e1.cuerpo.visible and e1.cuerpo.global_position.distance_to(p.global_position) < 2.0,
		e1.cuerpo.global_position - p.global_position)
	await foto("desmontada")
	tecla(KEY_W, true)
	await seg(1.0)
	tecla(KEY_W, false)
	comprobar("y vuelve a trotar", absf(p.rapidez - 2.2) < 0.05, p.rapidez)
	await seg(1.0)

	# se agota
	await junto_a(e1)
	await pulsar_tecla(KEY_E)
	await seg(1.8)
	e1.durabilidad = 1.5
	e1.reaparece_en = 2.0
	tecla(KEY_SPACE, true)
	await seg(1.2)
	await foto("casi_agotada")
	await seg(0.6)
	tecla(KEY_SPACE, false)
	comprobar("agotada: se rompe y cae", e1.estado == Escoba.Estado.ROTA and p.modo == Bruja.Modo.A_PIE and not e1.cuerpo.visible, [e1.estado, p.modo])
	await seg(2.5)
	comprobar("reaparece entera en su sitio", e1.estado == Escoba.Estado.LIBRE and e1.durabilidad == e1.duracion
		and e1.global_position.distance_to(Vector3(1.4, 0, 3.2)) < 0.01, [e1.estado, e1.global_position])

	# el menú volando
	await junto_a(e1)
	await pulsar_tecla(KEY_E)
	await seg(1.8)
	tecla(KEY_SPACE, true)
	await seg(1.0)
	tecla(KEY_SPACE, false)
	await seg(0.8)
	var sitio := p.global_position
	var dur := e1.durabilidad
	await boton(JOY_BUTTON_START)
	await seg(1.0)
	await boton(JOY_BUTTON_DPAD_UP)
	await seg(1.0)
	comprobar("menú volando: el otro se enseña en el suelo", juego.personaje is Lobo and juego.personaje.global_position.y < 0.2, juego.personaje.global_position)
	await foto("menu_volando")
	await boton(JOY_BUTTON_B)
	await seg(0.5)
	comprobar("al volver sigue volando donde estaba", juego.personaje == p and p.modo == Bruja.Modo.VOLANDO
		and p.global_position.distance_to(sitio) < 0.2, p.global_position - sitio)
	comprobar("el menú no gasta escoba", dur - e1.durabilidad < 0.8, dur - e1.durabilidad)

	# reiniciar volando
	await pulsar_tecla(KEY_BACKSPACE)
	await seg(0.8)
	comprobar("Retroceso: a pie en el inicio y la escoba en su sitio", p.modo == Bruja.Modo.A_PIE and p.global_position.length() < 0.2
		and e1.estado == Escoba.Estado.LIBRE and e1.durabilidad == e1.duracion, [p.modo, p.global_position, e1.estado])
	await foto("reiniciada")

	# cambiar de personaje volando
	await junto_a(e1)
	await pulsar_tecla(KEY_E)
	await seg(1.8)
	await boton(JOY_BUTTON_START)
	await boton(JOY_BUTTON_DPAD_UP)
	await boton(JOY_BUTTON_A)
	await seg(1.0)
	comprobar("elegir otro volando: la escoba queda libre", juego.personaje is Lobo and e1.estado == Escoba.Estado.LIBRE and e1.cuerpo.visible, e1.estado)
	var cuantos := juego.get_children().filter(func(n): return n is Personaje).size()
	comprobar("y solo queda un personaje en la escena", cuantos == 1, cuantos)

	print("FALLOS ", fallos)
	get_tree().quit()


func eje_boton(i: int, si: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = i
	e.pressed = si
	Input.parse_input_event(e)


## Pone al personaje a dos metros de la escoba y la cámara apuntándola.
func junto_a(cual: Escoba) -> void:
	var q: Personaje = juego.personaje
	var donde := cual.cuerpo.global_position + Vector3(-1.6, 0, -1.3)
	donde.y = cual.global_position.y
	q.recolocar(Transform3D(Basis.IDENTITY, donde))
	await seg(0.8)
	var d := cual.cuerpo.global_position - (q.global_position + Vector3.UP * q.ficha.camara_altura)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE      # que el ratón de verdad no mueva la cámara durante la prueba
	juego.camara._yaw = atan2(-d.x, -d.z)
	juego.camara._pitch = atan2(d.y, Vector2(d.x, d.z).length())
	await seg(0.8)
