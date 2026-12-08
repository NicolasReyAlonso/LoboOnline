shader_type spatial;
render_mode cull_disabled;
// El elfo sin toon (Toon.activo = false). El de siempre es elfo_toon.gdshader.
#include "elfo_color.gdshaderinc"

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float rugosidad : hint_range(0.0, 2.0) = 1.0;             // multiplica la de la textura

void fragment() {
	vec3 o = texture(orm_tex, UV).rgb;
	ALBEDO = elfo_color(UV, o.b);
	AO = mix(1.0, o.r, 0.6);
	ROUGHNESS = clamp(o.g * rugosidad, 0.04, 1.0);
	METALLIC = metal;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
}
