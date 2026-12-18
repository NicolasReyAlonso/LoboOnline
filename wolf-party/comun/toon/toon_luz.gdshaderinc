// La luz toon de los personajes: bandas de sombra, luz y luz alta, y lo propio de cada material (brillo, anillo del pelo,
// contraluz del terciopelo, reflejo pintado del metal). Los valores son los de un EstiloToon (estilo_toon.gd).
// Quien lo incluya pone TOON(color, rugosidad, metal, oclusion) en fragment().

// El destello rojo al perder vida (Personaje._destello_golpe): una variable por modelo, no por material, que los materiales se
// reparten entre todos los que los comparten. 0 = nada, 1 = todo rojo.
instance uniform float golpe : hint_range(0.0, 1.0) = 0.0;

group_uniforms luz;
uniform float corte : hint_range(-1.0, 1.0) = 0.05;                // dónde empieza la sombra (0: justo de perfil a la luz)
uniform float suave : hint_range(0.001, 0.5) = 0.03;               // lo difuminado del paso de luz a sombra
uniform float corte_alto : hint_range(0.0, 1.0) = 0.72;            // dónde empieza la banda más clara
uniform float alto : hint_range(0.0, 1.0) = 0.12;                  // cuánto más clara es
uniform vec3 sombra : source_color = vec3(0.35, 0.36, 0.45);       // tono que la luz deja en la sombra
uniform vec3 linea : source_color = vec3(0.0);                     // tono de la raya entre luz y sombra (la piel, rojiza)
uniform float ambiente : hint_range(0.0, 1.5) = 0.62;              // cuánto le afecta la luz ambiente
uniform float pliegues : hint_range(0.0, 1.5) = 0.6;               // cuánto se van a la sombra los huecos (oclusión)
uniform float relieve : hint_range(0.0, 2.0) = 0.5;                // fuerza del mapa de normales
uniform float saturacion : hint_range(0.0, 2.0) = 1.1;
group_uniforms brillo;
uniform float brillo : hint_range(0.0, 2.0) = 0.0;                 // fuerza del brillo
uniform float brillo_ancho : hint_range(0.0, 1.0) = 0.3;
uniform float brillo_suave : hint_range(0.001, 0.2) = 0.01;
uniform float brillo_tinte : hint_range(0.0, 1.0) = 0.4;           // 0: del color de la luz; 1: del color del material
uniform float anillo : hint_range(0.0, 2.0) = 0.0;                 // el brillo en banda del pelo
uniform float anillo_ancho : hint_range(0.0, 0.5) = 0.06;
group_uniforms contraluz;
uniform float filo : hint_range(0.0, 2.0) = 0.15;                  // claridad en los bordes por donde da la luz
uniform float filo_ancho : hint_range(0.0, 1.0) = 0.3;
uniform float filo_suave : hint_range(0.001, 0.5) = 0.05;
uniform float centro_oscuro : hint_range(0.0, 1.0) = 0.0;          // el terciopelo, de frente, es más oscuro
uniform float reflejo : hint_range(0.0, 1.0) = 1.0;                // reflejo pintado, solo en lo metálico
group_uniforms;

varying vec3 t_color;
varying vec3 t_datos;                                              // rugosidad, metal, oclusión
varying vec3 t_arriba;                                             // el "arriba" del mundo, en la vista

vec3 toon_satura(vec3 c, float s) {
	return max(mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, s), 0.0);
}

// La luz del mundo, comprimida: con un sol flojo (el pueblo) las bandas se tienen que ver igual que con uno fuerte.
vec3 toon_sol(vec3 l) {
	return l * 1.9 / (1.0 + 0.68 * max(l.r, max(l.g, l.b)));
}

// Devuelve el color que va a ALBEDO. "n" es la normal lisa (sin mapa): así las bandas del reflejo salen limpias.
vec3 toon(vec3 c, vec3 n, vec3 v, float met, mat4 vista_inversa) {
	c = toon_satura(c, saturacion);
	c += vec3(0.011, 0.011, 0.016) * (1.0 - smoothstep(0.0, 0.08, max(c.r, max(c.g, c.b))));      // el negro, un pelo gris: si no, pierde la forma
	float f = 1.0 - clamp(dot(n, v), 0.0, 1.0);
	c *= 1.0 - centro_oscuro * (1.0 - smoothstep(0.2, 0.6, f)) * (1.0 - met);
	float y = (vista_inversa * vec4(reflect(-v, n), 0.0)).y;
	float r = mix(0.42, 1.35, smoothstep(-0.10, -0.02, y));        // suelo oscuro, horizonte claro...
	r = mix(r, 0.82, smoothstep(0.34, 0.42, y));                   // ...y cielo
	return c * mix(1.0, r, met * reflejo);
}

