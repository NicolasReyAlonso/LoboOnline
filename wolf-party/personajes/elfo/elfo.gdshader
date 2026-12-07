shader_type spatial;
render_mode cull_disabled;
// Pintura del elfo: las texturas no llevan color, llevan cuánto pesa cada zona en cada píxel. El color sale de "colores"
// (0 = base; 1 a 4 = zonas RGBA; 5 a 8 = zonas2 RGBA), así que cambiar de color es cambiar la lista. Ver pintura.gd.

uniform vec4 colores[9] : source_color;
uniform sampler2D zonas : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D zonas2 : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relieve : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;    // R oclusión, G rugosidad, B matiz (0,5 = neutro)
uniform bool con_zonas2 = false;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float rugosidad : hint_range(0.0, 2.0) = 1.0;             // multiplica la de la textura
uniform float oclusion : hint_range(0.0, 1.0) = 0.6;
uniform float fuerza_relieve : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	vec4 z = texture(zonas, UV);
	vec3 c = colores[1].rgb * z.r + colores[2].rgb * z.g + colores[3].rgb * z.b + colores[4].rgb * z.a;
	float base = 1.0 - (z.r + z.g + z.b + z.a);
	if (con_zonas2) {
		vec4 y = texture(zonas2, UV);
		c += colores[5].rgb * y.r + colores[6].rgb * y.g + colores[7].rgb * y.b + colores[8].rgb * y.a;
		base -= y.r + y.g + y.b + y.a;
	}
	c += colores[0].rgb * max(base, 0.0);
	vec3 o = texture(orm, UV).rgb;
	ALBEDO = c * 2.0 * o.b;
	AO = mix(1.0, o.r, oclusion);
	ROUGHNESS = clamp(o.g * rugosidad, 0.04, 1.0);
	METALLIC = metal;
	NORMAL_MAP = texture(relieve, UV).rgb;
	NORMAL_MAP_DEPTH = fuerza_relieve;
}
