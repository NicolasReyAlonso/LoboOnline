class_name PaletaElfo
extends Resource
## Los colores de un elfo (y si lleva gorro). Cada skin es uno de estos recursos: personajes/elfo/skins/<id>.tres. Para
## hacer otra, duplicar uno en el editor, cambiar los colores y apuntarla en "skins" de ficha.tres. Los que trae son los
## del modelo. En marcha, Elfo.paleta = otra (o cambiar un color y llamar a Elfo.repintar()).

@export var gorro_puesto := true

@export_group("Ropa")
@export var gorro := Color(0.2717, 0.3558, 0.2717)
@export var gorro_remiendo := Color(0.3094, 0.4302, 0.2849)
@export var gorro_pespunte := Color(0.7977, 0.7858, 0.7354)
@export var banda := Color(0.3575, 0.2975, 0.2348)            ## la vuelta de cuero del gorro
@export var cascabel := Color(0.8095, 0.6652, 0.3035)
@export var chaleco := Color(0.2849, 0.3687, 0.2671)
@export var faldon := Color(0.2849, 0.3687, 0.2671)
@export var pantalon := Color(0.3354, 0.3575, 0.2528)
@export var remiendo_1 := Color(0.41, 0.2029, 0.1756)         ## rojo
@export var remiendo_2 := Color(0.4302, 0.2975, 0.2348)       ## marrón
@export var remiendo_3 := Color(0.443, 0.3959, 0.3656)        ## gris
@export var hilo := Color(0.1428, 0.1334, 0.1177)
@export var cinturon := Color(0.3094, 0.2427, 0.2029)
@export var hebilla := Color(0.6097, 0.6012, 0.5926)

@export_group("Pelo y cara")
@export var pelo := Color(0.2806, 0.4236, 0.2577)
@export var cejas := Color(0.2478, 0.3656, 0.2321)
@export var iris := Color(0.2671, 0.3734, 0.2528)
@export var blanco_ojo := Color(0.7084, 0.6944, 0.6538)
@export var pupila := Color(0.0507, 0.061, 0.0507)
@export var ojeras := Color(0.3886, 0.2762, 0.2975)
@export var labios := Color(0.5838, 0.4236, 0.3886)
@export var lineas := Color(0.2478, 0.168, 0.168)             ## párpados y boca

@export_group("Piel")
@export var piel := Color(0.7354, 0.6055, 0.5488)
@export var piel_rojiza := Color(0.7387, 0.493, 0.442)        ## nariz, orejas, codos y dedos
@export var piel_oscura := Color(0.588, 0.417, 0.375)         ## surcos, manchas y cicatrices
@export var mugre := Color(0.4492, 0.3406, 0.2934)            ## los pies
@export var unias := Color(0.7354, 0.6221, 0.5611)

@export_group("Materiales")
## Para cambiar un material entero y no solo su color (tela brillante, hielo...): nombre -> material. Nombres: Piel, Cabeza,
## Cejas, Pelo, Gorro, Banda, Cascabel, Chaleco, Faldon, Pantalon, Cinturon, Hebilla, Mango, Hoja.
@export var materiales: Dictionary[StringName, Material] = {}
## Rugosidad de un material: nombre -> por cuánto se multiplica la suya (1 = igual, 0,5 = más brillante).
@export var rugosidad: Dictionary[StringName, float] = {}

const METAL := {&"Hebilla": 0.85, &"Cascabel": 0.9, &"Hoja": 0.75}


## Los colores de un material del modelo, en el orden de sus zonas (0 = base).
func colores(material: StringName) -> PackedColorArray:
	match material:
		&"Piel": return [piel, piel_rojiza, piel_oscura, mugre, unias]
		&"Cabeza": return [piel, piel_rojiza, ojeras, piel_oscura, labios, lineas, blanco_ojo, iris, pupila]
		&"Chaleco": return [chaleco, remiendo_1, remiendo_2, remiendo_3, hilo]
		&"Faldon": return [faldon, remiendo_1, remiendo_2, remiendo_3, hilo]
		&"Pantalon": return [pantalon, remiendo_1, remiendo_2, remiendo_3, hilo]
		&"Gorro": return [gorro, piel_oscura, gorro_remiendo, gorro_pespunte]        # por el roto se ve la piel
		&"Banda": return [banda]
		&"Cascabel": return [cascabel]
		&"Cinturon": return [cinturon]
		&"Hebilla": return [hebilla]
		&"Pelo": return [pelo]
		&"Cejas": return [cejas]
		&"Mango": return [Color(0.7354, 0.6012, 0.4366)]
		&"Hoja": return [Color(0.2151, 0.2294, 0.2528), Color(0.5838, 0.5926, 0.6097)]
	return [Color.MAGENTA]
