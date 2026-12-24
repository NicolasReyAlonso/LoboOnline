// La luz de la mansión, horneada: una capa de 1024 px por zona (la dice el alfa del color del vértice: capa / 255; 255, sin mapa; 254, fuera).
// RGB es la de las lámparas y A la que entra del cielo por las ventanas. Va guardada la raíz de luz / TOPE_LUZ (ver
// lobo-characters/mapa/mansion/hornear.py). El color del vértice va también en raíz, y llega hasta 2.
const float TOPE_LUZ = 4.0;

uniform sampler2DArray luz : filter_linear, repeat_disable;
// lo que cambia con la hora (ciclo_mansion.gd; los valores de partida, en project.godot): son globales, iguales para todos los materiales
global uniform vec3 mansion_cielo;                        // lo que tiñe y pesa la luz que entra por las ventanas
global uniform float mansion_lamparas;                    // y lo que pesan las lámparas
global uniform vec3 mansion_fuera_abajo;                  // lo de fuera: lo que mira al suelo...
global uniform vec3 mansion_fuera_arriba;                 // ...y lo que mira al cielo

varying flat float capa;
varying vec3 color;
varying vec3 normal_mundo;

// En triángulos diminutos la normal o la tangente pueden salir sin valor (NaN), y con el resplandor un solo píxel así es una mancha
// blanca enorme. Las comparaciones van negadas a propósito: con un NaN dan siempre falso.
vec3 sin_nan(vec3 v, float tope, vec3 si_no) {
	return !(dot(v, v) <= tope * tope) ? si_no : v;
}

vec3 luz_en(vec2 uv, vec3 n) {
	if (capa > 253.5 && capa < 254.5) {                     // lo de fuera
		return mix(mansion_fuera_abajo, mansion_fuera_arriba, n.y * 0.5 + 0.5);
	}
	if (capa > 31.5) {                                      // sin mapa: cálida desde arriba, y algo de rebote por debajo
		return mix(vec3(0.42, 0.30, 0.22), vec3(1.05, 0.86, 0.66), n.y * 0.5 + 0.5) * mansion_lamparas + mansion_cielo * 0.12;
	}
	vec4 t = textureLod(luz, vec3(uv, capa), 0.0);
	t *= t * TOPE_LUZ;
	return t.rgb * mansion_lamparas + t.a * mansion_cielo;
}
