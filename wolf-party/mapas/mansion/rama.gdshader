shader_type spatial;
// Las ramas del árbol y de las guirnaldas: planos recortados, a dos caras.
render_mode unshaded, cull_disabled;
#include "luz.gdshaderinc"

uniform sampler2D dibujo : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tinte = vec3(1.0);                           // lineal: puede pasar de 1

void vertex() {
	capa = floor(COLOR.a * 255.0 + 0.5);
	color = COLOR.rgb * COLOR.rgb * 2.0;
	normal_mundo = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec4 t = texture(dibujo, UV);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALBEDO = t.rgb * color * tinte * luz_en(UV2, capa < 254.5 ? vec3(0.0, 0.75, 0.0) : normal_mundo);      // las de fuera, con nieve: todas igual de claras
}
