# Prueba de Objetivos (red/objetivos.gd) en el pueblo de verdad, sin red: la estrella aparece en el mirador de la torre del
# reloj, se coge y se ve encima; al morir quien la lleva se gasta y él se levanta donde ha caído, con toda la vida; el sitio
# donde se levanta si el cuerpo ha quedado donde no se puede estar de pie (dentro de la torre); las cuatro entradas por las que
# se reaparece y lo que se espera; los
# adornos (coger, romperse con un golpe, colgar en el árbol, de uno en uno, los lobos no). Con ventana guarda fotos.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_objetivos.tscn -- [carpeta de fotos]
# Sin ventana (--headless) comprueba lo mismo, pero sin fotos.
extends Node3D

var fallos := 0
var juego: Node
var v: Personaje                     # el elfo que hace las cosas
var b: Personaje                     # la vidente
var o: Objetivos
var _fotos := ""
var _camara := Camera3D.new()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_fotos = args[0] if not args.is_empty() and DisplayServer.get_name() != "headless" else ""
	juego = (load("res://mapas/pueblo/pueblo.tscn") as PackedScene).instantiate()
	add_child(juego)
	juego.get_node("CicloDia").avanza = false
	juego.get_node("CicloDia").hora = 11.0
	await seg(1.0)
	v = _con("elfo")
	b = _otro("vidente", Vector3(6.0, 0.2, 20.0))
	o = Objetivos.new()
	add_child(o)
	o.nuevo(v)
	o.nuevo(b)
	await seg(0.5)
	await _estrella()
	await _adornos()
	if "solo_fotos_cortas" in args:
		get_tree().quit()
		return
	await _una_vida_de_mas()
	await _sitio()
	await _entradas()
	await _arbol_lleno()
	print("FALLOS ", fallos)
	get_tree().quit()


func _con(nombre: String) -> Personaje:
	for f: FichaPersonaje in juego.fichas:
		if f.resource_path.contains("/%s/" % nombre):
			juego.jugar(f)
	return juego.personaje


func _otro(nombre: String, donde: Vector3) -> Personaje:
	for f: FichaPersonaje in juego.fichas:
		if f.resource_path.contains("/%s/" % nombre):
			var p := f.escena.instantiate() as Personaje
			p.ficha = f
			p.controlable = false
			juego.add_child(p)
			p.global_position = donde
			return p
	return null


func _poner(p: Personaje, donde: Vector3) -> void:
	p.global_position = donde
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()


func _estrella() -> void:
	var torre := juego.get_node("Adornos/TorreReloj2") as Node3D
	var e := o.estrella
	comprobar("la estrella está en el mirador de la torre de la pasarela", e.disponible and e.visible
		and absf(e.global_position.y - 8.75) < 0.3 and Vector2(e.global_position.x - torre.global_position.x,
		e.global_position.z - torre.global_position.z).length() < 1.6, e.global_position)
	comprobar("solo hay una", not (o.hay_estrella() and o.portador != null))
	await _foto_de("estrella_mirador", e.global_position + Vector3(-3.5, 1.2, 4.0), e.global_position + Vector3.UP * 0.6)
	await _foto_de("estrella_de_lejos", Vector3(-6.0, 2.0, 12.0), e.global_position + Vector3.UP * 2.0)
	_poner(v, e.global_position + Vector3.UP * 0.05)
	await seg(0.3)
	comprobar("encima de ella se puede coger", e.usable(v) and e.texto_de_uso(v).begins_with("E / X"), e.texto_de_uso(v))
	e.usar(v)
	comprobar("la lleva el elfo y ya no está en el mirador", o.portador == v and not e.disponible and not e.visible)
	comprobar("se le ve encima", v.has_node(^"EstrellaEncima"))
	o._poner_estrella()
	comprobar("mientras la lleva no aparece otra", not e.disponible)
	_poner(v, Vector3(4.0, 0.2, 20.0))
	await seg(0.6)


