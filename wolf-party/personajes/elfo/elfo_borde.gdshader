shader_type spatial;
render_mode cull_front;
// El contorno del elfo: el next_pass de elfo_toon.gdshader, con los mismos colores.
#include "elfo_color.gdshaderinc"
#include "res://comun/toon/toon_borde.gdshaderinc"

void vertex() {
	TOON_ENGORDA
}

void fragment() {
	TOON_BORDE(elfo_color(UV, texture(orm_tex, UV).b))
}
