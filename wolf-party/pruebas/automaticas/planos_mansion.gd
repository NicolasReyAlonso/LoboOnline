# Hace los planos de cada piso de la mansión para el minimapa (mapas/mansion/minimapa/piso_N.webp): la casa cortada por debajo
# de cada techo y vista desde arriba. Con el dibujo de verdad (mobile), como fotos_mansion; hay que repetirlo si cambia la casa.
#   godot --path . --rendering-method mobile res://pruebas/automaticas/planos_mansion.tscn
extends Node3D

const LADO_PX := 512
const CORTE := 3.4                   ## m sobre el suelo de cada piso


func _ready() -> void:
	var mapa := (load("res://mapas/mansion/mansion.tscn") as PackedScene).instantiate()
	var guion: GDScript = mapa.get_script()
	mapa.set_script(null)
	for n in ["HUD", "Selector", "Camara"]:
		mapa.get_node(n).free()
	add_child(mapa)
	mapa.get_node("Arte").set_process(false)              # todas las partes a la vez
	var vp := SubViewport.new()
	vp.size = Vector2i(LADO_PX, LADO_PX) * 2              # al doble y luego a la mitad: bordes limpios
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = guion.PLANO_LADO
	cam.near = 0.05
	cam.far = 9.0                                         # el piso y, por el hueco del atrio, el de debajo
	cam.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	var env := (mapa.get_node("WorldEnvironment") as WorldEnvironment).environment.duplicate() as Environment
	env.fog_enabled = false
	env.glow_enabled = false
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.07, 0.13)
	cam.environment = env
	vp.add_child(cam)
	add_child(vp)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://mapas/mansion/minimapa"))
	await get_tree().create_timer(4.0).timeout            # que se preparen las mallas
	for i in guion.PISOS.size():
		cam.position = Vector3(0.0, -5.0 + i * 5.0 + CORTE, 0.0)
		for k in 4:
			await RenderingServer.frame_post_draw
		var foto := vp.get_texture().get_image()
		foto.resize(LADO_PX, LADO_PX, Image.INTERPOLATE_LANCZOS)
		foto.convert(Image.FORMAT_RGB8)
		foto.save_webp("res://mapas/mansion/minimapa/piso_%d.webp" % i, true, 0.9)
		print("PLANO ", i)
	get_tree().quit()
