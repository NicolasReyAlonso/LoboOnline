# Prueba del mapa del pueblo, con teclado y ratón: se entra por todas las puertas, todos los personajes se acuestan, el
# reparto de los objetos, las pociones de vitalidad de la bruja, lo que recoge la vidente y quién pasa cada obstáculo.
# Guarda fotos y dice qué falla. Con "solo=seccion,seccion" hace solo esas.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_pueblo.tscn -- <carpeta de fotos> [solo=camas,bruja]
extends "res://pruebas/automaticas/prueba_apuntar.gd"

const SECCIONES := ["entrada", "puertas", "camas", "reparto", "lobos", "bruja", "vidente", "murallas", "sin_agarre", "barricada", "campana", "canal", "tejados", "cajas"]

var v: Personaje
var casas: Array


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_pueblo"
	DirAccess.make_dir_recursive_absolute(out)
	var hacer := SECCIONES
	for a in args:
		if a.begins_with("solo="):
			hacer = Array(a.substr(5).split(","))
	juego = (load("res://mapas/pueblo/pueblo.tscn") as PackedScene).instantiate()
	add_child(juego)
	juego.get_node("CicloDia").avanza = false    # la prueba dura más que un día: que no amanezca a mitad
	await seg(1.0)
	casas = juego.get_node("Casas").get_children()
	await foto("menu")
	await pulsar_tecla(KEY_ENTER)
	await seg(0.6)
	v = juego.personaje
	if not v.controlable:
		juego.jugar(juego.fichas[0])
	for s in hacer:
		print("--- ", s)
		await call("_" + s)
	print("FALLOS ", fallos)
	get_tree().quit()


# --- utilidades ----------------------------------------------------------------------------------------------------

func con(nombre: String) -> void:
	for f: FichaPersonaje in juego.fichas:
		if f.resource_path.contains("/%s/" % nombre):
			juego.abrir_menu()
			juego.jugar(f)
	v = juego.personaje
	await seg(0.2)


## Lo pone en "p" (a ras de suelo), mirando hacia "hacia".
func poner(p_: Vector3, hacia: Vector3) -> void:
	v.salir_de_la_cama()
	v.global_position = p_ + Vector3.UP * 0.06
	v.velocity = Vector3.ZERO
	v.reset_physics_interpolation()
	mira_a(hacia)
	juego.camara.global_position = juego.camara._punto_objetivo()
	await seg(0.35)


func mira_a(hacia: Vector3, pitch := -0.15) -> void:
	var d := hacia - v.global_position
	v.modelo.rotation.y = atan2(d.x, d.z)
	mirar(v.modelo.rotation.y, pitch)


func andar(s: float, k := KEY_W) -> void:
	tecla(k, true)
	await seg(s)
	tecla(k, false)
	await seg(0.35)


func e() -> void:
	await pulsar_tecla(KEY_E)


func suelo(x: float, z: float, desde := 30.0) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, desde, z), Vector3(x, -10, z), 1, [v.get_rid()])
	var c: Dictionary = juego.get_world_3d().direct_space_state.intersect_ray(q)
	return c.position if not c.is_empty() else Vector3(x, -99, z)


