# Prueba del destello rojo al perder vida: cada personaje recibe un golpe y se guardan fotos antes, en lo más fuerte del
# destello y cuando ya se ha apagado; comprueba que el uniforme "golpe" sube y vuelve a 0, y que sin perder vida no pasa nada.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_destello.tscn -- <carpeta de fotos> [personaje,...]
extends Node3D

var out := "user://prueba_destello"
var fallos := 0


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
	suelo.position = Vector3(0, -0.5, 0)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = caja.size
	m.mesh = bm
	suelo.add_child(m)
	add_child(suelo)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sol)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 38.0
	cam.current = true
	var nombres: Array = ["lobo", "lobo_albino", "bruja", "cazador", "vidente", "papanoel", "baltasar", "cupido", "elfo"]
	if args.size() > 1:
		nombres = Array(args[1].split(","))
	for n: String in nombres:
		var p := (load("res://personajes/%s/%s.tscn" % [n, n]) as PackedScene).instantiate() as Personaje
		add_child(p)
		p.position = Vector3(0, 0.05, 0)
		cam.look_at_from_position(Vector3(0, 1.4, 5.5), Vector3(0, 0.95, 0))
		await seg(1.0)
		var m0 := _golpe(p)
		await foto("%s_0_antes" % n)
		p._aplicar_golpe(p.vida - 3.0, Vector3.ZERO, 0.0, 3.0)         # un golpe suave
		await seg(0.03)
		var suave := _golpe(p)
		await seg(0.6)
		p._aplicar_golpe(p.vida - 40.0, Vector3.ZERO, 0.0, 40.0)       # y uno fuerte
		await seg(0.03)
		var fuerte := _golpe(p)
		await foto("%s_1_golpe" % n)
		await seg(0.7)
		var despues := _golpe(p)
		await foto("%s_2_despues" % n)
		comprobar("%s: sin golpe, sin destello" % n, m0 == 0.0, m0)
		comprobar("%s: un golpe suave tiñe (%.2f) y uno fuerte más (%.2f)" % [n, suave, fuerte], suave > 0.3 and fuerte > suave and fuerte <= 1.0, [suave, fuerte])
		comprobar("%s: el destello se apaga" % n, despues < 0.01, despues)
		var vida := p.vida
		p._aplicar_golpe(vida, Vector3.ZERO, 0.0, 5.0)                 # "daño" pero sin perder vida (ya la tiene así): nada
		await seg(0.03)
		comprobar("%s: si no pierde vida, no destella" % n, _golpe(p) == 0.0, _golpe(p))
		p.queue_free()
		await get_tree().process_frame
	print("FALLOS ", fallos)
	get_tree().quit()


# el máximo del uniforme "golpe" entre las mallas del modelo
func _golpe(p: Personaje) -> float:
	var mx := 0.0
	for m: MeshInstance3D in p.modelo.find_children("*", "MeshInstance3D", true, false):
		mx = maxf(mx, float(m.get_instance_shader_parameter(&"golpe") if m.get_instance_shader_parameter(&"golpe") != null else 0.0))
	return mx


func comprobar(que: String, ok: bool, dato: Variant = null) -> void:
	if not ok:
		fallos += 1
	print("PRUEBA ", "ok   " if ok else "FALLA", " ", que, "  ", dato if dato != null else "")


func seg(s: float) -> void:
	await get_tree().create_timer(s).timeout


func foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, nombre])
