class_name LoboSkins
## Skins del Lobo (lobo_v43): nueve prendas, todas pantalones que cubren. Muestra la elegida y oculta la piel que tapa: el cuerpo la trae en superficies
## aparte, M_Cuerpo_Cubierto (tapada por todas) y M_Cuerpo_Cubierto_<skin>[_<skin>...].
## Con "ninguna" no se oculta nada. El cuerpo que se ve lo pinta con el pelaje (LoboPelaje: el Lobo albino).

const SKINS := {&"noel": "Lobo_Noel", &"nieve": "Lobo_Nieve", &"galletas": "Lobo_Galletas",
	&"elfo": "Lobo_Elfo", &"peto": "Lobo_Peto", &"estrellas": "Lobo_Estrellas",
	&"luces": "Lobo_Luces", &"punto": "Lobo_Punto", &"regalo": "Lobo_Regalo"}
const PERNERAS: Array[StringName] = [&"nieve"]          ## las que llevan las patas anchas (FisicaPerneras)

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
