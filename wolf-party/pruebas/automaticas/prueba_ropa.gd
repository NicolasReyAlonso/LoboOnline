# Prueba de la ropa (capas, faldas, capuchas): el personaje quieto con el aire empujándola como si fuese en cada dirección
# (ver Montaje.estela), y fotos de lado y de espaldas para ver si la tela atraviesa el cuerpo.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_ropa.tscn -- <carpeta de fotos> [personaje] [m/s]
extends Node3D

var out := "user://prueba_ropa"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var quien := args[1] if args.size() > 1 else "vidente"
	var rapidez := float(args[2]) if args.size() > 2 else 4.0
	DirAccess.make_dir_recursive_absolute(out)
	var suelo := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(40, 1, 40)
	c.shape = caja
	suelo.add_child(c)
	suelo.position.y = -0.5
	add_child(suelo)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-40, 150, 0)
	sol.light_energy = 1.6
	var sol2 := DirectionalLight3D.new()
	sol2.rotation_degrees = Vector3(-30, -30, 0)
	add_child(sol2)
	add_child(sol)
	var p := (load("res://personajes/%s/%s.tscn" % [quien, quien]) as PackedScene).instantiate() as Personaje
	add_child(p)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40.0
	cam.current = true
	var Montaje = load("res://personajes/%s/montaje.gd" % quien)
	await seg(1.0)
	var casos := {"quieto": Vector3.ZERO, "adelante": Vector3(0, 0, rapidez), "atras": Vector3(0, 0, -rapidez),
		"izquierda": Vector3(rapidez, 0, 0), "derecha": Vector3(-rapidez, 0, 0)}
	for nombre: String in casos:
		Montaje.reiniciar(p.montaje)
		for i in 120:
			await get_tree().physics_frame
			Montaje.estela(p.montaje, casos[nombre])
		for vista: String in ["lado", "espalda", "frente"]:
			match vista:
				"lado":
					cam.look_at_from_position(Vector3(3.2, 1.2, 0.0), Vector3(0, 1.0, 0))
				"espalda":
					cam.look_at_from_position(Vector3(0, 1.4, -3.2), Vector3(0, 1.0, 0))
				"frente":
					cam.look_at_from_position(Vector3(0, 1.4, 3.2), Vector3(0, 1.0, 0))
			await get_tree().process_frame
			await get_tree().process_frame
			await foto("%s_%s" % [nombre, vista])
	get_tree().quit()


func seg(s: float) -> void:
	await get_tree().create_timer(s).timeout


func foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, nombre])
