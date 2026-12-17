# Monta en Godot lo que el .glb de la vidente no puede traer (modelo de juego vidente_v18 del repo lobo-characters,
# vidente/pipeline/export_juego.py):
#   - la física de la ropa y el pelo: SpringBoneSimulator3D (uno por SIMULADORES) con las cadenas de fisica.json (falda con sus paños y el
#     cinto colgante, capa con sus caídas, capelina, bordes de la capucha y trenzas) y cápsulas del cuerpo. Los ajustes
#     de FLOTAR mandan sobre los de fisica.json: poca gravedad y poco arrastre, la ropa casi flota. Un plano en el suelo
#     (hueso Root) para que la falda y la capa no lo atraviesen cuando se cae;
#   - la mirada de los ojos y el color por vértice de los mechones;
#   - la ropa por piezas (para cambiarla por temporadas): con una prenda puesta se oculta la piel que tapa
#     (M_Piel_Bajo_<prenda>) y, con las botas, los pies descalzos;
#   - la carta de la mano (Vidente_Carta, en el hueso Carta: las animaciones la escalan a 0 al soltarla);
#   - la bola de cristal y la vela (bola.glb, vela.glb), colgadas de las palmas (huesos Accesorio_Izq / _Der) y ocultas
#     hasta que se pidan; sus puntos Bola_Efecto y Vela_Efecto son para los efectos del autor.
# Uso:
#   var m = Montaje.montar(instancia_del_glb, "res://personajes/vidente/modelo")
#   Montaje.estela(m, velocidad)                # al mover el personaje (m/s, en el mundo)
#   Montaje.ropa(m, "Capucha", false)           # quitar o poner una prenda (PRENDAS)
#   Montaje.carta_en_mano(m, true)
#   Montaje.accesorio(m, "bola", true)          # "bola" (mano izquierda) o "vela" (mano derecha)
# La instancia tiene que estar ya en el árbol. El personaje mira a +z.
extends RefCounted

const Mirada = preload("res://personajes/vidente/mirada.gd")
# grupo de fisica.json -> rigidez, arrastre, gravedad (m/s²) y estela propia (lo que la empuja el aire al avanzar)
const FLOTAR = {
	"falda": {"rigidez": 0.7, "arrastre": 0.14, "gravedad": 0.02},
	"capa": {"rigidez": 0.38, "arrastre": 0.10, "gravedad": 0.015},
	"capelina": {"rigidez": 0.85, "arrastre": 0.16, "gravedad": 0.01},
	"capucha": {"rigidez": 1.0, "arrastre": 0.18, "gravedad": 0.01},
	"trenzas": {"rigidez": 0.65, "arrastre": 0.14, "gravedad": 0.03},
}
# un simulador por cómo le afecta el aire al avanzar: [grupos], empuje por m/s de velocidad y tope (m/s²). La capa y las
# trenzas vuelan; la falda y la capucha, poco (si no, la falda se va entera hacia atrás y la capucha hace de ala)
const SIMULADORES = {
	"FisicaCapa": [["capa", "trenzas"], 0.22, 0.45],
	"FisicaFalda": [["falda"], 0.05, 0.12],
	"FisicaCapucha": [["capelina", "capucha"], 0.06, 0.14],
}
const CON_SUELO = ["falda", "capa"]       # chocan con el plano del suelo
# la capa cuelga en semicírculo de la espalda a los costados y nunca debe pasar por delante: un plano pegado al pecho, a la
# altura del costado (z en reposo, el personaje mira a +z), que la deja detrás. Las cápsulas solo la paran por las
# articulaciones y, al flotar tanto, daba la vuelta por delante y la tela entre dos cadenas cruzaba brazos, cintura y falda
const ESPALDA = {"capa": {"hueso": "UpperChest", "z": 0.04}}
const PRENDAS = {
	"Interior": ["Vidente_Interior"],
	"Corpino": ["Vidente_Corpino"],
	"Falda": ["Vidente_Falda", "Vidente_Sobrefalda", "Vidente_Paneles", "Vidente_Pano", "Vidente_Pano_Bajo"],
	"Cintura": ["Vidente_Fajin", "Vidente_Cinturones", "Vidente_Cinto_Colgante"],
	"Brazaletes": ["Vidente_Brazaletes"],
	"Capa": ["Vidente_Capa", "Vidente_Caidas"],
	"Capelina": ["Vidente_Capelina"],
	"Capucha": ["Vidente_Capucha"],
	"Botas": ["Vidente_Botas"],
	"Joyas": ["Vidente_Diadema", "Vidente_Pendientes", "Vidente_Anillos_Izq", "Vidente_Anillos_Der"],
}
const ACCESORIOS = {"bola": "res://personajes/vidente/modelo/bola.glb", "vela": "res://personajes/vidente/modelo/vela.glb"}
const EFECTOS = {"bola": "Bola_Efecto", "vela": "Vela_Efecto"}


