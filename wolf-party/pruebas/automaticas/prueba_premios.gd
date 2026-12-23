# Los premios de los escondites de la mansión (los tres cuartos secretos y el mirador): el sorteo de cada día y lo que hace cada
# uno. La estrella, una vida de más aunque otro lleve la del mirador; el racimo, tres adornos de una vez; el chocolate, toda la
# vida a cualquiera, también a los lobos.
#   godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_premios.tscn
extends "res://pruebas/automaticas/prueba_mansion.gd"

const ESCONDITES := ["CamerinoSecreto", "VestidorSecreto", "EsconditeDeInvitados", "Mirador"]
const PREMIOS := [&"estrella", &"racimo", &"chocolate"]

var o: Objetivos
var r: Reparto


func _ready() -> void:
	juego = (load("res://mapas/mansion/mansion.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(0.5)
	r = juego.reparto
	comprobar("sin partida, chocolate en los cuatro", _puestos().values() == [&"chocolate", &"chocolate", &"chocolate", &"chocolate"], _puestos())
	o = Objetivos.new()
	juego.add_child(o)
	await seg(0.3)
	await _sorteo()
	await _chocolate()
	await _estrella()
	await _racimo()
	print("FALLOS %d (%d s)" % [fallos, Time.get_ticks_msec() / 1000])
	get_tree().quit()


func _repartir() -> void:
	Red.en_partida = true
	r.repartir()
	Red.en_partida = false


# escondite -> su premio
func _puestos() -> Dictionary:
	var hay := {}
	for s: Marker3D in r._ocupados:
		var que: StringName = r._ocupados[s][0]
		if que in PREMIOS:
			var casa := String(s.get_parent().name)
			hay[casa] = que if not hay.has(casa) else &"dos"
	return hay


func _premio(que: StringName) -> Hallazgo:
	for h: Hallazgo in get_tree().get_nodes_in_group(&"hallazgos"):
		if h.tipo == que and not h.is_queued_for_deletion():
			return h
	return null


func _sorteo() -> void:
	var mal := []
	var donde := {}
	for k in 40:
		_repartir()
		await get_tree().physics_frame
		var hay := _puestos()
		var cuales := hay.values()
		cuales.sort()
		var casas := hay.keys()
		casas.sort()
		var todas := ESCONDITES.duplicate()
		todas.sort()
		if casas != todas or cuales.count(&"estrella") != 1 or cuales.count(&"racimo") != 1 or cuales.count(&"chocolate") != 2:
			mal.append(hay)
		for casa: String in hay:
			if hay[casa] == &"estrella":
				donde[casa] = true
	comprobar("40 días: en cada escondite uno, una estrella, un racimo y dos chocolates", mal.is_empty(), mal.slice(0, 2))
	comprobar("la estrella no está siempre en el mismo", donde.size() == 4, donde.keys())


func _jugar(quien: String) -> Personaje:
	for f: FichaPersonaje in juego.fichas:
		if f.resource_path.get_base_dir().get_file() == quien:
			juego.abrir_menu()
			juego.jugar(f)
	await seg(0.3)
	return juego.personaje


# "p" se pone al lado del premio y lo usa con E, como jugando
func _coger(que: Hallazgo) -> bool:
	var sitio := o.sitio_cerca(p, que.global_position + Vector3(0.0, 0.1, 0.0))
	p.recolocar(Transform3D(Basis.IDENTITY, sitio + Vector3.UP * 0.05))
	var d := que.global_position - sitio
	if Vector2(d.x, d.z).length() > 0.1:                  # de cara
		p.modelo.rotation.y = atan2(d.x, d.z)
		juego.camara.detras(atan2(d.x, d.z))
	await seg(0.5)
	tecla(KEY_E, true)
	await seg(0.1)
	tecla(KEY_E, false)
	await seg(0.3)
	return not is_instance_valid(que) or que.is_queued_for_deletion()


func _chocolate() -> void:
	for quien: String in ["lobo", "elfo", "lobo_albino", "bruja", "cazador"]:
		p = await _jugar(quien)
		_repartir()
		await seg(0.2)
		var h := _premio(&"chocolate")
		p.vida = p.vida_maxima
		comprobar("%s: con toda la vida no se bebe" % quien, not h.usable(p) and not h.libre_en_red(p), h.texto_de_uso(p))
		comprobar("%s: beberlo no delata" % quien, not h.es_habilidad(p))
		p.vida = 15.0
		comprobar("%s: herido, sí" % quien, h.usable(p) and h.texto_de_uso(p).begins_with("E / X"), h.texto_de_uso(p))
		var bebido := await _coger(h)
		comprobar("%s: se lo bebe con E y se cura del todo" % quien, bebido and is_equal_approx(p.vida, p.vida_maxima), [bebido, p.vida])
	var otro := _premio(&"chocolate")
	p = await _jugar("lobo")
	otro.recibir_golpe(30.0, Vector3.ZERO, p)
	await seg(0.1)
	comprobar("un lobo lo rompe de un zarpazo", not is_instance_valid(otro) or otro.is_queued_for_deletion())
	var e := _premio(&"estrella")
	e.recibir_golpe(30.0, Vector3.ZERO, p)
	await seg(0.1)
	comprobar("pero la estrella no", is_instance_valid(e) and not e.is_queued_for_deletion())


func _estrella() -> void:
	p = await _jugar("lobo")
	_repartir()
	await seg(0.2)
	comprobar("la coge un lobo", await _coger(_premio(&"estrella")) and o.con_estrella.has(p) and p.has_node(^"EstrellaEncima"))
	comprobar("y la del mirador sigue en su sitio", o.estrella.disponible and o.portador == null)
	comprobar("con una no puede coger la otra", not o.estrella.usable(p) and not o.estrella.libre_en_red(p), o.estrella.texto_de_uso(p))
	var elfo: Personaje = null
	for f: FichaPersonaje in juego.fichas:
		if f.resource_path.get_base_dir().get_file() == "elfo":
			elfo = f.escena.instantiate()
			elfo.ficha = f
			elfo.controlable = false
			juego.add_child(elfo)
			elfo.global_position = juego.inicio.global_position
	await seg(0.2)
	o.estrella.usar(elfo)
	comprobar("otro lleva la del mirador a la vez", o.portador == elfo and o.con_estrella.size() == 2)
	_repartir()
	await seg(0.1)
	comprobar("mientras alguien la lleve no sale otra: chocolate en su lugar", _premio(&"estrella") == null and
		_puestos().values().count(&"chocolate") == 3, _puestos())
	comprobar("gastar la del escondite no toca la del mirador", o.gastar_estrella(p) and not o.con_estrella.has(p) and o.portador == elfo)
	await seg(0.1)
	comprobar("ya no se le ve encima, y al otro sí", not p.has_node(^"EstrellaEncima") and elfo.has_node(^"EstrellaEncima"))
	comprobar("solo vale una vez", not o.gastar_estrella(p))
	_repartir()
	await seg(0.1)
	comprobar("al día siguiente vuelve a haber", _premio(&"estrella") != null)
	o.coger_adorno(elfo, Color.RED)
	elfo.free()
	await seg(0.1)
	comprobar("si quien la lleva se va, queda libre", o.con_estrella.is_empty() and o.con_adorno.is_empty() and not o.hay_estrella())


func _racimo() -> void:
	p = await _jugar("lobo")
	comprobar("los lobos no lo cogen", not _premio(&"racimo").usable(p), _premio(&"racimo").texto_de_uso(p))
	p = await _jugar("elfo")
	var h := _premio(&"racimo")
	comprobar("los demás, sí", h.usable(p), h.texto_de_uso(p))
	comprobar("se coge con E", await _coger(h) and o.con_adorno.has(p) and p.has_node(^"AdornoEncima"))
	o.colgar(p)
	comprobar("vale por tres", o.adornos == 3 and o._bolas_arbol.size() == 3 and not o.con_adorno.has(p), o.adornos)
	_repartir()
	await seg(0.1)
	o.nuevo(p)
	_premio(&"racimo").usar(p)
	p.recibir_golpe(5.0, Vector3.ZERO, o)
	await seg(0.1)
	comprobar("de un golpe se rompe entero", not o.con_adorno.has(p) and o.adornos == 3)
	o.adornos = o.meta - 1
	o.coger_adorno(p, Color.RED, 3)
	o.colgar(p)
	comprobar("si sobran, solo se cuelgan los que caben", o._bolas_arbol.size() == 4 and o.adornos >= o.meta, [o._bolas_arbol.size(), o.adornos])
