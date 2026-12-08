# Prueba del sombreado toon: todos los personajes en el pueblo, con sus herramientas. Comprueba que no se ha quedado ninguna
# pieza sin él y que el mapa no lo lleva, y guarda fotos de cuerpo entero, de cerca y por detrás, de día, al ocaso y de noche.
# Con "antes" las hace sin toon (para comparar); con "solo=lobo,bruja", solo de esos; con "horas=10", solo a esa hora.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_toon.tscn -- <carpeta de fotos> [antes] [solo=lobo] [horas=10,18.2,0]
extends "res://pruebas/automaticas/prueba_apuntar.gd"

const SITIO := Vector3(0, 0, 50)

var camara := Camera3D.new()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_toon"
	DirAccess.make_dir_recursive_absolute(out)
	Toon.activo = not args.has("antes")
	var horas := [10.0, 17.6, 0.0]
	var solo := []
	for a in args:
		if a.begins_with("solo="):
			solo = Array(a.substr(5).split(","))
		if a.begins_with("horas="):
			horas = Array(a.substr(6).split(",")).map(func(h): return float(h))
	juego = (load("res://mapas/pueblo/pueblo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(0.5)
	var ciclo: Node = juego.find_child("CicloDia", true, false)
	if ciclo == null:
		for n in juego.get_children():
			if "duracion_dia" in n:
				ciclo = n
	ciclo.avanza = false
	juego.jugar(juego.fichas[0])
	await seg(0.2)
	juego.personaje.visible = false
	juego.personaje.controlable = false
	juego.personaje.global_position = SITIO + Vector3(0, 0, 8)
	camara.fov = 36.0
	camara.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camara)
	camara.make_current()
	var todos: Array[Personaje] = []
	for f in FichaPersonaje.todas():
		var id := f.resource_path.get_base_dir().get_file()
		if not solo.is_empty() and not solo.has(id):
			continue
		var p := f.escena.instantiate() as Personaje
		p.ficha = f
		p.controlable = false
		juego.add_child(p)
		p.recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3(todos.size() * 1.35, 0, 0)))
		todos.append(p)
		if Toon.activo:
			var sin := _sin_toon(p)
			comprobar("%s: todo lleva el toon" % f.nombre, sin.is_empty(), sin)
	var sueltos := _sueltos()
	comprobar("las herramientas sueltas también", not Toon.activo or _sin_toon(sueltos).is_empty(), _sin_toon(sueltos))
	comprobar("el mapa no lo lleva", _con_toon(juego.get_node("Casas")) == 0)
	for h: float in horas:
		ciclo.hora = h
		for i in todos.size():
			todos[i].recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3((i - (todos.size() - 1) / 2.0) * 1.35, 0, 0)))
			todos[i].modelo.rotation.y = 0.0
		await seg(0.8)
		var x := (todos.size() - 1) * 0.675
		await _foto("todos_%02d" % int(h), Vector3(0, 1.5, 4.0 + x * 1.5), Vector3(0, 1.0, 0))
		await _medir("todos a la vista, a las %d h" % int(h))
		await _foto("todos_detras_%02d" % int(h), Vector3(0, 1.5, -4.0 - x * 1.5), Vector3(0, 1.0, 0))
		sueltos.visible = true
		await seg(0.2)
		await _foto("sueltos_%02d" % int(h), Vector3(-0.4, 1.5, 11.6), Vector3(0, 0.45, 8.9))
		sueltos.visible = false
		for p in todos:
			var q: String = p.ficha.resource_path.get_base_dir().get_file()
			var alto: float = p.ficha.camara_altura
			for otro in todos:
				otro.visible = otro == p
			var a := Vector3(0, 0, 3)
			p.recolocar(Transform3D(Basis.IDENTITY, SITIO + a))
			await seg(0.4)
			a = p.global_position - SITIO
			await _foto("%s_%02d_frente" % [q, int(h)], a + Vector3(-1.2, 1.4, 3.6), a + Vector3(0, 0.95, 0))
			await _foto("%s_%02d_cerca" % [q, int(h)], a + Vector3(-0.55, alto, 1.3), a + Vector3(0, alto * 0.93, 0))
			await _foto("%s_%02d_detras" % [q, int(h)], a + Vector3(1.4, 1.5, -3.4), a + Vector3(0, 0.95, 0))
			p.recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3(0, 0, 14)))
		for p in todos:
			p.visible = true
	print("FALLOS ", fallos)
	get_tree().quit()


# las herramientas que se encuentran por el mapa, en fila
func _sueltos() -> Node3D:
	var n := Node3D.new()
	var escoba := Escoba.new()
	var azada := Azada.new()
	var cosas: Array[Node3D] = [escoba, azada]
	for t in Hallazgo.TIPOS:
		var h := Hallazgo.new()
		h.tipo = t
		cosas.append(h)
	for i in cosas.size():
		cosas[i].position = SITIO + Vector3((i - 2) * 0.55, 0, 9)
		n.add_child(cosas[i])
	juego.add_child(n)
	n.visible = false
	return n


func _foto(nombre: String, desde: Vector3, hacia: Vector3) -> void:
	for c: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	camara.look_at_from_position(SITIO + desde, SITIO + hacia)
	await get_tree().process_frame
	await foto(nombre)


# lo que cuesta dibujar lo que se ve ahora mismo (media de 60 cuadros)
func _medir(que: String) -> void:
	var v := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(v, true)
	var gpu := 0.0
	var cpu := 0.0
	for i in 70:
		await get_tree().process_frame
		if i >= 10:
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(v) / 60.0
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(v) / 60.0
	RenderingServer.viewport_set_measure_render_time(v, false)
	print("MEDIDA %s: %.2f ms de GPU, %.2f ms de CPU, %d llamadas de dibujo, %d triángulos" % [que, gpu, cpu,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


# las piezas con un material de los de siempre (menos las que se tapan con uno invisible y las luces)
func _sin_toon(p: Node) -> Array:
	var sin := []
	for mi: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is ArrayMesh:
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s)
				if m is ShaderMaterial and (m as ShaderMaterial).shader.code.contains("discard"):
					continue
				var toon := m is ShaderMaterial and m.get_shader_parameter(&"pliegues") != null
				if not toon and not (m is BaseMaterial3D and (m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or m.albedo_color.a == 0.0)):
					sin.append("%s/%s" % [mi.name, m.resource_name if m else "-"])
	return sin


func _con_toon(n: Node) -> int:
	var con := 0
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				con += int(mi.get_active_material(s) is ShaderMaterial and (mi.get_active_material(s) as ShaderMaterial).next_pass != null)
	return con
