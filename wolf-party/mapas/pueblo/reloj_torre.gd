extends Node3D
## Torre del reloj: las agujas dan la hora del ciclo de día y noche (ciclo_dia.gd). El modelo trae las agujas pintadas en
## la esfera (texturas/reloj.png); aquí se borran de la textura al cargar y se ponen agujas de verdad en las cuatro caras.

## El nodo del ciclo, para leer la hora; si no hay, se queda en las 12.
@export var ciclo: NodePath = ^"../../CicloDia"

const CARAS := [0.0, PI * 0.5, PI, -PI * 0.5]       # giro en Y de cada cara: +Z, +X, -Z, -X
const CENTRO := Vector3(0.0, 7.0, 1.55)             # centro de la esfera de la cara +Z
const RUTA_MATERIAL := "res://mapas/pueblo/materiales/Reloj.tres"

static var _limpia := false

var _ciclo: Node
var _horaria: Array[Node3D] = []
var _minutero: Array[Node3D] = []


func _ready() -> void:
	_ciclo = get_node_or_null(ciclo)
	_borrar_agujas_pintadas()
	_colgar_campana()
	Sonidos.bucle(&"bucle_reloj", self, -6.0, Vector3(0.0, CENTRO.y, 0.0))      # tic... tac, dentro de la torre
	var madera := StandardMaterial3D.new()
	madera.albedo_color = Color(0.09, 0.05, 0.04)
	madera.roughness = 0.5
	for giro: float in CARAS:
		var cara := Node3D.new()
		cara.rotation.y = giro
		cara.position = CENTRO.rotated(Vector3.UP, giro)
		add_child(cara)
		_horaria.append(_aguja(cara, madera, 0.46, 0.085, 0.025))
		_minutero.append(_aguja(cara, madera, 0.74, 0.055, 0.045))
		var eje := MeshInstance3D.new()
		var cilindro := CylinderMesh.new()
		cilindro.top_radius = 0.07
		cilindro.bottom_radius = 0.07
		cilindro.height = 0.07
		cilindro.material = madera
		eje.mesh = cilindro
		eje.rotation.x = PI * 0.5
		eje.position.z = 0.04
		eje.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cara.add_child(eje)
	_poner()


func _process(_delta: float) -> void:
	_poner()


## Una aguja: un pivote en el centro de la cara con una barra que sale hacia las 12 (algo pasada por el otro lado, de contrapeso).
func _aguja(cara: Node3D, mat: Material, largo: float, ancho: float, z: float) -> Node3D:
	var pivote := Node3D.new()
	pivote.position.z = z
	cara.add_child(pivote)
	var barra := MeshInstance3D.new()
	var caja := BoxMesh.new()
	caja.size = Vector3(ancho, largo + 0.12, 0.02)
	caja.material = mat
	barra.mesh = caja
	barra.position.y = (largo - 0.12) * 0.5
	barra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivote.add_child(barra)
	return pivote


func _poner() -> void:
	var hora: float = 12.0 if _ciclo == null else _ciclo.hora
	var h := -fposmod(hora, 12.0) / 12.0 * TAU        # en el sentido de las agujas del reloj, visto desde fuera
	var m := -fposmod(hora, 1.0) * TAU
	for p in _horaria:
		p.rotation.z = h
	for p in _minutero:
		p.rotation.z = m


## Quita de reloj.png las agujas y el eje pintados (pinta encima el fondo de la esfera, que es un degradado radial).
func _borrar_agujas_pintadas() -> void:
	if _limpia:
		return
	_limpia = true
	var mat := load(RUTA_MATERIAL) as StandardMaterial3D
	var img := mat.albedo_texture.get_image()
	if img.is_compressed():
		img.decompress()
	var w := img.get_width()
	var c := Vector2(w, img.get_height()) * 0.5
	var k := w / 512.0                                 # medidas pensadas para 512 px
	# fondo según la distancia al centro, de las partes de la esfera donde no hay agujas
	var suma := PackedColorArray()
	var cuenta := PackedInt32Array()
	suma.resize(int(c.x) + 2)
	cuenta.resize(int(c.x) + 2)
	for y in range(int(300 * k), int(420 * k)):
		for x in range(int(100 * k), int(420 * k)):
			var col := img.get_pixel(x, y)
			var r := int(Vector2(x, y).distance_to(c))
			if col.r + col.g + col.b > 2.0 and r < suma.size():
				suma[r] += col
				cuenta[r] += 1
	for y in range(int(104 * k), int(282 * k)):
		for x in range(int(200 * k), int(290 * k)):
			var col := img.get_pixel(x, y)
			var r := int(Vector2(x, y).distance_to(c))
			if r > 150 * k:
				continue
			while r < cuenta.size() - 1 and cuenta[r] == 0:   # cerca del centro no hay muestras: se usa la más próxima de fuera
				r += 1
			if cuenta[r] > 0:
				var fondo := suma[r] / cuenta[r]
				if absf(col.r - fondo.r) + absf(col.g - fondo.g) + absf(col.b - fondo.b) > 0.04:   # no es fondo: es aguja
					img.set_pixel(x, y, fondo)
	mat.albedo_texture = ImageTexture.create_from_image(img)


# --- la campana del campanario ----------------------------------------------------------------------------------------

const PIEZAS_CAMPANA := ["Laton", "Veta"]          ## materiales de la campana (y su vástago) en el modelo
const CUELGA := 11.2                                ## y de donde cuelga (el techo del campanario)
const BORDE := 10.05                                ## y algo por debajo del borde de la campana: ahí va CampanaTorre

static var _sin_campana: ArrayMesh                  # la torre sin la campana (las dos torres usan el mismo modelo)
static var _campana: ArrayMesh


## Saca la campana del modelo y la cuelga de una CampanaTorre, para que se balancee y se le pueda dar.
func _colgar_campana() -> void:
	var torre := find_child("Torre", true, false) as MeshInstance3D
	if torre == null or torre.mesh == null:
		return
	if _sin_campana == null:
		_sin_campana = ArrayMesh.new()
		_campana = ArrayMesh.new()
		for i in torre.mesh.get_surface_count():
			var mat := torre.mesh.surface_get_material(i)
			var nombre := mat.resource_path.get_file().get_basename() if mat else ""
			var destino := _campana if nombre in PIEZAS_CAMPANA else _sin_campana
			destino.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, torre.mesh.surface_get_arrays(i))
			destino.surface_set_material(destino.get_surface_count() - 1, mat)
	if _campana.get_surface_count() == 0:
		return                                    # el modelo ya no trae campana
	torre.mesh = _sin_campana
	var campana := CampanaTorre.new()
	campana.name = "Campana"
	campana.position = torre.transform * Vector3(0.0, BORDE, 0.0)
	add_child(campana)
	var pivote := Node3D.new()
	pivote.name = "Pivote"
	pivote.position.y = CUELGA - BORDE
	campana.add_child(pivote)
	var malla := MeshInstance3D.new()
	malla.mesh = _campana
	malla.position.y = -CUELGA
	pivote.add_child(malla)
	campana.cuerpo = pivote
