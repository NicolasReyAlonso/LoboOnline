extends Node
## Ciclo de día y noche del pueblo: mueve el sol y la luna, cambia el cielo, la niebla, la luz ambiente, enciende las
## farolas al anochecer y enseña estrellas. Va dentro de la escena del pueblo, junto a WorldEnvironment, Sol y Farolas.
## Las nubes (nubes.gd) leen de aquí el tinte de su luz.

## Lo que dura un día entero, en segundos.
@export var duracion_dia := 300.0
## Hora de partida (0 a 24; 12 es mediodía).
@export_range(0.0, 24.0) var hora := 10.0
## Con false el reloj se para (para pruebas o para fijar la hora).
@export var avanza := true

## Al pasar por esta hora empieza un día nuevo (amanecer): se vuelven a repartir los objetos (Reparto) y se llama a
## nuevo_dia() de los del grupo "nuevo_dia" (la bola de la vidente).
const AMANECE := 7.0
const ENERGIA_SOL := 0.42
const ENERGIA_LUNA := 0.3

# [noche, ocaso/amanecer, día] de cada cosa que cambia con la altura del sol
const CIELO_ARRIBA := [Color(0.012, 0.018, 0.07), Color(0.28, 0.30, 0.56), Color(0.42, 0.54, 0.70)]
const CIELO_HORIZONTE := [Color(0.05, 0.07, 0.17), Color(0.95, 0.56, 0.38), Color(0.72, 0.79, 0.87)]
const SUELO_CIELO := [Color(0.03, 0.04, 0.09), Color(0.45, 0.38, 0.48), Color(0.55, 0.62, 0.72)]
const AMBIENTE := [Color(0.30, 0.38, 0.64), Color(0.78, 0.66, 0.72), Color(0.66, 0.74, 0.90)]
const AMBIENTE_ENERGIA := [0.5, 0.6, 0.7]
const NIEBLA := [Color(0.05, 0.07, 0.15), Color(0.76, 0.56, 0.55), Color(0.62, 0.70, 0.81)]
const COLOR_SOL := [Color(1.0, 0.6, 0.35), Color(1.0, 0.62, 0.38), Color(1.0, 0.90, 0.80)]
const COLOR_NUBES := [Color(0.20, 0.23, 0.38), Color(1.0, 0.68, 0.58), Color(1.0, 1.0, 1.0)]
const ESTRELLAS := 900

signal amanecer                       ## ha llegado la hora AMANECE: un día nuevo

## Cuánto de noche es (0 de día, 1 de noche cerrada); lo leen las nubes y las estrellas.
var noche := 0.0
## El tinte que deben llevar las nubes a esta hora.
var color_nubes := Color.WHITE

var _sol: DirectionalLight3D
var _luna: DirectionalLight3D
var _entorno: Environment
var _cielo: ProceduralSkyMaterial
var _farolas: Array[OmniLight3D] = []
var _estrellas: MeshInstance3D
var _mat_estrellas: StandardMaterial3D


func _ready() -> void:
	var pueblo := get_parent()
	_sol = pueblo.get_node("Sol")
	_entorno = (pueblo.get_node("WorldEnvironment") as WorldEnvironment).environment
	_cielo = _entorno.sky.sky_material
	for l: OmniLight3D in pueblo.get_node("Farolas").find_children("Luz", "OmniLight3D", true, false):
		_farolas.append(l)
	_luna = DirectionalLight3D.new()
	_luna.name = "Luna"
	_luna.light_color = Color(0.62, 0.72, 1.0)
	_luna.light_specular = 0.2
	_luna.shadow_enabled = true
	_luna.shadow_blur = 1.6
	_luna.directional_shadow_mode = _sol.directional_shadow_mode
	_luna.directional_shadow_max_distance = _sol.directional_shadow_max_distance
	pueblo.add_child.call_deferred(_luna)
	_crear_estrellas()
	_aplicar.call_deferred()


func _process(delta: float) -> void:
	if avanza:
		var antes := hora
		hora = fposmod(hora + delta * 24.0 / duracion_dia, 24.0)
		if (antes < AMANECE and hora >= AMANECE) or (hora < antes and (antes < AMANECE or hora >= AMANECE)):
			amanecer.emit()
			get_tree().call_group(&"nuevo_dia", &"nuevo_dia")
	_aplicar()
	var cam := get_viewport().get_camera_3d()
	if cam:
		_estrellas.global_position = cam.global_position


