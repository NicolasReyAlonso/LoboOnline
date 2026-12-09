class_name Toon
## El sombreado toon de los personajes, su ropa y sus herramientas. Toon.vestir(nodo) cambia los materiales de un modelo
## recién instanciado por su versión toon, con las mismas texturas y colores y el EstiloToon que le toque según REGLAS.
## El mapa no pasa por aquí: se queda como está. El elfo tiene su propio sombreador de color (elfo.gdshader), con la misma luz.
##
## Los materiales nuevos se ponen en la malla, no encima de ella: conservan el nombre y las skins que tapan piel con un
## material invisible siguen funcionando igual.

const CARPETA := "res://comun/toon/estilos/%s.tres"

## "malla/material" (con comodines) -> estilo. Manda la primera que encaje; lo que no encaja es tela.
const REGLAS := [
	# de todos
	["*/*Ojo*", "ojo"], ["*/M_Iris*", "ojo"], ["*/M_Pupila*", "ojo"],
	["*/*Vidrio*", "vidrio"], ["*/A_Cristal", "vidrio"], ["*/W_Piedra*", "gema"], ["*/*Liquido", "gema"],
	["*/*Pestanas*", "pelo_fino"], ["*Vello*/*", "pelo_fino"], ["*Cejas_Mechas/*", "pelo_fino"],
	# Lobo
	["Lobo_*/M_Cuerpo*", "piel"], ["Lobo_Pelo*/*", "pelo_animal"], ["Lobo_*/M_Cuerno*", "cuerno"], ["Lobo_*/M_Garras*", "cuerno"],
	["Lobo_*/M_Pezuna*", "cuerno"], ["Lobo_*/M_Dientes*", "cuerno"],
	# Bruja
	["Bruja_Sombrero/*", "terciopelo"], ["Bruja_Adorno/*", "cuero"], ["Bruja_Amuleto/*", "cuero"], ["Bruja_Corse/*", "cuero"], ["Bruja_Cinturon/*", "cuero"],
	["Bruja_Capa/*", "seda"], ["*/M_Manga_juego", "seda"],
	["Escoba/*Madera", "madera"], ["Escoba/*Paja*", "paja"], ["Escoba/*", "cuero"], ["Pocion_*/*Corcho", "madera"],
	# Vidente
	["Vidente_Cap*/*", "terciopelo"], ["Vidente_Corpino/*", "terciopelo"], ["Vidente_Cinto*/*", "cuero"], ["Vidente_Cinturones/*", "cuero"],
	["Vidente_Fajin/*", "seda"], ["Vidente_Sobrefalda/*", "seda"], ["*/M_Joyas*", "metal"], ["*/W_Plata*", "metal"], ["*/A_Plata*", "metal"],
	["*/A_Peana", "metal"], ["*/M_Carta_Marco*", "metal"], ["*/W_Arma_*", "papel"], ["*/A_Cera", "cera"],
	# Cazador
	["Cazador_*/*Madera", "madera"], ["Cazador_*/*Acero*", "metal"], ["Cazador_*/*Hierro*", "metal"], ["Cazador_*/*Filo*", "metal"], ["*/M_Laton", "metal"],
	["*/M_Cartucho*", "metal"], ["*/M_Cuero*", "cuero"], ["Cazador_Mochila*/*", "cuero"], ["*/M_Boton*", "cuerno"], ["*/M_Piel_Roto*", "piel"],
	# Papá Noel
	["PapaNoel_Piel_*/*", "borrego"], ["PapaNoel_Puno_*/*", "borrego"], ["PapaNoel_Pompon/*", "borrego"], ["PapaNoel_Ribete*/*", "borrego"],
	["PapaNoel_Gorro/*", "terciopelo"], ["PapaNoel_Chaqueta/*", "terciopelo"], ["PapaNoel_Faldon*/*", "terciopelo"], ["PapaNoel_Pantalon/*", "terciopelo"],
	["PapaNoel_Venda*/*", "tela"], ["PapaNoel_Tirantes/*", "cuero"], ["PapaNoel_Herrajes/*", "metal"], ["PapaNoel_Hebilla/*", "metal"], ["*/M_Cinto", "cuero"],
	# Baltasar
	["Baltasar_Capa/M_Pelo", "borrego"], ["Baltasar_Capa/M_Capa", "terciopelo"], ["Baltasar_Corona/*", "terciopelo"], ["Baltasar_Velo/*", "seda"],
	["Baltasar_*/M_Detalles", "cuero"], ["Baltasar_*/M_Baston", "madera"], ["*/M_Rizos", "pelo"],
	# Cupido
	["Bufon_Gorro/*", "terciopelo"], ["Bufon_Cuello/*", "borrego"], ["Bufon_Punos/*", "borrego"], ["Bufon_Vueltas/*", "borrego"],
	["Bufon_Chaqueta/*", "seda"], ["Bufon_Mangas/*", "seda"], ["Bufon_Pantalon/*", "seda"], ["Bufon_Cinturon/*", "cuero"], ["Bufon_Bandolera/*", "cuero"],
	["Bufon_Carcaj*/*", "cuero"], ["Bufon_Cascabeles/*", "metal"], ["Bufon_Arco/*", "madera"], ["Flecha/*", "madera"], ["Bufon_Cejas/*", "pelo"],
	# lo común por nombre, al final
	["*/M_Piel*", "piel"], ["*/M_Cabeza*", "piel"], ["*/M_Manos*", "piel"], ["*/M_Botas*", "cuero"], ["*/M_Guantes*", "cuero"],
	["*Mechas/*", "mechones"], ["*/*Pelo*", "pelo"],
]

