shader_type spatial;
// Los cristales de las ventanas y las cúpulas. Desde dentro, lo que haya fuera a esa hora y escarcha en los bordes; desde fuera, la luz de la casa.
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D escarcha : source_color, filter_linear_mipmap, repeat_enable;
global uniform vec4 mansion_cristal;                       // el cielo que se ve detrás (ciclo_mansion.gd)
uniform vec4 casa : source_color = vec4(1.0, 0.66, 0.30, 0.80);
uniform vec4 hielo : source_color = vec4(0.62, 0.78, 1.0, 0.85);

void fragment() {
	vec4 t = texture(escarcha, UV);
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	ALBEDO = mix(mansion_cristal.rgb, hielo.rgb * t.rgb, t.a) + vec3(0.10, 0.14, 0.20) * f;
	ALPHA = mix(mansion_cristal.a, hielo.a, t.a);
	if (!FRONT_FACING) {
		ALBEDO = casa.rgb * mix(1.5, 0.75, t.a);
		ALPHA = casa.a;
	}
}
