extends Node3D
## La sombra redonda bajo cada personaje: la luz de la mansión va horneada y no les da la suya. Se pega al suelo que tienen
## debajo (también a lo que se mueve) y se va borrando según suben: sirve además para ver dónde se va a caer.

const HASTA := 6.0                   ## m bajo los pies a los que ya no se ve
const ANCHO := 1.25                  ## m de lado
const DESPEGUE := 0.025              ## m sobre el suelo

var _de := {}                        # personaje -> su MeshInstance3D
var _malla := QuadMesh.new()
var _material := ShaderMaterial.new()


func _ready() -> void:
	_malla.size = Vector2.ONE * ANCHO
	_malla.orientation = PlaneMesh.FACE_Y
	_material.shader = preload("res://mapas/mansion/sombra.gdshader")


func _process(_delta: float) -> void:
	for p in _de.keys():
		if not is_instance_valid(p) or not p.is_inside_tree():
			_de[p].queue_free()
			_de.erase(p)
	for p: Personaje in get_tree().get_nodes_in_group(&"personajes"):
		if not _de.has(p):
			var nueva := MeshInstance3D.new()
			nueva.mesh = _malla
			nueva.material_override = _material.duplicate()      # cada una se borra a su aire
			nueva.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(nueva)
			_de[p] = nueva
		_poner(p, _de[p])


func _poner(p: Personaje, sombra: MeshInstance3D) -> void:
	var pies := p.global_position
	var rayo := PhysicsRayQueryParameters3D.create(pies + Vector3.UP * 0.4, pies + Vector3.DOWN * HASTA, 1, [p.get_rid()])
	var suelo := get_world_3d().direct_space_state.intersect_ray(rayo)
	sombra.visible = p.is_visible_in_tree() and not suelo.is_empty() and suelo.normal.y > 0.3
	if not sombra.visible:
		return
	var n: Vector3 = suelo.normal
	var x := n.cross(Vector3.BACK).normalized()
	sombra.global_transform = Transform3D(Basis(x, n, x.cross(n)), suelo.position + n * DESPEGUE)
	var altura := maxf(pies.y - suelo.position.y, 0.0)
	(sombra.material_override as ShaderMaterial).set_shader_parameter(&"fuerza", 0.62 * (1.0 - altura / HASTA))
	sombra.scale = Vector3.ONE * (1.0 + altura * 0.12)
