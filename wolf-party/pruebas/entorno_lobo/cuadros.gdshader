// Cuadros de 1 m en coordenadas de mundo (como el suelo de los GIF del pipeline: la pezuña apoyada debe quedarse
// en su cuadro) y una línea cada 5 m. Vale para cualquier cara: suelo, paredes, rampas.
shader_type spatial;

uniform vec3 color_claro : source_color = vec3(0.56, 0.58, 0.52);
uniform vec3 color_oscuro : source_color = vec3(0.47, 0.49, 0.44);
uniform vec3 color_linea : source_color = vec3(0.30, 0.32, 0.29);
uniform float tamano_cuadro = 1.0;
uniform float cada_linea = 5.0;
uniform float grosor_linea = 0.025;
uniform float rugosidad = 0.92;

varying vec3 p_mundo;
varying vec3 n_mundo;

void vertex() {
	p_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(n_mundo);
	vec3 p = p_mundo - n * 0.01; // un poco dentro de la cara: sin parpadeo en caras que caen justo en un borde
	vec3 c = floor(p / tamano_cuadro);
	vec3 col = mix(color_claro, color_oscuro, mod(c.x + c.y + c.z, 2.0));
	vec3 g = abs(fract(p / cada_linea + 0.5) - 0.5) * cada_linea; // distancia a la línea más cercana, por eje
	vec3 a = abs(n);
	float d = a.y > 0.5 ? min(g.x, g.z) : (a.x > 0.5 ? min(g.y, g.z) : min(g.x, g.y));
	float l = 1.0 - smoothstep(grosor_linea, grosor_linea + fwidth(d) * 1.5, d);
	ALBEDO = mix(col, color_linea, l);
	ROUGHNESS = rugosidad;
}