func desde(nombre: String, camara: Vector3, punto: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var otra := Camera3D.new()
	add_child(otra)
	otra.fov = 55.0
	otra.look_at_from_position(camara, punto, Vector3.UP)
	var antes := get_viewport().get_camera_3d()
	otra.make_current()
	await get_tree().process_frame
	await foto(nombre)
	antes.make_current()
	otra.queue_free()


func centro_puerta(casa: Node3D) -> Vector3:
	return casa.get_node("Puerta").to_global(Vector3(0.74, 0, 0))


# --- secciones -----------------------------------------------------------------------------------------------------

func _entrada() -> void:
	comprobar("se aparece en la entrada del sur, mirando al pueblo", v.global_position.distance_to(Vector3(0, 0, 56)) < 0.5
		and absf(angle_difference(v.modelo.rotation.y, PI)) < 0.05, v.global_position)
	await foto("entrada")
	tecla(KEY_SHIFT, true)
	await andar(3.0)
	tecla(KEY_SHIFT, false)
	comprobar("y se va andando hacia el árbol", v.global_position.z < 45.0 and v.is_on_floor(), v.global_position)
	var mal := []
	for a in range(0, 360, 5):
		for r in [4.9, 11.0, 13.0, 16.0, 19.0, 33.5, 49.0, 62.0]:
			var s := suelo(r * sin(deg_to_rad(a + 0.37)), r * cos(deg_to_rad(a + 0.37)))
			if s.y < -1.0 or s.y > 15.0:
				mal.append(s)
	comprobar("hay suelo en todas partes", mal.is_empty(), mal)
	await poner(suelo(40, 47), Vector3(60, 0, 70))
	tecla(KEY_SHIFT, true)
	await andar(4.0)
	tecla(KEY_SHIFT, false)
	comprobar("no se sale del mapa", Vector2(v.global_position.x, v.global_position.z).length() < 63.5, v.global_position)


func _puertas() -> void:
	await con("lobo")
	for casa: Node3D in casas:
		var puerta: Puerta = casa.get_node("Puerta")
		var c := centro_puerta(casa)
		var fuera := casa.global_basis.z
		await poner(suelo(c.x + fuera.x * 1.7, c.z + fuera.z * 1.7, 2.0), c)
		var antes := v.global_position
		await andar(1.0)
		var cerrada := casa.to_local(v.global_position).z
		await poner(antes, c)
		var texto := v.aviso()
		await e()
		await seg(0.5)
		tecla(KEY_W, true)
		await seg(1.5)
		tecla(KEY_W, false)
		await seg(0.2)
		var dentro := casa.to_local(v.global_position)
		var en_puerta: float = puerta.position.z
		comprobar("%s: cerrada no deja pasar, con E se abre y el lobo entra" % casa.name,
			cerrada > en_puerta and texto.contains("abrir") and dentro.z < en_puerta - 0.8 and dentro.y > 0.05, [cerrada, texto, dentro])
		if casa.get_index() in [0, 2, 12, 16, 18]:
			await foto("dentro_" + casa.name)
	# cerrarla desde dentro: no se cierra sobre nadie
	var casa: Node3D = casas[0]
	var puerta: Puerta = casa.get_node("Puerta")
	var c := centro_puerta(casa)
	await poner(c, c - casa.global_basis.z)
	puerta.cerrar()
	await seg(0.8)
	comprobar("con alguien en el hueco, la puerta no le encierra", puerta._solida.disabled)
	await poner(c - casa.global_basis.z * 1.5, c)
	comprobar("y al apartarse, sí", not puerta._solida.disabled)


func _camas() -> void:
	var casa: Node3D = casas[2]
	var cama: Cama = casa.get_node("Camas/Cama")
	for f: FichaPersonaje in juego.fichas:
		juego.abrir_menu()
		juego.jugar(f)
		v = juego.personaje
		var lado := cama.to_global(Vector3(1.45, 0.0, 0.3))
		await poner(lado, cama.global_position)
		v.vida = 40.0
		var texto := v.aviso()
		await e()
		await seg(2.0)
		var tumbado: bool = v.cama == cama and not v.controlable
		var quien := f.nombre
		await desde("cama_" + quien, cama.to_global(Vector3(2.0, 2.2, 2.2)), cama.to_global(Vector3(0, 0.8, 0)))
		await desde("cama_lado_" + quien, cama.to_global(Vector3(2.7, 1.1, 0.0)), cama.to_global(Vector3(0, 0.8, 0)))
		await raton_y_nada()
		var vida := v.vida
		await seg(1.0)
		comprobar("%s se tumba y no recupera vida (las camas no curan)" % quien, tumbado and texto.contains("tumbarse") and v.vida == 40.0
			and vida == 40.0, [texto, vida, v.vida])
		if f.nombre.to_lower().contains("lobo"):
			await foto("cama_camara")
			v.recibir_golpe(10.0, Vector3(0, 0, 3), self)
			comprobar("un golpe le tira de la cama", v.cama == null and v.global_position.distance_to(lado) < 0.6)
			await seg(1.0)
			await poner(lado, cama.global_position)
			await e()
			await seg(1.5)
		tecla(KEY_W, true)
		await seg(0.2)
		tecla(KEY_W, false)
		await seg(1.0)
		comprobar("%s se levanta al moverse" % quien, v.cama == null and v.controlable and v.is_on_floor() and absf(v.modelo.rotation.x) < 0.01
			and cama.to_local(v.global_position).length() < 2.6, cama.to_local(v.global_position))
	await con("lobo")


# tumbado, los botones de atacar no hacen nada
func raton_y_nada() -> void:
	raton(MOUSE_BUTTON_LEFT, true)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.2)
	raton(MOUSE_BUTTON_LEFT, false)
	raton(MOUSE_BUTTON_RIGHT, false)
	comprobar("tumbado no ataca ni apunta", v.cama != null and not v.esta_apuntando())


