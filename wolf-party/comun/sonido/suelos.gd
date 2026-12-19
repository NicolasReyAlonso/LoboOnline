class_name Suelos
## De qué es el suelo que pisa un personaje, para el sonido de los pasos: nieve, piedra, madera, tejas o hielo.
##   - el hielo del pueblo va en el grupo "hielo";
##   - el suelo del pueblo (el cuerpo "Suelo" del terreno) es nieve o adoquines según el mapa del terreno (el canal R de
##     terreno.png, el mismo que usa terreno.gdshader para pintar el camino);
##   - lo demás, por la pieza del mapa de la que es (casas: tejas en el tejado y madera dentro; puentes, pasarelas, vallas,
##     regalos, muebles: madera; muros y rocas: piedra; el muro de nieve, nieve). Lo que no se sabe, piedra.

const NIEVE := &"nieve"
const PIEDRA := &"piedra"
const MADERA := &"madera"
const TEJAS := &"tejas"
const HIELO := &"hielo"
const TERRENO := "res://mapas/pueblo/materiales/Terreno.tres"

const POR_PIEZA := [["muro_nieve", NIEVE], ["pasarela", MADERA], ["puente", MADERA], ["barricada", MADERA],
	["valla", MADERA], ["trineo", MADERA], ["puesto", MADERA], ["regalo", MADERA], ["/m_", MADERA], ["poste", MADERA],
	["muro", PIEDRA], ["roca", PIEDRA], ["torreon", PIEDRA]]

static var _mapa: Image
static var _lado := 136.0


## Lo que hay justo debajo de "desde" (hasta "hondo" m más abajo); "" si no hay nada.
static func debajo(mundo: World3D, desde: Vector3, excluir: Array[RID] = [], hondo := 0.8) -> StringName:
	var q := PhysicsRayQueryParameters3D.create(desde + Vector3.UP * 0.3, desde + Vector3.DOWN * hondo)
	q.exclude = excluir
	var r := mundo.direct_space_state.intersect_ray(q)
	if r.is_empty():
		return &""
	return de(r.collider, r.position, r.normal)


static func de(cuerpo: Object, donde: Vector3, normal: Vector3) -> StringName:
	var n := cuerpo as Node
	if n == null:
		return PIEDRA
	if n.is_in_group(&"hielo"):
		return HIELO
	if n.name == &"Suelo":
		return PIEDRA if _camino(donde) > 0.5 else NIEVE
	var pieza := _pieza(n)
	if pieza.contains("/casas/") or pieza.contains("casa_") or pieza.contains("torre_reloj"):
		return TEJAS if normal.y < 0.97 else MADERA
	for par in POR_PIEZA:
		if pieza.contains(par[0]):
			return par[1]
	return PIEDRA


# la escena (o el .glb) de la pieza del mapa a la que pertenece el nodo
static func _pieza(n: Node) -> String:
	while n:
		if n.scene_file_path != "":
			return n.scene_file_path
		n = n.get_parent()
	return ""


# cuánto camino (adoquines) hay en ese punto del terreno: 0 nieve, 1 camino
static func _camino(donde: Vector3) -> float:
	if _mapa == null:
		var m := load(TERRENO) as ShaderMaterial
		var tex := m.get_shader_parameter(&"mapa") as Texture2D if m else null
		if tex == null:
			return 0.0
		_mapa = tex.get_image()
		if _mapa.is_compressed():
			_mapa.decompress()
		var l = m.get_shader_parameter(&"lado")
		if l != null:
			_lado = float(l)
	var u := donde.x / _lado + 0.5
	var v := donde.z / _lado + 0.5
	if u < 0.0 or u >= 1.0 or v < 0.0 or v >= 1.0:
		return 0.0
	return _mapa.get_pixel(int(u * _mapa.get_width()), int(v * _mapa.get_height())).r
