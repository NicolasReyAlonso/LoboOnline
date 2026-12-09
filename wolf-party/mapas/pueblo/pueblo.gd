extends "res://pruebas/entorno_lobo/entorno_lobo.gd"
## El pueblo de Navidad: es el mapa de pruebas (cámara, HUD, selector y teclas, en entorno_lobo.gd) y a la vez el de juego.
## Se aparece en la entrada del sur. Casas con puertas, camas y objetos al azar (Reparto); obstáculos en "Obstaculos".
## La escena la escribe lobo-characters/mapa/pueblo/a_godot.py a partir de plano.py: si se cambia a mano, no volver a generarla.

@onready var reparto: Reparto = $Reparto


## La primera vez se entra mirando al pueblo (en el menú se le ve de frente, con el pueblo detrás).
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
	get_tree().call_group(&"puertas", &"reponer")
	get_tree().call_group(&"reponibles", &"reponer")
	reparto.repartir()