func _reparto() -> void:
	var r: Reparto = juego.reparto
	var sitios := {}
	var mal := []
	var ayer := {}                        # qué -> casas del reparto anterior (cada día nuevo, en otras)
	for k in 60:
		r.repartir()
		await get_tree().physics_frame
		var n := {}
		var casa_tiene := {}
		var hoy := {}
		for s: Marker3D in r._ocupados:
			var que: StringName = r._ocupados[s][0]
			var casa: Node = s.owner
			n[que] = int(n.get(que, 0)) + 1
			sitios[[s, que]] = true
			if casa_tiene.has([casa, que]):
				mal.append("dos %s en %s" % [que, casa.name])
			casa_tiene[[casa, que]] = true
			if que == &"vela" and casa in ayer.get(que, []):
				mal.append("%s en %s, como el día anterior" % [que, casa.name])
			hoy[que] = hoy.get(que, []) + [casa]
			if que in [&"carta", &"vela"] and casa.get_meta(&"dificil", false):
				mal.append("%s en %s, que es difícil" % [que, casa.name])
			if que == &"azada" and s.get_meta(&"clase") != &"suelo":
				mal.append("azada encima de un mueble")
			if (r._ocupados[s][1] as Node3D).global_position.distance_to(s.global_position) > 0.3:
				mal.append("%s fuera de su sitio" % que)
		if n != {&"carta": r.cartas, &"vela": 1, &"vitalidad": r.pociones, &"flechas": r.flechas, &"veneno": r.venenos,
				&"cartuchos": r.cartuchos, &"balas": r.balas, &"azada": r.azadas}:
			mal.append(n)
		ayer = hoy
	comprobar("60 repartos (días): las cosas justas, sin repetir en una casa, las cartas y la vela donde entra cualquiera y la vela cada día en otra casa",
		mal.is_empty(), mal.slice(0, 4))
	var distintos := sitios.keys().filter(func(x): return x[1] == &"vela").size()
	comprobar("y cada vez en un sitio", distintos > 25, distintos)
	await get_tree().physics_frame
	comprobar("no sobra nada de los repartos anteriores", get_tree().get_nodes_in_group(&"hallazgos").size() == r.pociones + r.cartas + 1 + r.flechas + r.venenos
		+ r.cartuchos + r.balas
		and get_tree().get_nodes_in_group(&"azadas").size() == r.azadas, get_tree().get_nodes_in_group(&"hallazgos").size())

	# lo recogido no vuelve hasta el amanecer (CicloDia), y entonces se reparte todo otra vez
	var ciclo: Node = r.get_parent().get_node("CicloDia")
	var una: Hallazgo = de_tipo(&"vitalidad")[0]
	r._recogido(una, null)
	una.queue_free()
	await seg(1.0)
	comprobar("lo recogido no vuelve al rato", de_tipo(&"vitalidad").size() == r.pociones - 1, de_tipo(&"vitalidad").size())
	var dias := r.dias
	var antes: float = ciclo.hora
	var avanzaba: bool = ciclo.avanza
	ciclo.hora = ciclo.AMANECE - 0.02
	ciclo.avanza = true
	await seg(0.6)
	await get_tree().physics_frame
	comprobar("al amanecer se reparte otra vez, con todo", r.dias == dias + 1 and de_tipo(&"vitalidad").size() == r.pociones
		and get_tree().get_nodes_in_group(&"hallazgos").size() == r.pociones + r.cartas + 1 + r.flechas + r.venenos + r.cartuchos + r.balas,
		[r.dias - dias, de_tipo(&"vitalidad").size()])
	ciclo.hora = antes
	ciclo.avanza = avanzaba


# los lobos no recogen nada, pero rompen de un zarpazo lo que se reparte (hasta el día siguiente); los demás, no
func _lobos() -> void:
	var r: Reparto = juego.reparto
	r.repartir()
	await seg(0.2)
	var rotas := []
	r.cosa_rota.connect(func(n: Node3D) -> void: rotas.append(String(n.name)))
	await con("papanoel")
	var h: Hallazgo = de_tipo(&"carta")[0]
	await ir_a(h)
	await zarpazo()
	comprobar("Papá Noel no rompe lo que no es suyo", is_instance_valid(h) and not h.is_queued_for_deletion() and rotas.is_empty())
	await con("lobo")
	await ir_a(h)
	comprobar("el lobo no la recoge", not h.usable(v) and h.texto_de_uso(v).contains("zarpazo"), h.texto_de_uso(v))
	await e()
	await seg(0.3)
	comprobar("ni con E", is_instance_valid(h) and not h.is_queued_for_deletion())
	await foto("lobo_bola")
	await zarpazo()
	comprobar("de un zarpazo, la rompe", (not is_instance_valid(h) or h.is_queued_for_deletion()) and rotas.size() == 1, rotas)
	var a: Azada = get_tree().get_nodes_in_group(&"azadas")[0]
	await ir_a(a)
	comprobar("la azada tampoco la coge", not a.usable(v) and a.texto_de_uso(v).contains("zarpazo"), a.texto_de_uso(v))
	await zarpazo()
	await seg(1.0)
	comprobar("y la rompe hasta el día siguiente", a.estado == Azada.Estado.ROTA and rotas.size() == 2, [a.estado, rotas])
	r.repartir()
	await seg(0.2)
	comprobar("al día siguiente vuelve todo", a.estado == Azada.Estado.LIBRE and de_tipo(&"carta").size() == juego.reparto.cartas)


func zarpazo() -> void:
	raton(MOUSE_BUTTON_LEFT, true)
	await seg(0.1)
	raton(MOUSE_BUTTON_LEFT, false)
	await seg(1.1)


