@tool
extends EditorScenePostImport
## Al importar un modelo del pueblo: cada superficie usa el material de res://mapas/pueblo/materiales/ que se llama como ella,
## y los choques quedan en un solo cuerpo. Los modelos salen de lobo-characters (mapa/pueblo).

const CARPETA := "res://mapas/pueblo/materiales/"


func _post_import(escena: Node) -> Object:
	for n: MeshInstance3D in escena.find_children("*", "MeshInstance3D", true, false):
		for i in n.mesh.get_surface_count():
			var m := n.mesh.surface_get_material(i)
			var ruta := CARPETA + (m.resource_name if m else "") + ".tres"
			if ResourceLoader.exists(ruta):
				n.mesh.surface_set_material(i, load(ruta))
			else:
				push_warning("%s: no hay material «%s»" % [get_source_file(), m.resource_name if m else "?"])
	if escena.find_child("Hielo", true, false):
		_terreno(escena)
		return escena
	var cuerpos := escena.find_children("*", "StaticBody3D", true, false)
	if cuerpos.size() > 1:
		var uno := StaticBody3D.new()
		uno.name = "Choques"
		escena.add_child(uno)
		uno.owner = escena
		for c: StaticBody3D in cuerpos:
			for f: CollisionShape3D in c.find_children("*", "CollisionShape3D", true, false):
				var t := c.transform * f.transform
				f.owner = null
				f.reparent(uno, false)
				f.transform = t
				f.owner = escena
			c.get_parent().remove_child(c)
			c.free()
	return escena


# el suelo: choca con su propia malla; el hielo va aparte, en el grupo "hielo" (resbala). Capa visual 2: ver terreno.gdshader
func _terreno(escena: Node) -> void:
	var suelo := StaticBody3D.new()
	suelo.name = "Suelo"
	var hielo := StaticBody3D.new()
	hielo.name = "SueloHielo"
	hielo.add_to_group(&"hielo", true)
	for c: StaticBody3D in [suelo, hielo]:
		escena.add_child(c)
		c.owner = escena
	for n: MeshInstance3D in escena.find_children("*", "MeshInstance3D", true, false):
		n.layers = 2
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var f := CollisionShape3D.new()
		f.name = "Forma" + n.name
		f.shape = n.mesh.create_trimesh_shape()
		f.transform = n.transform
		var c := hielo if n.name.begins_with("Hielo") else suelo
		c.add_child(f)
		f.owner = escena
