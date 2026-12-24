# Fotos rápidas de la mansión, sin personajes ni juego: solo la escena, las cámaras que se piden y a guardar. Sirve para ver el arte
# mientras se hace (lobo-characters/mapa/mansion).
#   godot --path . --resolution 960x540 res://pruebas/automaticas/fotos_mansion.tscn -- /ruta/ [toma ...]
# Sin tarjeta gráfica, con el dibujo de verdad (mobile) y no con el de OpenGL, que saca los colores más oscuros y vivos de lo que son:
#   VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a godot --audio-driver Dummy --rendering-driver vulkan ...
# Cada toma: nombre:x,y,z:x,y,z[:campo de visión] (desde dónde y a dónde mira). Sin ninguna, las de TOMAS.
# Con hora=H (0 a 24), a esa hora: si no, con la luz de partida.
# Con "objetos" salen los objetos al azar (siempre los mismos).
# Con premio=estrella:x,y,z (o racimo, chocolate: Hallazgo.TIPOS) sale ese objeto ahí. Vale repetirlo.
# Con quien=lobo:x,y,z:giro sale además ese personaje, de pie (los pies en x, y, z; con 0 grados mira al sur). Vale repetirlo.
extends Node3D

const TOMAS := {
	"entrada": [Vector3(0, 2.2, 11.0), Vector3(0, 3.6, 0), 70.0],
	"atrio_alto": [Vector3(10.6, 12.2, 5.0), Vector3(-2, 8.6, -2), 75.0],
	"atrio_desde_arriba": [Vector3(-9.0, 17.0, 9.0), Vector3(1, 6.0, 0), 75.0],
	"copa": [Vector3(8.0, 16.5, -9.5), Vector3(0, 18.5, 0), 75.0],
	"biblioteca": [Vector3(-13.0, 2.4, -1.5), Vector3(-20.0, 1.6, -9.5), 72.0],
	"biblioteca2": [Vector3(-21.5, 2.6, -10.8), Vector3(-14.5, 1.3, -2.5), 72.0],
	"salon": [Vector3(21.8, 2.3, 1.0), Vector3(14.5, 1.0, 8.5), 72.0],
	"salon2": [Vector3(13.0, 2.2, 10.8), Vector3(20.0, 1.0, 2.0), 72.0],
	"escalera": [Vector3(-11.2, 2.0, -12.9), Vector3(-5.0, 2.6, -16.5), 75.0],
	"sotano": [Vector3(8.0, -2.9, 8.0), Vector3(-2, -3.6, -3), 72.0],
	"fuera": [Vector3(16.0, 7.0, 46.0), Vector3(0, 9.0, 0), 60.0],
}


func _ready() -> void:
	var donde := "user://"
	var tomas := {}
	var gente := []
	var premios := []
	var objetos := false
	var abiertas := false
	var hora := -1.0
	for a in OS.get_cmdline_user_args():
		var q := a.split(":")
		if a.begins_with("hora="):
			hora = float(a.substr(5))
		elif a.begins_with("premio="):
			premios.append([StringName(q[0].substr(7)), _v(q[1])])
		elif a.begins_with("quien="):
			gente.append([q[0].substr(6), _v(q[1]), float(q[2])])
		elif q.size() >= 3:
			tomas[q[0]] = [_v(q[1]), _v(q[2]), float(q[3]) if q.size() > 3 else 70.0]
		elif a == "objetos":
			objetos = true
		elif a == "abiertas":
			abiertas = true
		elif TOMAS.has(a):
			tomas[a] = TOMAS[a]
		elif a.begins_with("/"):
			donde = a.path_join("")
	if tomas.is_empty():
		tomas = TOMAS
	var mapa := (load("res://mapas/mansion/mansion.tscn") as PackedScene).instantiate()
	mapa.set_script(null)                                    # nada de menús ni personajes
	for n in ["HUD", "Selector", "Camara"]:
		mapa.get_node(n).free()
	add_child(mapa)
	var puertas := (load("res://mapas/mansion/puertas.tscn") as PackedScene).instantiate()
	mapa.add_child(puertas)
	for pu: Puerta in puertas.get_children():
		mapa.get_node(^"Arte").apuntar_a_varias(pu, pu.get_meta(&"zonas"))
		if abiertas:
			pu.abrir()
	if hora >= 0.0:
		var ciclo := (load("res://mapas/mansion/ciclo_mansion.gd") as GDScript).new() as CicloDia
		ciclo.name = "CicloDia"
		ciclo.hora = hora
		ciclo.avanza = false
		mapa.add_child(ciclo)
	if objetos:
		var o := (load("res://mapas/mansion/objetos.tscn") as PackedScene).instantiate()
		o.get_node("Reparto").semilla = 3
		mapa.add_child(o)
	for par: Array in premios:
		var h := Hallazgo.new()
		h.tipo = par[0]
		add_child(h)
		h.global_position = par[1]
	if not gente.is_empty():                                 # si el personaje se carga mientras se preparan las mallas del mapa, Godot se cuelga
		await get_tree().create_timer(6.0).timeout
	for g: Array in gente:
		for f: FichaPersonaje in FichaPersonaje.todas():
			if f.resource_path.get_base_dir().get_file() == g[0]:
				var p := f.escena.instantiate() as Personaje
				p.ficha = f
				p.controlable = false
				p.position = g[1]
				add_child(p)
				p.modelo.rotation.y = deg_to_rad(g[2])
	if not gente.is_empty():
		await get_tree().create_timer(1.5).timeout
	var camara := Camera3D.new()
	camara.near = 0.05
	camara.far = 260.0
	add_child(camara)
	camara.make_current()
	for nombre: String in tomas:
		camara.fov = tomas[nombre][2]
		camara.look_at_from_position(tomas[nombre][0], tomas[nombre][1])
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(donde + nombre + ".png")
		print("FOTO %s (%d dibujos, %d triángulos, %d s)" % [nombre, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), Time.get_ticks_msec() / 1000])
	get_tree().quit()


func _v(t: String) -> Vector3:
	var p := t.split_floats(",")
	return Vector3(p[0], p[1], p[2])