func ir_a(h: Node3D) -> void:
	# al lado, en el punto libre más cercano desde el que se ve
	var mejor := Vector3.INF
	for k in 16:
		var p_ := h.global_position + Vector3(sin(TAU * k / 16), 0, cos(TAU * k / 16)) * 1.15
		var c := CapsuleShape3D.new()
		c.radius = 0.34
		c.height = 1.6
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = c
		q.collision_mask = 1
		q.exclude = [v.get_rid()]
		var alto := suelo(p_.x, p_.z, h.global_position.y + 0.6)
		q.transform = Transform3D(Basis.IDENTITY, alto + Vector3.UP * 1.0)
		if absf(alto.y) < 0.6 and juego.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			mejor = alto
			await poner(mejor, h.global_position)
			if v.apuntado == h:
				return
	if mejor == Vector3.INF:
		await poner(h.global_position + Vector3(1.0, 0, 0), h.global_position)


func de_tipo(t: StringName) -> Array:
	return get_tree().get_nodes_in_group(&"hallazgos").filter(func(h): return h.tipo == t and not h.is_queued_for_deletion())


func _bruja() -> void:
	await con("bruja")
	var b := v as Bruja
	juego.reparto.repartir()
	await seg(0.2)
	var sin_llegar := []
	var fotos := 0
	for h: Hallazgo in de_tipo(&"vitalidad"):
		await ir_a(h)
		if v.apuntado != h:
			sin_llegar.append([h.global_position, v.global_position, v.apuntado])
		elif fotos < 2:
			fotos += 1
			await foto("pocion_%d" % fotos)
	comprobar("se llega a todas las pociones", sin_llegar.is_empty(), sin_llegar)
	for k in 3:
		await ir_a(de_tipo(&"vitalidad")[0])
		await e()
	comprobar("recoge tres", b.vitalidades == 3 and de_tipo(&"vitalidad").size() == juego.reparto.pociones - 3, [b.vitalidades, de_tipo(&"vitalidad").size()])
	await ir_a(de_tipo(&"vitalidad")[0])
	await e()
	comprobar("la cuarta no le cabe", b.vitalidades == 3)
	await poner(suelo(3, 46), Vector3(0, 0, 0))
	await seg(0.5)
	await pulsar_tecla(KEY_R)
	comprobar("con la vida llena no bebe", b.vitalidades == 3 and b._bebe_t < 0.0)
	b.vida = 30.0
	await foto("marcador_pociones")
	await pulsar_tecla(KEY_R)
	for k in 6:
		var d := Basis(Vector3.UP, b.modelo.rotation.y)
		await desde("beber_%d" % k, b.global_position + d * Vector3(-0.9, 1.45, 1.3), b.global_position + Vector3.UP * 1.3)
		await seg(0.14)
	await seg(0.8)
	comprobar("con R se la bebe: +50", b.vitalidades == 2 and absf(b.vida - 80.0) < 0.1, [b.vitalidades, b.vida])
	# lanzar la azul a otro
	var diana: Diana = juego.get_node("Dianas/Diana")
	await poner(diana.global_position + Vector3(-5, 0.2, -1), diana.global_position)
	diana.vida = 20.0
	b.vida = 30.0
	boton_raton(MOUSE_BUTTON_WHEEL_UP)
	await seg(0.2)
	comprobar("con la rueda elige la azul", b.pocion == "azul", b.pocion)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.6)
	mira_a(diana.global_position, -0.22)
	await seg(0.3)
	await foto("apunta_azul")
	raton(MOUSE_BUTTON_LEFT, true)
	await seg(0.1)
	raton(MOUSE_BUTTON_LEFT, false)
	await seg(1.2)
	await foto("estallido_azul")
	raton(MOUSE_BUTTON_RIGHT, false)
	comprobar("la azul cura a quien pille", diana.vida >= 69.0 and b.vitalidades == 1, [diana.vida, b.vitalidades])
	comprobar("a ella, de lejos, no", b.vida < 31.0, b.vida)
	await seg(1.0)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(0.5)
	mirar(b.modelo.rotation.y, -1.2)
	await seg(0.4)
	raton(MOUSE_BUTTON_LEFT, true)
	await seg(0.1)
	raton(MOUSE_BUTTON_LEFT, false)
	await seg(1.2)
	raton(MOUSE_BUTTON_RIGHT, false)
	comprobar("a los pies, se cura ella; sin azules vuelve a la roja", b.vida > 75.0 and b.vitalidades == 0 and b.pocion == "roja", [b.vida, b.vitalidades])
	await con("cazador")                    # (los lobos tampoco, pero las rompen: ver _lobos)
	var h: Hallazgo = de_tipo(&"vitalidad")[0]
	await ir_a(h)
	comprobar("los demás no las recogen", not h.usable(v) and h.texto_de_uso(v).contains("solo"), h.texto_de_uso(v))


