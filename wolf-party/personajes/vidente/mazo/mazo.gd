class_name Mazo
extends RefCounted
## Los cinco tipos de carta de la vidente: qué hacen, con qué probabilidad salen y su cara (diseños preliminares, los dibuja
## hacer_cartas.py en esta carpeta). Lo que hace cada una al clavarse está en Vidente (_efecto_carta); los números, en el
## inspector de la vidente (grupo «Cartas»).
##
## Las nuevas salen al azar con PROBABILIDAD (en %, suman 100): al empezar, las de cada noche y las que se encuentran por las
## casas. Solo las conoce su dueña: en vuelo, todos ven el dorso.

const TIPOS := {
	&"danio": {"nombre": "Daño", "texto": "Quita 12 de vida", "color": Color(0.91, 0.27, 0.31)},
	&"resbalo": {"nombre": "Resbalón", "texto": "Lo tira al suelo 3 s", "color": Color(0.98, 0.84, 0.27)},
	&"aturdir": {"nombre": "Aturdir", "texto": "Lo deja aturdido 5 s", "color": Color(0.38, 0.77, 1.0)},
	&"teleporte": {"nombre": "Teletransporte", "texto": "Vas donde dé (a un personaje: os cambiáis)", "color": Color(0.27, 0.89, 0.73)},
	&"revelar": {"nombre": "Revelación", "texto": "Te enseña lo que es", "color": Color(0.70, 0.43, 1.0)},
}
const ORDEN: Array[StringName] = [&"danio", &"resbalo", &"aturdir", &"teleporte", &"revelar"]
const PROBABILIDAD := {&"danio": 35, &"resbalo": 20, &"aturdir": 20, &"teleporte": 13, &"revelar": 12}

static var _caras := {}


## Un tipo al azar, según PROBABILIDAD.
static func al_azar(azar: RandomNumberGenerator = null) -> StringName:
	var n := (azar.randi_range(0, 99) if azar else randi_range(0, 99))
	for t: StringName in ORDEN:
		n -= PROBABILIDAD[t]
		if n < 0:
			return t
	return ORDEN[0]


static func nombre(t: StringName) -> String:
	return TIPOS[t].nombre if TIPOS.has(t) else "?"


## La cara de la carta (256 x 452).
static func cara(t: StringName) -> Texture2D:
	if not _caras.has(t):
		_caras[t] = load("res://personajes/vidente/mazo/%s.png" % t) if TIPOS.has(t) else null
	return _caras[t]
