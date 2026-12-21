# Prueba del ragdoll de la muerte: un elfo en un suelo cae muerto y se guardan fotos para ver cómo se queda.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_ragdoll.tscn -- <carpeta de fotos> [personaje,...] [segundos,...]
# Con nombres, solo esos y con fotos de cerca (de lado y de frente) en vez de las de grupo.
extends Node3D

var out := "user://prueba_ragdoll"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var suelo := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(40, 1, 120)
	c.shape = caja
	suelo.add_child(c)
	suelo.position = Vector3(0, -0.5, -30)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = caja.size
	m.mesh = bm
	suelo.add_child(m)
	add_child(suelo)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sol)
	var solo: Array = args[1].split(",") if args.size() > 1 else []
	var nombres := ["hombre_lobo", "lobo", "lobo_albino", "bruja", "cazador", "vidente", "papanoel", "baltasar", "cupido", "elfo"]
	if not solo.is_empty():
		nombres = solo
	var todos: Array[Personaje] = []
	for k in nombres.size():
		var p := (load("res://personajes/%s/%s.tscn" % [nombres[k], nombres[k]]) as PackedScene).instantiate() as Personaje
		add_child(p)
		p.position = Vector3((k % 3 - 1) * 3.0, 0.05, -(k / 3) * 12.0) if solo.is_empty() else Vector3(k * 6.0, 0.05, 0.0)
		todos.append(p)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 38.0
	cam.current = true
	await seg(1.2)
	if not solo.is_empty():
		for k in todos.size():
			_describir(nombres[k], todos[k])
	await fotos("0_de_pie", cam, todos, solo)
	for p in todos:
		p.velocity = Vector3(0, 0, -1.5)
		p._morir()
	var antes := 0.0
	var tiempos: Array = [0.4, 0.9, 2.0, 5.0]
	if args.size() > 2:
		tiempos = Array(args[2].split(",")).map(func(x): return float(x))
	for t in tiempos:
		await seg(t - antes)
		antes = t
		await fotos("muertos_%.1fs" % t, cam, todos, solo)
		if not solo.is_empty():
			for k in todos.size():
				_flexiones(nombres[k], todos[k], t)
	for k in todos.size():
		var sk := todos[k].modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		print(nombres[k], " ragdoll: ", sk.get_node_or_null("Ragdoll") != null, " caderas y=%.2f" % (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin).y)
	get_tree().quit()


## Los huesos del ragdoll de "p": dónde están y cuánto miden, para afinar las cápsulas.
func _describir(nombre: String, p: Personaje) -> void:
	var sk := p.modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var k := sk.get_bone_global_rest(maxi(sk.find_bone("Head"), 0)).origin.y / Ragdoll.ALTO_REF
	print("== ", nombre, " k=%.2f" % k)
	for mi: MeshInstance3D in p.modelo.find_children("*", "MeshInstance3D", true, false):
		print("   malla %s visible=%s tamaño=%s" % [mi.name, mi.is_visible_in_tree(), mi.get_aabb().size.snapped(Vector3.ONE * 0.01)])
	for h in Ragdoll.HUESOS:
		var b := sk.find_bone(h.hueso)
		if b >= 0:
			var padre := sk.get_bone_parent(b)
			print("   padre de %s: %s" % [h.hueso, sk.get_bone_name(padre) if padre >= 0 else "-"])
	for h in Ragdoll.HUESOS:
		var i := sk.find_bone(h.hueso)
		if i < 0:
			print("   FALTA ", h.hueso)
			continue
		var r := sk.get_bone_global_rest(i)
		var j := sk.find_bone(h.hasta) if h.hasta != "" else -1
		var largo := (sk.get_bone_global_rest(j).origin - r.origin).length() if j >= 0 else -1.0
		print("   %-15s y=%.2f z=%.2f largo=%.2f radio=%.3f" % [h.hueso, r.origin.y, r.origin.z, largo, h.r * k])


## La inclinación de cada hueso físico (grados sobre el horizonte; 90 = vertical hacia arriba, -90 = hacia abajo) y hacia
## dónde mira en el plano (0 = +z, el frente del personaje), para ver cómo se ha doblado.
func _flexiones(nombre: String, p: Personaje, t: float) -> void:
	var sk := p.modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var sim := sk.get_node("Ragdoll")
	var linea := "%s a %.1fs:" % [nombre, t]
	for f in sim.get_children():
		if not f is PhysicalBone3D:
			continue
		var forma := f.get_child(0) as CollisionShape3D
		if forma.shape is SphereShape3D:
			continue
		var eje: Vector3 = f.global_transform.basis * forma.transform.basis * Vector3.UP
		linea += " %s=%.0f" % [f.bone_name.replace("Left", "L").replace("Right", "R"), rad_to_deg(asin(clampf(eje.normalized().y, -1.0, 1.0)))]
	print(linea)


func seg(s: float) -> void:
	await get_tree().create_timer(s).timeout


func foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, nombre])


func fotos(nombre: String, cam: Camera3D, todos: Array[Personaje], solo: Array) -> void:
	if solo.is_empty():
		await foto_grupos(nombre, cam)
		return
	for k in todos.size():
		var c := todos[k].position + Vector3(0, 0.6, 0)
		for lado in ["lado", "frente"]:
			var d := Vector3(5.0, 1.8, 0.0) if lado == "lado" else Vector3(0.0, 1.8, 5.0)
			cam.look_at_from_position(c + d, c)
			await get_tree().process_frame
			await foto("%s_%s_%s" % [nombre, solo[k], lado])


func foto_grupos(nombre: String, cam: Camera3D) -> void:
	for g in 3:
		cam.look_at_from_position(Vector3(0, 2.6, -g * 12.0 + 6.0), Vector3(0, 0.3, -g * 12.0))
		await foto("%s_g%d" % [nombre, g])