func _vidente() -> void:
	await con("vidente")
	# ningún sitio se alcanza desde fuera de la casa
	var mal := []
	for casa: Node3D in casas.slice(0, 3) + [casas[16], casas[18], casas[20]]:
		for s: Marker3D in casa.get_node("Sitios").get_children():
			var h := Hallazgo.new()
			h.tipo = &"carta"
			casa.add_child(h)
			h.global_position = s.global_position
			for k in 24:
				var p_ := s.position + Vector3(sin(TAU * k / 24), 0, cos(TAU * k / 24)) * 1.3
				var caja: Vector2 = Vector2(absf(p_.x), absf(p_.z))
				var m: AABB = casa.get_node("Modelo").find_children("*", "MeshInstance3D", true, false)[0].get_aabb()
				if caja.x < m.size.x / 2.0 - 0.3 and caja.y < m.size.z / 2.0 - 0.9:
					continue
				v.global_position = casa.to_global(Vector3(p_.x, 0.1, p_.z))
				mira_a(h.global_position)
				await get_tree().physics_frame
				await get_tree().physics_frame
				if v.apuntado == h:
					mal.append([casa.name, s.name, s.position, p_])
			h.free()
	comprobar("nada se coge a través de las paredes", mal.is_empty(), [mal.size(), mal.slice(0, 6)])
	juego.reparto.repartir()
	await seg(0.2)
	var tenia: int = v.cartas
	for que: StringName in [&"carta", &"vela"]:
		await ir_a(de_tipo(que)[0])
		await foto("hallazgo_" + que)
		await e()
	await seg(0.2)
	comprobar("la vidente recoge una carta y la vela, y salen en el marcador", v.objetos() == "Vela" and v.cartas == tenia + 1
		and de_tipo(&"carta").size() == juego.reparto.cartas - 1 and v.municion() == "Cartas  %d / 10" % (tenia + 1), [v.objetos(), v.cartas])
	await foto("marcador_vidente")
	await con("lobo")
	await seg(0.3)
	comprobar("si se va, no vuelven hasta el día siguiente", de_tipo(&"carta").size() == juego.reparto.cartas - 1 and de_tipo(&"vela").is_empty())
	juego.reparto.repartir()                # lo que hace el amanecer
	await seg(0.2)
	comprobar("y al día siguiente, sí", de_tipo(&"carta").size() == juego.reparto.cartas and de_tipo(&"vela").size() == 1)


## Corre hacia "hasta" saltando en el momento justo (y otra vez en lo alto, si es el elfo o Cupido). Devuelve si ha llegado.
func saltar_a(desde_: Vector3, hasta: Vector3, salta_a: float, doble := true, segundos := 2.2) -> Vector3:
	await poner(desde_, hasta)
	tecla(KEY_W, true)
	var t := 0.0
	var antes := v.global_position
	var saltado := false
	var dos := false
	while t < segundos:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if not saltado and Vector2(v.global_position.x - antes.x, v.global_position.z - antes.z).length() >= salta_a:
			saltado = true
			tecla(KEY_SPACE, true)
		elif saltado and v.fase == Personaje.Fase.AIRE and not dos and doble and (v is Elfo or v is Cupido) and v.velocity.y < 0.8:
			dos = true
			tecla(KEY_SPACE, false)
			await get_tree().physics_frame
			tecla(KEY_SPACE, true)
	tecla(KEY_SPACE, false)
	tecla(KEY_W, false)
	await seg(0.3)
	return v.global_position


func _murallas() -> void:
	var casa: Node3D = casas[18]
	for q in ["lobo", "bruja", "cazador", "vidente", "papanoel", "cupido", "elfo"]:
		await con(q)
		var ini := casa.to_global(Vector3(4.2, 0, -7.4))
		var fin := casa.to_global(Vector3(4.2, 0, 0.0))
		var r := casa.to_local(await saltar_a(suelo(ini.x, ini.z), fin, 1.5))
		var dentro := r.z > -3.6
		if q == "elfo":
			await foto("dentro_de_la_muralla")
		comprobar("muralla de 1,75: %s %s" % [q, "la salta" if q == "elfo" else "no pasa"], dentro == (q == "elfo"), r)
		if q != "elfo":
			comprobar("muralla de 1,75: %s no se agarra ni se sube encima" % q, r.y < 1.0 and v.fase != Personaje.Fase.COLGADO, [r, Personaje.Fase.keys()[v.fase]])
		# el agujero
		ini = casa.to_global(Vector3(-1.5, 0, 7.6))
		await poner(suelo(ini.x, ini.z), casa.to_global(Vector3(-1.5, 0, 0)))
		if q == "elfo":
			await foto("gatera")
		await andar(1.8)
		r = casa.to_local(v.global_position)
		comprobar("agujero: %s %s" % [q, "cabe" if q == "elfo" else "no cabe"], (r.z < 4.5) == (q == "elfo"), r)
	# de dentro se sale por los regalos: el que menos salta es la bruja
	await con("bruja")
	var s := casa.to_global(Vector3(0.6, 0, 3.75))
	var r1 := casa.to_local(await saltar_a(suelo(s.x, s.z, 1.0), casa.to_global(Vector3(2.95, 0, 3.75)), 0.45, false, 1.6))
	await foto("salir_de_la_muralla")
	var r2 := casa.to_local(await saltar_a(v.global_position, casa.to_global(Vector3(5.0, 0, 3.75)), 0.0, false, 1.4))
	var r3 := casa.to_local(await saltar_a(casa.to_global(Vector3(4.6, 1.22, 3.15)), casa.to_global(Vector3(4.6, 0, 8.0)), 0.25, false, 1.8))
	comprobar("de dentro sale cualquiera por los regalos", r3.z > 5.4, [r1, r2, r3])


