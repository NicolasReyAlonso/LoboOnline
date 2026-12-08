@tool
extends Node3D
## El bosque que rodea el pueblo y el límite del mapa. Los pinos van en "pinos" (variante, x, z, giro en grados, escala, altura
## del suelo), que escribe lobo-characters/mapa/pueblo/a_godot.py, y se pintan por sectores con MultiMesh. Los que quedan dentro
## del límite tienen el tronco sólido. El límite es un muro invisible.

@export var modelos: Array[PackedScene]
@export var pinos: PackedFloat32Array
@export var limite := 63.0           ## m desde el árbol
@export var alto_limite := 90.0

const SECTORES := 16
const LEJOS := 74.0


func _ready() -> void:
	var grupos := {}
	var troncos := StaticBody3D.new()
	troncos.name = "Troncos"
	var formas := {}
	for i in range(0, pinos.size(), 6):
		var v := int(pinos[i])
		var sitio := Vector3(pinos[i + 1], pinos[i + 5], pinos[i + 2])
		var r := Vector2(sitio.x, sitio.z).length()
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(pinos[i + 3])).scaled(Vector3.ONE * pinos[i + 4]), sitio)
		var sector := int(fposmod(atan2(sitio.x, sitio.z), TAU) / TAU * SECTORES)
		var clave := Vector3i(v, sector, 1 if r > LEJOS else 0)
		if not grupos.has(clave):
			grupos[clave] = []
		grupos[clave].append(t)
		if r < limite + 1.0 and not Engine.is_editor_hint():
			if not formas.has(v):
				var c := CylinderShape3D.new()
				c.radius = 0.38
				c.height = 6.0
				formas[v] = c
			var f := CollisionShape3D.new()
			f.shape = formas[v]
			f.position = sitio + Vector3.UP * 2.8
			troncos.add_child(f)
	for clave: Vector3i in grupos:
		var lista: Array = grupos[clave]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _malla(modelos[clave.x])
		mm.instance_count = lista.size()
		for k in lista.size():
			mm.set_instance_transform(k, lista[k])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if clave.z == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	if Engine.is_editor_hint():
		troncos.free()
		return
	add_child(troncos)
	_muro()


func _malla(escena: PackedScene) -> Mesh:
	var n := escena.instantiate()
	var m := (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	n.free()
	return m


func _muro() -> void:
	var muro := StaticBody3D.new()
	muro.name = "Limite"
	var caja := BoxShape3D.new()
	var n := 40
	caja.size = Vector3(TAU * (limite + 1.0) / n + 0.6, alto_limite, 1.0)
	for k in n:
		var f := CollisionShape3D.new()
		f.shape = caja
		f.transform = Transform3D(Basis(Vector3.UP, TAU * k / n), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0.0, alto_limite / 2.0 - 2.0, limite + 0.5))
		muro.add_child(f)
	add_child(muro)
