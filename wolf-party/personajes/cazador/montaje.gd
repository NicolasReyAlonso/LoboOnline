# Monta en Godot lo que el .glb del cazador no puede traer: las tres físicas ya probadas (pecheras y solapas, flequillo,
# equipo colgado: fisica.gd, una por cada fisica_*.json), la mirada de los ojos, el color por vértice de los mechones y
# la ropa por piezas (para cambiarla por temporadas). Copiado de lobo-characters (godot/prueba_rig/cazador.gd), con los
# cartuchos de recargar.
# Uso:
#   var m = Montaje.montar(instancia_del_glb, "res://personajes/cazador/modelo")   # carpeta con montaje.json y fisica_*.json
#   Montaje.estela(m, velocidad)                  # al mover el personaje (m/s, en el mundo)
#   Montaje.ropa(m, "Botas", false)               # quitar o poner una prenda (PRENDAS)
#   Montaje.arma(m, "Hacha")                      # el arma en la mano: Hacha, Escopeta, Rifle o "" (ninguna)
#   Montaje.cartuchos(m, true)                    # los cartuchos en la mano (solo al recargar)
#   Montaje.espalda(m, "Rifle", true)             # la copia del arma colgada a la espalda (ESPALDA), que se ve o no
#   Montaje.boca(m, "Escopeta")                   # dónde está ahora la boca del cañón (en el mundo), para el tiro
# La instancia tiene que estar ya en el árbol. El personaje mira a +z.
extends RefCounted

const Fisica = preload("res://personajes/cazador/fisica.gd")
const Mirada = preload("res://personajes/cazador/mirada.gd")
const ESTELA_MAXIMA = 0.28
# prenda -> mallas que la forman. Con la prenda puesta se oculta la piel que tapa (M_Piel_Bajo_<prenda>) y, con las
# botas, los pies descalzos. Los guantes son las manos: no se quitan.
const PRENDAS = {
	"Camisa": ["Cazador_Camisa", "Cazador_Faldon_Izq", "Cazador_Faldon_Der", "Cazador_Cuello"],
	"Pantalon": ["Cazador_Pantalon", "Cazador_Pantalon_Rotos"],
	"Botas": ["Cazador_Botas", "Cazador_Botas_Suela"],
	"Tirantes": ["Cazador_Tirantes"],
	"Cinturon": ["Cazador_Cinturon", "Cazador_Bolsa", "Cazador_Cantimploras"],
	"Mochila": ["Cazador_Mochila", "Cazador_Mochila_Correas"],
}
const PIES = ["Cazador_Pie_Izq", "Cazador_Pie_Der"]
# van en la mano derecha (hueso del mismo nombre); las animaciones coger_* la hacen aparecer al agarrarla
const ARMAS = ["Hacha", "Escopeta", "Rifle"]
const CARTUCHOS = {"Escopeta": "Cazador_Cartuchos_Escopeta", "Rifle": "Cazador_Cartucho_Rifle"}
# las armas que no lleva en la mano van colgadas a la espalda, por detrás de la mochila: una copia fija de cada una (sin
# esqueleto, en su pose de reposo) pegada a un hueso. Por arma: el hueso, dónde va su centro, hacia dónde apunta la punta
# (cañón o filo) y hacia dónde mira su costado (el +X de su hueso), todo en el espacio del modelo en reposo (mira a +z: la
# espalda es -z y su izquierda, +x). Las escopetas, cruzadas; el hacha, de lado bajo la mochila.
const ESPALDA = {
	"Escopeta": ["UpperChest", Vector3(0.0, 1.42, -0.36), Vector3(0.45, 1.0, 0.0), Vector3(0.0, 0.0, -1.0)],
	"Rifle": ["UpperChest", Vector3(0.0, 1.42, -0.39), Vector3(-0.45, 1.0, 0.0), Vector3(0.0, 0.0, -1.0)],
	"Hacha": ["Spine", Vector3(0.0, 1.02, -0.27), Vector3(-1.0, -0.3, 0.0), Vector3(0.0, 0.0, -1.0)],
}


static func leer(ruta: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ruta))


static func montar(inst: Node3D, carpeta: String) -> Dictionary:
	var datos := leer(carpeta.path_join("montaje.json"))
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var mirada := Mirada.new()
	mirada.name = "Mirada"
	mirada.tope_lado = datos.mirada.tope_lado
	mirada.tope_vertical = datos.mirada.tope_vertical
	sk.add_child(mirada)
	var fisicas := []
	var faltan := []
	for f in datos.fisicas:
		var m: Dictionary = Fisica.montar(inst, leer(carpeta.path_join(f)))     # también activa el color de los mechones
		fisicas.append(m)
		faltan.append_array(m.cadenas_sin_huesos)
	var montaje := {"esqueleto": sk, "mirada": mirada, "fisicas": fisicas, "cadenas_sin_huesos": faltan,
		"inst": inst, "puestas": {}, "nada": _nada()}
	for p in PRENDAS:
		ropa(montaje, p, true)
	arma(montaje, "")
	_colgar(montaje)
	_bocas(montaje)
	return montaje


