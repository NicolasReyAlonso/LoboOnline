class_name LoboSkins
## Skins del Lobo (lobo_v40): nueve prendas. Muestra la elegida y oculta la piel que tapa: el cuerpo la trae en superficies
## aparte, M_Cuerpo_Cubierto (tapada por todas) y M_Cuerpo_Cubierto_<skin>[_<skin>...].
## Con "ninguna" no se oculta nada. El cuerpo que se ve lo pinta con el pelaje (LoboPelaje: el Lobo albino).

const SKINS := {&"calzon": "Lobo_Calzon", &"slip": "Lobo_Slip", &"jockstrap": "Lobo_Jockstrap",
	&"boxer": "Lobo_Boxer", &"ajustado": "Lobo_Ajustado", &"largo": "Lobo_Largo",
	&"bikini": "Lobo_Bikini", &"tanga": "Lobo_Tanga", &"hilo": "Lobo_Hilo"}
const PERNERAS: Array[StringName] = [&"boxer"]          ## las que llevan las patas anchas (FisicaPerneras)
## Cuánto más se mueven las nalgas (FisicaCarne.soltura) con las prendas que las dejan al aire; las demás, 1.
const SOLTURA := {&"jockstrap": 1.7, &"tanga": 1.7, &"hilo": 1.7}

static var _oculto: ShaderMaterial


static func poner(modelo: Node, skin: StringName, pelaje: StringName = &"normal") -> void:
	LoboPelaje.poner_piezas(modelo, pelaje)
	for k in SKINS:
		var m := modelo.find_child(SKINS[k], true, false) as MeshInstance3D
		if m:
			m.visible = k == skin
	var cuerpo := modelo.find_child("Lobo_Cuerpo", true, false) as MeshInstance3D
	if cuerpo == null:
		return
	if _oculto == null:
		var s := Shader.new()
		s.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;\n" \
			+ "void vertex() { POSITION = vec4(0.0, 0.0, -2.0, 1.0); }\nvoid fragment() { discard; }\n"
		_oculto = ShaderMaterial.new()
		_oculto.shader = s
	for i in cuerpo.mesh.get_surface_count():
		var mat := cuerpo.mesh.surface_get_material(i)
		var n := mat.resource_name if mat else ""
		var tapada := false
		if SKINS.has(skin) and n.begins_with("M_Cuerpo_Cubierto"):
			var partes := n.trim_prefix("M_Cuerpo_Cubierto").split("_", false)
			tapada = partes.is_empty() or partes.has(String(skin))
		cuerpo.set_surface_override_material(i, _oculto if tapada else LoboPelaje.material_cuerpo(mat, pelaje))
