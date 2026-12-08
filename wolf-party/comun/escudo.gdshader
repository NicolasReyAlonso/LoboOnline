// El escudo que rodea a un personaje: borde dorado, estrellas de ocho puntas, y un fogonazo donde le pegan.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.66, 0.16, 1.0);
uniform vec4 color_fondo : source_color = vec4(0.42, 0.16, 0.62, 1.0);
uniform float alto = 1.0;                 // medio alto de la cápsula (m)
uniform float radio = 0.6;
uniform float aparece = 1.0;              // 0 a 1: sube desde los pies
uniform float queda = 1.0;                // 0 a 1: cuanto menos, más fino
uniform float golpe = 0.0;                // 1 recién dado, baja a 0
uniform vec3 golpe_dir = vec3(0.0, 0.0, 1.0);
uniform float roto = 0.0;                 // 0 a 1: se abre en estrellas y se va

varying vec3 punto;

void vertex() {
	punto = VERTEX;
	VERTEX += NORMAL * (roto * 0.35 + golpe * 0.05 * max(dot(NORMAL, golpe_dir), 0.0));
}

float estrella(vec2 q) {
	vec2 a = abs(q);
	vec2 b = abs(vec2(q.x + q.y, q.x - q.y)) * 0.7071;
	return min(max(a.x, a.y), max(b.x, b.y));
}

void fragment() {
	float borde = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float vueltas = round(6.2832 * radio / 0.34);
	vec2 q = vec2((atan(punto.x, punto.z) / 6.2832 + TIME * 0.012) * vueltas, punto.y / 0.34 + 0.5);
	float e = estrella(fract(q) - 0.5);
	float ancho = 0.02 + fwidth(e);
	float linea = smoothstep(ancho, 0.0, abs(e - 0.33)) + 0.5 * smoothstep(ancho, 0.0, abs(e - 0.20));
	linea *= smoothstep(1.0, 0.72, abs(punto.y) / alto);
	float onda = 0.55 + 0.45 * sin(punto.y * 5.0 - TIME * 2.2);
	float sitio = pow(max(dot(normalize(punto * vec3(1.0, 0.45, 1.0)), golpe_dir), 0.0), 5.0) * golpe;
	float frente = mix(-alto - 0.1, alto + 0.1, aparece);
	float sube = smoothstep(frente + 0.02, frente - 0.06, punto.y);
	float filo = smoothstep(0.10, 0.0, abs(punto.y - frente)) * step(aparece, 0.999);
	float a = borde * mix(0.40, 0.80, queda) + linea * (0.16 + 0.22 * onda) * mix(0.5, 1.0, queda) + 0.05 + sitio * (0.5 + linea);
	a = (a * sube + filo * 0.9) * (1.0 - smoothstep(0.1, 1.0, roto + e * roto));
	ALBEDO = mix(color_fondo.rgb, color.rgb, clamp(borde * 1.4 + linea + sitio + filo, 0.0, 1.0)) * (1.15 + sitio * 1.5 + filo);
	ALPHA = clamp(a, 0.0, 0.95);
}