// La luz ambiente, también en dos tonos, como si viniera de arriba y de un lado de la cámara: sin sol (al ocaso, dentro de
// una casa) se quedarían planos.
float toon_relleno(vec3 n, vec3 arriba, float ocl) {
	float d = dot(n, normalize(arriba * 0.65 + vec3(-0.5, 0.0, 0.6))) - (1.0 - ocl) * pliegues;
	return mix(0.68, 1.45, smoothstep(0.12 - suave * 1.5, 0.12 + suave * 1.5, d));
}

// (las varyings solo se pueden escribir dentro de fragment(); la respuesta a la luz es toda de aquí: el motor solo pone la luz
// ambiente, que se regula con AO, y una pizca de luz propia para que de noche, a contraluz, no se queden en negro)
#define TOON(c, rug, met, ocl) 	t_datos = vec3(rug, met, ocl); 	t_arriba = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz; 	t_color = toon(c, NORMAL, VIEW, t_datos.y, INV_VIEW_MATRIX); 	ALBEDO = mix(t_color, t_color * vec3(0.6, 0.25, 0.25), golpe); 	ROUGHNESS = 1.0; 	SPECULAR = 0.0; 	AO = ambiente * mix(1.0, t_datos.z, 0.5) * toon_relleno(NORMAL, t_arriba, t_datos.z); 	EMISSION = t_color * 0.045 + vec3(0.6, 0.03, 0.02) * golpe;

void light() {
	float met = t_datos.y;
	float tapa = LIGHT_IS_DIRECTIONAL ? smoothstep(0.2, 0.8, ATTENUATION) : 1.0;
	float caida = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;
	vec3 l = (LIGHT_IS_DIRECTIONAL ? toon_sol(LIGHT_COLOR / PI) : LIGHT_COLOR / PI) * caida;
	float nl = dot(NORMAL, LIGHT) - (1.0 - t_datos.z) * pliegues;
	float paso = smoothstep(corte - suave, corte + suave, nl);
	float luz = paso * tapa;
	float arriba = smoothstep(corte_alto - suave, corte_alto + suave, nl) * tapa;
	DIFFUSE_LIGHT += l * (luz * (0.86 + alto * arriba) + sombra * sombra * 0.5 * (1.0 - luz) + linea * 4.0 * paso * (1.0 - paso) * tapa);

	// brillo de un solo tono, con el borde recortado; más pequeño cuanto más pulido
	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(NORMAL, h), 0.0);
	float pulido = 1.0 - t_datos.x;
	float ancho = mix(brillo_ancho, 0.42, met) * mix(0.35, 0.10, pulido);
	float b = smoothstep(1.0 - ancho - brillo_suave, 1.0 - ancho + brillo_suave, nh) * mix(brillo * smoothstep(0.05, 0.75, pulido), 0.9, met);
	b += smoothstep(1.0 - ancho * 3.2 - brillo_suave, 1.0 - ancho * 3.2 + brillo_suave, nh) * 0.30 * met;
	vec3 tono = mix(vec3(1.0), t_color * 1.6 + 0.08, max(brillo_tinte, met * 0.75));

	// el anillo del pelo: los mechones caen, así que brillan donde su caída es perpendicular al rayo
	vec3 caen = normalize(t_arriba - NORMAL * dot(t_arriba, NORMAL) + 1e-4);
	float th = dot(caen, h) + 0.12;
	float a = smoothstep(1.0 - anillo_ancho, 1.0 - anillo_ancho * 0.6, sqrt(max(1.0 - th * th, 0.0))) * smoothstep(0.0, 0.35, nl) * anillo;

	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float c = smoothstep(1.0 - filo_ancho - filo_suave, 1.0 - filo_ancho + filo_suave, f) * filo * (1.0 - met);
	SPECULAR_LIGHT += l * luz * (tono * b + (t_color * 1.5 + 0.03) * (a + c));
}
