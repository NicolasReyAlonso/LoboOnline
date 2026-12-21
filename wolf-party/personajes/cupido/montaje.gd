# Monta en Godot lo que el .glb de Cupido no puede traer (modelo de juego bufon_v5 del repo lobo-characters, bufon/juego/):
#   - la física de la punta del gorro con su cascabel: un SpringBoneSimulator3D con la cadena y las cápsulas de fisica.json;
#   - las flechas del carcaj, que enseñan las que lleva (cinco para el carcaj lleno);
#   - la flecha montada en la cuerda al apuntar: va del centro de la cuerda (hueso ArcoCuerda, que las animaciones llevan
#     hasta el puño derecho al tensar) a la empuñadura (hueso Arco).
# Uso:
#   var m = Montaje.montar(instancia_del_glb)
#   Montaje.carcaj(m, flechas, maximo)          # enseñar las que lleva (de 0 a maximo)
#   Montaje.flecha_montada(m, se_ve)            # cada cuadro
#   Montaje.estela(m, velocidad)                # al mover el personaje (m/s, en el mundo)
# La instancia tiene que estar ya en el árbol. El personaje mira a +z.
extends RefCounted

const MODELO := "res://personajes/cupido/modelo"
# grupo de fisica.json -> rigidez, arrastre y gravedad (m/s²)
const AJUSTES = {}
# grupo -> empuje del aire por m/s de velocidad y tope (m/s²)
const ESTELA = {"gorro": [0.06, 0.30]}


static func leer(ruta: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ruta))


# coordenadas de fisica.json (Blender: z arriba, mira a -y) -> Godot (y arriba, mira a +z)
static func g(v: Array) -> Vector3:
	return Vector3(v[0], v[2], -v[1])


static func montar(inst: Node3D) -> Dictionary:
	var datos := leer(MODELO.path_join("montaje.json"))
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var fisica := leer(MODELO.path_join(datos.fisica))
	var fisicas := {}
	var faltan := []
	for grupo in fisica.grupos:
		fisicas[grupo] = _fisica(inst, sk, fisica, grupo, faltan)
	var carcaj: Array[MeshInstance3D] = []
	for n in datos.carcaj:
		carcaj.append(inst.find_child(n, true, false) as MeshInstance3D)
	var cuerda := BoneAttachment3D.new()
	cuerda.name = "Cuerda"
	sk.add_child(cuerda)
	cuerda.bone_name = datos.arco.cuerda
	var empunadura := BoneAttachment3D.new()
	empunadura.name = "Empunadura"
	sk.add_child(empunadura)
	empunadura.bone_name = datos.arco.hueso
	var escena := load(MODELO.path_join("flecha.glb")) as PackedScene
	var montada := escena.instantiate() as Node3D
	montada.name = "FlechaMontada"
	montada.visible = false
	montada.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	inst.add_child(montada)
	return {"esqueleto": sk, "fisicas": fisicas, "cadenas_sin_huesos": faltan, "inst": inst, "datos": datos, "carcaj": carcaj,
		"cuerda": cuerda, "empunadura": empunadura, "montada": montada, "flecha": escena, "largo_flecha": float(datos.flecha.largo_m)}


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


## Vuelve a poner el gorro en reposo (al teletransportarlo).
static func reiniciar(montaje: Dictionary) -> void:
	for grupo in montaje.fisicas:
		(montaje.fisicas[grupo] as SpringBoneSimulator3D).reset()


## Enseña en el carcaj las flechas que lleva: cada una de las cinco vale por la quinta parte de "maximo".
static func carcaj(montaje: Dictionary, flechas: int, maximo: int) -> void:
	var lista: Array = montaje.carcaj
	for i in lista.size():
		if lista[i]:
			lista[i].visible = i < ceili(flechas * lista.size() / float(maximo))


## Coloca la flecha de la cuerda (del centro de la cuerda a la empuñadura) o la esconde.
static func flecha_montada(montaje: Dictionary, se_ve: bool) -> void:
	var f: Node3D = montaje.montada
	f.visible = se_ve
	if not se_ve:
		return
	var a: Vector3 = (montaje.cuerda as Node3D).global_position
	var d: Vector3 = (montaje.empunadura as Node3D).global_position - a
	if d.length() < 0.005:
		return
	d = d.normalized()
	f.global_transform = Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.97 else Vector3.FORWARD), a)


## Dónde está ahora la flecha de la cuerda: la cola y hacia dónde apunta.
static func montada_en(montaje: Dictionary) -> Transform3D:
	flecha_montada(montaje, true)
	return (montaje.montada as Node3D).global_transform
