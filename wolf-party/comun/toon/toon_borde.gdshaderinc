// El contorno: una segunda capa de la malla, un poco más gorda y vista por dentro. No es negro: lleva el color de la
// superficie, más claro por donde le da la luz y más oscuro por donde no. Lo muy claro (armiño, barba) no se puede aclarar:
// ahí se queda siempre algo más oscuro, para que se separe de la nieve.
// Quien lo incluya pone TOON_ENGORDA en vertex() y TOON_BORDE(color) en fragment().

group_uniforms borde;
uniform float borde : hint_range(0.0, 8.0) = 3.4;                  // ancho en píxeles, con la pantalla a 1080
uniform float borde_tope : hint_range(0.0, 0.05) = 0.01;          // m: de lejos no engorda más que esto
uniform float borde_oscuro : hint_range(0.0, 1.0) = 0.55;          // por la sombra, la superficie por esto
uniform float borde_claro : hint_range(0.0, 3.0) = 1.7;           // por la luz
group_uniforms;

varying vec3 b_color;

// Lo que engorda, en metros.
float toon_grosor(vec3 p, mat4 modelo_vista, mat4 proyeccion) {
	return min(borde * 2.0 * length((modelo_vista * vec4(p, 1.0)).xyz) / (abs(proyeccion[1][1]) * 1080.0), borde_tope);
}

// Un pelo hacia atrás en profundidad, para que no asome en las arrugas, en los labios ni entre piezas pegadas.
vec4 toon_atras(vec3 p, float grosor, mat4 modelo_vista, mat4 proyeccion) {
	vec4 v = modelo_vista * vec4(p, 1.0);
	v.xyz += normalize(v.xyz) * (0.002 + grosor * 1.3);
	return proyeccion * v;
}

#define TOON_ENGORDA 	float grosor = toon_grosor(VERTEX, MODELVIEW_MATRIX, PROJECTION_MATRIX); 	VERTEX += normalize(NORMAL) * grosor / length(MODEL_MATRIX[0].xyz); 	POSITION = toon_atras(VERTEX, grosor, MODELVIEW_MATRIX, PROJECTION_MATRIX);

// (LIGHT_VERTEX: se ilumina un poco por fuera de la malla; si no, ella misma le haría sombra)
#define TOON_BORDE(c) 	b_color = max(mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, 1.3), 0.0) + vec3(0.008, 0.008, 0.013); 	ALBEDO = b_color * borde_oscuro; 	ROUGHNESS = 1.0; 	SPECULAR = 0.0; 	AO = 0.62; 	EMISSION = b_color * 0.02; 	LIGHT_VERTEX = VERTEX + NORMAL * 0.02 + VIEW * 0.04;

void light() {
	float tapa = LIGHT_IS_DIRECTIONAL ? smoothstep(0.2, 0.8, ATTENUATION) : 1.0;
	vec3 l = LIGHT_COLOR / PI;
	if (LIGHT_IS_DIRECTIONAL) {
		l *= 1.9 / (1.0 + 0.68 * max(l.r, max(l.g, l.b)));
	} else {
		l *= ATTENUATION;
	}
	float luz = smoothstep(-0.05, 0.55, dot(NORMAL, LIGHT)) * tapa;
	float clara = smoothstep(0.35, 0.65, dot(b_color, vec3(0.2126, 0.7152, 0.0722)));
	DIFFUSE_LIGHT += l * mix(0.06, mix(borde_claro, 0.62, clara) / borde_oscuro, luz);
	SPECULAR_LIGHT += l * luz * (1.0 - clara) * (b_color * 0.3 + 0.05);
}
