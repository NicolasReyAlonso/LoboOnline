class_name Bruja
extends Personaje
## La bruja (modelo de juego bruja_v30 del repo lobo-characters). El movimiento y el salto son los de Personaje; aquí
## van su montaje (física de la ropa y el pelo, ojos) y sus animaciones (control.gd).

const Montaje = preload("montaje.gd")
const Control_ = preload("control.gd")
const MODELO := "res://personajes/bruja/modelo/"

const SALTO_IMPULSO_S := 0.28        ## saltar: los pies dejan el suelo

var montaje: Dictionary
var animador: Control_


func _preparar_modelo() -> void:
	var zancadas := {}
	for m in Marchas.NOMBRES:         # zancada = velocidad sin patinar (informe.json) por lo que dura el ciclo
		zancadas[m] = Control_.VELOCIDADES[String(m)] * anim_player.get_animation(m).length
	marchas = Marchas.new(anim_player, zancadas)
	montaje = Montaje.montar(modelo, Montaje.leer(MODELO + "fisica.json"))
	animador = Control_.new()
	animador.name = "Animador"
	add_child(animador)
	animador.preparar(modelo, montaje, load(MODELO + "escoba.glb"),
		{"roja": load(MODELO + "pocion_roja.glb"), "azul": load(MODELO + "pocion_azul.glb")},
		Montaje.leer(MODELO + "props.json"), marchas.crear_arbol(&"reposo"))
	animador.estado("suelo")
	animador.arbol.advance(0.0)       # pose de reposo desde el primer fotograma


func _poner_estado(estado: StringName) -> void:
	match estado:
		&"saltar": animador.saltar()
		&"caer": animador.caer()
		&"pisar_suelo": animador.aterrizar("suelo")
		_: animador.estado("suelo")


func _animar_marchas(v: float) -> void:
	marchas.actualizar(animador.arbol, "parameters/a_suelo/", v)


func _salto(_con_carrerilla: bool) -> Array:
	return [&"saltar", SALTO_IMPULSO_S]


func _salto_acabado() -> bool:
	return _salto_t >= Control_.SALTO_FIN - 0.05


func _duracion_aterrizaje() -> float:
	return Control_.ATERRIZAJE_FIN - 0.18


func _physics_process(delta: float) -> void:
	super(delta)
	Montaje.estela(montaje, velocity)     # el aire empuja la ropa al avanzar


func recolocar(donde: Transform3D) -> void:
	super(donde)
	montaje.fisica.reset()
