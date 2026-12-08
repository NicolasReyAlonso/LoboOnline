shader_type spatial;
render_mode cull_disabled;
// El elfo: su color por zonas con la luz toon de todos los personajes.
#include "elfo_color.gdshaderinc"
#include "res://comun/toon/toon_luz.gdshaderinc"

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float rugosidad : hint_range(0.0, 2.0) = 1.0;             // multiplica la de la textura

void fragment() {
	vec3 o = texture(orm_tex, UV).rgb;
	TOON(elfo_color(UV, o.b), clamp(o.g * rugosidad, 0.0, 1.0), metal, o.r)
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = relieve;
}
