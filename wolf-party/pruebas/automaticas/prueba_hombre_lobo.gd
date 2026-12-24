# Prueba del hombre lobo (personajes/hombre_lobo): sale el primero en el selector, trae los huesos y las animaciones que usa
# Lobo, la cola tiene su física y no pisa por debajo del suelo. Saca fotos de sus poses.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_hombre_lobo.tscn -- <carpeta de fotos>
extends Node3D

const ANIMS := ["andar", "trotar", "correr", "saltar", "caer", "pisar_suelo", "rugir", "zarpazo_izq", "zarpazo_der", "agarrarse",
	"colgado", "subir", "encaramarse", "colgado_lateral_der", "colgado_lateral_izq", "levantarse_boca_arriba", "levantarse_lado_izq",
	"levantarse_lado_der", "levantarse_boca_abajo"]
var out := "user://prueba_hombre_lobo"
var fallos := 0
var cam: Camera3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_escenario()
	var ficha: FichaPersonaje = FichaPersonaje.todas()[0]
	comprobar("es el primero del selector", ficha.nombre == "Hombre lobo", ficha.nombre)
	var p := ficha.escena.instantiate() as Personaje
	p.ficha = ficha
	p.skin = ficha.skin_por_defecto()
	add_child(p)
	p.controlable = false
	await seg(0.8)
	comprobar("es un Lobo (zarpazo y rugido)", p is Lobo and p is HombreLobo)
	for n in ANIMS:
		comprobar("animación " + n, p.anim_player.has_animation(n))
	var sk := p.modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	comprobar("cinco huesos de cola", range(1, 6).all(func(i: int) -> bool: return sk.find_bone("Tail%d" % i) >= 0))
	for n in ["Lobo_Cuerpo", "Lobo_Vaquero", "Lobo_Pelo", "Lobo_ColaPelo", "Lobo_Garras", "Lobo_Dientes", "Lobo_Iris"]:
		comprobar("malla " + n, p.find_child(n, true, false) is MeshInstance3D)
	await foto("quieto_frente")
	# las prendas: una a la vista cada vez, y la piel que tapa, oculta
	comprobar("seis skins en la ficha", ficha.skins.keys() == HombreLobo.PRENDAS.keys(), ficha.skins.keys())
	var mallas := ["Lobo_Cuerpo", "Lobo_Pelo"].map(func(n: String) -> MeshInstance3D: return p.find_child(n, true, false))
	_mirar(Vector3(2.4, 1.2, 3.4), Vector3(0, 1.0, 0))
	for s: StringName in ficha.skins:
		p.skin = s
		await seg(0.15)
		var vistas := HombreLobo.PRENDAS.values().filter(func(n: String) -> bool: return (p.find_child(n, true, false) as MeshInstance3D).visible)
		comprobar("skin %s: solo su prenda" % s, vistas == [HombreLobo.PRENDAS[s]], vistas)
		var bien := true
		for malla: MeshInstance3D in mallas:
			for i in malla.mesh.get_surface_count():
				var n := malla.mesh.surface_get_material(i).resource_name
				bien = bien and (n.contains("_Cubierto_") and n.contains("_" + s)) == (malla.get_surface_override_material(i) != null)
		comprobar("skin %s: oculta la piel y el pelo que tapa" % s, bien)
		await foto("skin_" + s)
	# las costuras y la vista de atrás, de cerca
	for s: StringName in ficha.skins:
		p.skin = s
		_mirar(Vector3(0.55, 1.0, 1.35), Vector3(0, 0.88, 0))
		await seg(0.15)
		await foto("costura_" + s)
		_mirar(Vector3(1.6, 1.1, -2.2), Vector3(0, 0.88, 0))
		await seg(0.15)
		await foto("detras_" + s)
	p.cambiar_skin(1)
	comprobar("de la última pasa a la primera", p.skin == ficha.skin_por_defecto(), p.skin)
	_mirar(Vector3(3.6, 1.5, 3.2), Vector3(0, 1.1, 0))
	await seg(0.1)
	await foto("quieto_tres")
	_mirar(Vector3(-2.6, 1.7, -4.2), Vector3(0, 1.1, 0))
	await seg(0.1)
	await foto("quieto_atras")
	_mirar(Vector3(0.7, 1.75, 1.7), Vector3(0, 1.72, 0.1))
	await seg(0.1)
	await foto("cara")
	_mirar(Vector3(3.6, 1.5, 3.2), Vector3(0, 1.1, 0))
	(p as Lobo)._lanzar_accion(&"zarpazo_der")
	await seg(0.47)
	await foto("zarpazo")
	await seg(1.0)
	(p as Lobo)._lanzar_accion(&"rugir")
	await seg(0.8)
	await foto("rugir")
	await seg(2.0)
	# las animaciones tal cual (sin el árbol): marchas de lado y levantarse
	(p as Lobo).arbol.active = false
	p.set_physics_process(false)
	_mirar(Vector3(5.0, 1.2, 0.3), Vector3(0, 1.0, 0))
	for par in [["andar", 0.25], ["trotar", 0.17], ["correr", 0.1], ["correr", 0.35], ["caer", 0.4], ["levantarse_boca_arriba", 0.03], ["levantarse_boca_abajo", 0.03],
			["levantarse_boca_arriba", 0.9]]:
		p.anim_player.play(par[0])
		p.anim_player.seek(0.0, true)
		await seg(par[1])
		await foto("%s_%d" % [par[0], int(par[1] * 100)])
	# las prendas en plena zancada, de cerca: que no asome la piel
	_mirar(Vector3(2.0, 1.0, 1.7), Vector3(0, 0.85, 0))
	for s: StringName in ficha.skins:
		p.skin = s
		p.anim_player.play("correr")
		p.anim_player.seek(0.1, true)
		p.anim_player.pause()
		await seg(0.3)
		await foto("correr_" + s)
	p.skin = ficha.skin_por_defecto()
	_mirar(Vector3(5.0, 1.2, 0.3), Vector3(0, 1.0, 0))
	# tumbado quieto un rato: la cola se asienta junto a las piernas
	for n in ["levantarse_boca_arriba", "levantarse_boca_abajo"]:
		p.anim_player.play(n)
		p.anim_player.seek(0.0, true)
		p.anim_player.pause()
		await seg(1.5)
		await foto(n + "_quieto")
	print("FALLOS %d" % fallos)
	get_tree().quit(1 if fallos else 0)


func _mirar(desde: Vector3, a: Vector3) -> void:
	cam.position = desde
	cam.look_at(a)


func _escenario() -> void:
	var suelo := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	forma.shape = WorldBoundaryShape3D.new()
	suelo.add_child(forma)
	var malla := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(20, 20)
	malla.mesh = plano
	suelo.add_child(malla)
	add_child(suelo)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-40, 30, 0)
	sol.shadow_enabled = true
	add_child(sol)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.42, 0.45, 0.5)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.7, 0.72, 0.78)
	we.environment.ambient_light_energy = 0.6
	add_child(we)
	cam = Camera3D.new()
	cam.fov = 32
	add_child(cam)
	_mirar(Vector3(0, 1.3, 5.2), Vector3(0, 1.1, 0))


func comprobar(que: String, ok: bool, detalle: Variant = "") -> void:
	if ok:
		print("OK   ", que)
	else:
		fallos += 1
		print("MAL  ", que, "  ", detalle)


func seg(s: float) -> void:
	for i in maxi(1, roundi(s * 60.0)):
		await get_tree().physics_frame


func foto(nombre: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(nombre + ".png"))
