class_name Mapas
## Los mapas de Wolf Party que se pueden elegir para probar: en el menú principal y, jugando, en el de elegir personaje
## (Esc / Start). Un mapa nuevo: una entrada más en LISTA; los menús y la pantalla de carga salen de aquí.
## Las partidas en red no pasan por aquí: van siempre en Red.PARTIDA (el pueblo).

const LISTA: Array[Dictionary] = [
	{"nombre": "El pueblo", "escena": "res://mapas/pueblo/pueblo.tscn", "cargando": "Cargando el pueblo",
		"descripcion": "El pueblo de Navidad: casas, tejados y muralla, con día y noche."},
	{"nombre": "La mansión", "escena": "res://mapas/mansion/mansion.tscn", "cargando": "Cargando la mansión",
		"descripcion": "21 salas en cinco pisos alrededor del árbol gigante. En desarrollo: para recorrerla, aún sin partida."},
]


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
