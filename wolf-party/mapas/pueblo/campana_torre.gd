class_name CampanaTorre
extends StaticBody3D
## La campana del campanario de la torre del reloj. Viene en el modelo de la torre: reloj_torre.gd la saca de él y la
## cuelga aquí para que se balancee. Darle con la azada (un elfo: con el doble salto se llega al campanario) llama a votar
## (ReglasPartida); cualquier otro golpe solo la hace sonar.
##
## El nodo está algo por debajo del borde de la campana, para que la azada llegue desde el suelo del campanario (el elfo
## da a lo que tiene a menos de 1,6 m de alto); "cuerpo" se balancea alrededor de donde cuelga.

signal golpeada(autor: Node)          ## (servidor, o sin red) le han dado

const CENTRO := 0.45                  ## m del nodo al centro de la campana
const RADIO := 0.42

var cuerpo: Node3D                    ## lo que se balancea: el pivote de donde cuelga, con la campana debajo
var toques := 0
var _vaiven := 0.0
var _t := 0.0
var _lado := 0.0                     # hacia dónde iba el balanceo (para tañer al llegar a cada lado)


func _ready() -> void:
	add_to_group(&"golpeables")
	add_to_group(&"sin_agarre")                   # se balancea (Bordillos)
	add_to_group(&"campanas_torre")
	var bola := SphereShape3D.new()
	bola.radius = RADIO
	var forma := CollisionShape3D.new()
	forma.shape = bola
	forma.position.y = CENTRO
	add_child(forma)


## ¿Le ha dado "autor" con una azada en la mano?
static func con_azada(autor: Node) -> bool:
	return is_instance_valid(autor) and "azada" in autor and autor.azada != null


## En red solo le llegan al servidor (Red.golpe), que la hace sonar en todos.
func recibir_golpe(_danio: float, _empuje: Vector3, autor: Node = null, _aturde := 0.0) -> void:
	if Red.activa() and not multiplayer.is_server():
		return
	if Red.activa():
		_tocar.rpc()
	_tocar()
	golpeada.emit(autor)


@rpc("authority", "call_remote", "reliable")
func _tocar() -> void:
	toques += 1
	_vaiven = 0.55
	_t = 0.0
	_lado = 0.0
	_tanir()


func _process(delta: float) -> void:
	if cuerpo == null or _vaiven <= 0.003:
		return
	_t += delta
	_vaiven *= exp(-0.7 * delta)
	cuerpo.rotation.x = _vaiven * sin(_t * 4.5)
	_tanir_al_llegar()


# un tañido: al tocarla y cada vez que el balanceo llega a un lado, más flojo según se va parando
func _tanir() -> void:
	Sonidos.tocar(&"campana_torre", global_position + Vector3.UP * 0.4, linear_to_db(clampf(_vaiven / 0.55, 0.05, 1.0)) - 2.0)


func _tanir_al_llegar() -> void:
	var va := signf(cos(_t * 4.5))
	if _lado != 0.0 and va != _lado and _vaiven > 0.08:
		_tanir()
	_lado = va
