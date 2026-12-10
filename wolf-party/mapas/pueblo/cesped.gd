class_name Cesped
extends Node3D
## El césped del pueblo: manchas de matojos de hierba (los dibujos de sprites/) por la nieve, que se mecen con el viento
## y se apartan al paso de los personajes (cesped.gdshader).
##
## Se siembra al cargar, igual en todos los equipos (con "semilla"): donde lo dice un ruido (las manchas) y donde no hay
## camino, ni casa, ni nieve pisada (lo dice terreno.png, el mismo mapa que pinta el suelo), y solo si debajo está el suelo
## del pueblo (un rayo: así no sale en el hielo, ni bajo los tejados, ni encima de los obstáculos). Junto a las casas y
## las farolas, donde el calor ha derretido la nieve, la hierba es verde; en el resto, nevada, y en algunas manchas con
## flores. Va por trozos de TROZO m, que dejan de pintarse lejos de la cámara.

const MAPA := "res://mapas/pueblo/texturas/terreno.png"
const LADO := 136.0                    ## m que cubre terreno.png (como en terreno.gdshader)
const TROZO := 16.0                    ## m de lado de cada trozo
const MAX_PISADAS := 8
const TAM_DIBUJO := Vector2(2048, 2048) ## lo que miden los PNG de sprites/ (los recortes de TIPOS van en esos píxeles)
const HUNDIR := 0.07                   ## m que se mete la base en la nieve (por su escala): los lados del dibujo suben algo
const DESNIVEL := 0.18                 ## m de desnivel bajo un matojo a partir de los que no se pone
## Cada dibujo: la imagen, la parte con hierba (en píxeles de 2048) y lo que mide de ancho el matojo (m).
const TIPOS := {
	&"verde1": {"imagen": "res://sprites/Hierva1.png", "recorte": Rect2(164, 457, 1727, 1173), "ancho": 1.0},
	&"verde2": {"imagen": "res://sprites/Hierva2.png", "recorte": Rect2(164, 436, 1727, 1194), "ancho": 1.0},
	&"nevada": {"imagen": "res://sprites/hierva_nevada1.png", "recorte": Rect2(164, 456, 1727, 1257), "ancho": 1.05},
	&"flores": {"imagen": "res://sprites/hierva_nevada_flores.png", "recorte": Rect2(217, 499, 1598, 1187), "ancho": 0.95},
}

@export var semilla := 7
@export var paso := 0.5                ## m entre matojos dentro de una mancha
@export var radio := 56.0              ## m desde el centro del pueblo (más allá está el bosque)
@export var manchas := 0.55            ## 0..1: cuanto más alto, menos césped
@export var calor_verde := 0.10        ## luz cálida (canal G del mapa) a partir de la que la hierba es verde
@export var ver_hasta := 50.0          ## m a la cámara

var cuantos := {}                      ## tipo -> matojos sembrados
var _materiales: Array[ShaderMaterial] = []
var _pisadas := PackedVector4Array()


func _ready() -> void:
	_pisadas.resize(MAX_PISADAS)
	_sembrar.call_deferred()            # cuando ya esté el suelo en la física


# --- sembrar ---------------------------------------------------------------------------------------------------------

func _sembrar() -> void:
	await get_tree().physics_frame
	var mapa := (load(MAPA) as Texture2D).get_image()
	if mapa.is_compressed():
		mapa.decompress()
	var suelo := _suelo()
	var espacio := get_world_3d().direct_space_state
	var azar := RandomNumberGenerator.new()
	azar.seed = semilla
	var ruido := FastNoiseLite.new()
	ruido.seed = semilla
	ruido.frequency = 0.09
	ruido.fractal_octaves = 2
	var flores := FastNoiseLite.new()
	flores.seed = semilla + 1
	flores.frequency = 0.12
	var trozos := {}                    # Vector2i -> {tipo -> Array[Transform3D]}
	var n := int(radio * 2.0 / paso)
	for i in n:
		for j in n:
			var x := -radio + (i + azar.randf()) * paso
			var z := -radio + (j + azar.randf()) * paso
			var al_azar := azar.randf()
			if x * x + z * z > radio * radio or ruido.get_noise_2d(x, z) * 0.5 + 0.5 < manchas:
				continue
			var m := _pixel(mapa, x, z)
			if m.r > 0.3 or m.b < 0.6 or m.a > 0.35:
				continue                    # camino, casa o árbol (sombra), nieve pisada
			var rayo := espacio.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 25.0, z), Vector3(x, -5.0, z), 1))
			if rayo.is_empty() or rayo.collider != suelo or rayo.normal.y < 0.85:
				continue
			var tipo := &"nevada"
			if m.g > calor_verde:
				tipo = &"verde1" if al_azar < 0.5 else &"verde2"
			elif flores.get_noise_2d(x, z) > 0.2 and al_azar < 0.6:
				tipo = &"flores"
			var escala := azar.randf_range(0.75, 1.25)
			var abajo := _suelo_bajo(espacio, suelo, rayo.position, 0.55 * escala)
			if is_nan(abajo):
				continue                    # escalón o borde: el matojo quedaría en el aire
			var t := Transform3D(Basis(Vector3.UP, azar.randf() * TAU).scaled(Vector3.ONE * escala),
				Vector3(x, abajo - HUNDIR * escala, z))
			var celda := Vector2i(floori(x / TROZO), floori(z / TROZO))
			var de_celda: Dictionary = trozos.get_or_add(celda, {})
			(de_celda.get_or_add(tipo, []) as Array).append(t)
			cuantos[tipo] = cuantos.get(tipo, 0) + 1
	_plantar(trozos)


