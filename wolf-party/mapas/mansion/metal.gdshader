shader_type spatial;
// El oro, el latón y las bolas del árbol: el reflejo sale de una imagen (matcap) según hacia dónde mira cada punto, y pesa lo que la luz horneada.
render_mode unshaded;
#include "luz.gdshaderinc"

uniform sampler2D reflejo : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D relieve : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float fuerza : hint_range(0.0, 3.0) = 0.0;
uniform float pintado : hint_range(0.0, 1.0) = 0.0;        // 1: solo el brillo de la imagen, con el color del vértice

const float MINIMO = 0.55;

void vertex() {
	capa = floor(COLOR.a * 255.0 + 0.5);
	color = COLOR.rgb * COLOR.rgb * 2.0;
	normal_mundo = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 t = texture(relieve, UV).xyz * 2.0 - 1.0;
	vec3 n = sin_nan(NORMAL, 2.0, VIEW) + sin_nan((TANGENT * t.x + BINORMAL * t.y) * fuerza, 8.0, vec3(0.0));
	n = sin_nan(normalize(n), 2.0, VIEW);
	vec3 x = normalize(vec3(VIEW.z, 0.0, -VIEW.x));
	vec3 y = cross(VIEW, x);
	vec3 r = textureLod(reflejo, vec2(dot(x, n), -dot(y, n)) * 0.485 + 0.5, 0.0).rgb;
	r = max(r, textureLod(reflejo, vec2(0.5), 6.0).rgb * MINIMO);          // el borde de la imagen es casi negro: ninguna cornisa deja de verse dorada (el color medio de la imagen)
	float claro = dot(r, vec3(0.3, 0.6, 0.1));
	r = mix(r * color, color * claro * 1.6 + vec3(pow(claro, 4.0)) * 0.8, pintado);
	vec3 l = max(luz_en(UV2, sin_nan(normal_mundo, 2.0, vec3(0.0, 1.0, 0.0))), vec3(0.0));
	ALBEDO = sin_nan(r * (l * 0.75 + sqrt(l) * 0.45), 60.0, vec3(0.0));                              // el metal recoge luz de toda la sala: en lo oscuro no se apaga del todo
}
