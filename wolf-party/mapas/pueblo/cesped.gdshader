shader_type spatial;
// Matojos de hierba del césped (cesped.gd): tres planos cruzados con un dibujo (sprites/), que se mecen con el viento
// (un vaivén y rachas que recorren el pueblo) y se apartan al paso de los personajes ("pisadas"). Lejos se hunden en la
// nieve hasta desaparecer. La normal mira siempre arriba, para que el matojo tenga la luz del suelo por las dos caras.
render_mode cull_disabled, world_vertex_coords;

uniform sampler2D textura : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 recorte = vec4(0.0, 0.0, 1.0, 1.0);        // la parte del dibujo con hierba (x, y, ancho, alto en UV)
uniform vec3 tinte : source_color = vec3(1.0);
uniform sampler2D rachas : filter_linear, repeat_enable; // ruido que se mueve con el viento
uniform vec2 viento = vec2(0.8, 0.45);                  // dirección (sin normalizar: la longitud es la fuerza)
uniform float rapidez_rachas = 0.06;
uniform float vaiven_m = 0.09;                           // m que se mueve la punta con el viento (con una racha, el doble)
uniform float lejos_desde = 36.0;                        // m a la cámara a partir de los que empieza a hundirse
uniform float lejos_hasta = 50.0;                        // y en los que ya no se ve
uniform vec4 pisadas[8];                                 // personajes cerca: xyz en el mundo, w radio (0: nada)

varying float alto;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	alto = 1.0 - UV.y;
	float peso = alto * alto;
	float fase = INSTANCE_CUSTOM.x * 6.2832;
	float racha = texture(rachas, base.xz * 0.018 - viento * TIME * rapidez_rachas).r;
	float vaiven = sin(TIME * 1.6 + dot(base.xz, vec2(0.31, 0.23)) + fase) * 0.28
		+ sin(TIME * 3.4 + fase * 2.0) * 0.07;
	vec3 mueve = vec3(viento.x, 0.0, viento.y) * (racha * 1.1 - 0.15 + vaiven) * vaiven_m * peso;
	for (int i = 0; i < 8; i++) {
		vec4 p = pisadas[i];
		if (p.w <= 0.0 || abs(base.y - p.y) > 1.6) {
			continue;
		}
		vec2 d = base.xz - p.xz;
		float k = clamp(1.0 - length(d) / p.w, 0.0, 1.0);
		k = k * k * (3.0 - 2.0 * k);
		mueve.xz += normalize(d + vec2(0.0001, 0.0)) * k * 0.38 * peso;
		mueve.y -= k * 0.22 * peso;
	}
	mueve.y -= length(mueve.xz) * 0.25 * peso;           // al doblarse, baja un poco
	float d_camara = distance(CAMERA_POSITION_WORLD, base);
	float hundido = smoothstep(lejos_desde, lejos_hasta, d_camara);
	VERTEX += mueve;
	VERTEX.y -= hundido * (MODEL_MATRIX[1].y * 0.9 + 0.05);   // lo que mide de alto con su escala, y algo más
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec4 c = texture(textura, recorte.xy + UV * recorte.zw);
	ALBEDO = c.rgb * tinte * mix(0.62, 1.0, alto);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = 0.9;
	SPECULAR = 0.12;
	BACKLIGHT = vec3(0.18, 0.22, 0.12);
}