static func leer(ruta: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ruta))


# coordenadas de fisica.json (Blender: z arriba, mira a -y) -> Godot (y arriba, mira a +z)
static func g(v: Array) -> Vector3:
	return Vector3(v[0], v[2], -v[1])


static func montar(inst: Node3D, carpeta: String) -> Dictionary:
	var datos := leer(carpeta.path_join("montaje.json"))
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	_colores(inst)
	var mirada := Mirada.new()
	mirada.name = "Mirada"
	mirada.tope_lado = datos.mirada.tope_lado
	mirada.tope_vertical = datos.mirada.tope_vertical
	sk.add_child(mirada)
	var fisica := leer(carpeta.path_join(datos.fisica))
	var fisicas := []
	var faltan := []
	for n in SIMULADORES:
		var f := _fisica(inst, sk, fisica, n)
		fisicas.append(f)
		faltan.append_array(f.faltan)
	RopaColisiones.crear(sk, fisica, ["capa", "falda", "capelina"], g)      # después de los simuladores: aparta la tela del cuerpo
	var montaje := {"esqueleto": sk, "mirada": mirada, "fisicas": fisicas, "cadenas_sin_huesos": faltan, "inst": inst, "puestas": {}, "nada": _nada(), "piel_bajo": datos.piel_bajo,
		"pies": datos.pies, "accesorios": {}, "huesos_accesorio": datos.accesorios}
	for p in PRENDAS:
		ropa(montaje, p, true)
	for a in ACCESORIOS:
		_colgar(montaje, a)
	carta_en_mano(montaje, false)
	return montaje


# el importador de glTF no siempre activa el color por vértice: sin esto, los mechones salen blancos
static func _colores(inst: Node3D) -> void:
	for mi: MeshInstance3D in inst.find_children("*Mechas*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat:
				mat.vertex_color_use_as_albedo = true


static func _fisica(inst: Node3D, sk: Skeleton3D, fisica: Dictionary, nombre: String) -> Dictionary:
	var grupos: Array = SIMULADORES[nombre][0]
	var cadenas: Array = fisica.cadenas.filter(func(c): return c.grupo in grupos)
	var sim := SpringBoneSimulator3D.new()
	sim.name = nombre
	sk.add_child(sim)
	var capsulas := {}
	for n in fisica.colisiones:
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
		capsulas[n] = cap
	# el suelo, pegado a los pies del personaje (Root no se mueve con la cadera: sigue en el suelo al caerse)
	var suelo := SpringBoneCollisionPlane3D.new()
	suelo.name = "suelo"
	sim.add_child(suelo)
	suelo.bone_name = "Root"
	var raiz := sk.get_bone_global_rest(sk.find_bone("Root")).affine_inverse()
	suelo.position_offset = raiz * Vector3(0, 0.015, 0)
	suelo.rotation_offset = Quaternion(Vector3.UP, (raiz.basis * Vector3.UP).normalized())
	capsulas["suelo"] = suelo
	for grupo in ESPALDA:
		if grupo in grupos:
			var e: Dictionary = ESPALDA[grupo]
			var plano := SpringBoneCollisionPlane3D.new()
			plano.name = "espalda_" + grupo
			sim.add_child(plano)
			plano.bone_name = e.hueso
			var rest := sk.get_bone_global_rest(sk.find_bone(e.hueso))
			var inv := rest.affine_inverse()
			plano.position_offset = inv * Vector3(0.0, rest.origin.y, e.z)
			plano.rotation_offset = Quaternion(Vector3.UP, (inv.basis * Vector3(0.0, 0.0, -1.0)).normalized())    # normal: atrás
			capsulas["espalda_" + grupo] = plano
	sim.setting_count = cadenas.size()
	var faltan := []
	for i in cadenas.size():
		var c: Dictionary = cadenas[i]
		var gr: Dictionary = fisica.grupos[c.grupo].duplicate()
		gr.merge(FLOTAR.get(c.grupo, {}), true)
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
		# la inercia se mide respecto al personaje (si no, al correr o teletransportarlo la ropa sale disparada); el
		# aire al avanzar se da aparte, con estela()
		sim.set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_NODE)
		sim.set_center_node(i, sim.get_path_to(inst))
		sim.set_enable_all_child_collisions(i, false)
		var choques: Array = gr.colisiones.duplicate()
		if c.grupo in CON_SUELO:
			choques.append("suelo")
		if ESPALDA.has(c.grupo):
			choques.append("espalda_" + c.grupo)
		sim.set_collision_count(i, choques.size())
		for k in choques.size():
			sim.set_collision_path(i, k, sim.get_path_to(capsulas[choques[k]]))
	sim.reset()
	return {"fisica": sim, "capsulas": capsulas, "faltan": faltan, "estela": SIMULADORES[nombre][1],
		"tope": SIMULADORES[nombre][2]}


