shader_type spatial;
// Una mancha redonda y difusa que oscurece lo que tiene debajo.
render_mode unshaded, depth_draw_never;

uniform float fuerza = 0.6;

void fragment() {
	float d = 1.0 - smoothstep(0.1, 1.0, length(UV * 2.0 - 1.0));
	ALBEDO = vec3(0.03, 0.015, 0.01);
	ALPHA = d * fuerza;
}
