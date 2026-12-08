shader_type spatial;
// El suelo del pueblo: nieve y adoquines según terreno.png, que se ve desde arriba y cubre "lado" metros centrados en el árbol
// (R camino, G luz de farolas y ventanas, B sombra de contacto, A nieve pisada). La luz cálida va pintada, así las farolas no
// tienen que alumbrar el suelo (está en la capa visual 2, que no está entre las suyas).

uniform sampler2D mapa : filter_linear_mipmap, repeat_disable;
uniform sampler2D adoquines : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D adoquines_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nieve_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float lado = 136.0;
uniform float losa = 3.2;              // m que mide una repetición de los adoquines
uniform vec3 nieve : source_color = vec3(0.90, 0.935, 1.0);
uniform vec3 pisada : source_color = vec3(0.80, 0.83, 0.90);
uniform vec3 luz : source_color = vec3(1.0, 0.70, 0.36);
uniform float fuerza = 2.3;

varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, -1.0);
}

void fragment() {
	vec4 m = texture(mapa, mundo.xz / lado + 0.5);
	vec4 a = texture(adoquines, mundo.xz / losa);
	float piedra = smoothstep(0.40, 0.60, m.r + (a.a - 0.5) * 0.55) * smoothstep(0.10, 0.34, a.a);
	vec3 losas = mix(vec3(dot(a.rgb, vec3(0.3, 0.6, 0.1))), a.rgb, 0.72) * vec3(1.30, 1.32, 1.22);
	vec3 color = mix(mix(nieve, pisada, m.a), losas, piedra) * mix(0.35, 1.0, m.b);
	ALBEDO = color;
	EMISSION = color * luz * m.g * fuerza;
	NORMAL_MAP = mix(texture(nieve_n, mundo.xz / 2.6).rgb, texture(adoquines_n, mundo.xz / losa).rgb, piedra);
	NORMAL_MAP_DEPTH = mix(0.7, 1.0, piedra);
	ROUGHNESS = mix(0.8, 0.72, piedra);
	SPECULAR = 0.35;
}
