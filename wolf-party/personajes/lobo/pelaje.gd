class_name LoboPelaje
## Pelajes del Lobo: la misma malla, esqueleto y animaciones (lobo_v41.glb) con otros colores. "normal" es el modelo tal
## cual; "albino" (repo Lobo: export/lobo_v41_albino, pipeline/textura_paleta.py) cambia la textura de color del cuerpo
## (pelo blanco crema, piel rosada) y el color plano de los mechones, el iris y la pupila (rojos), las pezuñas y las
## garras. Las normales, el calzoncillo, las astas y los dientes son los de siempre.
##
## El Lobo albino es su propio personaje (personajes/lobo_albino: la escena del Lobo con Lobo.pelaje = albino y las mismas
## nueve prendas). Lo aplica LoboSkins.poner, que es quien decide también qué superficies del cuerpo se ocultan.

const PELAJES: Array[StringName] = [&"normal", &"albino"]

## Textura de color del cuerpo de cada pelaje (la normal es la del .glb).
const TEXTURA := {&"albino": "res://personajes/lobo/modelo/lobo_v41_albino_cuerpo_color.png"}

## Color plano (sRGB, albedo_color) de las piezas sueltas, por nombre de malla: export/lobo_v41_albino/paleta.json.
const COLORES := {&"albino": {
	"Lobo_Pelo": Color(0.8323, 0.7977, 0.7220),
	"Lobo_PeloClaro": Color(0.9357, 0.9163, 0.8703),
	"Lobo_Iris": Color(0.7977, 0.1284, 0.1897),
	"Lobo_Pupilas": Color(0.3959, 0.0000, 0.0861),
	"Lobo_Pezunas": Color(0.7484, 0.6800, 0.6343),
	"Lobo_Garras": Color(0.7674, 0.7014, 0.6500),
}}

static var _cache := {}   # [material original, pelaje] -> material con los colores del pelaje


## El material de "original" con los colores de "pelaje" (null con el normal: se queda el del .glb).
static func material_cuerpo(original: Material, pelaje: StringName) -> Material:
	if not TEXTURA.has(pelaje) or original == null:
		return null
	var clave := [original, pelaje]
	if not _cache.has(clave):
		_cache[clave] = _con(original, load(TEXTURA[pelaje]), null)
	return _cache[clave]


## Pinta las piezas sueltas (mechones, ojos, pezuñas, garras) con el pelaje. El cuerpo lo pinta LoboSkins.poner.
static func poner_piezas(modelo: Node, pelaje: StringName) -> void:
	var colores: Dictionary = COLORES.get(pelaje, {})
	for nombre in COLORES[&"albino"]:
		var m := modelo.find_child(nombre, true, false) as MeshInstance3D
		if m == null:
			continue
		for i in m.mesh.get_surface_count():
			var original := m.mesh.surface_get_material(i)
			if original == null or not colores.has(nombre):
				m.set_surface_override_material(i, null)
				continue
			var clave := [original, pelaje]
			if not _cache.has(clave):
				_cache[clave] = _con(original, null, colores[nombre])
			m.set_surface_override_material(i, _cache[clave])


## Copia de un material con otra textura de color o con otro color plano. Vale para el del .glb (StandardMaterial3D) y
## para el toon (Toon.vestir: ShaderMaterial con "color" / "color_tex", y el contorno en next_pass con los mismos).
static func _con(original: Material, textura: Texture2D, color: Variant) -> Material:
	var m := original.duplicate() as Material
	if m is BaseMaterial3D:
		if textura:
			(m as BaseMaterial3D).albedo_texture = textura
		if color != null:
			(m as BaseMaterial3D).albedo_color = color
	elif m is ShaderMaterial:
		if textura:
			(m as ShaderMaterial).set_shader_parameter(&"color_tex", textura)
		if color != null:
			(m as ShaderMaterial).set_shader_parameter(&"color", color)
	if original.next_pass:
		m.next_pass = _con(original.next_pass, textura, color)
	return m
