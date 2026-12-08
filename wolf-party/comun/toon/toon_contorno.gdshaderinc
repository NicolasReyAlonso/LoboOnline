// Contorno toon de los personajes: el next_pass de toon.gdshaderinc, con el mismo color.
#include "toon_color.gdshaderinc"
#include "toon_borde.gdshaderinc"

void vertex() {
	UV = UV * uv_escala.xy + uv_mueve.xy;
	TOON_ENGORDA
}

void fragment() {
	vec4 c = toon_superficie(UV, COLOR);
	TOON_BORDE(c.rgb)
#ifdef RECORTE
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = recorte;
#endif
}
