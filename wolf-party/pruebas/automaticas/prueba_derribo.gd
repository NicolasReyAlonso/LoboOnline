# Prueba del derribo: a 0 de vida el personaje cae hecho un ragdoll y, pasado derribado_s, se levanta con la animación
# que va con cómo ha quedado (Derribo), donde ha quedado, y vuelve a poder andar. Se le tira de cuatro maneras (hacia
# delante, hacia atrás y a cada lado), para que quede de varias formas.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_derribo.tscn -- <carpeta de fotos> [personaje,...]
# Con --headless no hay fotos y va en segundos.
extends Node3D

const EMPUJES := {"adelante": Vector3(0, 1.5, 5.0), "atras": Vector3(0, 1.5, -5.0), "izquierda": Vector3(5.0, 1.5, 0),
	"derecha": Vector3(-5.0, 1.5, 0)}

var out := "user://prueba_derribo"
var fallos := 0
var cam: Camera3D
var pantalla := DisplayServer.get_name() != "headless"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_suelo(Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	_suelo(Vector3(0, 1.0, -9.0), Vector3(20, 4, 1))         # una pared: que no se levante dentro de ella
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sol)
	cam = Camera3D.new()
	add_child(cam)
	cam.fov = 45.0
	cam.current = true
	var nombres: Array = args[1].split(",") if args.size() > 1 else ["elfo"]
	for n: String in nombres:
		for como: String in EMPUJES:
			await _derribar(n, como, Vector3.ZERO)
		await _derribar(n, "contra la pared", Vector3(0, 0, -7.9))
	print("FALLOS ", fallos)
	get_tree().quit()


func _derribar(nombre: String, como: String, donde: Vector3) -> void:
	var p := (load("res://personajes/%s/%s.tscn" % [nombre, nombre]) as PackedScene).instantiate() as Personaje
	add_child(p)
	p.position = donde + Vector3(0, 0.05, 0)
	var empuje: Vector3 = EMPUJES.get(como, Vector3(0, 1.5, -5.0))
	cam.look_at_from_position(donde + Vector3(4.5, 2.2, 3.5), donde + Vector3(0, 0.5, 0))
	await seg(1.0)
	var antes := p.global_position
	p._aplicar_golpe(0.0, empuje * p.peso, 0.0, p.vida)
	var sk := p.modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	await seg(0.3)
	comprobar("%s %s: derribado, es un ragdoll" % [nombre, como], p.esta_derribado() and sk.get_node_or_null("Ragdoll") != null)
	await foto("%s_%s_0_cae" % [nombre, como])
	await seg(p.derribado_s - 0.5)
	await foto("%s_%s_1_tumbado" % [nombre, como])
	var cadera := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin
	await _esperar(func() -> bool: return not p.esta_derribado(), 1.0)
	comprobar("%s %s: se levanta, sin ragdoll" % [nombre, como], not p.esta_derribado() and sk.get_node_or_null("Ragdoll") == null)
	print("  %s %s: %s (%.0f° de diferencia), %.2f s, se movió %.2f m; cadera del ragdoll a %.2f m del cuerpo" % [nombre, como,
		p.levantarse_anim, _error(p), p.levantarse_s, Vector2(p.global_position.x - antes.x, p.global_position.z - antes.z).length(),
		Vector2(cadera.x - p.global_position.x, cadera.z - p.global_position.z).length()])
	comprobar("%s %s: elige una animación de levantarse" % [nombre, como], p.levantarse_anim != &"" or Derribo.candidatas(p.anim_player).is_empty(), p.levantarse_anim)
	var en_pared := donde != Vector3.ZERO
	comprobar("%s %s: no se mete en la pared" % [nombre, como], not en_pared or p.global_position.z > -8.5 + 0.2, p.global_position)
	for i in 4:
		await foto("%s_%s_2_levanta_%d" % [nombre, como, i])
		await seg(0.12 if i < 3 else 0.0)
	await seg(p.levantarse_s + 0.3)
	var de_pie := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin).y - p.global_position.y
	comprobar("%s %s: acaba de pie" % [nombre, como], de_pie > 0.8 * sk.get_bone_global_rest(sk.find_bone("Head")).origin.y, de_pie)
	comprobar("%s %s: el modelo derecho" % [nombre, como], absf(p.modelo.rotation.x) < 0.01 and absf(p.modelo.rotation.z) < 0.01, p.modelo.rotation)
	comprobar("%s %s: sin la pose del ragdoll encima" % [nombre, como], sk.get_node_or_null("PoseCongelada") == null)
	await foto("%s_%s_3_de_pie" % [nombre, como])
	var ya := p.global_position
	p.controlable = true
	Input.action_press(&"mover_atras")             # (+z: lejos de la pared)
	await seg(0.6)
	Input.action_release(&"mover_atras")
	comprobar("%s %s: vuelve a andar" % [nombre, como], p.global_position.distance_to(ya) > 0.3, p.global_position.distance_to(ya))
	p.queue_free()
	await seg(0.2)


func _error(p: Personaje) -> float:
	return p.levantarse_error


func _suelo(pos: Vector3, tam: Vector3) -> void:
	var s := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = tam
	c.shape = caja
	s.add_child(c)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	m.mesh = bm
	s.add_child(m)
	s.position = pos
	add_child(s)


func comprobar(que: String, bien: bool, dato: Variant = null) -> void:
	if not bien:
		fallos += 1
	print("PRUEBA %s %s  %s" % ["ok   " if bien else "FALLA", que, dato if dato != null else ""])


func seg(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _esperar(que: Callable, s: float) -> bool:
	for i in roundi(s * 60.0):
		if que.call():
			return true
		await get_tree().physics_frame
	return que.call()


func foto(nombre: String) -> void:
	if not pantalla:
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(nombre + ".png"))