## Los muros, que solo se pasan saltando, no se agarran; los regalos fijos, los tejados y los aleros, sí.
func _sin_agarre() -> void:
	var sin := 0
	var con_agarre := 0
	for sitio in ["Obstaculos", "Adornos"]:
		for n in juego.get_node(sitio).get_children():
			var nombre := String(n.name).rstrip("0123456789")
			var cuerpos := n.find_children("*", "CollisionObject3D", true, false)
			if n is CollisionObject3D:
				cuerpos.append(n)
			if cuerpos.is_empty():
				continue
			var no := cuerpos.all(func(c: Node) -> bool: return not Bordillos.vale(c))
			if nombre in juego.SIN_AGARRE:
				sin += 1
				if not no:
					comprobar("%s/%s no se agarra" % [sitio, n.name], false)
			elif nombre in ["RegaloBajo", "RegaloMedio", "RegaloAlto"]:
				con_agarre += 1
				comprobar("%s/%s sí se agarra" % [sitio, n.name], cuerpos.any(func(c: Node) -> bool: return Bordillos.vale(c)))
	comprobar("hay muros sin agarre, y todos los regalos fijos con él", sin >= 30 and con_agarre >= 10, [sin, con_agarre])
	var casa: Node3D = casas[18]
	# el que más llega agarrándose (el lobo) tampoco sube a un muro de 3,08 m, que antes ya no pasaba nadie
	var alto: Node3D = juego.get_node("Obstaculos/MuroAlto")
	await con("lobo")
	var u := -alto.global_basis.z                    # hacia donde mira el muro (su cara)
	var ini := alto.global_position + u * 2.5
	var r: Vector3 = await saltar_a(suelo(ini.x, ini.z), alto.global_position, 1.0, false, 2.0)
	comprobar("muro de 3,08: el lobo no se sube", r.y < 1.0 and v.fase != Personaje.Fase.COLGADO, r)
	# a un regalo de 1,2 m, en cambio, se sube hasta quien salta menos (el cazador, 1,0 m): agarrándose al borde
	var regalo: Node3D = juego.get_node("Adornos/RegaloMedio")
	await con("cazador")
	var d := regalo.global_basis.z
	ini = regalo.global_position + d * 2.7                # el regalo mide 2,1 m: la cara, a 1,05 m del centro
	r = await saltar_a(suelo(ini.x, ini.z), regalo.global_position, 0.5, false, 3.0)
	comprobar("regalo de 1,2 m: el cazador se sube al borde y pasa por encima", regalo.to_local(r).z < -1.2, regalo.to_local(r))
	# y al de 1,75 m, el más alto de los fijos, el lobo (que es de los que más llegan)
	var alto_r: Node3D = juego.get_node("Obstaculos/RegaloAlto")
	await con("lobo")
	ini = alto_r.global_position + alto_r.global_basis.z * 3.0
	r = await saltar_a(suelo(ini.x, ini.z), alto_r.global_position, 0.5, false, 3.0)
	comprobar("regalo de 1,75 m: el lobo se sube al borde y pasa por encima", alto_r.to_local(r).z < -1.4, alto_r.to_local(r))


func _barricada() -> void:
	var b: Barricada = juego.get_node("Obstaculos/Barricada")
	for q in [["lobo", 2], ["papanoel", 6], ["cazador", 3]]:
		await con(q[0])
		await poner(suelo(0, 45), Vector3.ZERO)
		b.reponer()
		await seg(0.2)
		var ini := b.to_global(Vector3(0, 0, 1.35))
		await poner(suelo(ini.x, ini.z, 2.0), b.global_position)
		if q[0] == "lobo":
			await foto("barricada")
			await andar(0.8)
			comprobar("la barricada cierra el paso", b.to_local(v.global_position).z > 0.3)
		var golpes := 0
		while not b.esta_rota() and golpes < 12:
			golpes += 1
			raton(MOUSE_BUTTON_LEFT, true)
			await seg(0.1)
			raton(MOUSE_BUTTON_LEFT, false)
			await seg(1.1)
		comprobar("%s la rompe a golpes" % q[0], b.esta_rota(), golpes)
		if q[0] == "lobo":
			await foto("barricada_rota")
		await poner(suelo(ini.x, ini.z, 2.0), b.global_position)
		await andar(1.4)
		comprobar("y pasa", b.to_local(v.global_position).z < -0.8, b.to_local(v.global_position))
	b._falta = 0.01
	await seg(0.3)
	comprobar("con alguien dentro no se vuelve a montar", b.esta_rota())
	var lejos := b.to_global(Vector3(0, 0, 6))
	await poner(suelo(lejos.x, lejos.z, 2.0), b.global_position)
	await seg(0.3)
	comprobar("al irse, sí", not b.esta_rota() and not b._forma.disabled)
	b.recibir_golpe(40.0, Vector3.ZERO, v)
	comprobar("lo que llega de lejos, la cuarta parte", absf(b.vida - 80.0) < 0.1, b.vida)
	var den := b.to_global(Vector3(0, 0, -1.0))
	await poner(suelo(den.x, den.z, 2.0), b.global_position)
	comprobar("desde dentro se cae sola", b.esta_rota())
	await poner(suelo(0, 45), Vector3.ZERO)
	b.reponer()