# el aire al avanzar: empuja la ropa hacia atrás según la velocidad (m/s, en el mundo); llamar cada vez que cambie
static func estela(montaje: Dictionary, velocidad: Vector3) -> void:
	# el simulador toma la fuerza en el espacio del esqueleto, que gira con el modelo: sin pasarla, el aire solo empujaba
	# hacia atrás yendo hacia +z (hacia -z metía la capa por el cuerpo)
	var al_esqueleto := (montaje.esqueleto as Skeleton3D).global_basis.get_rotation_quaternion().inverse()
	for f in montaje.fisicas:
		(f.fisica as SpringBoneSimulator3D).external_force = al_esqueleto * (-velocidad * f.estela).limit_length(f.tope)


## Vuelve a poner la ropa en reposo (al teletransportar o levantarse).
static func reiniciar(montaje: Dictionary) -> void:
	for f in montaje.fisicas:
		(f.fisica as SpringBoneSimulator3D).reset()


static func _nada() -> StandardMaterial3D:
	var nada := StandardMaterial3D.new()
	nada.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	nada.albedo_color = Color(0, 0, 0, 0)
	return nada


static func _mallas(inst: Node3D, nombre: String) -> Array:
	return inst.find_children(nombre, "MeshInstance3D", true, false)


## Pone o quita una prenda: sus mallas, la piel que tapa y (las botas) los pies descalzos.
static func ropa(montaje: Dictionary, prenda: String, puesta: bool) -> void:
	var inst: Node3D = montaje.inst
	montaje.puestas[prenda] = puesta
	for n in PRENDAS[prenda]:
		for mi in _mallas(inst, n):
			mi.visible = puesta
	if prenda == "Botas":
		for n in montaje.pies:
			for mi in _mallas(inst, n):
				mi.visible = not puesta
	if not montaje.piel_bajo.has(prenda):
		return
	var oculta: String = montaje.piel_bajo[prenda]
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat and mat.resource_name == oculta:
				mi.set_surface_override_material(s, montaje.nada if puesta else null)


## La carta en la mano derecha (la animación de lanzar la escala a 0 al soltarla y la repone).
static func carta_en_mano(montaje: Dictionary, si: bool) -> void:
	for mi in _mallas(montaje.inst, "Vidente_Carta"):
		mi.visible = si


static func _colgar(montaje: Dictionary, cual: String) -> void:
	var sk: Skeleton3D = montaje.esqueleto
	var sujeta := BoneAttachment3D.new()
	sujeta.name = "Sujeta_" + cual.capitalize()
	sujeta.bone_name = montaje.huesos_accesorio[cual]
	sk.add_child(sujeta)
	# el hueso sale de la palma hacia fuera (+Y): la base del accesorio en la palma y su +Y hacia fuera
	var obj: Node3D = (load(ACCESORIOS[cual]) as PackedScene).instantiate()
	obj.name = cual.capitalize()
	sujeta.add_child(obj)
	obj.visible = false
	montaje.accesorios[cual] = obj


## Enseña u oculta la bola de cristal ("bola", palma izquierda) o la vela ("vela", palma derecha).
static func accesorio(montaje: Dictionary, cual: String, si: bool) -> void:
	(montaje.accesorios[cual] as Node3D).visible = si


## El punto donde van los efectos del accesorio (centro de la bola, mecha de la vela): un Node3D que sigue a la mano.
static func punto_efecto(montaje: Dictionary, cual: String) -> Node3D:
	return (montaje.accesorios[cual] as Node3D).find_child(EFECTOS[cual], true, false)
