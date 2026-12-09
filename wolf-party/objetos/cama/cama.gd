class_name Cama
extends Interactuable
## Cama en la que se tumba cualquiera con E / X para dormir (no cura). Tumbado no se puede defender; se levanta
## al moverse, al saltar o con E / X, y un golpe lo tira de la cama. Quien mueve al personaje es Personaje.acostarse().
##
## El nodo está en el suelo, en el centro de la cama; el cabecero queda hacia -Z.

const COLCHON := 0.72                ## altura a la que queda la espalda
const ALMOHADA := -0.78              ## z de la cabeza

var ocupante: Personaje


func _ready() -> void:
	add_to_group(&"camas")
	cerca = 2.0
	var caja := BoxShape3D.new()
	caja.size = Vector3(1.66, 0.6, 2.4)
	var forma := CollisionShape3D.new()
	forma.shape = caja
	forma.position = Vector3(0.0, 0.75, 0.0)
	add_child(forma)


func texto_de_uso(_quien: Personaje) -> String:
	return "La cama está ocupada" if ocupada() else "E / X: tumbarse a dormir"


func ocupada() -> bool:
	return is_instance_valid(ocupante) and ocupante.is_inside_tree() and ocupante.cama == self


func usable(quien: Personaje) -> bool:
	return not ocupada() and quien.puede_acostarse()


func usar(quien: Personaje) -> void:
	quien.acostarse(self)


func libre_en_red(_quien: Personaje) -> bool:
	return not ocupada()


func punto_de_uso() -> Vector3:
	return global_position + Vector3.UP * 1.0


## Dónde van los pies de alguien que mide "alto" y tiene la espalda a "grueso" de su eje.
func sitio(alto: float, grueso: float) -> Vector3:
	return to_global(Vector3(0.0, COLCHON + grueso, ALMOHADA + alto * 0.90))
