# Monta en Godot lo que el .glb de Baltasar no puede traer (modelo de juego baltasar_v5 del repo lobo-characters,
# baltasar/juego/):
#   - la física de las faldas (saya y túnica) y la capa: SpringBoneSimulator3D (uno por grupo) con las cadenas y las
#     cápsulas del cuerpo de fisica.json. AJUSTES manda sobre lo que traiga el json. Las cadenas cuelgan de unos huesos
#     guía (Falda_NN, Capa_N) que mueven las animaciones para apartar la tela de las piernas y los brazos: la física solo
#     añade el vuelo;
#   - el color por vértice del vello (barba, armiño y borla);
#   - el bastón en la mano (hueso Baston);
#   - la corona con el velo, que se quitan juntos y dejan ver el pelo.
# Uso:
#   var m = Montaje.montar(instancia_del_glb)
#   Montaje.corona(m, false)                    # quitarse la corona y el velo
#   Montaje.estela(m, velocidad)                # al mover el personaje (m/s, en el mundo)
# La instancia tiene que estar ya en el árbol. El personaje mira a +z.
extends RefCounted

const MODELO := "res://personajes/baltasar/modelo"
# grupo de fisica.json -> rigidez, arrastre y gravedad (m/s²)
const AJUSTES = {}
# grupo -> empuje del aire por m/s de velocidad y tope (m/s²)
const ESTELA = {"falda": [0.04, 0.16], "capa": [0.12, 0.50]}


static func leer(ruta: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ruta))


# coordenadas de fisica.json (Blender: z arriba, mira a -y) -> Godot (y arriba, mira a +z)
static func g(v: Array) -> Vector3:
	return Vector3(v[0], v[2], -v[1])


static func montar(inst: Node3D) -> Dictionary:
	var datos := leer(MODELO.path_join("montaje.json"))
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	_vello(inst)
	var fisica := leer(MODELO.path_join(datos.fisica))
	var fisicas := {}
	var faltan := []
	for grupo in fisica.grupos:
		fisicas[grupo] = _fisica(inst, sk, fisica, grupo, faltan)
	RopaColisiones.crear(sk, fisica, ["falda", "capa"], g)      # después de los simuladores: aparta la tela del cuerpo
	var mano := BoneAttachment3D.new()
	mano.name = "Baston"
	sk.add_child(mano)
	mano.bone_name = datos.baston.hueso
	var baston := (load(MODELO.path_join("baston.glb")) as PackedScene).instantiate() as Node3D
	# hueso: +Y de la punta al puño, con el origen en el agarre. Modelo del bastón: de pie, con el origen en la punta
	baston.position = Vector3(0, -datos.baston.agarre_m, 0)
	mano.add_child(baston)
	var montaje := {"esqueleto": sk, "fisicas": fisicas, "cadenas_sin_huesos": faltan, "inst": inst, "datos": datos, "baston": baston, "corona": true}
	corona(montaje, true)
	return montaje


# el importador de glTF no siempre activa el color por vértice: sin esto, el vello sale blanco
static func _vello(inst: Node3D) -> void:
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat:
				mat.vertex_color_use_as_albedo = mat.resource_name == "M_Pelo"


static func _fisica(inst: Node3D, sk: Skeleton3D, fisica: Dictionary, grupo: String, faltan: Array) -> SpringBoneSimulator3D:
	var gr: Dictionary = fisica.grupos[grupo].duplicate()
	gr.merge(AJUSTES.get(grupo, {}), true)
	var sim := SpringBoneSimulator3D.new()
	sim.name = "Fisica" + grupo.capitalize()
	sk.add_child(sim)
	var choques := []
	for n in gr.colisiones:
		var c: Dictionary = fisica.colisiones[n]
		var inv := sk.get_bone_global_rest(sk.find_bone(c.hueso)).affine_inverse()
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
		choques.append(cap)
	# el suelo, pegado a los pies del personaje (Root no se mueve con la cadera: sigue en el suelo al caerse)
	var suelo := SpringBoneCollisionPlane3D.new()
	suelo.name = "suelo"
	sim.add_child(suelo)
	suelo.bone_name = "Root"
	var raiz := sk.get_bone_global_rest(sk.find_bone("Root")).affine_inverse()
	suelo.position_offset = raiz * Vector3(0, 0.01, 0)
	suelo.rotation_offset = Quaternion(Vector3.UP, (raiz.basis * Vector3.UP).normalized())
	choques.append(suelo)
	var cadenas: Array = fisica.cadenas.filter(func(c): return c.grupo == grupo)
	sim.setting_count = cadenas.size()
	for i in cadenas.size():
		var c: Dictionary = cadenas[i]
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
		# la inercia se mide respecto al personaje (si no, al correr o teletransportarlo sale disparada); el aire al
		# avanzar se da aparte, con estela()
		sim.set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_NODE)
		sim.set_center_node(i, sim.get_path_to(inst))
		sim.set_enable_all_child_collisions(i, false)
		sim.set_collision_count(i, choques.size())
		for k in choques.size():
			sim.set_collision_path(i, k, sim.get_path_to(choques[k]))
	sim.reset()
	return sim


# el aire al avanzar: empuja hacia atrás según la velocidad (m/s, en el mundo)
static func estela(montaje: Dictionary, velocidad: Vector3) -> void:
	# el simulador toma la fuerza en el espacio del esqueleto, que gira con el modelo: sin pasarla, el aire solo empujaba
	# hacia atrás yendo hacia +z (hacia -z metía la capa por el cuerpo)
	var al_esqueleto := (montaje.esqueleto as Skeleton3D).global_basis.get_rotation_quaternion().inverse()
	for grupo in montaje.fisicas:
		var e: Array = ESTELA[grupo]
		(montaje.fisicas[grupo] as SpringBoneSimulator3D).external_force = al_esqueleto * (-velocidad * e[0]).limit_length(e[1])


## Vuelve a poner las faldas y la capa en reposo (al teletransportarlo).
static func reiniciar(montaje: Dictionary) -> void:
	for grupo in montaje.fisicas:
		(montaje.fisicas[grupo] as SpringBoneSimulator3D).reset()


## Pone o quita la corona con el velo; sin ellos se ve el pelo.
static func corona(montaje: Dictionary, puesta: bool) -> void:
	montaje.corona = puesta
	for prenda in montaje.datos.prendas:
		for n in montaje.datos.prendas[prenda]:
			((montaje.inst as Node3D).find_child(n, true, false) as MeshInstance3D).visible = (prenda == "Regio") == puesta
