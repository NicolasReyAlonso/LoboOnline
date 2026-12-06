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

@export_group("Skins")
## Las skins que tiene, en orden: id (el que entiende el personaje en _poner_skin) -> nombre que se ve en el menú. La
## primera es la de por defecto. Vacío o una sola: no sale la fila de skins en el selector.
@export var skins: Dictionary[StringName, String] = {}

@export_group("Cámara")
@export var camara_altura := 1.75               ## punto que mira, sobre los pies (m)
@export var camara_distancia := 5.5


## La skin "paso" posiciones más allá de "actual" (da la vuelta); la primera si "actual" no es de la lista.
func skin_vecina(actual: StringName, paso: int) -> StringName:
	if skins.is_empty():
		return &""
	var ids := skins.keys()
	var i := ids.find(actual)
	return ids[0] if i < 0 else ids[posmod(i + paso, ids.size())]


func skin_por_defecto() -> StringName:
	return skins.keys()[0] if not skins.is_empty() else &""


static func todas() -> Array[FichaPersonaje]:
	var fichas: Array[FichaPersonaje] = []
	for d in ResourceLoader.list_directory(CARPETA):
		var ruta := CARPETA.path_join(d).path_join("ficha.tres")
		if d.ends_with("/") and ResourceLoader.exists(ruta):
			fichas.append(load(ruta) as FichaPersonaje)
	fichas.sort_custom(func(a: FichaPersonaje, b: FichaPersonaje) -> bool: return a.orden < b.orden)
	return fichas
