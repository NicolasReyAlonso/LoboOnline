# Los materiales del elfo y de la azada: uno por zona del modelo (Piel, Cabeza, Gorro, Chaleco...), todos con
# elfo.gdshader, y los colores de una PaletaElfo. Las superficies del .glb se llaman "M_<material>".
extends RefCounted

const SOMBREADO = preload("elfo.gdshader")
const ATLAS := {&"Piel": "cuerpo", &"Cabeza": "cabeza", &"Pantalon": "ropa", &"Chaleco": "ropa", &"Faldon": "ropa", &"Cinturon": "ropa",
	&"Hebilla": "ropa", &"Gorro": "gorro", &"Banda": "gorro", &"Cascabel": "gorro", &"Pelo": "gorro", &"Cejas": "gorro", &"Mango": "azada", &"Hoja": "azada"}


static func _textura(atlas: String, cual: String) -> Texture2D:
	return load(("res://objetos/azada/azada_%s.png" % cual) if atlas == "azada" else "res://personajes/elfo/modelo/elfo_v8_%s_%s.png" % [atlas, cual])


static func crear(nombre: StringName) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var atlas: String = ATLAS[nombre]
	m.shader = SOMBREADO
	m.resource_name = nombre
	m.set_shader_parameter(&"zonas", _textura(atlas, "zonas"))
	m.set_shader_parameter(&"relieve", _textura(atlas, "normal"))
	m.set_shader_parameter(&"orm", _textura(atlas, "orm"))
	m.set_shader_parameter(&"metal", PaletaElfo.METAL.get(nombre, 0.0))
	if atlas == "cabeza":
		m.set_shader_parameter(&"con_zonas2", true)
		m.set_shader_parameter(&"zonas2", _textura(atlas, "zonas2"))
	return m


static func pintar(m: ShaderMaterial, paleta: PaletaElfo) -> void:
	var c := paleta.colores(m.resource_name)
	while c.size() < 9:
		c.append(c[0])
	m.set_shader_parameter(&"colores", c)
	m.set_shader_parameter(&"rugosidad", paleta.rugosidad.get(StringName(m.resource_name), 1.0))


## El material del modelo al que corresponde una superficie ("" si no es de los nuestros).
static func nombre_de(mi: MeshInstance3D, s: int) -> StringName:
	var mat := mi.mesh.surface_get_material(s)
	var n := mat.resource_name.trim_prefix("M_") if mat else ""
	return &"Piel" if n.begins_with("Piel_Bajo") else StringName(n) if ATLAS.has(StringName(n)) else &""


## Pone a todas las mallas de "inst" sus materiales con esa paleta. "hechos" (nombre -> material) los guarda entre llamadas.
static func vestir(inst: Node, paleta: PaletaElfo, hechos: Dictionary) -> void:
	var mallas := inst.find_children("*", "MeshInstance3D", true, false)
	if inst is MeshInstance3D:
		mallas.append(inst)
	for mi: MeshInstance3D in mallas:
		for s in mi.mesh.get_surface_count():
			var n := nombre_de(mi, s)
			if n == &"":
				continue
			if not hechos.has(n):
				hechos[n] = crear(n)
			mi.set_surface_override_material(s, paleta.materiales.get(n, hechos[n]))
	for n in hechos:
		pintar(hechos[n], paleta)
