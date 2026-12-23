class_name Mapas
## Los mapas de Wolf Party: se eligen para probar en el menú principal y, jugando, en el de elegir personaje (Esc / Start), y
## para una partida en red, en la sala de espera (el anfitrión). Un mapa nuevo: una entrada más en LISTA; los menús, la
## pantalla de carga y lo que se dice en la partida salen de aquí. Para jugarlo en red puede traer además sus entradas
## (entradas(), ver PartidaRed) y dónde van la estrella y los adornos (sitio_estrella() y arbol_adornos(), ver Objetivos).

const LISTA: Array[Dictionary] = [
	{"id": "pueblo", "nombre": "El pueblo", "escena": "res://mapas/pueblo/pueblo.tscn", "cargando": "Cargando el pueblo",
		"descripcion": "El pueblo de Navidad: casas, tejados y muralla, con día y noche.",
		"vuelta": "Has vuelto al pueblo.", "del_arbol": "de la plaza", "por_donde": "por las casas",
		"mirador": "en el mirador de la torre del reloj"},
	{"id": "mansion", "nombre": "La mansión", "escena": "res://mapas/mansion/mansion.tscn", "cargando": "Cargando la mansión",
		"descripcion": "21 salas en cinco pisos alrededor del árbol gigante.",
		"vuelta": "Has vuelto a la mansión.", "del_arbol": "del atrio", "por_donde": "por las salas",
		"mirador": "en el observatorio del ático"},
]


## La entrada de LISTA del mapa "id"; si no hay ninguno que se llame así, la del primero (el pueblo).
static func de(id: String) -> Dictionary:
	for m in LISTA:
		if m.id == id:
			return m
	return LISTA[0]


## Lo que se lee mientras se carga esa escena.
static func cargando(escena: String) -> String:
	for m in LISTA:
		if m.escena == escena:
			return m.cargando
	return "Cargando"


## Pasa a ese mapa con la pantalla de carga delante. La escena de la que se viene se quita ya: así no están los dos mapas
## a la vez en memoria (en un móvil no caben) ni le llegan las teclas mientras se carga.
static func ir_a(arbol: SceneTree, escena: String) -> void:
	Engine.time_scale = 1.0
	PantallaCarga.ir_a(arbol, escena)
	arbol.unload_current_scene.call_deferred()
