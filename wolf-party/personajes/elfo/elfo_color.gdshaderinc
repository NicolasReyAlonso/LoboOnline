// El color del elfo: las texturas no llevan color, llevan cuánto pesa cada zona en cada píxel. El color sale de "colores"
// (0 = base; 1 a 4 = zonas RGBA; 5 a 8 = zonas2 RGBA), así que cambiar de color es cambiar la lista. Ver pintura.gd.

uniform vec4 colores[9] : source_color;
uniform sampler2D zonas : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D zonas2 : hint_default_transparent, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;    // R oclusión, G rugosidad, B matiz (0,5 = neutro)
uniform bool con_zonas2 = false;

vec3 elfo_color(vec2 uv, float matiz) {
	vec4 z = texture(zonas, uv);
	vec3 c = colores[1].rgb * z.r + colores[2].rgb * z.g + colores[3].rgb * z.b + colores[4].rgb * z.a;
	float base = 1.0 - (z.r + z.g + z.b + z.a);
	if (con_zonas2) {
		vec4 y = texture(zonas2, uv);
		c += colores[5].rgb * y.r + colores[6].rgb * y.g + colores[7].rgb * y.b + colores[8].rgb * y.a;
		base -= y.r + y.g + y.b + y.a;
	}
	return (c + colores[0].rgb * max(base, 0.0)) * 2.0 * matiz;
}
