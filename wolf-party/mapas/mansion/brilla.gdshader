shader_type spatial;
// Bombillas, llamas y cera: su color, tal cual, multiplicado.
render_mode unshaded;

uniform vec3 fuerza = vec3(3.0, 2.2, 1.2);

void fragment() {
	ALBEDO = COLOR.rgb * COLOR.rgb * 2.0 * fuerza;
}
