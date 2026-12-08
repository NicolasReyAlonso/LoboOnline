class_name EstiloToon
extends Resource
## Cómo le da la luz a un material en el sombreado toon de los personajes: piel, tela, terciopelo, cuero... Hay uno por
## material en comun/toon/estilos/ y se retocan en el inspector; qué lleva cada pieza está en Toon.REGLAS (toon.gd).
## Cada propiedad es un valor del sombreador con su mismo nombre (toon_luz.gdshaderinc y toon_borde.gdshaderinc).
## Lo metálico sale de la textura de cada modelo, píxel a píxel: un cinturón de cuero ya lleva la hebilla de metal.

@export_group("Luz")
@export_range(-1.0, 1.0) var corte := 0.05            ## Dónde empieza la sombra. Más bajo, más parte iluminada
@export_range(0.001, 0.5) var suave := 0.03           ## Lo difuminado del paso de luz a sombra
@export_range(0.0, 1.0) var corte_alto := 0.72        ## Dónde empieza la banda más clara
@export_range(0.0, 1.0) var alto := 0.12              ## Cuánto más clara es esa banda
@export_color_no_alpha var sombra := Color(0.35, 0.36, 0.45)   ## Tono de la sombra
@export_color_no_alpha var linea := Color.BLACK       ## Tono de la raya entre luz y sombra (negro: sin raya)
@export_range(0.0, 1.5) var ambiente := 0.62          ## Cuánto le afecta la luz ambiente. Menos, sombras más oscuras
@export_range(0.0, 1.5) var pliegues := 0.6           ## Cuánto se van a la sombra los huecos
@export_range(0.0, 2.0) var relieve := 0.5            ## Fuerza del mapa de normales
@export_range(0.0, 2.0) var saturacion := 1.1
@export_range(0.0, 4.0) var simple := 0.0             ## Cuánto se simplifica el dibujo de la textura

@export_group("Brillo")
@export_range(0.0, 2.0) var brillo := 0.0
@export_range(0.0, 1.0) var brillo_ancho := 0.3
@export_range(0.001, 0.2) var brillo_suave := 0.01
@export_range(0.0, 1.0) var brillo_tinte := 0.4       ## 0: del color de la luz. 1: del color del material
@export_range(0.0, 2.0) var anillo := 0.0             ## El brillo en banda del pelo
@export_range(0.0, 0.5) var anillo_ancho := 0.06

@export_group("Contraluz")
@export_range(0.0, 2.0) var filo := 0.15              ## Claridad en los bordes por donde da la luz
@export_range(0.0, 1.0) var filo_ancho := 0.3
@export_range(0.001, 0.5) var filo_suave := 0.05
@export_range(0.0, 1.0) var centro_oscuro := 0.0      ## El terciopelo, de frente, es más oscuro
@export_range(0.0, 1.0) var reflejo := 1.0            ## Reflejo pintado de lo metálico
@export_range(0.0, 1.0) var canto := 0.0              ## Lo transparente, cuánto menos lo es en los bordes (vidrio)

@export_group("Contorno")
@export_range(0.0, 8.0) var borde := 3.4              ## Ancho en píxeles (a 1080). 0: sin contorno
@export_range(0.0, 0.05) var borde_tope := 0.01      ## m: de lejos no engorda más que esto
@export_range(0.0, 1.0) var borde_oscuro := 0.55      ## Por la sombra: la superficie multiplicada por esto
@export_range(0.0, 3.0) var borde_claro := 1.7       ## Por la luz

const DE_LUZ: Array[StringName] = [&"corte", &"suave", &"corte_alto", &"alto", &"sombra", &"linea", &"ambiente", &"pliegues",
	&"relieve", &"saturacion", &"brillo", &"brillo_ancho", &"brillo_suave", &"brillo_tinte", &"anillo", &"anillo_ancho",
	&"filo", &"filo_ancho", &"filo_suave", &"centro_oscuro", &"reflejo"]
const DE_BORDE: Array[StringName] = [&"borde", &"borde_tope", &"borde_oscuro", &"borde_claro"]


## Pasa sus valores a un material toon y a su contorno (el next_pass).
func poner(m: ShaderMaterial) -> void:
	for p in DE_LUZ:
		m.set_shader_parameter(p, get(p))
	m.set_shader_parameter(&"simple", simple)
	m.set_shader_parameter(&"canto", canto)
	var b := m.next_pass as ShaderMaterial
	if b:
		for p in DE_BORDE:
			b.set_shader_parameter(p, get(p))
		b.set_shader_parameter(&"simple", simple + 1.0)
