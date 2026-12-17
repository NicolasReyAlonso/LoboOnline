# Monta en Godot lo que el .glb de Papá Noel no puede traer (modelo de juego papanoel_v14 del repo lobo-characters,
# papanoel/juego/exportar.py):
#   - la física de la barba, la punta del gorro con su pompón y el faldón: SpringBoneSimulator3D (uno por grupo) con las
#     cadenas y las cápsulas del cuerpo de fisica.json. AJUSTES manda sobre lo que traiga el json;
#   - la mirada de los ojos y el color por vértice del vello;
#   - las dos skins (montaje.json: &"base", sin camisa, y &"chaqueta"), hechas de prendas sueltas: con una prenda puesta
#     se oculta la piel que tapa (M_Piel_Bajo_*) y, con las botas, los pies descalzos.
# Uso:
#   var m = Montaje.montar(instancia_del_glb, "res://personajes/papanoel/modelo")
#   Montaje.skin(m, &"chaqueta")
#   Montaje.ropa(m, "Gorro", false)             # quitar o poner una prenda (las de montaje.json)
#   Montaje.estela(m, velocidad)                # al mover el personaje (m/s, en el mundo)
# La instancia tiene que estar ya en el árbol. El personaje mira a +z.
extends RefCounted

const Mirada = preload("res://personajes/papanoel/mirada.gd")
# grupo de fisica.json -> rigidez, arrastre y gravedad (m/s²)
const AJUSTES = {}
# grupo -> empuje del aire por m/s de velocidad y tope (m/s²)
const ESTELA = {"faldon": [0.06, 0.20], "barba": [0.10, 0.34], "gorro": [0.16, 0.60]}
const CON_SUELO = ["faldon", "gorro"]     # chocan con el plano del suelo (al caerse)


static func leer(ruta: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ruta))


# coordenadas de fisica.json (Blender: z arriba, mira a -y) -> Godot (y arriba, mira a +z)
static func g(v: Array) -> Vector3:
	return Vector3(v[0], v[2], -v[1])


static func montar(inst: Node3D, carpeta: String) -> Dictionary:
	var datos := leer(carpeta.path_join("montaje.json"))
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	_vello(inst)
	var mirada := Mirada.new()
	mirada.name = "Mirada"
	mirada.tope_lado = datos.mirada.tope_lado
	mirada.tope_vertical = datos.mirada.tope_vertical
	sk.add_child(mirada)
	var fisica := leer(carpeta.path_join(datos.fisica))
	var fisicas := {}
	var faltan := []
	for grupo in fisica.grupos:
		fisicas[grupo] = _fisica(inst, sk, fisica, grupo, faltan)
	var montaje := {"esqueleto": sk, "mirada": mirada, "fisicas": fisicas, "cadenas_sin_huesos": faltan, "inst": inst,
		"puestas": {}, "nada": _nada(), "datos": datos, "skin": &""}
	skin(montaje, &"base")
	return montaje


# el importador de glTF no siempre activa el color por vértice: sin esto, el vello sale blanco
static func _vello(inst: Node3D) -> void:
	for mi: MeshInstance3D in inst.find_children("PapaNoel_Vello", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat:
				mat.vertex_color_use_as_albedo = true


static func _fisica(inst: Node3D, sk: Skeleton3D, fisica: Dictionary, grupo: String, faltan: Array) -> Dictionary:
	var gr: Dictionary = fisica.grupos[grupo].duplicate()
	gr.merge(AJUSTES.get(grupo, {}), true)
	var sim := SpringBoneSimulator3D.new()
	sim.name = "Fisica" + grupo.capitalize()
	sk.add_child(sim)
	var choques := []
	var solo := []                             # [cápsula, radio, skin]: solo estorban con esa skin puesta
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
		if c.has("solo"):
			solo.append([cap, c.radio, StringName(c.solo)])
	if grupo in CON_SUELO:
		# pegado a los pies del personaje (Root no se mueve con la cadera: sigue en el suelo al caerse)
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
	return {"fisica": sim, "solo": solo}


# el aire al avanzar: empuja hacia atrás según la velocidad (m/s, en el mundo)
static func estela(montaje: Dictionary, velocidad: Vector3) -> void:
	# el simulador toma la fuerza en el espacio del esqueleto, que gira con el modelo: sin pasarla, el aire solo empujaba
	# hacia atrás yendo hacia +z (hacia -z metía la capa por el cuerpo)
	var al_esqueleto := (montaje.esqueleto as Skeleton3D).global_basis.get_rotation_quaternion().inverse()
	for grupo in montaje.fisicas:
		var e: Array = ESTELA[grupo]
		(montaje.fisicas[grupo].fisica as SpringBoneSimulator3D).external_force = al_esqueleto * (-velocidad * e[0]).limit_length(e[1])


## Vuelve a poner barba, gorro y faldón en reposo (al teletransportarlo).
static func reiniciar(montaje: Dictionary) -> void:
	for grupo in montaje.fisicas:
		(montaje.fisicas[grupo].fisica as SpringBoneSimulator3D).reset()


static func _nada() -> StandardMaterial3D:
	var nada := StandardMaterial3D.new()
	nada.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	nada.albedo_color = Color(0, 0, 0, 0)
	return nada


## Se pone una skin entera: las prendas de su lista puestas y las demás quitadas.
static func skin(montaje: Dictionary, cual: StringName) -> void:
	var datos: Dictionary = montaje.datos
	if not datos.skins.has(String(cual)):
		cual = &"base"
	for p in datos.prendas:
		ropa(montaje, p, p in datos.skins[String(cual)])
	montaje.skin = cual
	for grupo in montaje.fisicas:
		for s in montaje.fisicas[grupo].solo:
			(s[0] as SpringBoneCollisionCapsule3D).radius = s[1] if s[2] == cual else 0.001


## Pone o quita una prenda: sus mallas, la piel que tapa y (las botas) los pies descalzos.
static func ropa(montaje: Dictionary, prenda: String, puesta: bool) -> void:
	var inst: Node3D = montaje.inst
	montaje.puestas[prenda] = puesta
	for n in montaje.datos.prendas[prenda]:
		(inst.find_child(n, true, false) as MeshInstance3D).visible = puesta
	if prenda == "Botas":
		for n in montaje.datos.pies:
			(inst.find_child(n, true, false) as MeshInstance3D).visible = not puesta
	var ocultas: Array = montaje.datos.piel_bajo.get(prenda, [])
	if ocultas.is_empty():
		return
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat and mat.resource_name in ocultas:
				mi.set_surface_override_material(s, montaje.nada if puesta else null)
