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
	return montaje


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