## Con false no cambia nada (para comparar, o para un equipo muy justo). Hay que ponerlo antes de cargar los personajes.
static var activo := true

static var _estilos := {}                # nombre -> EstiloToon
static var _sombreadores := {}           # variante -> Shader
static var _hechos := {}                 # material original + estilo -> ShaderMaterial


## Pone el sombreado toon a todas las mallas de "nodo". Se puede llamar más de una vez.
static func vestir(nodo: Node) -> void:
	if not activo:
		return
	var mallas := nodo.find_children("*", "MeshInstance3D", true, false)
	if nodo is MeshInstance3D:
		mallas.append(nodo)
	for mi: MeshInstance3D in mallas:
		if not mi.mesh is ArrayMesh:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if mat and mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
				mi.mesh.surface_set_material(s, _crear(mat, estilo_de(mi.name, mat.resource_name)))


static func estilo(nombre: String) -> EstiloToon:
	if not _estilos.has(nombre):
		_estilos[nombre] = load(CARPETA % nombre)
	return _estilos[nombre]


## El nombre del estilo que le toca a una pieza.
static func estilo_de(malla: String, material: String) -> String:
	var pieza := malla + "/" + material
	for r in REGLAS:
		if pieza.match(r[0]):
			return r[1]
	return "tela"


## El sombreador que hace falta: de dos caras o no, opaco, con recorte o transparente, y la superficie o su contorno.
static func _sombreador(m: BaseMaterial3D, borde: bool) -> Shader:
	var modos: Array[String] = []
	var define := ""
	match m.transparency:
		BaseMaterial3D.TRANSPARENCY_DISABLED:
			pass
		BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH:
			define = "#define RECORTE\n"
		_:
			define = "#define RECORTE\n" if borde else "#define TRANSPARENTE\n"
			if not borde and m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
				modos.append("depth_prepass_alpha")
	if borde:
		modos.append("cull_front")
	elif m.cull_mode == BaseMaterial3D.CULL_DISABLED:
		modos.append("cull_disabled")
	var codigo := "shader_type spatial;\n"
	if not modos.is_empty():
		codigo += "render_mode %s;\n" % ", ".join(modos)
	codigo += define + "#include \"res://comun/toon/%s.gdshaderinc\"\n" % ("toon_contorno" if borde else "toon")
	if not _sombreadores.has(codigo):
		var s := Shader.new()
		s.code = codigo
		_sombreadores[codigo] = s
	return _sombreadores[codigo]


static func _crear(m: BaseMaterial3D, nombre: String) -> ShaderMaterial:
	var clave := [m, nombre]
	if _hechos.has(clave):
		return _hechos[clave]
	var e := estilo(nombre)
	var t := ShaderMaterial.new()
	t.shader = _sombreador(m, false)
	t.resource_name = m.resource_name
	t.render_priority = m.render_priority
	_color(t, m)
	t.set_shader_parameter(&"rugosidad", m.roughness)
	t.set_shader_parameter(&"metal", m.metallic)
	# en los .glb, rugosidad y metal van en la misma imagen, que es también la de oclusión (ORM)
	if m.roughness_texture:
		t.set_shader_parameter(&"orm_tex", m.roughness_texture)
	if m.normal_enabled and m.normal_texture:
		t.set_shader_parameter(&"normal_tex", m.normal_texture)
		t.set_shader_parameter(&"con_normal", true)
	if m.emission_enabled:
		t.set_shader_parameter(&"emite", m.emission * m.emission_energy_multiplier)
		if m.emission_texture:
			t.set_shader_parameter(&"emite_tex", m.emission_texture)
	if e.borde > 0.0:
		var b := ShaderMaterial.new()
		b.shader = _sombreador(m, true)
		_color(b, m)
		t.next_pass = b
	e.poner(t)
	_hechos[clave] = t
	return t


static func _color(t: ShaderMaterial, m: BaseMaterial3D) -> void:
	t.set_shader_parameter(&"color", m.albedo_color)
	if m.albedo_texture:
		t.set_shader_parameter(&"color_tex", m.albedo_texture)
	t.set_shader_parameter(&"color_vertice", m.vertex_color_use_as_albedo)
	t.set_shader_parameter(&"uv_escala", m.uv1_scale)
	t.set_shader_parameter(&"uv_mueve", m.uv1_offset)
	t.set_shader_parameter(&"recorte", m.alpha_scissor_threshold)