func _campana() -> void:
	var r: Reja = juego.get_node("Obstaculos/Reja")
	var c: Campana = juego.get_node("Obstaculos/PosteCampana/Campana")
	for q in ["vidente", "cazador"]:
		await con(q)
		await poner(suelo(0.1, 45), Vector3.ZERO)
		r.reponer()
		await seg(2.5)
		var ini := r.to_global(Vector3(1.4, 0, 3.0))
		await poner(suelo(ini.x, ini.z, 2.0), r.global_position)
		comprobar("la reja está bajada", not r.esta_abierta() and r._alto < 0.01)
		if q == "cazador":
			v._coger(&"rifle")
			await seg(1.0)
		else:
			await foto("reja")
		var toques := c.toques
		for k in 3:
			raton(MOUSE_BUTTON_RIGHT, true)
			await seg(0.7)
			# la mira, en la campana: se corrige con lo que se ve desde la cámara
			for i in 25:
				var cam := get_viewport().get_camera_3d()
				var d := cam.unproject_position(c.global_position + Vector3(0, -0.35, 0)) - get_viewport().get_visible_rect().size / 2.0
				if cam.is_position_behind(c.global_position):
					d = Vector2(400, 0)
				juego.camara._yaw -= clampf(d.x * 0.0012, -0.3, 0.3)
				juego.camara._pitch -= clampf(d.y * 0.0012, -0.2, 0.2)
				await seg(0.03)
			if k == 0:
				await foto("apunta_campana_" + q)
			raton(MOUSE_BUTTON_LEFT, true)
			await seg(0.1)
			raton(MOUSE_BUTTON_LEFT, false)
			await seg(0.8)
			raton(MOUSE_BUTTON_RIGHT, false)
			if c.toques > toques:
				break
		await seg(0.8)
		comprobar("%s toca la campana y la reja sube" % q, c.toques > toques and r.esta_abierta(), [c.toques, r._alto])
		await poner(suelo(r.to_global(Vector3(0, 0, 2.2)).x, r.to_global(Vector3(0, 0, 2.2)).z, 2.0), r.to_global(Vector3(0, 0, -5)))
		await foto("reja_abierta")
		await andar(1.6)
		comprobar("y se pasa por debajo", r.to_local(v.global_position).z < -0.6, r.to_local(v.global_position))
	r._queda = 0.0
	var den := r.to_global(Vector3(-2.6, 0, -1.1))
	await poner(suelo(den.x, den.z, 2.0), r.to_global(Vector3(0, 0, -1.1)))
	r._queda = 0.0
	await seg(3.0)
	comprobar("al rato baja", r._alto < 0.01, r._alto)
	await andar(1.2)
	await seg(0.8)
	comprobar("desde dentro se abre al acercarse", r._alto > 0.5, r._alto)
	await poner(suelo(0, 45), Vector3.ZERO)


func _canal() -> void:
	# de orilla a orilla, entre un puente y un puesto del mercado
	var a := deg_to_rad(147.3)
	var d := Vector3(sin(a), 0, -cos(a))
	for q in ["lobo", "cazador", "elfo"]:
		await con(q)
		var ini := d * 22.2
		var fin := d * 8.0
		if q == "elfo":
			raton(MOUSE_BUTTON_LEFT, true)           # esprintando
		else:
			tecla(KEY_SHIFT, true)
		var t := 3.4 if q == "elfo" else 3.0
		var r: Vector3 = await saltar_a(suelo(ini.x, ini.z), fin, t, true, 1.6 if q == "elfo" else 1.9)
		raton(MOUSE_BUTTON_LEFT, false)
		tecla(KEY_SHIFT, false)
		var cruzado := r.y > -0.4 and Vector2(r.x, r.z).length() < 14.6
		comprobar("canal de un salto: %s %s" % [q, "sí" if q == "elfo" else "no"], cruzado == (q == "elfo"), [r, Vector2(r.x, r.z).length()])
		if q == "lobo":
			await foto("canal")
	await con("lobo")
	var h := d * 16.1
	await poner(Vector3(h.x, -0.84, h.z), h + d.rotated(Vector3.UP, PI / 2.0) * 5.0)
	comprobar("el hielo está a -0,85", absf(v.global_position.y + 0.85) < 0.12 and v._en_hielo, v.global_position)
	await andar(0.8)
	var ya := v.rapidez
	comprobar("y resbala: sigue deslizando al soltar", ya > 0.6, ya)
	# se sale por las rampas de los pasos del norte y del sur
	for sur in [true, false]:
		var b := deg_to_rad(150.0 if sur else 30.0)
		var ini := Vector3(sin(b) * 16.1, -0.8, -cos(b) * 16.1)
		await poner(ini, Vector3(0, 0, 16.1 if sur else -16.1))
		await andar(4.5)
		comprobar("del canal se sale por la rampa del %s" % ("sur" if sur else "norte"), v.global_position.y > -0.2, v.global_position)
		await foto("rampa_%s" % ("sur" if sur else "norte"))
	# y los puentes se cruzan andando
	for rumbo in [45, 90, 135, 225, 270, 315]:
		var b := deg_to_rad(rumbo + 0.3)
		var u := Vector3(sin(b), 0, -cos(b))
		await poner(suelo(u.x * 20.5, u.z * 20.5), Vector3.ZERO)
		await andar(3.2)
		comprobar("puente del %d" % rumbo, Vector2(v.global_position.x, v.global_position.z).length() < 13.5 and v.global_position.y > -0.2, v.global_position)


