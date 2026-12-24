// Lo que comparten arte.gdshader y arte_doble.gdshader.
#include "luz.gdshaderinc"

uniform sampler2D dibujo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relieve : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float fuerza : hint_range(0.0, 3.0) = 1.0;         // del relieve
uniform float brillo : hint_range(0.0, 1.0) = 0.0;         // lo encerado que está: refleja la luz mirado de lado
uniform vec3 tinte = vec3(1.0);                           // lineal: puede pasar de 1

void vertex() {
	capa = floor(COLOR.a * 255.0 + 0.5);
	color = COLOR.rgb * COLOR.rgb * 2.0;
	normal_mundo = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 t = texture(relieve, UV).xyz * 2.0 - 1.0;
	vec3 sale = sin_nan((TANGENT * t.x + BINORMAL * t.y) * fuerza, 8.0, vec3(0.0));                 // lo que el relieve tuerce la normal
	vec3 desde = (VIEW_MATRIX * vec4(0.42, 0.80, 0.42, 0.0)).xyz;
	vec3 l = luz_en(UV2, sin_nan(normal_mundo, 2.0, vec3(0.0, 1.0, 0.0)));
	vec3 a = texture(dibujo, UV).rgb * color * tinte;
	float f = pow(1.0 - clamp(dot(normalize(NORMAL + sale), VIEW), 0.0, 1.0), 4.0) * brillo;
	ALBEDO = sin_nan(l * (a * max(1.0 + dot(sale, desde), 0.2) + vec3(0.55, 0.50, 0.44) * f), 60.0, vec3(0.0));
}
