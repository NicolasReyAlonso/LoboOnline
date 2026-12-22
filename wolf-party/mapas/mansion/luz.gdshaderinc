// La luz de la mansión, horneada: una capa de 1024 px por zona (la dice el alfa del color del vértice: capa / 255; 255, sin mapa; 254, fuera).
// RGB es la de las lámparas y A la que entra del cielo por las ventanas. Va guardada la raíz de luz / TOPE_LUZ (ver
// lobo-characters/mapa/mansion/hornear.py). El color del vértice va también en raíz, y llega hasta 2.
const float TOPE_LUZ = 4.0;

uniform sampler2DArray luz : filter_linear, repeat_disable;
uniform vec3 cielo = vec3(0.36, 0.46, 0.70);               // lo que tiñe y pesa la luz de fuera: de noche, azul y poca

varying flat float capa;
varying vec3 color;
varying vec3 normal_mundo;

vec3 luz_en(vec2 uv, vec3 n) {
	if (capa > 253.5 && capa < 254.5) {                     // lo de fuera: la noche con nieve
		return mix(vec3(0.10, 0.14, 0.27), vec3(0.40, 0.55, 0.92), n.y * 0.5 + 0.5);
	}
	if (capa > 31.5) {                                      // sin mapa: cálida desde arriba, y algo de rebote por debajo
		return mix(vec3(0.42, 0.30, 0.22), vec3(1.05, 0.86, 0.66), n.y * 0.5 + 0.5);
	}
	vec4 t = textureLod(luz, vec3(uv, capa), 0.0);
	t *= t * TOPE_LUZ;
	return t.rgb + t.a * cielo;
}