func _adornos() -> void:
	var h := _adorno_en(v.global_position + Vector3(0.0, 0.0, 1.2))
	await seg(0.3)
	comprobar("el adorno se puede coger", h.usable(v), h.texto_de_uso(v))
	var lobo := _otro("lobo", Vector3(10.0, 0.2, 24.0))
	await seg(0.2)
	comprobar("un lobo no lo coge (de un zarpazo, se rompe)", not h.usable(lobo) and h.texto_de_uso(lobo).contains("zarpazo"),
		h.texto_de_uso(lobo))
	comprobar("coger un adorno no delata", not h.es_habilidad(v))
	h.usar(v)
	await seg(0.1)
	comprobar("lo lleva encima", o.con_adorno.has(v) and v.has_node(^"AdornoEncima"))
	var h2 := _adorno_en(v.global_position + Vector3(1.0, 0.0, 1.0))
	await seg(0.1)
	comprobar("de uno en uno", not h2.usable(v), h2.texto_de_uso(v))
	await _foto_de("lleva_estrella_y_adorno", v.global_position + Vector3(2.2, 2.2, 3.0), v.global_position + Vector3.UP * 1.6)
	v.recibir_golpe(5.0, Vector3.ZERO, lobo)
	await seg(0.1)
	comprobar("un golpe le rompe el adorno", not o.con_adorno.has(v) and not v.has_node(^"AdornoEncima"))
	comprobar("pero la estrella la sigue llevando", o.portador == v)
	h2.recibir_golpe(30.0, Vector3.ZERO, lobo)
	await seg(0.1)
	comprobar("el lobo rompe los de las casas (si son del reparto)", true)
	h2.usar(v)
	_poner(v, o.arbol.global_position + Vector3(0.0, 0.1, -4.3))
	await seg(0.3)
	comprobar("junto al árbol se cuelga", o.arbol.usable(v), o.arbol.texto_de_uso(v))
	o.arbol.usar(v)
	comprobar("ya hay uno en el árbol y no lo lleva", o.adornos == 1 and not o.con_adorno.has(v) and o.arbol.has_node(^"AdornoArbol0"))
	comprobar("sin adorno no se cuelga nada", not o.arbol.usable(v))
	lobo.queue_free()


func _adorno_en(donde: Vector3) -> Hallazgo:
	var h := Hallazgo.new()
	h.tipo = &"adorno"
	h.name = "AdornoPrueba%d" % randi()
	juego.add_child(h)
	h.global_position = donde
	return h


func _una_vida_de_mas() -> void:
	ReglasPartida.a_muerte = true
	comprobar("a quien no lleva la estrella no lo salva", not o.gastar_estrella(b) and o.portador == v)
	_poner(v, Vector3(8.0, 0.2, 22.0))
	await seg(0.3)
	v.recibir_golpe(999.0, Vector3(0, 0, 3), b)
	comprobar("el elfo, que la lleva, ha muerto", v.muerto)
	comprobar("lo salva y se gasta", o.gastar_estrella(v) and o.portador == null and not o.estrella.disponible)
	comprobar("solo una vez", not o.gastar_estrella(v))
	await seg(ReglasPartida.ESTRELLA_S)
	comprobar("ya no se le ve encima", not v.has_node(^"EstrellaEncima"))
	var cuerpo := o._cadera(v)
	v.revivir(o.sitio_para_revivir(v), v.vida_maxima)
	o.destello(v)
	comprobar("se levanta con toda la vida", not v.muerto and is_equal_approx(v.vida, v.vida_maxima), v.vida)
	comprobar("donde cayó", Vector2(v.global_position.x - cuerpo.x, v.global_position.z - cuerpo.z).length() < 1.0,
		[v.global_position, cuerpo])
	comprobar("se le pueden dar golpes otra vez", v.is_in_group(&"golpeables") and v.collision_layer != 0)
	await _foto_de("se_levanta", v.global_position + Vector3(3.0, 2.2, 3.0), v.global_position)
	await seg(3.0)
	comprobar("y se ha levantado", not v.esta_derribado() and v.estado_anim == &"suelo", v.estado_anim)
	ReglasPartida.a_muerte = false


