class_name HombreLobo
extends Lobo
## El hombre lobo (modelo de lobo-characters/hombre_lobo). Se mueve, araña y ruge como el Lobo (mismos huesos
## y mismas animaciones, horneadas para su cuerpo); lo suyo es la cola, con inercia, y sus seis prendas.

## Sus prendas (lobo-characters/hombre_lobo/pipeline/prendas.py): id de la skin -> malla. Los nombres del menú, en ficha.tres.
const PRENDAS := {&"vaquero": "Lobo_Vaquero", &"bermudas": "Lobo_Bermudas", &"lenador": "Lobo_Lenador", &"boxer": "Lobo_Boxer",
	&"largo": "Lobo_Largo", &"termico": "Lobo_Termico"}

static var _tapada: ShaderMaterial

var fisica_cola: SpringBoneSimulator3D


## Enseña la prenda elegida y oculta la piel y el pelo que tapa: vienen en superficies aparte, M_Cuerpo_Cubierto_<prenda>...
## y M_Pelo_Cubierto_<prenda>.
func _poner_skin(s: StringName) -> void:
	var cual := s if PRENDAS.has(s) else &"vaquero"
	for k: StringName in PRENDAS:
		var m := modelo.find_child(PRENDAS[k], true, false) as MeshInstance3D
		if m:
			m.visible = k == cual
	if _tapada == null:
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;\n" \
			+ "void vertex() { POSITION = vec4(0.0, 0.0, -2.0, 1.0); }\nvoid fragment() { discard; }\n"
		_tapada = ShaderMaterial.new()
		_tapada.shader = sh
	for nombre: String in ["Lobo_Cuerpo", "Lobo_Pelo"]:
		var malla := modelo.find_child(nombre, true, false) as MeshInstance3D
		for i in malla.mesh.get_surface_count():
			var mat := malla.mesh.surface_get_material(i)
			var de := (mat.resource_name if mat else "").split("_Cubierto_")
			var oculta := de.size() == 2 and de[1].split("_").has(String(cual))
			malla.set_surface_override_material(i, _tapada if oculta else null)


## En vez de la física de las prendas del Lobo, la de la cola: un muelle sobre la animación, de Tail1 a Tail5.
func _montar_fisica() -> void:
	var esqueleto := modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	fisica_cola = SpringBoneSimulator3D.new()
	fisica_cola.name = "FisicaCola"
	esqueleto.add_child(fisica_cola)
	fisica_cola.setting_count = 1
	fisica_cola.set_root_bone_name(0, "Tail1")
	fisica_cola.set_end_bone_name(0, "Tail5")
	fisica_cola.set_stiffness(0, 2.2)
	fisica_cola.set_drag(0, 0.45)
	fisica_cola.set_gravity(0, 0.25)
