# Prueba de los tiros del cazador (lo que no mira prueba_cazador): salen de la boca del arma (si algo se cruza entre la
# boca y la mira, dan en eso; pegado a una pared, en la pared), el daño en partida a un personaje (escopeta 30 a
# bocajarro si dan todos, rifle 10: no se rebaja con ReglasPartida.danio), los efectos (fogonazo, rastro, chispazo y el
# agujero, que solo se queda en lo fijo), las cajas de munición (Hallazgo &"cartuchos" y &"balas": las recoge el
# cazador, una recarga cada una; el lobo no) y el panel de armas (ArmasHud: cuentas, la elegida y cogerla tocándola).
# Guarda fotos.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_tiros.tscn -- <carpeta de fotos>
extends "res://pruebas/automaticas/prueba_cazador.gd"

const SITIO := Vector3(-14, 0, -24)

var muro: StaticBody3D
var hud: ArmasHud


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_tiros"
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.0)
	d1 = juego.get_node("Dianas/Diana1")
	d2 = juego.get_node("Dianas/Diana2")
	d3 = juego.get_node("Dianas/Diana3")
	for f in FichaPersonaje.todas():
		if f.nombre == "Cazador":
			juego.jugar(f)
	await seg(1.0)
	c = juego.personaje as Cazador
	comprobar("jugando con el cazador", c != null and c.controlable)
	muro = _caja(SITIO + Vector3(0, 1.5, 7.0), Vector3(6, 3, 0.3), "Muro")

	# --- panel de armas ----------------------------------------------------------------------------------------------
	hud = _buscar_hud(juego)
	comprobar("el panel de armas está en pantalla", hud != null and hud.is_visible_in_tree())
	await seg(0.3)
	comprobar("cuentas: el hacha sin cuenta; escopeta 2 / 0 y rifle 7 / 0", hud.cuenta(&"hacha") == ""
		and hud.cuenta(&"escopeta") == "2 / 0" and hud.cuenta(&"rifle") == "7 / 0",
		[hud.cuenta(&"escopeta"), hud.cuenta(&"rifle")])
	comprobar("la elegida, el hacha, levantada y más grande", is_equal_approx(hud.sitio(0)[1], ArmasHud.GRANDE)
		and is_equal_approx(hud.sitio(1)[1], 1.0))
	var punto: Vector2 = hud._sitios[2][0]
	var toque := InputEventMouseButton.new()
	toque.button_index = MOUSE_BUTTON_LEFT
	toque.pressed = true
	toque.position = punto
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud._gui_input(toque)
	await seg(0.1)
	comprobar("tocando el rifle en el panel, lo coge", c.arma == &"rifle" and c.brazos == "coger_rifle", [c.arma, c.brazos])
	await seg(1.3)
	await foto("panel_rifle")

	# --- de la boca: algo entre la boca y la mira ---------------------------------------------------------------------
	colocar(SITIO, 0.0)
	await seg(0.6)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.9)
	var blanco := SITIO + Vector3(0, 1.4, 6.85)
	await apuntar_a(blanco)
	var boca: Vector3 = Cazador.Montaje.boca(c.montaje, "Rifle")
	comprobar("la boca del rifle, delante del cazador y a la altura del pecho", (boca - c.global_position).y > 1.1
		and (boca - c.global_position).dot(c.modelo.global_basis.z) > 0.5, boca - c.global_position)
	var poste := _caja(boca + (blanco - boca).normalized() * 1.2, Vector3(0.12, 0.5, 0.12), "Poste")
	await seg(0.1)
	var dado := await _disparo()
	comprobar("con un poste entre la boca y la mira (la mira no lo ve), da en el poste",
		dado.size() == 1 and dado[0].distance_to(poste.global_position) < 0.4, dado)
	poste.queue_free()
	await seg(0.9)
	await apuntar_a(blanco)
	dado = await _disparo()
	comprobar("sin el poste, en el muro, donde mira", dado.size() == 1 and absf(dado[0].z - (muro.global_position.z - 0.15)) < 0.05
		and dado[0].distance_to(blanco) < 0.6, dado)
	var agujeros := get_tree().get_nodes_in_group(&"impactos").filter(func(n: Node3D) -> bool: return n.global_position.distance_to(dado[0]) < 0.1)
	comprobar("y deja su agujero en el muro", agujeros.size() == 1)

	# --- efectos, de cerca --------------------------------------------------------------------------------------------
	await seg(0.9)
	await apuntar_a(blanco)
	var cam := Camera3D.new()
	juego.add_child(cam)
	cam.global_position = c.global_position + c.modelo.global_basis.x * 1.8 + Vector3.UP * 1.9 + c.modelo.global_basis.z * 2.2
	cam.look_at(c.global_position + Vector3.UP * 1.4 + c.modelo.global_basis.z * 3.0)
	cam.make_current()
	raton(MOUSE_BUTTON_LEFT, true)
	await get_tree().physics_frame
	raton(MOUSE_BUTTON_LEFT, false)
	for k in 6:
		await foto("rifle_cerca_%d" % k)
		await get_tree().physics_frame
	await seg(1.0)
	c.arma = &"escopeta"
	c._coger(&"escopeta")
	await seg(1.4)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.9)
	juego.camara.vista().make_current()
	await apuntar_a(blanco)
	cam.make_current()
	raton(MOUSE_BUTTON_LEFT, true)
	await get_tree().physics_frame
	raton(MOUSE_BUTTON_LEFT, false)
	for k in 6:
		await foto("escopeta_cerca_%d" % k)
		await get_tree().physics_frame
	cam.global_position = muro.global_position + Vector3(1.2, 0.3, -2.0)
	cam.look_at(blanco)
	await seg(0.3)
	await foto("agujeros")
	cam.queue_free()
	raton(MOUSE_BUTTON_RIGHT, false)
	await seg(0.5)

	# --- pegado a una pared: la boca la atraviesa ---------------------------------------------------------------------
	c.balas[&"escopeta"] = 2
	colocar(SITIO + Vector3(0, 0, 6.0), 0.0)       # el muro a 1 m: el cañón entra en él
	await seg(0.6)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.9)
	await apuntar_a(SITIO + Vector3(0, 1.4, 30.0))
	dado = await _disparo()
	comprobar("pegado al muro, los 8 perdigones dan en el muro (no lo atraviesan)", dado.size() == 8
		and dado.all(func(p: Vector3) -> bool: return p.z < muro.global_position.z + 0.2), dado)
	raton(MOUSE_BUTTON_RIGHT, false)
	await seg(0.6)

	# --- daño en partida a un personaje -------------------------------------------------------------------------------
	var lobo: Lobo = (load("res://personajes/lobo/lobo.tscn") as PackedScene).instantiate()
	lobo.ficha = load("res://personajes/lobo/ficha.tres")
	lobo.controlable = false
	juego.add_child(lobo)
	var hacia_lobo := Vector3(-8.0, 0, 0)
	lobo.recolocar(Transform3D(Basis.IDENTITY, SITIO + hacia_lobo + Vector3(0, 0, 2.2)))
	ReglasPartida.danio = ReglasPartida.DANIO
	c.balas[&"escopeta"] = 2
	colocar(SITIO + hacia_lobo, 0.0)
	await seg(0.8)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.9)
	await apuntar_a(lobo.global_position + Vector3.UP * 0.75)
	var vida := lobo.vida
	dado = await _disparo()
	comprobar("escopeta a bocajarro en partida: dan los 8 y quita 30", dado.size() == 8 and is_equal_approx(vida - lobo.vida, 30.0),
		[dado.size(), vida - lobo.vida])
	raton(MOUSE_BUTTON_RIGHT, false)
	await seg(0.4)
	c._coger(&"rifle")
	await seg(1.4)
	lobo.vida = lobo.vida_maxima
	colocar(SITIO + hacia_lobo + Vector3(0, 0, -14.0), 0.0)
	await seg(0.8)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.9)
	await apuntar_a(lobo.global_position + Vector3.UP * 0.75)
	vida = lobo.vida
	dado = await _disparo()
	comprobar("rifle en partida a 16 m: quita 10", is_equal_approx(vida - lobo.vida, 10.0), vida - lobo.vida)
	comprobar("en el lobo, chispazo sin agujero", get_tree().get_nodes_in_group(&"impactos").all(
		func(n: Node3D) -> bool: return n.global_position.distance_to(dado[0]) > 0.1) if not dado.is_empty() else false)
	ReglasPartida.danio = 1.0
	raton(MOUSE_BUTTON_RIGHT, false)
	await seg(0.4)

	# --- cajas de munición --------------------------------------------------------------------------------------------
	c.reserva = {&"escopeta": 0, &"rifle": 0}
	var cartuchos := _hallazgo(&"cartuchos", SITIO + Vector3(3, 0, 0))
	var balas := _hallazgo(&"balas", SITIO + Vector3(3.6, 0, 0))
	await seg(0.5)
	comprobar("el lobo no las recoge: las rompe", not cartuchos.usable(lobo) and cartuchos.texto_de_uso(lobo).contains("se rompe"),
		cartuchos.texto_de_uso(lobo))
	comprobar("el cazador sí", cartuchos.usable(c) and cartuchos.texto_de_uso(c) == "E / X: recoger la caja de cartuchos",
		cartuchos.texto_de_uso(c))
	var cam2 := Camera3D.new()
	juego.add_child(cam2)
	cam2.global_position = SITIO + Vector3(3.3, 0.55, -0.9)
	cam2.look_at(SITIO + Vector3(3.3, 0.12, 0))
	cam2.make_current()
	await seg(0.2)
	await foto("cajas")
	cam2.queue_free()
	cartuchos.usar(c)
	balas.usar(c)
	await seg(0.1)
	comprobar("recogidas: una recarga de cada arma", c.reserva[&"escopeta"] == 2 and c.reserva[&"rifle"] == 7, c.reserva)
	comprobar("y desaparecen", not is_instance_valid(cartuchos) or cartuchos.is_queued_for_deletion())
	await seg(0.3)
	comprobar("el panel cuenta la reserva", hud.cuenta(&"rifle").ends_with("/ 7") and hud.cuenta(&"escopeta").ends_with("/ 2"),
		[hud.cuenta(&"escopeta"), hud.cuenta(&"rifle")])
	c.reserva[&"rifle"] = c.max_reserva(&"rifle")
	var otra := _hallazgo(&"balas", SITIO + Vector3(4.2, 0, 0))
	comprobar("lleno de balas (21): no la recoge y lo dice", not otra.usable(c) and otra.texto_de_uso(c) == "No caben más balas",
		otra.texto_de_uso(c))
	await foto("panel_final")
	print("FALLOS ", fallos)
	get_tree().quit()


# un tiro con el arma que lleva, apuntando ya: lo que ha dado (sin los que no dan en nada)
func _disparo() -> Array:
	var dado := []
	var guardar := func(_o: Vector3, _d: Vector3, imp: Array) -> void: dado.append_array(imp)
	c.disparo.connect(guardar)
	raton(MOUSE_BUTTON_LEFT, true)
	await get_tree().physics_frame
	raton(MOUSE_BUTTON_LEFT, false)
	await seg(0.1)
	c.disparo.disconnect(guardar)
	return dado


func _caja(donde: Vector3, tam: Vector3, nombre: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = nombre
	var f := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tam
	f.shape = forma
	b.add_child(f)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	m.mesh = bm
	b.add_child(m)
	juego.add_child(b)
	b.global_position = donde
	return b


func _hallazgo(tipo: StringName, donde: Vector3) -> Hallazgo:
	var h := Hallazgo.new()
	h.tipo = tipo
	juego.add_child(h)
	h.global_position = donde
	return h


func _buscar_hud(n: Node) -> ArmasHud:
	if n is ArmasHud:
		return n
	for h in n.get_children():
		var r := _buscar_hud(h)
		if r:
			return r
	return null