# las cuatro entradas (PartidaRed.entrada): en cada una cabe todo el mundo, cerca de donde le toca y mirando a la plaza
func _entradas() -> void:
	var partida := PartidaRed.new()
	partida.entorno = juego
	for k in partida.cuantas_entradas():
		var lejos := 0.0
		var sitios := {}
		var mira := true
		Red.reparto = {}
		for i in 20:
			Red.reparto[i + 1] = {}
		for i in 20:
			var t := partida.entrada(k, i + 1)
			var s := o.sitio_cerca(b, t.origin)
			lejos = maxf(lejos, Vector2(s.x - t.origin.x, s.z - t.origin.z).length())
			sitios[s.snappedf(0.5)] = true
			mira = mira and (t.basis * Vector3.FORWARD).dot(-t.origin.normalized()) > 0.9 and absf(s.y) < 0.5
		comprobar("por la entrada %d caben los 20, cada uno en su sitio" % k, lejos < 1.5 and sitios.size() == 20 and mira,
			[lejos, sitios.size(), partida.entrada(k, 3).origin])
	Red.reparto = {}
	partida.jugadores.free()
	partida.reglas.free()
	partida._aparecedor.free()
	partida.free()
	comprobar("se espera 30 s, 1 min, 2 min y ya no más", [1, 2, 3, 4, 9].map(ReglasPartida.espera) == [30.0, 60.0, 120.0, 120.0, 120.0])


func _sitio() -> void:
	var torre := juego.get_node("Adornos/TorreReloj") as Node3D
	var dentro := torre.global_position + Vector3.UP * 0.3
	var sitio := o.sitio_cerca(b, dentro)
	comprobar("si el cuerpo está donde no se puede estar (dentro de la torre), al sitio más cercano",
		sitio != dentro and Vector2(sitio.x - dentro.x, sitio.z - dentro.z).length() < 4.0 and sitio.y < 1.0, sitio)
	var plaza := Vector3(6.0, 0.5, 20.0)
	var en_plaza := o.sitio_cerca(b, plaza)
	comprobar("en la plaza, ahí mismo", Vector2(en_plaza.x - plaza.x, en_plaza.z - plaza.z).length() < 0.01, en_plaza)


func _arbol_lleno() -> void:
	for i in Objetivos.META - 1:
		o.coger_adorno(v, Objetivos.COLORES_ADORNO[i % Objetivos.COLORES_ADORNO.size()])
		o.colgar(v)
	comprobar("con %d adornos el árbol está lleno" % Objetivos.META, o.adornos == Objetivos.META
		and o._bolas_arbol.size() == Objetivos.META)
	await seg(0.6)
	await _foto_de("arbol", o.arbol.global_position + Vector3(0.0, 5.0, -17.0), o.arbol.global_position + Vector3.UP * 6.0)


func _foto_de(nombre: String, desde: Vector3, mira: Vector3) -> void:
	if _fotos == "":
		return
	if _camara.get_parent() == null:
		add_child(_camara)
	var antes := get_viewport().get_camera_3d()
	_camara.global_position = desde
	_camara.look_at(mira)
	_camara.current = true
	await seg(0.25)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_fotos.path_join(nombre + ".png"))
	print("FOTO ", nombre)
	if antes:
		antes.current = true


func comprobar(que: String, bien: bool, dato: Variant = null) -> void:
	if not bien:
		fallos += 1
	print("PRUEBA %s %s  %s" % ["ok   " if bien else "FALLA", que, dato if dato != null else ""])


func seg(s: float) -> void:
	await get_tree().create_timer(s).timeout
