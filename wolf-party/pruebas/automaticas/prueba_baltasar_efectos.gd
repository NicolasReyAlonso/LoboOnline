# Prueba de los efectos de Baltasar: la estela de la cabeza del bastón (sale solo mientras barre, en los dos bastonazos, y se
# va), el chispazo en quien recibe, y el escudo: el escudito de oro que vuela hasta el aliado (con su luz y su cola), el
# destello al llegar y al ponérselo él mismo. Guarda fotos y secuencias para mirarlas.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_baltasar_efectos.tscn -- <carpeta de fotos>
# Sin ventana (--headless) comprueba lo mismo, pero sin fotos.
extends "res://pruebas/automaticas/prueba_baltasar.gd"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_baltasar_efectos"
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.0)
	for i in 6:
		await boton(JOY_BUTTON_DPAD_DOWN)
	await boton(JOY_BUTTON_A)
	await seg(1.0)
	v = juego.personaje as Baltasar
	if v == null:
		comprobar("jugando con Baltasar", false, juego.personaje)
		print("FALLOS ", fallos)
		get_tree().quit()
		return
	v.bastonazo_dado.connect(func(cual, _p, a): dados.append([cual, a]))
	v.escudo_puesto.connect(func(e: Escudo) -> void: puestos.append(e.quien))
	await _baston()
	await _escudo()
	print("FALLOS ", fallos)
	get_tree().quit()


func _vigilar(s: float, mira: Callable) -> Dictionary:
	var visto := {}
	var t := 0.0
	while t < s:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		for k in mira.call():
			visto[k] = true
	return visto


func _baston() -> void:
	var lobo: Lobo = (load("res://personajes/lobo/lobo.tscn") as PackedScene).instantiate()
	lobo.controlable = false
	juego.add_child(lobo)
	colocar(SITIO, 0.0)
	lobo.recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3(0, 0, 1.6)))
	lobo.modelo.rotation.y = PI
	await seg(0.8)
	comprobar("antes de pegar, sin estela", not v.estela.se_ve())
	dados.clear()
	await boton_raton(MOUSE_BUTTON_LEFT)
	var visto := await _vigilar(0.9, func() -> Array:
		var r := []
		var tramo: Array = EfectosBaltasar.BARRE.get(v.accion, [])
		if v.estela.se_ve():
			r.append("estela")
			if v.accion == "bastonazo" and v._t < float(EfectosBaltasar.BARRE["bastonazo"][0]) - 0.03:
				r.append("antes")
		if juego.find_child("ChispazoBaston", true, false):
			r.append("chispazo")
		return r)
	comprobar("bastonazo: la estela sale mientras barre, no antes", visto.has("estela") and not visto.has("antes"), visto)
	comprobar("le da al lobo, con chispazo", dados.size() == 1 and dados[0][1] == [lobo] and visto.has("chispazo"), [dados, visto])
	await seg(0.5)
	comprobar("la estela se va", not v.estela.se_ve())
	# el de vuelta
	await seg(0.6)
	lobo.recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3(0, 0, 1.6)))
	await seg(0.5)
	dados.clear()
	await boton_raton(MOUSE_BUTTON_LEFT)
	await seg(0.42)
	await boton_raton(MOUSE_BUTTON_LEFT)
	visto = await _vigilar(0.6, func() -> Array:
		return ["estela"] if v.accion == "bastonazo_vuelta" and v.estela.se_ve() else [])
	comprobar("el de vuelta también deja estela", visto.has("estela") and dados.size() == 2 and dados[1][0] == 2, [visto, dados])
	await seg(1.5)
	# fotos de lado
	lobo.recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3(0, 0, 1.6)))
	await seg(0.6)
	await boton_raton(MOUSE_BUTTON_LEFT)
	await grabar_lado("baston_estela", 0.5, lobo)
	await seg(0.1)
	await boton_raton(MOUSE_BUTTON_LEFT)
	await grabar_lado("baston_vuelta_estela", 0.45, lobo)
	lobo.queue_free()
	await seg(1.0)


func _escudo() -> void:
	var lobo: Lobo = (load("res://personajes/lobo/lobo.tscn") as PackedScene).instantiate()
	lobo.ficha = load("res://personajes/lobo/ficha.tres")
	lobo.controlable = false
	juego.add_child(lobo)
	lobo.recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3(0, 0, 8)))
	colocar(SITIO, 0.0)
	v.mana = 100.0
	v._espera = 0.0
	await seg(0.6)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.8)
	await mirar_a(lobo)
	await seg(0.4)
	puestos.clear()
	await boton_raton(MOUSE_BUTTON_LEFT)
	var lejos := [0.0]                   # en un array: la lambda no cambia variables de fuera
	var visto := await _vigilar(1.4, func() -> Array:
		var r := []
		var vuela := juego.find_child("EscudoVolando", true, false) as Node3D
		if vuela:
			r.append("vuela")
			if vuela.find_child("Cola", false, false) and vuela.find_children("*", "OmniLight3D", false, false).size() == 1:
				r.append("luz y cola")
			lejos[0] = maxf(lejos[0], vuela.global_position.distance_to(v.global_position))
		if juego.find_child("DestelloEscudo", true, false):
			r.append("destello")
			if puestos.has(lobo):
				r.append("destello y escudo")
		return r)
	comprobar("el escudito vuela hasta el lobo, con luz y cola", visto.has("vuela") and visto.has("luz y cola") and lejos[0] > 4.0,
		[visto, lejos])
	comprobar("al llegar, el destello y el escudo puesto", visto.has("destello y escudo") and puestos == [lobo], [visto, puestos])
	comprobar("y el escudito ya no está", juego.find_child("EscudoVolando", true, false) == null)
	await seg(0.8)
	comprobar("el destello se va", juego.find_child("DestelloEscudo", true, false) == null)
	# las fotos del vuelo, desde un lado
	await seg(1.0)
	v._espera = 0.0
	v.mana = 100.0
	await mirar_a(lobo)
	await boton_raton(MOUSE_BUTTON_LEFT)
	for i in 6:
		await retrato_de("escudo_vuela_%d" % i, Vector3(-4.5, 2.2, 4.0))
		await seg(0.08)
	raton(MOUSE_BUTTON_RIGHT, false)
	await seg(0.6)
	# para él mismo
	lobo.recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3(12, 0, 0)))
	v._espera = 0.0
	v.mana = 100.0
	mirar(2.5, -0.1)
	await seg(0.4)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.8)
	puestos.clear()
	await boton_raton(MOUSE_BUTTON_LEFT)
	visto = await _vigilar(0.8, func() -> Array:
		return ["destello"] if juego.find_child("DestelloEscudo", true, false) else [])
	comprobar("para él mismo: destello, sin escudito volando", visto.has("destello") and puestos == [v]
		and juego.find_child("EscudoVolando", true, false) == null, [visto, puestos])
	raton(MOUSE_BUTTON_RIGHT, false)
	await seg(0.1)
	await retrato_de("escudo_propio", Vector3(-2.3, 1.5, 2.6))
	lobo.queue_free()