# lo más bajo del suelo bajo el matojo (el centro y cuatro puntos a "r"), para que ningún lado quede en el aire;
# NAN si entre ellos hay más de DESNIVEL o alguno no cae en el suelo
func _suelo_bajo(espacio: PhysicsDirectSpaceState3D, suelo: Object, centro: Vector3, r: float) -> float:
	var minimo := centro.y
	var maximo := centro.y
	for lado: Vector3 in [Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
		var desde := centro + lado + Vector3.UP * 2.0
		var rayo := espacio.intersect_ray(PhysicsRayQueryParameters3D.create(desde, desde + Vector3.DOWN * 4.0, 1))
		if rayo.is_empty() or rayo.collider != suelo:
			return NAN
		minimo = minf(minimo, rayo.position.y)
		maximo = maxf(maximo, rayo.position.y)
	return NAN if maximo - minimo > DESNIVEL else minimo


# el cuerpo del suelo del pueblo (en el terreno: ver materiales.gd)
func _suelo() -> Object:
	var terreno := get_parent().get_node_or_null(^"Terreno")
	return terreno.get_node_or_null(^"Suelo") if terreno else null


func _pixel(mapa: Image, x: float, z: float) -> Color:
	var px := clampi(int((x / LADO + 0.5) * mapa.get_width()), 0, mapa.get_width() - 1)
	var pz := clampi(int((z / LADO + 0.5) * mapa.get_height()), 0, mapa.get_height() - 1)
	return mapa.get_pixel(px, pz)


func _plantar(trozos: Dictionary) -> void:
	var rachas := NoiseTexture2D.new()
	rachas.width = 256
	rachas.height = 256
	rachas.seamless = true
	var ruido := FastNoiseLite.new()
	ruido.frequency = 0.012
	rachas.noise = ruido
	var mallas := {}
	var materiales := {}
	var sombreado := load("res://mapas/pueblo/cesped.gdshader") as Shader
	for tipo: StringName in TIPOS:
		var d: Dictionary = TIPOS[tipo]
		var imagen := load(d.imagen) as Texture2D
		var r: Rect2 = d.recorte
		var tam := TAM_DIBUJO             # el recorte va en píxeles del PNG, no de la textura importada (más pequeña)
		var mat := ShaderMaterial.new()
		mat.shader = sombreado
		mat.set_shader_parameter(&"textura", imagen)
		mat.set_shader_parameter(&"recorte", Vector4(r.position.x / tam.x, r.position.y / tam.y, r.size.x / tam.x, r.size.y / tam.y))
		mat.set_shader_parameter(&"rachas", rachas)
		mat.set_shader_parameter(&"lejos_desde", ver_hasta - 14.0)
		mat.set_shader_parameter(&"lejos_hasta", ver_hasta)
		materiales[tipo] = mat
		_materiales.append(mat)
		mallas[tipo] = _matojo(d.ancho, d.ancho * r.size.y / r.size.x, mat)
	for celda: Vector2i in trozos:
		for tipo: StringName in trozos[celda]:
			var lista: Array = trozos[celda][tipo]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = mallas[tipo]
			mm.instance_count = lista.size()
			var azar := RandomNumberGenerator.new()
			azar.seed = hash(celda) + semilla
			for k in lista.size():
				mm.set_instance_transform(k, lista[k])
				mm.set_instance_custom_data(k, Color(azar.randf(), 0.0, 0.0, 0.0))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Trozo_%d_%d_%s" % [celda.x, celda.y, tipo]
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = ver_hasta + TROZO * 0.75
			mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(mmi)


## Un matojo: tres planos que se cruzan en el centro, con una fila de vértices a media altura para que se doble.
func _matojo(ancho: float, alto: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var eje := Vector3.RIGHT.rotated(Vector3.UP, k * PI / 3.0) * ancho * 0.5
		var filas := [0.0, 0.45, 1.0]
		for f in 2:
			var y0: float = filas[f]
			var y1: float = filas[f + 1]
			var a := -eje + Vector3.UP * alto * y0
			var b := eje + Vector3.UP * alto * y0
			var c := eje + Vector3.UP * alto * y1
			var d := -eje + Vector3.UP * alto * y1
			for v: Array in [[a, Vector2(0, 1.0 - y0)], [b, Vector2(1, 1.0 - y0)], [c, Vector2(1, 1.0 - y1)],
					[a, Vector2(0, 1.0 - y0)], [c, Vector2(1, 1.0 - y1)], [d, Vector2(0, 1.0 - y1)]]:
				st.set_normal(Vector3.UP)
				st.set_uv(v[1])
				st.add_vertex(v[0])
	st.set_material(mat)
	var malla := st.commit()
	malla.custom_aabb = AABB(Vector3(-ancho, -0.5, -ancho), Vector3(ancho * 2.0, alto + 1.0, ancho * 2.0))   # lo que se dobla
	return malla


# --- viento y pisadas --------------------------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if _materiales.is_empty():
		return
	var camara := get_viewport().get_camera_3d()
	var cerca: Array = []
	for p: Node3D in get_tree().get_nodes_in_group(&"personajes"):
		if p.is_inside_tree() and p.visible:
			cerca.append(p)
	if camara and cerca.size() > MAX_PISADAS:
		var desde := camara.global_position
		cerca.sort_custom(func(a: Node3D, b: Node3D) -> bool:
			return a.global_position.distance_squared_to(desde) < b.global_position.distance_squared_to(desde))
	for i in MAX_PISADAS:
		if i < cerca.size():
			var g: Vector3 = cerca[i].global_position
			_pisadas[i] = Vector4(g.x, g.y, g.z, 0.9)
		else:
			_pisadas[i] = Vector4.ZERO
	for m in _materiales:
		m.set_shader_parameter(&"pisadas", _pisadas)
