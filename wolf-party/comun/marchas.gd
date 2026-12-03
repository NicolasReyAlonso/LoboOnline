class_name Marchas
extends RefCounted
## Reposo y las tres marchas de un personaje, mezcladas según su velocidad real. Los tres ciclos tienen que empezar igual
## (el mismo pie tocando el suelo): se reproducen a la vez, sincronizados, y el ritmo (ciclos por segundo) es
## velocidad / zancada, así el pie apoyado no patina ni al acelerar.
##
##   en_marcha (Blend2: reposo <-> marchas)
##   marchas (Blend3, sync): andar | trotar | correr, cada una tras su TimeScale (ritmo_*)

const NOMBRES: Array[StringName] = [&"andar", &"trotar", &"correr"]

var animaciones: AnimationPlayer
var zancadas: Dictionary       ## marcha -> metros por ciclo (dos pasos)
var mezcla := -1.0             ## -1 andar, 0 trotar, 1 correr
var ritmo := 0.0               ## ciclos por segundo


func _init(reproductor: AnimationPlayer, metros_por_ciclo: Dictionary) -> void:
	animaciones = reproductor
	zancadas = metros_por_ciclo


func velocidad(marcha: StringName) -> float:
	return zancadas[marcha] / animaciones.get_animation(marcha).length


func _nodo(nombre: StringName) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = nombre
	return a


func crear_arbol(reposo: StringName) -> AnimationNodeBlendTree:
	var suelo := AnimationNodeBlendTree.new()
	suelo.add_node(&"reposo", _nodo(reposo), Vector2(0, -160))
	var marchas := AnimationNodeBlend3.new()
	marchas.sync = true  # las tres avanzan siempre, también con peso 0: siguen en fase
	suelo.add_node(&"marchas", marchas, Vector2(560, 120))
	for i in NOMBRES.size():
		var m := NOMBRES[i]
		suelo.add_node(m, _nodo(m), Vector2(0, 40 + 140 * i))
		suelo.add_node(StringName("ritmo_" + m), AnimationNodeTimeScale.new(), Vector2(280, 40 + 140 * i))
		suelo.connect_node(StringName("ritmo_" + m), 0, m)
		suelo.connect_node(&"marchas", i, StringName("ritmo_" + m))  # 0 "-blend" andar, 1 "in" trotar, 2 "+blend" correr
	suelo.add_node(&"en_marcha", AnimationNodeBlend2.new(), Vector2(800, 0))
	suelo.connect_node(&"en_marcha", 0, &"reposo")
	suelo.connect_node(&"en_marcha", 1, &"marchas")
	suelo.connect_node(&"output", 0, &"en_marcha")
	return suelo


## Mezcla y ritmo para la velocidad v (m/s). "ruta" es la del árbol de crear_arbol dentro del AnimationTree, acabada
## en "/" (p. ej. "parameters/estados/suelo/"). Con sentido -1 los ciclos van al revés: andar de espaldas.
func actualizar(arbol: AnimationTree, ruta: String, v: float, sentido := 1.0) -> void:
	var va := velocidad(&"andar")
	var vt := velocidad(&"trotar")
	var vc := velocidad(&"correr")
	var zancada: float
	if v <= va:
		mezcla = -1.0
		zancada = zancadas[&"andar"]
	elif v <= vt:
		var w := inverse_lerp(va, vt, v)
		mezcla = w - 1.0
		zancada = lerpf(zancadas[&"andar"], zancadas[&"trotar"], w)
	elif v <= vc:
		var w := inverse_lerp(vt, vc, v)
		mezcla = w
		zancada = lerpf(zancadas[&"trotar"], zancadas[&"correr"], w)
	else:
		mezcla = 1.0
		zancada = zancadas[&"correr"]
	ritmo = v / zancada
	arbol.set(StringName(ruta + "marchas/blend_amount"), mezcla)
	arbol.set(StringName(ruta + "en_marcha/blend_amount"), smoothstep(0.05, 0.7, v))
	for m in NOMBRES:
		# misma fase para las tres: cada una avanza "ritmo" ciclos por segundo
		arbol.set(StringName(ruta + "ritmo_%s/scale" % m), sentido * ritmo * animaciones.get_animation(m).length)
