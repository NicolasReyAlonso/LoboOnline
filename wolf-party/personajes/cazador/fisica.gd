# Monta en Godot la física del cazador: SpringBoneSimulator3D con cápsulas y planos a partir de un fisica.json. Se llama
# una vez por cada uno: cazador/export/camisa/fisica.json (pecheras y solapas), pelo_fisica.json (flequillo) y
# equipo_fisica.json (bolsa, cantimploras y mochila), cada cual con su simulador porque la estela es distinta.
# Uso: var m = preload("res://personajes/cazador/fisica.gd").montar(instancia_del_glb, preload("res://personajes/cazador/fisica.gd").leer(ruta))
# La instancia tiene que estar ya en el árbol. El personaje mira a +z. Al moverlo: CazadorCamisa.estela(m, velocidad).
extends RefCounted

const ESTELA_MAXIMA = 0.28


static func leer(ruta: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ruta))


# coordenadas de fisica.json (Blender: z arriba, mira a -y) -> Godot (y arriba, mira a +z)
static func g(v: Array) -> Vector3:
	return Vector3(v[0], v[2], -v[1])


# el importador de glTF no siempre activa el color por vértice: sin esto, el pelo sale blanco
static func colores(inst: Node3D) -> void:
	for mi: MeshInstance3D in inst.find_children("*Mechas*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat:
				mat.vertex_color_use_as_albedo = true


static func montar(inst: Node3D, fisica: Dictionary) -> Dictionary:
	colores(inst)
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var sim := SpringBoneSimulator3D.new()
	sim.name = fisica.get("sistema", "FisicaPelo" if fisica.grupos.has("suelto") else "FisicaCamisa")
	sk.add_child(sim)
	var capsulas := {}
	for n in fisica.colisiones:
		var c: Dictionary = fisica.colisiones[n]
		var b := sk.find_bone(c.hueso)
		var inv := sk.get_bone_global_rest(b).affine_inverse()
		if c.has("normal"):                      # plano: la pieza colgada puede separarse del cuerpo, no meterse
			var plano := SpringBoneCollisionPlane3D.new()
			plano.name = n
			sim.add_child(plano)
			plano.bone_name = c.hueso
			plano.position_offset = inv * g(c.punto)
			plano.rotation_offset = Quaternion(Vector3.UP, (inv.basis * g(c.normal)).normalized())
			capsulas[n] = plano
			continue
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
		# las pecheras llevan bisagra de un solo eje (van y vienen sin cruzarse sobre la barriga); el cuello va libre
		if c.get("eje"):
			var local: Vector3 = sk.get_bone_global_rest(sk.find_bone(c.raiz)).basis.orthonormalized().inverse() * g(c.eje)
			sim.set_rotation_axis(i, SkeletonModifier3D.ROTATION_AXIS_CUSTOM)
			sim.set_rotation_axis_vector(i, local.normalized())
		# la inercia se mide respecto al personaje (si no, al teletransportarlo la ropa sale disparada); el aire al
		# avanzar se da aparte, con estela()
		sim.set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_NODE)
		sim.set_center_node(i, sim.get_path_to(inst))
		sim.set_enable_all_child_collisions(i, false)
		sim.set_collision_count(i, gr.colisiones.size())
		for k in gr.colisiones.size():
			sim.set_collision_path(i, k, sim.get_path_to(capsulas[gr.colisiones[k]]))
	sim.reset()
	return {"estela": float(fisica.get("estela", 0.05)), "esqueleto": sk, "fisica": sim, "capsulas": capsulas,
		"cadenas_sin_huesos": faltan}


# empuja la camisa hacia atrás según la velocidad del personaje (m/s, en el mundo); llamar cada vez que cambie
static func estela(montaje: Dictionary, velocidad: Vector3) -> void:
	# el simulador toma la fuerza en el espacio del esqueleto, que gira con el modelo: sin pasarla, el aire solo empujaba
	# hacia atrás yendo hacia +z (hacia -z metía la capa por el cuerpo)
	var al_esqueleto := (montaje.esqueleto as Skeleton3D).global_basis.get_rotation_quaternion().inverse()
	montaje.fisica.external_force = al_esqueleto * (-velocidad * montaje.estela).limit_length(ESTELA_MAXIMA)
