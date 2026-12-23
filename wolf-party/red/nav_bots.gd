class_name NavBots
extends NavigationRegion3D
## La malla de navegación del pueblo, para los bots (red/bot.gd). El mapa no trae una: se hace al empezar una partida con
## bots, solo en el servidor, con los choques del mapa (lo que hay en ZONA). Las puertas cuentan como paso abierto (los
## bots las abren al llegar). Si el mapa tiene malla_bots(malla), ajusta ahí lo suyo (la mansión, con pisos y rampas, la
## necesita más fina). Se calcula en otro hilo: hasta que está "lista", los bots van en línea recta.

signal hecha

const ZONA := AABB(Vector3(-110.0, -6.0, -110.0), Vector3(220.0, 40.0, 220.0))

var lista := false


func _ready() -> void:
	name = "NavBots"
	var malla := NavigationMesh.new()
	malla.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	malla.geometry_collision_mask = 0xFFFFFFFF
	malla.agent_radius = 0.4
	malla.agent_height = 1.7
	malla.agent_max_climb = 0.45
	malla.agent_max_slope = 40.0
	malla.cell_size = 0.25
	malla.cell_height = 0.25
	malla.filter_baking_aabb = ZONA
	if get_parent().has_method(&"malla_bots"):
		get_parent().malla_bots(malla)
	NavigationServer3D.map_set_cell_size(get_navigation_map(), malla.cell_size)
	NavigationServer3D.map_set_cell_height(get_navigation_map(), malla.cell_height)
	var fuente := NavigationMeshSourceGeometryData3D.new()
	# las puertas, sin choque mientras se lee el mapa: así el camino pasa por ellas
	var quitadas := []
	for pu in get_tree().get_nodes_in_group(&"puertas"):
		for b: StaticBody3D in pu.find_children("*", "StaticBody3D", false, false):
			quitadas.append([b, b.collision_layer])
			b.collision_layer = 0
	var desde := Time.get_ticks_msec()
	NavigationServer3D.parse_source_geometry_data(malla, fuente, get_parent())
	for q in quitadas:
		q[0].collision_layer = q[1]
	var leido := Time.get_ticks_msec() - desde
	NavigationServer3D.bake_from_source_geometry_data_async(malla, fuente, func() -> void:
		var antes := NavigationServer3D.map_get_iteration_id(get_navigation_map())
		navigation_mesh = malla
		for _i in 120:                   # hasta que el servidor de navegación la tiene (si no, los caminos salen vacíos)
			await get_tree().physics_frame
			if NavigationServer3D.map_get_iteration_id(get_navigation_map()) > antes + 1:
				break
		lista = true
		if Red.opciones.has("wp-prueba"):
			print("NAV lista: leer %d ms, total %d ms, %d polígonos" % [leido, Time.get_ticks_msec() - desde,
				malla.get_polygon_count()])
		hecha.emit())


## El punto de la malla más cercano a "a" (el mismo si aún no está lista).
func cerca_de(a: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(get_navigation_map(), a) if lista else a


## El camino de "desde" a "hasta" por la malla (sin el punto de salida); solo "hasta" si aún no está lista.
func camino(desde: Vector3, hasta: Vector3) -> PackedVector3Array:
	if not lista:
		return PackedVector3Array([hasta])
	var r := NavigationServer3D.map_get_path(get_navigation_map(), desde, hasta, true)
	if r.size() > 1:
		r.remove_at(0)
	return r if not r.is_empty() else PackedVector3Array([hasta])
