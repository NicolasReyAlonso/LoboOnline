# Monta en Godot lo que el .glb del elfo no puede traer (modelo de juego elfo_v8 del repo lobo-characters, elfo/juego/):
#   - los materiales (pintura.gd) con los colores de una PaletaElfo;
#   - la física del gorro con su cascabel, el faldón, los bajos del chaleco y los del pantalón: SpringBoneSimulator3D (uno
#     por grupo) con las cadenas y las cápsulas del cuerpo de fisica.json. AJUSTES manda sobre lo que traiga el json;
#   - las prendas sueltas (montaje.json): con una puesta se oculta la piel que tapa. El pelo de la coronilla solo se ve
#     sin gorro;
#   - la azada en la mano (hueso Azada), oculta hasta que se coge.
# Uso:
#   var m = Montaje.montar(instancia_del_glb)
#   Montaje.poner_paleta(m, paleta)
#   Montaje.ropa(m, "Gorro", false)             # quitar o poner una prenda
#   Montaje.estela(m, velocidad)                # al mover el personaje (m/s, en el mundo)
# La instancia tiene que estar ya en el árbol. El personaje mira a +z.
extends RefCounted

const Pintura = preload("res://personajes/elfo/pintura.gd")
const MODELO := "res://personajes/elfo/modelo"
# grupo de fisica.json -> rigidez, arrastre y gravedad (m/s²)
const AJUSTES = {}
# grupo -> empuje del aire por m/s de velocidad y tope (m/s²)
const ESTELA = {"gorro": [0.12, 0.65], "faldon": [0.10, 0.45], "chaleco": [0.08, 0.40], "bajos": [0.05, 0.25]}
const CON_SUELO = ["gorro", "faldon", "chaleco"]     # chocan con el plano del suelo (al caerse)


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
	RopaColisiones.crear(sk, fisica, ["faldon", "chaleco", "bajos"], g)      # después de los simuladores: aparta la tela del cuerpo
	var mano := BoneAttachment3D.new()
	mano.name = "Azada"
	sk.add_child(mano)
	mano.bone_name = datos.azada.hueso
	var azada := (load("res://objetos/azada/azada.glb") as PackedScene).instantiate() as Node3D
	# hueso: +Y por el mango hacia la chapa, +X hacia donde mira la chapa, y su origen en el agarre. Modelo de la azada:
	# +Y por el mango desde el extremo, +Z la chapa
	azada.transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(0, -datos.azada.agarre_m, 0))
	mano.add_child(azada)
	azada.visible = false
	var montaje := {"esqueleto": sk, "fisicas": fisicas, "cadenas_sin_huesos": faltan, "inst": inst, "puestas": {},
		"nada": _nada(), "datos": datos, "azada": azada, "materiales": {}, "paleta": null}
	for p in datos.prendas:
		montaje.puestas[p] = true
	poner_paleta(montaje, PaletaElfo.new())
	return montaje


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
	if grupo in CON_SUELO:
		# pegado a los pies del personaje (Root no se mueve con la cadera: sigue en el suelo al caerse)
		var suelo := SpringBoneCollisionPlane3D.new()
		suelo.name = "suelo"
		sim.add_child(suelo)
		suelo.bone_name = "Root"
		var raiz := sk.get_bone_global_rest(sk.find_bone("Root")).affine_inverse()
		suelo.position_offset = raiz * Vector3(0, 0.005, 0)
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


## Vuelve a poner la ropa y el gorro en reposo (al teletransportarlo).
static func reiniciar(montaje: Dictionary) -> void:
	for grupo in montaje.fisicas:
		(montaje.fisicas[grupo] as SpringBoneSimulator3D).reset()


static func _nada() -> StandardMaterial3D:
	var nada := StandardMaterial3D.new()
	nada.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	nada.albedo_color = Color(0, 0, 0, 0)
	return nada


## Los colores y materiales de una paleta, y si lleva el gorro.
static func poner_paleta(montaje: Dictionary, paleta: PaletaElfo) -> void:
	montaje.paleta = paleta
	Pintura.vestir(montaje.inst, paleta, montaje.materiales)
	montaje.puestas["Gorro"] = paleta.gorro_puesto
	for p in montaje.puestas:
		ropa(montaje, p, montaje.puestas[p])


## Pone o quita una prenda: sus mallas y la piel que tapa. "Pelo_copa" va al revés que el gorro: no se toca a mano.
static func ropa(montaje: Dictionary, prenda: String, puesta: bool) -> void:
	var inst: Node3D = montaje.inst
	if prenda == "Pelo_copa":
		puesta = not montaje.puestas["Gorro"]
	montaje.puestas[prenda] = puesta
	for n in montaje.datos.prendas[prenda]:
		(inst.find_child(n, true, false) as MeshInstance3D).visible = puesta
	if prenda == "Gorro":
		ropa(montaje, "Pelo_copa", not puesta)
	var ocultas: Array = montaje.datos.piel_bajo.get(prenda, [])
	if ocultas.is_empty():
		return
	var piel: Material = (montaje.paleta as PaletaElfo).materiales.get(&"Piel", montaje.materiales[&"Piel"])
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat and mat.resource_name in ocultas:
				mi.set_surface_override_material(s, montaje.nada if puesta else piel)
