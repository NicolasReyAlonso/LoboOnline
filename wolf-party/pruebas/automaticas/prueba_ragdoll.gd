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
	caja.size = Vector3(40, 1, 40)
	c.shape = caja
	suelo.add_child(c)
	suelo.position.y = -0.5
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = caja.size
	m.mesh = bm
	suelo.add_child(m)
	add_child(suelo)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sol)
	var e := (load("res://personajes/elfo/elfo.tscn") as PackedScene).instantiate() as Elfo
	add_child(e)
	var cam := Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(Vector3(1.6, 1.4, 1.9), Vector3(0, 0.3, -0.6))
	cam.current = true
	await seg(1.0)
	await foto("0_de_pie")
	e.velocity = Vector3(0, 0, -2.0)
	e._morir()
	var n := 0
	for t in [0.3, 0.7, 1.2, 2.5, 5.0]:
		await seg(t - (0.0 if n == 0 else [0.3, 0.7, 1.2, 2.5, 5.0][n - 1]))
		await foto("%d_muerto_%.1fs" % [n + 1, t])
		n += 1
	var sk: Skeleton3D = e.montaje.esqueleto
	var hips := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin
	print("caderas ", hips, " ragdoll: ", sk.get_node_or_null("Ragdoll"))
	get_tree().quit()


func seg(s: float) -> void:
	await get_tree().create_timer(s).timeout


func foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, nombre])
