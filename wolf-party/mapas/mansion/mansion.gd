extends "res://pruebas/entorno_lobo/entorno_lobo.gd"
## La mansión de Navidad: 21 salas en cinco alturas alrededor de un atrio con el árbol gigante. Se juega dentro; lo de fuera es
## decorado. Cómo se lee la casa: canto de latón, ahí uno se puede subir o agarrar; terciopelo rojo, se mueve (objetos/plataforma);
## friso dorado tallado, cornisa por la que se va colgado; hielo, el tramo de la espiral al que solo llega el elfo desde la galería
## (nadie se agarra a él: grupo "sin_agarre").
## La luz de la casa va horneada (luz.gdshaderinc): las lámparas de "Luces" solo alumbran a los personajes y a lo que no es de la casa.
## La escena la escribe lobo-characters/mapa/mansion/a_godot.py: si se cambia a mano, no volver a generarla.

## Donde se enseña al personaje al elegirlo por primera vez: en medio del vestíbulo. En la entrada (Inicio) la cámara, que
## le mira de frente, queda contra la puerta.
const ESCAPARATE := Vector3(0.0, 0.05, 8.2)
## Los objetos al azar: cuántos (nodo Reparto) y dónde pueden salir (sitios.tscn). Va aparte para que volver a generar
## mansion.tscn no se lo lleve por delante.
const OBJETOS := preload("res://mapas/mansion/objetos.tscn")

var reparto: Reparto


func _ready() -> void:
	var objetos := OBJETOS.instantiate()
	add_child(objetos)
	reparto = objetos.get_node(^"Reparto")
	Sonidos.musica.poner(&"dia")         # aquí no hay ciclo de día que la cambie (Ambiente): si no, sigue la del menú, más alta
	super()


func abrir_menu() -> void:
	if jugando == null:
		_sitio.origin = ESCAPARATE
	super()


## La primera vez se entra por la puerta mirando al árbol (en el menú se le ve de frente, con el árbol detrás).
func jugar(ficha: FichaPersonaje) -> void:
	if jugando == null:
		_mostrar(ficha)
		personaje.recolocar(inicio.global_transform)
		personaje.modelo.rotation.y = PI
		camara.seguir(personaje, ficha.camara_altura, ficha.camara_distancia)
	super(ficha)


func _reiniciar() -> void:
	super()
	if partida_red:
		return
	personaje.modelo.rotation.y = PI
	camara.detras(PI)
	reparto.repartir()
