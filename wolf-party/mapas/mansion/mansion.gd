extends "res://pruebas/entorno_lobo/entorno_lobo.gd"
## La mansión de Navidad, de momento en bloques grises: 21 salas en cinco alturas alrededor de un atrio con el árbol gigante.
## Se juega dentro; lo de fuera es decorado. Cada color dice para qué es la pieza: naranja, plataformeo; rojo, lo que se
## mueve (objetos/plataforma); azul, escaleras; rosa, cornisas por las que se va colgado;
## amarillo, objetivos (la campana de votar y la estrella); gris oscuro, muebles y barandas; turquesa, el tramo de la espiral
## al que solo llega el elfo desde la galería (nadie se agarra a él: grupo "sin_agarre").
## La escena la escribe lobo-characters/mapa/mansion/a_godot.py a partir de plano.py: si se cambia a mano, no volver a generarla.


## La primera vez se entra mirando al árbol (en el menú se le ve de frente, con el árbol detrás).
func jugar(ficha: FichaPersonaje) -> void:
	if jugando == null:
		_mostrar(ficha)
		personaje.modelo.rotation.y = PI
	super(ficha)


func _reiniciar() -> void:
	super()
	if partida_red:
		return
	personaje.modelo.rotation.y = PI
	camara.detras(PI)
