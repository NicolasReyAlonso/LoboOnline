class_name Disfraz
extends Node3D
## Lo que ven los demás de un personaje disfrazado en una partida en red: un elfo con los colores de su jugador que hace
## lo mismo que él (estar quieto, andar, correr, saltar, caer, aturdido, tumbarse en la cama). Solo se ve: ni choca ni
## se le puede dar. Lo pone ReglasPartida en cada equipo, encima del personaje de verdad, cuyo modelo esconde; lo que
## hace con su rol no lo imita (hacerlo a la vista de alguien lo delata y entonces se quita el disfraz).

const MODELO := preload("res://personajes/elfo/modelo/elfo_v8.glb")
## Las velocidades de las marchas del Elfo (sus valores del inspector): con ellas se mezclan las animaciones.
const VELOCIDADES := {&"andar": 0.96, &"trotar": 2.3, &"correr": 4.2, &"esprintar": 6.5}

var de: Personaje                       ## el personaje de verdad
var paleta: PaletaElfo
var modelo: Node3D
var montaje: Dictionary
var marchas: Marchas
var arbol: AnimationTree
var _estado := ""


func _init(personaje: Personaje, colores: PaletaElfo) -> void:
	name = "Disfraz"
	de = personaje
	paleta = colores


func _ready() -> void:
	modelo = MODELO.instantiate() as Node3D
	modelo.name = "Modelo"
	add_child(modelo)
	var reproductor := modelo.get_node(^"AnimationPlayer") as AnimationPlayer
	marchas = Elfo.MarchasElfo.new(reproductor, Elfo.ZANCADAS, VELOCIDADES)
	montaje = Elfo.Montaje.montar(modelo)
	Toon.vestir(modelo)
	Elfo.Montaje.poner_paleta(montaje, paleta)
	_crear_arbol(reproductor)
	_seguir(0.0)
	Elfo.Montaje.reiniciar(montaje)


# los estados del Elfo (Elfo.ESTADOS), sin acciones: "suelo" son sus marchas
func _crear_arbol(reproductor: AnimationPlayer) -> void:
	var raiz := AnimationNodeBlendTree.new()
	var cambio := AnimationNodeTransition.new()
	cambio.xfade_time = 0.12
	cambio.allow_transition_to_self = true
	for e: String in Elfo.ESTADOS:
		cambio.add_input(e)
		if e == "suelo":
			raiz.add_node("e_suelo", marchas.crear_arbol(&"reposo"))
		else:
			var a := AnimationNodeAnimation.new()
			a.animation = Elfo.ESTADOS[e]
			raiz.add_node("e_" + e, a)
	raiz.add_node("estados", cambio)
	for i in Elfo.ESTADOS.size():
		raiz.connect_node("estados", i, "e_" + Elfo.ESTADOS.keys()[i])
	raiz.connect_node("output", 0, "estados")
	arbol = AnimationTree.new()
	arbol.name = "AnimationTree"
	modelo.add_child(arbol)
	arbol.anim_player = arbol.get_path_to(reproductor)
	arbol.tree_root = raiz
	arbol.active = true
	_estado = "suelo"
	arbol.set("parameters/estados/transition_request", _estado)
	arbol.advance(0.0)


func _process(delta: float) -> void:
	_seguir(delta)


# mira hacia donde mira él (y tumbado, si está en la cama), en el estado que se le parezca y a su velocidad
func _seguir(_delta: float) -> void:
	var giro := de.modelo.rotation
	modelo.rotation = Vector3(giro.x if de.cama else 0.0, giro.y, 0.0)
	var e := _estado_de(de)
	if e != _estado:
		_estado = e
		arbol.set("parameters/estados/transition_request", e)
	marchas.actualizar(arbol, "parameters/e_suelo/", de.rapidez if e == "suelo" else 0.0)
	Elfo.Montaje.estela(montaje, de.velocity)


static func _estado_de(p: Personaje) -> String:
	if p.esta_derribado():
		return "caerse"
	if p.cama:
		return "suelo"
	var e := String(p.estado_anim)
	if e.begins_with("saltar"):
		return "saltar_doble" if e == "saltar_doble" else "saltar"
	match e:
		"suelo", "caer", "aturdido":
			return e
		"pisar_suelo":
			return "aterrizar"
		"planear":
			return "caer"
	return "caer" if p.fase == Personaje.Fase.AIRE else "suelo"
