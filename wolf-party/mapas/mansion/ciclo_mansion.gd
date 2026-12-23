extends CicloDia
## El día y la noche en la mansión. El reloj, los amaneceres y la red son los del pueblo (CicloDia); lo que cambia aquí es otra
## cosa, porque la luz de la casa va horneada: cuánta entra por las ventanas y de qué color, lo que alumbran las lámparas (de
## noche se dejan más bajas), el cielo de detrás de los cristales y lo nevado de fuera. Va por los parámetros globales
## "mansion_*" de los sombreadores (project.godot); a los personajes les llega por la luz ambiente y las lámparas de "Luces".
## Lo pone mansion.gd.

# [noche, ocaso/amanecer, día]
const VENTANAS := [Vector3(0.24, 0.33, 0.60), Vector3(1.30, 0.66, 0.42), Vector3(1.25, 1.45, 1.70)]
const LAMPARAS := [0.72, 1.0, 0.92]
const FUERA_ABAJO := [Vector3(0.08, 0.11, 0.22), Vector3(0.32, 0.24, 0.30), Vector3(0.38, 0.45, 0.58)]
const FUERA_ARRIBA := [Vector3(0.32, 0.44, 0.78), Vector3(1.05, 0.72, 0.62), Vector3(1.05, 1.12, 1.22)]
const CRISTAL := [Color(0.012, 0.030, 0.115, 0.60), Color(0.72, 0.34, 0.20, 0.60), Color(0.42, 0.60, 0.86, 0.60)]     # lineales
const GENTE := [Color(0.80, 0.76, 0.86), Color(1.0, 0.80, 0.66), Color(1.0, 0.92, 0.84)]          # la luz ambiente, que solo les da a ellos
const GENTE_ENERGIA := [0.42, 0.55, 0.66]

var _luces: Array[OmniLight3D] = []
var _energia: Array[float] = []           # la de cada lámpara, tal como viene en la escena
var _hecha := -1.0                        # la hora que ya está puesta


func _preparar() -> void:
	var casa := get_parent()
	_entorno = (casa.get_node(^"WorldEnvironment") as WorldEnvironment).environment
	_cielo = _entorno.sky.sky_material
	for l: OmniLight3D in casa.get_node(^"Luces").find_children("*", "OmniLight3D", true, false):
		_luces.append(l)
		_energia.append(l.light_energy)
	_crear_estrellas()
	_aplicar()


# todo como venía, para lo que se abra después
func _exit_tree() -> void:
	for n: String in ["cielo", "lamparas", "fuera_abajo", "fuera_arriba", "cristal"]:
		RenderingServer.global_shader_parameter_set("mansion_" + n, ProjectSettings.get_setting("shader_globals/mansion_" + n).value)


func _aplicar() -> void:
	if absf(hora - _hecha) < 0.01:         # cambia despacio: no hace falta en cada fotograma
		return
	_hecha = hora
	var h := sin((hora - 6.0) / 12.0 * PI)                     # la altura del sol, como en el pueblo
	noche = 1.0 - smoothstep(-0.25, 0.05, h)
	var lamparas: float = _mezcla(LAMPARAS, h)
	RenderingServer.global_shader_parameter_set(&"mansion_cielo", _mezcla(VENTANAS, h))
	RenderingServer.global_shader_parameter_set(&"mansion_lamparas", lamparas)
	RenderingServer.global_shader_parameter_set(&"mansion_fuera_abajo", _mezcla(FUERA_ABAJO, h))
	RenderingServer.global_shader_parameter_set(&"mansion_fuera_arriba", _mezcla(FUERA_ARRIBA, h))
	var c: Color = _mezcla(CRISTAL, h)
	RenderingServer.global_shader_parameter_set(&"mansion_cristal", Vector4(c.r, c.g, c.b, c.a))
	for i in _luces.size():
		_luces[i].light_energy = _energia[i] * lamparas
	_cielo.sky_top_color = _mezcla(CIELO_ARRIBA, h)
	_cielo.sky_horizon_color = _mezcla(CIELO_HORIZONTE, h)
	_cielo.ground_horizon_color = _cielo.sky_horizon_color
	_cielo.ground_bottom_color = _mezcla(SUELO_CIELO, h)
	_entorno.ambient_light_color = _mezcla(GENTE, h)
	_entorno.ambient_light_energy = _mezcla(GENTE_ENERGIA, h)
	_entorno.fog_light_color = _mezcla(NIEBLA, h)
	_mat_estrellas.albedo_color.a = clampf((noche - 0.35) / 0.65, 0.0, 1.0)
	_estrellas.visible = _mat_estrellas.albedo_color.a > 0.01
