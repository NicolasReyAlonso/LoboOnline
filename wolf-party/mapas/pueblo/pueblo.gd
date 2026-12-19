extends "res://pruebas/entorno_lobo/entorno_lobo.gd"
## El pueblo de Navidad: es el mapa de pruebas (cámara, HUD, selector y teclas, en entorno_lobo.gd) y a la vez el de juego.
## Se aparece en la entrada del sur. Casas con puertas, camas y objetos al azar (Reparto); obstáculos en "Obstaculos".
## La escena la escribe lobo-characters/mapa/pueblo/a_godot.py a partir de plano.py: si se cambia a mano, no volver a generarla.

@onready var reparto: Reparto = $Reparto

## Los obstáculos pensados por altura: solo se pasan saltando por encima (el elfo, con la voltereta), así que no se pueden
## agarrar (grupo "sin_agarre", ver Bordillos). Con el agarre, a una muralla de 1,75 m (y hasta a la de 3,08) se sube cualquiera:
## agarrándose se llega hasta 3,1 m (la bruja, 2,8) y el elfo, que salta más, solo a 3,7. Subir más la muralla no separa al
## elfo de los demás (el lobo llega a 3,5), por eso no se agarran: cuentan los saltos, como antes (prueba_alturas.tscn).
## Los regalos fijos (de 0,8, 1,2 y 1,75 m), los tejados y los aleros, sí: cualquiera se sube a sus cantos.
const SIN_AGARRE := [&"MuroNieve", &"MuroGatera", &"MuroAlto", &"ArcoBarricada", &"ArcoReja"]
## El agujero de la gatera se ve de 0,76 m de ancho y 1,52 de alto, y por él cabrían el elfo (cápsula de 0,48 m) y Cupido
## (0,54): unas jambas invisibles lo dejan en GATERA_HUECO para chocar, y solo pasa el elfo, sin que rocen lo que se ve.
const GATERA_HUECO := 0.52
const GATERA := Vector2(0.76, 1.52)


func _ready() -> void:
	for sitio in [&"Obstaculos", &"Adornos"]:       # por el nombre, sin el número: así vale también si se vuelve a generar el pueblo
		for n in get_node(String(sitio)).get_children():
			if StringName(String(n.name).rstrip("0123456789")) in SIN_AGARRE:
				for c in n.find_children("*", "CollisionObject3D", true, false):
					c.add_to_group(&"sin_agarre")
			if String(n.name).begins_with("MuroGatera"):
				_estrechar_gatera(n as Node3D)
	Ambiente.poner(self, get_node_or_null(^"CicloDia") as CicloDia)     # el viento de día y de noche
	super()


func _estrechar_gatera(muro: Node3D) -> void:
	var jambas := StaticBody3D.new()
	jambas.name = "Jambas"
	jambas.add_to_group(&"sin_agarre")
	var ancho := (GATERA.x - GATERA_HUECO) / 2.0 + 0.02       # un poco dentro de la nieve, para que no quede rendija
	for s in [-1.0, 1.0]:
		var forma := CollisionShape3D.new()
		var caja := BoxShape3D.new()
		caja.size = Vector3(ancho, GATERA.y, 0.72)
		forma.shape = caja
		forma.position = Vector3(s * (GATERA_HUECO + ancho) / 2.0, GATERA.y / 2.0, 0.0)
		jambas.add_child(forma)
	muro.add_child(jambas)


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
