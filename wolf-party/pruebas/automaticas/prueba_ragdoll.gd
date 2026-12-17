# Prueba del ragdoll de la muerte: un elfo en un suelo cae muerto y se guardan fotos para ver cómo se queda.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_ragdoll.tscn -- <carpeta de fotos>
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
	var nombres := ["lobo", "lobo_albino", "bruja", "cazador", "vidente", "papanoel", "baltasar", "cupido", "elfo"]
	var todos: Array[Personaje] = []
	for k in nombres.size():
		var p := (load("res://personajes/%s/%s.tscn" % [nombres[k], nombres[k]]) as PackedScene).instantiate() as Personaje
		add_child(p)
		p.position = Vector3((k % 3 - 1) * 3.0, 0.05, -(k / 3) * 12.0)
		todos.append(p)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 38.0
	cam.current = true
	await seg(1.2)
	await foto_grupos("0_de_pie", cam)
	for p in todos:
		p.velocity = Vector3(0, 0, -1.5)
		p._morir()
	var antes := 0.0
	for t in [0.4, 0.9, 2.0, 5.0]:
		await seg(t - antes)
		antes = t
		await foto_grupos("muertos_%.1fs" % t, cam)
	for k in todos.size():
		var sk := todos[k].modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		print(nombres[k], " ragdoll: ", sk.get_node_or_null("Ragdoll") != null, " caderas y=%.2f" % (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin).y)
	get_tree().quit()


func seg(s: float) -> void:
	await get_tree().create_timer(s).timeout


func foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, nombre])


func foto_grupos(nombre: String, cam: Camera3D) -> void:
	for g in 3:
		cam.look_at_from_position(Vector3(0, 2.6, -g * 12.0 + 6.0), Vector3(0, 0.3, -g * 12.0))
		await foto("%s_g%d" % [nombre, g])