## Pone todo como toca a la hora actual.
func _aplicar() -> void:
	if _luna == null or not _luna.is_inside_tree():
		return
	var a := (hora - 6.0) / 12.0 * PI           # 0 sale, PI/2 mediodía, PI se pone
	var sol := Vector3(-cos(a), sin(a), 0.4).normalized()   # hacia dónde está el sol
	var h := sol.y                              # altura: 1 arriba del todo, 0 en el horizonte, negativa de noche
	_sol.global_basis = Basis.looking_at(-sol)
	_luna.global_basis = Basis.looking_at(sol)
	var dia := smoothstep(-0.04, 0.22, h)
	var luna := smoothstep(-0.04, 0.22, -h)
	_sol.light_energy = ENERGIA_SOL * dia
	_sol.visible = dia > 0.01
	_sol.light_color = _mezcla(COLOR_SOL, h)
	_luna.light_energy = ENERGIA_LUNA * luna
	_luna.visible = luna > 0.01
	noche = 1.0 - smoothstep(-0.25, 0.05, h)

	_cielo.sky_top_color = _mezcla(CIELO_ARRIBA, h)
	_cielo.sky_horizon_color = _mezcla(CIELO_HORIZONTE, h)
	_cielo.ground_horizon_color = _cielo.sky_horizon_color
	_cielo.ground_bottom_color = _mezcla(SUELO_CIELO, h)
	_entorno.ambient_light_color = _mezcla(AMBIENTE, h)
	_entorno.ambient_light_energy = _mezcla(AMBIENTE_ENERGIA, h)
	_entorno.fog_light_color = _mezcla(NIEBLA, h)
	color_nubes = _mezcla(COLOR_NUBES, h)

	var luz_farola := lerpf(0.5, 2.4, smoothstep(0.0, 1.0, noche))
	for l in _farolas:
		l.light_energy = luz_farola
	_mat_estrellas.albedo_color.a = clampf((noche - 0.35) / 0.65, 0.0, 1.0)
	_estrellas.visible = _mat_estrellas.albedo_color.a > 0.01


## Noche, ocaso y día según la altura del sol "h": se mezclan de noche a ocaso por debajo del horizonte y de ocaso a día por encima.
func _mezcla(t: Array, h: float) -> Variant:
	if h < 0.0:
		return lerp(t[0], t[1], smoothstep(-0.3, 0.0, h))
	return lerp(t[1], t[2], smoothstep(0.0, 0.4, h))


## Un cielo de puntos: estrellas sueltas a 200 m, que siguen a la cámara y salen de noche.
func _crear_estrellas() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1225
	var puntos := PackedVector3Array()
	var colores := PackedColorArray()
	for i in ESTRELLAS:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn())
		if d.length() < 0.01:
			continue
		d = d.normalized()
		if d.y < -0.1:
			d.y = -d.y                          # ni una por debajo del horizonte
		puntos.append(d * 200.0)
		var brillo := rng.randf_range(0.35, 1.0)
		colores.append(Color(1.0, 0.96 + rng.randf() * 0.04, 0.85 + rng.randf() * 0.15, brillo))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = puntos
	arrays[Mesh.ARRAY_COLOR] = colores
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
	_mat_estrellas = StandardMaterial3D.new()
	_mat_estrellas.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_estrellas.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_estrellas.vertex_color_use_as_albedo = true
	_mat_estrellas.use_point_size = true
	_mat_estrellas.point_size = 2.5
	_mat_estrellas.disable_fog = true
	_mat_estrellas.albedo_color = Color(1, 1, 1, 0)
	malla.surface_set_material(0, _mat_estrellas)
	_estrellas = MeshInstance3D.new()
	_estrellas.name = "Estrellas"
	_estrellas.mesh = malla
	_estrellas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_estrellas.custom_aabb = AABB(Vector3.ONE * -300.0, Vector3.ONE * 600.0)
	_estrellas.top_level = true
	add_child(_estrellas)
