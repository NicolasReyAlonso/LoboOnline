# Las marchas del elfo: las tres de todos y una cuarta, esprintar. Además el reposo se mezcla con el de estar sin aliento.
#
#   en_marcha (Blend2): sin_aliento (reposo <-> agotado) <-> a_tope (marchas <-> esprintar)
#
# La velocidad de cada marcha es la que se le diga (las de Elfo, en el inspector); el ritmo sale de la zancada, así que
# cambiándolas los pies siguen sin patinar.
extends Marchas

var velocidades: Dictionary                ## marcha -> m/s
var jadeo := 0.0                           ## 0 reposo normal, 1 doblado y sin aliento


func _init(reproductor: AnimationPlayer, metros_por_ciclo: Dictionary, m_s: Dictionary) -> void:
	super(reproductor, metros_por_ciclo)
	velocidades = m_s


func velocidad(marcha: StringName) -> float:
	return velocidades[marcha]


func crear_arbol(reposo: StringName) -> AnimationNodeBlendTree:
	var suelo := super(reposo)
	suelo.disconnect_node(&"en_marcha", 0)          # se mete lo nuevo en medio
	suelo.disconnect_node(&"en_marcha", 1)
	suelo.add_node(&"agotado", _nodo(&"agotado"))
	suelo.add_node(&"sin_aliento", AnimationNodeBlend2.new())
	suelo.connect_node(&"sin_aliento", 0, &"reposo")
	suelo.connect_node(&"sin_aliento", 1, &"agotado")
	suelo.add_node(&"esprintar", _nodo(&"esprintar"))
	suelo.add_node(&"ritmo_esprintar", AnimationNodeTimeScale.new())
	suelo.connect_node(&"ritmo_esprintar", 0, &"esprintar")
	var tope := AnimationNodeBlend2.new()
	tope.sync = true
	suelo.add_node(&"a_tope", tope)
	suelo.connect_node(&"a_tope", 0, &"marchas")
	suelo.connect_node(&"a_tope", 1, &"ritmo_esprintar")
	suelo.connect_node(&"en_marcha", 0, &"sin_aliento")
	suelo.connect_node(&"en_marcha", 1, &"a_tope")
	return suelo


func actualizar(arbol: AnimationTree, ruta: String, v: float, sentido := 1.0) -> void:
	super(arbol, ruta, v, sentido)
	var vc := velocidad(&"correr")
	var w := clampf(inverse_lerp(vc, maxf(velocidad(&"esprintar"), vc + 0.1), v), 0.0, 1.0)
	if w > 0.0:
		mezcla = 1.0 + w                   # 2 = esprintar
		ritmo = v / lerpf(zancadas[&"correr"], zancadas[&"esprintar"], w)
		for m in NOMBRES:
			arbol.set(StringName(ruta + "ritmo_%s/scale" % m), sentido * ritmo * animaciones.get_animation(m).length)
	arbol.set(StringName(ruta + "ritmo_esprintar/scale"), sentido * ritmo * animaciones.get_animation(&"esprintar").length)
	arbol.set(StringName(ruta + "a_tope/blend_amount"), w)
	arbol.set(StringName(ruta + "sin_aliento/blend_amount"), jadeo)
