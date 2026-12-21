# Prueba de Objetivos (red/objetivos.gd) en el pueblo de verdad, sin red: la estrella aparece en el mirador de la torre del
# reloj, se coge y se ve encima; revivir a un muerto (se corta con un golpe; al acabar vuelve con media vida y se gasta la
# estrella); el sitio donde se revive si el cuerpo ha quedado donde no se puede estar de pie (dentro de la torre); los
# adornos (coger, romperse con un golpe, colgar en el árbol, de uno en uno, los lobos no). Con ventana guarda fotos.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_objetivos.tscn -- [carpeta de fotos]
# Sin ventana (--headless) comprueba lo mismo, pero sin fotos.
extends Node3D

var fallos := 0
var juego: Node
var v: Personaje                     # el elfo que hace las cosas
var b: Personaje                     # la vidente, que muere y revive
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
	await _revivir()
	await _sitio()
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


func _revivir() -> void:
	ReglasPartida.a_muerte = true
	_poner(b, Vector3(8.0, 0.2, 22.0))
	await seg(0.3)
	b.recibir_golpe(999.0, Vector3(0, 0, 3), v)
	await seg(0.1)
	o.al_morir(b)
	await seg(1.5)
	comprobar("la vidente ha muerto y tiene alma", b.muerto and o._almas.has(b))
	var alma: Objetivos.Alma = o._almas[b]
	_poner(v, alma.global_position + Vector3(-1.2, 0.0, 0.0))
	v.global_position.y = 0.2
	await seg(0.3)
	comprobar("con la estrella se revive", alma.usable(v) and alma.texto_de_uso(v).begins_with("E / X: revivir"), alma.texto_de_uso(v))
	alma.usar(v)
	await seg(1.0)
	comprobar("revivir lleva su tiempo", b.muerto and o.reviviendo(v) > 0.1 and o.reviviendo(v) < 0.3, o.reviviendo(v))
	await _foto_de("reviviendo", alma.global_position + Vector3(3.0, 2.2, 3.0), alma.global_position)
	v.recibir_golpe(1.0, Vector3.ZERO, b)
	await seg(0.1)
	comprobar("un golpe lo corta, y la estrella sigue con él", o.reviviendo(v) < 0.0 and b.muerto and o.portador == v)
	alma.usar(v)
	await seg(3.0)
	_poner(v, v.global_position + Vector3(2.0, 0.0, 0.0))
	await seg(0.2)
	comprobar("si se mueve, se corta", o.reviviendo(v) < 0.0 and b.muerto)
	_poner(v, alma.global_position + Vector3(-1.2, 0.0, 0.0))
	v.global_position.y = 0.2
	await seg(0.3)
	var cuerpo := o._cadera(b)
	alma.usar(v)
	await seg(Objetivos.REVIVIR_S + 0.5)
	comprobar("ha vuelto a la vida con la mitad de la vida", not b.muerto and is_equal_approx(b.vida, b.vida_maxima * 0.5), b.vida)
	comprobar("donde cayó", Vector2(b.global_position.x - cuerpo.x, b.global_position.z - cuerpo.z).length() < 1.0,
		[b.global_position, cuerpo])
	comprobar("se le pueden dar golpes otra vez", b.is_in_group(&"golpeables") and b.collision_layer != 0)
	comprobar("se ha gastado la estrella", o.portador == null and not o.estrella.disponible and not v.has_node(^"EstrellaEncima"))
	comprobar("ya no tiene alma", not o._almas.has(b))
	await seg(1.5)
	comprobar("y se ha levantado", not b.esta_derribado(), b.estado_anim)
	ReglasPartida.a_muerte = false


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
