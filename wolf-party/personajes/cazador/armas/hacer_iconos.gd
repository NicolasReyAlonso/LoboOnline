# Dibuja los iconos de las armas del cazador para ArmasHud (hacha.png, escopeta.png y rifle.png, en esta carpeta): cada arma
# del modelo de juego, de perfil y en diagonal (la punta arriba a la derecha), con el estilo del juego y el fondo
# transparente. Hay que volver a pasarlo si cambian las armas del modelo:
#   godot --path . res://personajes/cazador/armas/hacer_iconos.tscn
extends Node

const MODELO := "res://personajes/cazador/modelo/cazador_v84.glb"
const TAM := Vector2i(256, 192)
const ANGULO := 32.0                  ## grados de la diagonal
const MARGEN := 0.06                  ## lo que se deja alrededor (proporción del lado)


func _ready() -> void:
	var inst: Node3D = (load(MODELO) as PackedScene).instantiate()
	add_child(inst)
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	for a in ["Hacha", "Escopeta", "Rifle"]:
		var orig: MeshInstance3D = inst.find_children("Cazador_" + a, "MeshInstance3D", true, false)[0]
		await _icono(orig.mesh, sk.get_bone_global_rest(sk.find_bone(a)), a.to_lower())
	get_tree().quit()


func _icono(malla: Mesh, hueso: Transform3D, nombre: String) -> void:
	var vp := SubViewport.new()
	vp.size = TAM * 2
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var d := Vector3(cos(deg_to_rad(ANGULO)), sin(deg_to_rad(ANGULO)), 0.0)
	var x := Vector3(0, 0, -1)
	var y := -d
	var giro := Basis(x, y, x.cross(y))   # el -Y del hueso (la punta) hacia arriba a la derecha, de perfil
	var mi := MeshInstance3D.new()
	mi.mesh = malla.duplicate(true)
	mi.transform = Transform3D(giro) * hueso.affine_inverse()
	vp.add_child(mi)
	Toon.vestir(mi)
	var caja := mi.transform * malla.get_aabb()
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-40, -30, 0)
	luz.light_energy = 1.2
	vp.add_child(luz)
	var entorno := WorldEnvironment.new()
	entorno.environment = Environment.new()
	entorno.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	entorno.environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	entorno.environment.background_mode = Environment.BG_CLEAR_COLOR
	vp.add_child(entorno)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var aspecto := float(TAM.x) / TAM.y
	cam.size = maxf(caja.size.y, caja.size.x / aspecto) * (1.0 + MARGEN * 2.0)
	cam.position = caja.get_center() + Vector3(0, 0, 3)
	vp.add_child(cam)
	cam.current = true
	for i in 4:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.resize(TAM.x, TAM.y, Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path("res://personajes/cazador/armas/%s.png" % nombre))
	print("icono ", nombre)
	vp.queue_free()
