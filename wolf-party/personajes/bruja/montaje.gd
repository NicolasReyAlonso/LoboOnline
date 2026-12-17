# Monta lo que el .glb de la bruja no puede traer: la física de la ropa y el pelo (SpringBoneSimulator3D con cápsulas, a
# partir de fisica.json), la mirada de los ojos y la piel que queda tapada bajo la ropa. Copiado de lobo-characters
# (godot/prueba_rig/bruja.gd). La instancia tiene que estar ya en el árbol; el personaje mira a +z.
extends RefCounted

const Mirada = preload("mirada.gd")
const ESTELA_MAXIMA = 0.28
const PIEL_CUBIERTA = "M_Piel_Cubierta"        # piel bajo el corsé y las botas (para cambiar de ropa)


static func leer(ruta: String) -> Dictionary:
	return (load(ruta) as JSON).data


# coordenadas de fisica.json (Blender: z arriba, mira a -y) -> Godot (y arriba, mira a +z)
static func g(v: Array) -> Vector3:
	return Vector3(v[0], v[2], -v[1])


static func montar(inst: Node3D, fisica: Dictionary) -> Dictionary:
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var ocultas := ocultar(inst, PIEL_CUBIERTA)
	transparencias(inst)
	var mirada := Mirada.new()
	mirada.name = "Mirada"
	mirada.tope_lado = fisica.mirada.tope_lado
	mirada.tope_vertical = fisica.mirada.tope_vertical
	sk.add_child(mirada)
	var sim := SpringBoneSimulator3D.new()
	sim.name = "Fisica"
	sk.add_child(sim)
	var capsulas := {}
	for n in fisica.colisiones:
		var c: Dictionary = fisica.colisiones[n]
		var b := sk.find_bone(c.hueso)
		var inv := sk.get_bone_global_rest(b).affine_inverse()
		var a: Vector3 = inv * g(c.a)
		var z: Vector3 = inv * g(c.b)
		var cap := SpringBoneCollisionCapsule3D.new()
		cap.name = n
		sim.add_child(cap)
		cap.bone_name = c.hueso
		cap.radius = c.radio
		cap.height = (z - a).length() + 2.0 * c.radio
		cap.position_offset = (a + z) / 2.0
		cap.rotation_offset = Quaternion(Vector3.UP, (z - a).normalized())
		capsulas[n] = cap
	sim.setting_count = fisica.cadenas.size()
	var faltan := []
	for i in fisica.cadenas.size():
		var c: Dictionary = fisica.cadenas[i]
		var gr: Dictionary = fisica.grupos[c.grupo]
		if c.grupo == "pecho" and Graficos.nivel == Graficos.Nivel.BAJA:
			continue          # el balanceo del pecho es un detalle: en móviles flojos el pecho va rígido
		if sk.find_bone(c.raiz) < 0 or sk.find_bone(c.fin) < 0:
			faltan.append(c.nombre)
			continue
		sim.set_root_bone_name(i, c.raiz)
		sim.set_end_bone_name(i, c.fin)
		sim.set_radius(i, gr.radio)
		sim.set_stiffness(i, gr.rigidez)
		sim.set_drag(i, gr.arrastre)
		sim.set_gravity(i, gr.gravedad)
		sim.set_gravity_direction(i, Vector3.DOWN)
		# la inercia se mide respecto al personaje: si no, al correr o teletransportarlo la ropa sale disparada.
		# Lo que arrastra el aire al avanzar se da aparte, con estela()
		sim.set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_NODE)
		sim.set_center_node(i, sim.get_path_to(inst))
		sim.set_enable_all_child_collisions(i, false)
		sim.set_collision_count(i, gr.colisiones.size())
		for k in gr.colisiones.size():
			sim.set_collision_path(i, k, sim.get_path_to(capsulas[gr.colisiones[k]]))
	sim.reset()
	RopaColisiones.crear(sk, fisica, ["falda", "capa"], g)      # después del simulador: aparta la tela del cuerpo
	return {"estela": float(fisica.get("estela", 0.25)), "esqueleto": sk, "fisica": sim, "mirada": mirada, "capsulas": capsulas, "cadenas_sin_huesos": faltan,
		"superficies_ocultas": ocultas}


# empuja la ropa hacia atrás según la velocidad del personaje (m/s, en el mundo); llamar cada vez que cambie. Con
# tope: a más empuje la capa vuela horizontal
static func estela(montaje: Dictionary, velocidad: Vector3) -> void:
	# el simulador toma la fuerza en el espacio del esqueleto, que gira con el modelo: sin pasarla, el aire solo empujaba
	# hacia atrás yendo hacia +z (hacia -z metía la capa por el cuerpo)
	var al_esqueleto := (montaje.esqueleto as Skeleton3D).global_basis.get_rotation_quaternion().inverse()
	montaje.fisica.external_force = al_esqueleto * (-velocidad * montaje.estela).limit_length(ESTELA_MAXIMA)


# deja sin pintar las superficies con ese material
static func ocultar(inst: Node3D, material: String) -> int:
	var nada := StandardMaterial3D.new()
	nada.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	nada.albedo_color = Color(0, 0, 0, 0)
	var n := 0
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat and mat.resource_name == material:
				mi.set_surface_override_material(s, nada)
				n += 1
	return n


# las telas semitransparentes de dos caras (capa, mangas) escriben primero la profundidad de lo casi opaco: sin esto
# Godot ordena mal sus pliegues entre sí
static func transparencias(inst: Node3D) -> void:
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if mat and mat.resource_name in ["M_Capa_juego", "M_Manga_juego"]:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