func _tejados() -> void:
	await con("elfo")
	var casa: Node3D = casas[17]
	var ruta := [[Vector3(4.85, 0, 7.3), Vector3(4.85, 1.8, 4.35), 1.1], [Vector3(4.85, 1.8, 4.6), Vector3(2.0, 3.0, 3.9), 0.6]]
	for k in ruta.size():
		var ini := casa.to_global(ruta[k][0])
		var r := casa.to_local(await saltar_a(suelo(ini.x, ini.z, 2.6), casa.to_global(ruta[k][1]), ruta[k][2], true, 1.5))
		comprobar("tejados, paso %d" % (k + 1), r.y > ruta[k][1].y - 0.5, r)
		await desde("tejado_%d" % k, casa.to_global(Vector3(6, 5, 12)), v.global_position)
	# del toldo a la cumbrera andando, por ella hasta la pasarela, y de la pasarela al mirador de la torre
	mira_a(casa.to_global(Vector3(-0.35, 0, 3.75)))
	await andar(0.75)
	await saltar_a(v.global_position, casa.to_global(Vector3(-0.35, 0, 0.0)), 0.0, true, 2.4)
	var alto := casa.to_local(v.global_position)
	comprobar("del toldo al tejado", alto.y > 4.5, alto)
	for k in 12:
		mira_a(casa.to_global(Vector3(casa.to_local(v.global_position).x - 0.8, 0, 0.0)))
		await andar(0.3)
		if casa.to_local(v.global_position).x < -2.2:
			break
	# el lomo de glaseado sobresale del agua: se sube de un salto
	alto = casa.to_local(v.global_position)
	mira_a(casa.to_global(Vector3(alto.x, 0, 0)))
	tecla(KEY_W, true)
	tecla(KEY_SPACE, true)
	await seg(0.2)
	tecla(KEY_SPACE, false)
	for k in 90:
		await get_tree().physics_frame
		if absf(casa.to_local(v.global_position).z) < 0.12:
			break
	tecla(KEY_W, false)
	await seg(0.7)
	for k in 12:
		if casa.to_local(v.global_position).x < -3.9:
			break
		mira_a(casa.to_global(Vector3(casa.to_local(v.global_position).x - 1.0, 0, 0.0)))
		await andar(0.2)
	alto = casa.to_local(v.global_position)
	comprobar("por la cumbrera", alto.y > 6.4 and alto.x < -3.0, alto)
	await foto("cumbrera")
	var torre := Vector3.INF
	for t: Node3D in juego.get_node("Adornos").get_children():
		if t.name.begins_with("TorreReloj") and t.global_position.distance_to(casa.global_position) < 15.0:
			torre = t.global_position
	await desde("pasarela_lado", casa.to_global(Vector3(-6, 9.5, 7.5)), v.global_position.lerp(torre + Vector3.UP * 8.0, 0.5))
	mira_a(torre)
	await andar(1.1)
	await foto("pasarela")
	var fin: Vector3 = await saltar_a(v.global_position, torre, 0.05, true, 1.8)
	comprobar("y por la pasarela al mirador de la torre", fin.y > 8.3 and Vector2(fin.x - torre.x, fin.z - torre.z).length() < 1.5, [fin, torre])
	await foto("mirador")


func _cajas() -> void:
	await con("lobo")
	var c: RigidBody3D = juego.get_node("Obstaculos/RegaloSuelto")
	var antes := c.global_position
	await poner(suelo(antes.x - 1.6, antes.z - 0.1, 2.0), antes)
	raton(MOUSE_BUTTON_LEFT, true)
	await seg(0.1)
	raton(MOUSE_BUTTON_LEFT, false)
	await seg(1.5)
	comprobar("las cajas se empujan", c.global_position.distance_to(antes) > 0.5, c.global_position.distance_to(antes))
	await foto("cajas")
	casas[0].get_node("Puerta").abrir()
	await pulsar_tecla(KEY_BACKSPACE)
	await seg(0.8)
	comprobar("Retroceso: él a la entrada, las cajas en su sitio y las puertas cerradas", v.global_position.distance_to(Vector3(0, 0, 56)) < 0.5
		and c.global_position.distance_to(antes) < 0.4 and not casas[0].get_node("Puerta").abierta, [v.global_position, c.global_position.distance_to(antes)])
