# Dibuja el icono de la azada para AzadaHud (azada.png, en esta carpeta): la azada del juego, de perfil y en diagonal (la
# chapa arriba a la derecha), pintada como en el mapa y con el fondo transparente. Hay que volver a pasarlo si cambia:
#   godot --path . res://personajes/elfo/azada/hacer_icono.tscn
extends Node

const PaletaElfo = preload("res://personajes/elfo/paleta_elfo.gd")
const Pintura = preload("res://personajes/elfo/pintura.gd")
const TAM := Vector2i(192, 192)
const ANGULO := 50.0                  ## grados de la diagonal
const MARGEN := 0.05
const GIRO := 55.0                    ## grados sobre el mango
const DESDE_ARRIBA := 25.0            ## grados que se ve desde arriba


func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = TAM * 2
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var azada := (load("res://objetos/azada/azada.glb") as PackedScene).instantiate() as Node3D
	vp.add_child(azada)
	Pintura.vestir(azada, PaletaElfo.new(), {})
	# modelo: +Y por el mango, +Z la chapa. El mango sube en diagonal a la derecha y la chapa mira a la izquierda, de perfil
	var d := Vector3(cos(deg_to_rad(ANGULO)), sin(deg_to_rad(ANGULO)), 0.0)
	var z := Vector3(-d.y, d.x, 0.0)
	# girada sobre el mango y algo vista desde arriba, para que se vea la cara de la chapa
	var b := Basis(z.cross(d) * -1.0, d, z).orthonormalized() * Basis(Vector3.UP, deg_to_rad(GIRO))
	azada.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(DESDE_ARRIBA)) * b, Vector3.ZERO)
	var caja := AABB()
	var primera := true
	for m: MeshInstance3D in azada.find_children("*", "MeshInstance3D", true, false):
		var c := azada.transform * m.transform * m.mesh.get_aabb()
		caja = c if primera else caja.merge(c)
		primera = false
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
	cam.size = maxf(caja.size.x, caja.size.y) * (1.0 + MARGEN * 2.0)
	cam.position = caja.get_center() + Vector3(0, 0, 3)
	vp.add_child(cam)
	cam.current = true
	for i in 4:
		await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.resize(TAM.x, TAM.y, Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path("res://personajes/elfo/azada/azada.png"))
	print("icono azada")
	get_tree().quit()
