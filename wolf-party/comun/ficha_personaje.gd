class_name FichaPersonaje
extends Resource
## Lo que el juego necesita saber de un personaje. Para añadir uno: carpeta nueva en res://personajes/<nombre>/ con su
## escena (raíz con un script que extienda Personaje) y un "ficha.tres" de este tipo. El selector lo encuentra solo.

const CARPETA := "res://personajes"

@export var nombre := ""
@export_multiline var descripcion := ""
@export var escena: PackedScene
@export var orden := 0                          ## posición en el selector
@export var habilidades: Array[StringName] = [] ## lo que puede hacer además de lo común (p. ej. &"escoba")
@export_multiline var controles := ""           ## ayuda en pantalla de lo propio del personaje

@export_group("Cámara")
@export var camara_altura := 1.75               ## punto que mira, sobre los pies (m)
@export var camara_distancia := 5.5


static func todas() -> Array[FichaPersonaje]:
	var fichas: Array[FichaPersonaje] = []
	for d in ResourceLoader.list_directory(CARPETA):
		var ruta := CARPETA.path_join(d).path_join("ficha.tres")
		if d.ends_with("/") and ResourceLoader.exists(ruta):
			fichas.append(load(ruta) as FichaPersonaje)
	fichas.sort_custom(func(a: FichaPersonaje, b: FichaPersonaje) -> bool: return a.orden < b.orden)
	return fichas
