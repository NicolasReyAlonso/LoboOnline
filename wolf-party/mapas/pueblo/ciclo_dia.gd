class_name CicloDia
extends Node
## Ciclo de día y noche del pueblo: mueve el sol y la luna, cambia el cielo, la niebla, la luz ambiente, enciende las
## farolas al anochecer y enseña estrellas. Va dentro de la escena del pueblo, junto a WorldEnvironment, Sol y Farolas.
## Las nubes (nubes.gd) leen de aquí el tinte de su luz.
## Otro mapa pone lo suyo con una clase hija que cambie _preparar() y _aplicar() (la mansión, ciclo_mansion.gd).
##
## El día (de AMANECE a ANOCHECE) dura dia_s segundos y la noche, noche_s. Al amanecer empieza un día nuevo: se vuelven a
## repartir los objetos (Reparto) y se llama a nuevo_dia() de los del grupo "nuevo_dia". Al anochecer se llama a
## nueva_noche() de los del grupo "nueva_noche" (las dos cartas de la vidente) y, en una partida, muere quien no esté en una
## cama (ReglasPartida).
## En red el reloj lo lleva el servidor: él decide cuándo amanece y anochece (y lo dice a los demás: _evento_red) y
## manda la hora cada HORA_CADA s para que todos la tengan igual (_hora_red). Los demás la siguen adelantándola a la
## vez. Una votación la para (parado) y si los lobos matan de noche, el servidor salta al amanecer (saltar_a).

## Segundos de día (de AMANECE a ANOCHECE).
@export var dia_s := 180.0
## Segundos de noche (de ANOCHECE a AMANECE).
@export var noche_s := 60.0
## Hora de partida (0 a 24; 12 es mediodía).
@export_range(0.0, 24.0) var hora := 10.0
## Con false el reloj se para (para pruebas o para fijar la hora).
@export var avanza := true

const AMANECE := 7.0
const ANOCHECE := 20.0
const HORA_CADA := 1.0                ## s entre envíos de la hora (en red, desde el servidor)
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
signal anochecer                      ## ha llegado la hora ANOCHECE

## El día que es (1 el primero; suma uno a cada amanecer).
var dia := 1
## Parado por una votación (el reloj no avanza, ni con "avanza").
var parado := false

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
var _enviar_t := 0.0


func _ready() -> void:
	_preparar()


# busca lo que va a cambiar con la hora
func _preparar() -> void:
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
	if avanza and not parado:
		var nueva := fposmod(hora + delta * horas_por_segundo(), 24.0)
		if _manda():
			_pasar_a(nueva)
		else:
			hora = nueva                  # en red, lo que pasa lo dice el servidor (_evento_red)
	if _manda() and Red.activa():
		_enviar_t -= delta
		if _enviar_t <= 0.0:
			_enviar_t = HORA_CADA
			_hora_red.rpc(hora, parado, dia)
	_aplicar()
	var cam := get_viewport().get_camera_3d()
	if cam and _estrellas:
		_estrellas.global_position = cam.global_position


## ¿Es de noche (de ANOCHECE a AMANECE)?
func es_de_noche() -> bool:
	return de_noche(hora)


static func de_noche(h: float) -> bool:
	return h >= ANOCHECE or h < AMANECE


## Cuántas horas del reloj pasan en un segundo, a esta hora.
func horas_por_segundo() -> float:
	return (24.0 - ANOCHECE + AMANECE) / noche_s if es_de_noche() else (ANOCHECE - AMANECE) / dia_s


## Segundos que faltan para que anochezca (de día) o amanezca (de noche), al ritmo de ahora.
func segundos_hasta_cambio() -> float:
	var meta := AMANECE if es_de_noche() else ANOCHECE
	return fposmod(meta - hora, 24.0) / horas_por_segundo()


## (servidor, o sin red) Pone el reloj en "h", pasando por lo que haya en medio (un amanecer, un anochecer).
func saltar_a(h: float) -> void:
	if _manda():
		_pasar_a(fposmod(h, 24.0), true)
		if Red.activa():
			_hora_red.rpc(hora, parado, dia)


## (servidor) Para el reloj o lo vuelve a poner en marcha (las votaciones), en todos.
func parar(si: bool) -> void:
	parado = si
	if _manda() and Red.activa():
		_hora_red.rpc(hora, parado, dia)


# ¿Decide este equipo lo que pasa con el reloj? Sin red, sí; en red, el servidor
func _manda() -> bool:
	return not Red.activa() or multiplayer.is_server()


# avanza hasta "nueva" y, si en medio queda el amanecer o el anochecer, lo hace pasar (y lo dice a los demás)
func _pasar_a(nueva: float, salto := false) -> void:
	var antes := hora
	hora = nueva
	var paso := fposmod(nueva - antes, 24.0)
	if paso <= 0.0 or (paso > 12.0 and not salto):
		return
	for evento: StringName in [&"anochecer", &"amanecer"]:
		var en := ANOCHECE if evento == &"anochecer" else AMANECE
		var falta := fposmod(en - antes, 24.0)
		if falta > 0.0 and falta <= paso:
			var nuevo := dia + (1 if evento == &"amanecer" else 0)
			if Red.activa():              # antes que lo que pase por ello (las muertes de la noche)
				_evento_red.rpc(evento, nuevo)
			_hacer(evento, nuevo)


func _hacer(evento: StringName, nuevo_dia: int) -> void:
	dia = nuevo_dia
	if evento == &"amanecer":
		amanecer.emit()
		get_tree().call_group(&"nuevo_dia", &"nuevo_dia")
	else:
		anochecer.emit()
		get_tree().call_group(&"nueva_noche", &"nueva_noche")


# en los demás equipos: lo que ha pasado en el del servidor
@rpc("authority", "call_remote", "reliable")
func _evento_red(evento: StringName, nuevo_dia: int) -> void:
	if evento in [&"amanecer", &"anochecer"]:
		hora = AMANECE if evento == &"amanecer" else ANOCHECE
		_hacer(evento, nuevo_dia)


# en los demás equipos: la hora del servidor. Si se ha ido poco, se acerca poco a poco; si mucho, de golpe
@rpc("authority", "call_remote", "unreliable_ordered")
func _hora_red(h: float, esta_parado: bool, su_dia: int) -> void:
	parado = esta_parado
	dia = su_dia
	var diferencia := wrapf(h - hora, -12.0, 12.0)
	if absf(diferencia) > 0.25 or parado:
		hora = h
	else:
		hora = fposmod(hora + diferencia * 0.5, 24.0)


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
