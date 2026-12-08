// Superficie toon de los personajes. Toon._sombreador() monta las variantes: RECORTE (encaje, flecos) y TRANSPARENTE (gasa, vidrio).
#include "toon_color.gdshaderinc"
#include "toon_luz.gdshaderinc"

uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;       // R oclusión, G rugosidad, B metal
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool con_normal = false;
uniform float rugosidad : hint_range(0.0, 1.0) = 1.0;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float canto : hint_range(0.0, 1.0) = 0.0;                  // lo transparente (vidrio), cuánto menos en los bordes
uniform vec3 emite : source_color = vec3(0.0);
uniform sampler2D emite_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

void vertex() {
	UV = UV * uv_escala.xy + uv_mueve.xy;
}

void fragment() {
	vec4 c = toon_superficie(UV, COLOR);
	vec3 o = texture(orm_tex, UV).rgb;
	TOON(c.rgb, o.g * rugosidad, smoothstep(0.3, 0.7, o.b * metal), o.r)
	EMISSION += emite * texture(emite_tex, UV).rgb;
	if (con_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = relieve;
	}
#ifdef RECORTE
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = recorte;
#endif
#ifdef TRANSPARENTE
	ALPHA = mix(c.a, 1.0, canto * smoothstep(0.45, 0.6, 1.0 - abs(dot(NORMAL, VIEW))));
#endif
}
