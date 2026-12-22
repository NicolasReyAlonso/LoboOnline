@tool
extends EditorScenePostImport
## Al importar un modelo de la mansión: cada superficie usa el material de res://mapas/mansion/materiales/ que se llama como
## ella, y no da sombra (la luz va horneada). Los modelos salen de lobo-characters (mapa/mansion/arte.py) y no traen choques:
## esos los pone mansion.tscn.

const CARPETA := "res://mapas/mansion/materiales/"


func _post_import(escena: Node) -> Object:
	for n: MeshInstance3D in escena.find_children("*", "MeshInstance3D", true, false):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in n.mesh.get_surface_count():
			var m := n.mesh.surface_get_material(i)
			var ruta := CARPETA + (m.resource_name if m else "") + ".tres"
			if ResourceLoader.exists(ruta):
				n.mesh.surface_set_material(i, load(ruta))
			else:
				push_warning("%s: no hay material «%s»" % [get_source_file(), m.resource_name if m else "?"])
	return escena
