// El color de una superficie normal y corriente (la de los .glb): lo que traía su StandardMaterial3D. Toon.vestir() rellena
// estos valores. El sombreado y el contorno usan el mismo.

group_uniforms color;
uniform vec4 color : source_color = vec4(1.0);
uniform sampler2D color_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool color_vertice = false;
uniform float simple : hint_range(0.0, 4.0) = 0.0;                 // cuánto se simplifica el dibujo de la textura
uniform vec3 uv_escala = vec3(1.0);
uniform vec3 uv_mueve = vec3(0.0);
uniform float recorte : hint_range(0.0, 1.0) = 0.5;
group_uniforms;

vec4 toon_superficie(vec2 uv, vec4 vertice) {
	vec4 c = color * texture(color_tex, uv, simple);
	return color_vertice ? c * vertice : c;
}