# la boca de cada arma de fuego en el espacio de su hueso: el centro de los vértices de la punta del cañón (el arma va a lo
# largo del -Y de su hueso)
static func _bocas(montaje: Dictionary) -> void:
	var sk: Skeleton3D = montaje.esqueleto
	montaje["bocas"] = {}
	for a in CARTUCHOS:
		var orig: Array = _mallas(montaje.inst, "Cazador_" + a)
		var hueso := sk.find_bone(a)
		if orig.is_empty() or hueso < 0:
			continue
		var malla: Mesh = (orig[0] as MeshInstance3D).mesh
		var inv := sk.get_bone_global_rest(hueso).affine_inverse()
		var puntos: Array[Vector3] = []
		var bajo := INF
		for s in malla.get_surface_count():
			for v: Vector3 in malla.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var q := inv * v
				puntos.append(q)
				bajo = minf(bajo, q.y)
		var suma := Vector3.ZERO
		var cuantos := 0
		for q in puntos:
			if q.y < bajo + 0.015:
				suma += q
				cuantos += 1
		montaje.bocas[a] = [hueso, suma / maxi(cuantos, 1)]


## Dónde está ahora la boca de "nombre" (Escopeta o Rifle), en el mundo; la mano derecha si no se sabe.
static func boca(montaje: Dictionary, nombre: String) -> Vector3:
	var sk: Skeleton3D = montaje.esqueleto
	var b: Array = montaje.get("bocas", {}).get(nombre, [])
	if b.is_empty():
		return sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightHand")).origin
	return sk.global_transform * sk.get_bone_global_pose(b[0]) * (b[1] as Vector3)


# hace las copias de la espalda (montaje.espalda: arma -> MeshInstance3D)
static func _colgar(montaje: Dictionary) -> void:
	var sk: Skeleton3D = montaje.esqueleto
	montaje["espalda"] = {}
	for a in ESPALDA:
		var orig: Array = _mallas(montaje.inst, "Cazador_" + a)
		var hueso_arma := sk.find_bone(a)
		if orig.is_empty() or hueso_arma < 0:
			continue
		var malla: Mesh = (orig[0] as MeshInstance3D).mesh
		var dato: Array = ESPALDA[a]
		var del_arma := sk.get_bone_global_rest(hueso_arma)       # el agarre; el arma va a lo largo de su -Y
		var inv := del_arma.affine_inverse()
		var bajo := INF
		var alto := -INF
		for s in malla.get_surface_count():
			for v: Vector3 in malla.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var y := (inv * v).y
				bajo = minf(bajo, y)
				alto = maxf(alto, y)
		var punta := (dato[2] as Vector3).normalized()
		var x := (dato[3] as Vector3) - punta * (dato[3] as Vector3).dot(punta)
		x = x.normalized()
		var y_ := -punta
		var base := Basis(x, y_, x.cross(y_))
		var centro_y := (bajo + alto) / 2.0
		var colgada := Transform3D(base, (dato[1] as Vector3) - y_ * centro_y)   # el centro del arma en dato[1]
		var sujeta := BoneAttachment3D.new()
		sujeta.name = "Espalda_" + a
		sujeta.bone_name = dato[0]
		sk.add_child(sujeta)
		var copia := MeshInstance3D.new()
		copia.name = "Cazador_Espalda_" + a
		copia.mesh = malla
		sujeta.add_child(copia)
		copia.transform = sk.get_bone_global_rest(sk.find_bone(dato[0])).affine_inverse() * colgada * inv
		montaje.espalda[a] = copia


## Enseña u oculta la copia de "nombre" colgada a la espalda.
static func espalda(montaje: Dictionary, nombre: String, si: bool) -> void:
	var copia: MeshInstance3D = montaje.get("espalda", {}).get(nombre)
	if copia:
		copia.visible = si


# enseña el arma que lleva en la mano ("" para ninguna)
static func arma(montaje: Dictionary, nombre: String) -> void:
	montaje["arma"] = nombre
	for a in ARMAS:
		for mi in _mallas(montaje.inst, "Cazador_" + a):
			mi.visible = a == nombre
	cartuchos(montaje, false)


# enseña los cartuchos del arma que lleva en la mano derecha (la animación de recargar los escala a 0 cuando no van)
static func cartuchos(montaje: Dictionary, si: bool) -> void:
	for a in CARTUCHOS:
		for mi in _mallas(montaje.inst, CARTUCHOS[a]):
			mi.visible = si and a == montaje.get("arma", "")


static func _nada() -> StandardMaterial3D:
	var nada := StandardMaterial3D.new()
	nada.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	nada.albedo_color = Color(0, 0, 0, 0)
	return nada


static func _mallas(inst: Node3D, nombre: String) -> Array:
	return inst.find_children(nombre, "MeshInstance3D", true, false)


# pone o quita una prenda: sus mallas, la piel que tapa y (las botas) los pies
static func ropa(montaje: Dictionary, prenda: String, puesta: bool) -> void:
	var inst: Node3D = montaje.inst
	montaje.puestas[prenda] = puesta
	for n in PRENDAS[prenda]:
		for mi in _mallas(inst, n):
			mi.visible = puesta
	if prenda == "Botas":
		for n in PIES:
			for mi in _mallas(inst, n):
				mi.visible = not puesta
	var oculta := "M_Piel_Bajo_" + prenda
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat and mat.resource_name == oculta:
				mi.set_surface_override_material(s, montaje.nada if puesta else null)
	# los guantes son las manos: la piel del antebrazo dentro del puño siempre oculta
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat and mat.resource_name == "M_Piel_Bajo_Guantes":
				mi.set_surface_override_material(s, montaje.nada)


# el aire al avanzar (cada física con su estela); llamar cada vez que cambie la velocidad
static func estela(montaje: Dictionary, velocidad: Vector3) -> void:
	for m in montaje.fisicas:
		Fisica.estela(m, velocidad)
