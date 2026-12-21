class_name Objetivos
extends Node3D
## Lo que se puede hacer en la partida, además de matar (lo pone ReglasPartida, en todos los equipos):
##
##  - La estrella del mirador: al empezar y cada amanecer, si no hay ninguna (ni en el mirador, ni en el suelo, ni la lleva
##    nadie), aparece una en el mirador de la torre del reloj a la que se llega por los tejados (la que tiene la pasarela al
##    lado). Una sola por ciclo de día y noche: se revive una vez como mucho. La coge cualquiera, lobos incluidos (E / X), y
##    se ve encima de quien la lleva. Si muere, se le cae donde está. Los golpes no se la quitan.
##  - Revivir: con la estrella, junto al cuerpo de un muerto (E / X: "Alma" de cada muerto), quieto REVIVIR_S s. Se corta si
##    le golpean, si se aleja más de REVIVIR_LEJOS m de donde empezó o si cae. Al acabar se gasta la estrella y el muerto vuelve
##    con VIDA_REVIVIR de su vida donde cayó o, si ahí no se puede estar de pie, en el sitio más cercano donde sí. Vuelve
##    delatado ante todos (ya se sabía lo que era: se dijo al morir).
##  - Salvar la Navidad: por las casas aparecen adornos (Reparto: "adornos" al día, Hallazgo tipo &"adorno") que cualquiera
##    menos los lobos puede llevar, de uno en uno, al árbol gigante de la plaza (E / X junto al árbol). Si a quien lleva uno le
##    dan un golpe (o muere), el adorno se rompe; los lobos rompen de un zarpazo los que estén en las casas. Con "meta"
##    adornos en el árbol gana el pueblo; si llega la noche "nochebuena" sin tenerlos, ganan los lobos (ReglasPartida).
##
## En red lo decide el servidor: la estrella aparece y se gasta, los adornos se rompen y se revive por sus RPC; coger y dejar
## cosas va por Red.usar, que se hace en todos los equipos a la vez.

signal adorno_colgado(cuantos: int)                  ## en todos
signal revivido(quien: Personaje, a: Personaje)      ## en todos: "quien" ha revivido a "a"

const META := 12                       ## adornos en el árbol para salvar la Navidad
const NOCHEBUENA := 5                  ## la noche en la que, sin el árbol listo, ganan los lobos
const REVIVIR_S := 6.0
const REVIVIR_LEJOS := 1.2             ## m que se puede mover mientras revive
const VIDA_REVIVIR := 0.5              ## de la vida máxima
const ORO := Color(1.0, 0.82, 0.30)
const COLORES_ADORNO: Array[Color] = [Color(0.86, 0.12, 0.14), Color(0.95, 0.75, 0.20), Color(0.15, 0.45, 0.85),
	Color(0.20, 0.62, 0.30), Color(0.75, 0.30, 0.80), Color(0.92, 0.92, 0.95)]
const ARBOL_ALTO := 13.6               ## m: el cono del árbol gigante (de 3,3 m de radio abajo a nada arriba)
const ARBOL_RADIO := 3.3

var reglas: ReglasPartida
var meta := META
var nochebuena := NOCHEBUENA
var adornos := 0                       ## colgados en el árbol
var estrella: Estrella
var arbol: ArbolNavidad
var portador: Personaje                ## quien lleva la estrella (null: nadie)
var con_adorno := {}                   ## Personaje -> la bola que lleva encima
var mirador := Vector3.ZERO            ## dónde aparece la estrella (Vector3.ZERO: el mapa no tiene torre)
var _rituales := {}                    ## Personaje que revive -> {"a": muerto, "t": s, "desde": Vector3, "efecto": Node3D}
var _almas := {}                       ## muerto -> Alma
var _sobre_portador: Node3D            ## la estrella encima de quien la lleva
var _bolas_arbol: Array[Node3D] = []


func _init() -> void:
	name = "Objetivos"


func _ready() -> void:
	add_to_group(&"objetivos")
	meta = int(Red.opciones.get("wp-adornos", str(META)))
	nochebuena = int(Red.opciones.get("wp-nochebuena", str(NOCHEBUENA)))
	estrella = Estrella.new()
	estrella.objetivos = self
	add_child(estrella)
	estrella.esconder()
	var centro := _buscar_arbol()
	if centro:
		arbol = ArbolNavidad.new()
		arbol.objetivos = self
		add_child(arbol)
		arbol.global_position = centro.global_position
		for c in centro.find_children("*", "CollisionObject3D", true, false):
			c.add_to_group(&"muebles")          # el árbol no tapa a su propio "colgar" (Interactuable._tapado)
	if reglas and reglas.ciclo:
		reglas.ciclo.amanecer.connect(_al_amanecer)
	if multiplayer.is_server():
		for i in 3:                         # que el mapa ya esté en el espacio de física (los rayos del mirador)
			await get_tree().physics_frame
		mirador = _buscar_mirador()
		_poner_estrella()


## El de la partida (null fuera de una).
static func de(n: Node) -> Objetivos:
	return n.get_tree().get_first_node_in_group(&"objetivos") as Objetivos if n.is_inside_tree() else null


## ¿Es un lobo de verdad? (los adornos no los coge, y los rompe). El albino no: es del pueblo.
static func es_lobo(n: Node) -> bool:
	if not n is Personaje:
		return false
	if Red.en_partida:
		return ReglasPartida.rol_de(n as Personaje) == "lobo"
	return n is Lobo


# la torre del reloj que tiene la pasarela de los tejados más cerca; el suelo de su mirador, en una esquina (en el centro
# cuelga la campana)
func _buscar_mirador() -> Vector3:
	var mapa := _mapa()
	if mapa == null:
		return Vector3.ZERO
	var adornos_mapa := mapa.get_node_or_null(^"Adornos")
	var pasarela := mapa.get_node_or_null(^"Obstaculos/Pasarela") as Node3D
	if adornos_mapa == null:
		return Vector3.ZERO
	var torre: Node3D = null
	for n in adornos_mapa.get_children():
		if n is Node3D and String(n.name).begins_with("TorreReloj"):
			if torre == null or (pasarela and n.global_position.distance_to(pasarela.global_position)
					< torre.global_position.distance_to(pasarela.global_position)):
				torre = n
	if torre == null:
		return Vector3.ZERO
	var esquina := torre.global_position + torre.global_basis * Vector3(0.75, 0.0, 0.75)
	var q := PhysicsRayQueryParameters3D.create(esquina + Vector3.UP * 10.4, esquina + Vector3.UP * 7.0, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return (r.position as Vector3) if r else esquina + Vector3.UP * 8.75


func _buscar_arbol() -> Node3D:
	var mapa := _mapa()
	return mapa.get_node_or_null(^"Adornos/ArbolGigante") as Node3D if mapa else null


# el mapa: el de la partida o, si no, el que tenga "Adornos" (el pueblo)
func _mapa() -> Node:
	if reglas and reglas.partida and reglas.partida.entorno:
		return reglas.partida.entorno
	var adornos_mapa := get_tree().current_scene.find_child("Adornos", true, false)
	return adornos_mapa.get_parent() if adornos_mapa else null


## (ReglasPartida.nuevo) ha aparecido "p": si le dan llevando un adorno, se le rompe.
func nuevo(p: Personaje) -> void:
	p.golpeado.connect(func(_autor: Node) -> void: _golpeado(p))


# --- la estrella -----------------------------------------------------------------------------------------------------

func _al_amanecer() -> void:
	if multiplayer.is_server():
		_poner_estrella()


## ¿Hay estrella en juego (en el mirador, en el suelo o encima de alguien)?
func hay_estrella() -> bool:
	return portador != null or estrella.disponible


# (servidor) si no hay ninguna, aparece en el mirador
func _poner_estrella() -> void:
	if hay_estrella() or mirador == Vector3.ZERO or (reglas and reglas.terminada):
		return
	_avisar(&"_estrella_en", [mirador, true])


@rpc("authority", "call_remote", "reliable")
func _estrella_en(donde: Vector3, en_el_mirador: bool) -> void:
	_quitar_de_encima()
	estrella.poner(donde)
	if en_el_mirador and reglas:
		reglas.avisar("Ha aparecido una estrella en el mirador de la torre del reloj: con ella se revive a un muerto.")


## (Estrella.usar, en todos) "quien" la coge.
func coger_estrella(quien: Personaje) -> void:
	estrella.esconder()
	portador = quien
	_sobre_portador = _icono_estrella()
	_sobre_portador.name = "EstrellaEncima"
	quien.add_child(_sobre_portador, true)
	_colocar_encima(quien, _sobre_portador, 0.0)
	Sonidos.tocar(&"recoger", quien.global_position + Vector3.UP, 0.0)
	if reglas and ReglasPartida.es_mio(quien):
		reglas.avisar("Llevas la estrella: ve junto al cuerpo de un muerto y pulsa E / X para revivirlo (%d s quieto)." % REVIVIR_S)


func _quitar_de_encima() -> void:
	if is_instance_valid(_sobre_portador):
		_sobre_portador.queue_free()
	_sobre_portador = null
	portador = null


# (servidor) quien la lleva ha muerto: se le cae
func _soltar_estrella(p: Personaje) -> void:
	_avisar(&"_estrella_en", [_suelo_bajo(p.global_position), false])


@rpc("authority", "call_remote", "reliable")
func _estrella_gastada() -> void:
	_quitar_de_encima()
	estrella.esconder()


# --- revivir ---------------------------------------------------------------------------------------------------------

## (ReglasPartida._al_morir, en todos) ha muerto "p": junto a su cuerpo se le puede revivir; si llevaba la estrella o un
## adorno, se le caen.
func al_morir(p: Personaje) -> void:
	var alma := Alma.new()
	alma.objetivos = self
	alma.muerto = p
	alma.name = "Alma_" + String(p.name)
	add_child(alma, true)
	alma.seguir()
	_almas[p] = alma
	for q: Personaje in _rituales.keys():
		if q == p or _rituales[q].a == p:
			_acabar_ritual(q)
	if multiplayer.is_server():
		if p == portador:
			_soltar_estrella(p)
		if con_adorno.has(p):
			_avisar(&"_adorno_roto", [p.get_path()])


## (Alma.usar, en todos) "quien", con la estrella, empieza a revivir a "a".
func empezar_ritual(quien: Personaje, a: Personaje) -> void:
	if _rituales.has(quien):
		return
	var efecto := _efecto_ritual(a)
	_rituales[quien] = {"a": a, "t": 0.0, "desde": quien.global_position, "efecto": efecto}
	Sonidos.tocar(&"escudo_puesto", a.global_position + Vector3.UP * 0.5, 0.0)
	if reglas and ReglasPartida.es_mio(quien):
		reglas.avisar("Reviviendo a %s… no te muevas." % ReglasPartida.nombre_de(a))


## ¿Está "quien" reviviendo a alguien? (para la barra: lo que lleva de 0 a 1; -1 si no)
func reviviendo(quien: Personaje) -> float:
	return clampf(_rituales[quien].t / REVIVIR_S, 0.0, 1.0) if _rituales.has(quien) else -1.0


func _physics_process(delta: float) -> void:
	for q: Personaje in _rituales.keys():
		var r: Dictionary = _rituales[q]
		r.t += delta
		if not multiplayer.is_server():
			continue
		if not is_instance_valid(q) or not is_instance_valid(r.a) or q.muerto or q.esta_derribado() or not r.a.muerto \
				or q != portador or Vector2(q.global_position.x - r.desde.x, q.global_position.z - r.desde.z).length() > REVIVIR_LEJOS:
			_avisar(&"_ritual_cortado", [q.get_path() if is_instance_valid(q) else NodePath()])
		elif r.t >= REVIVIR_S:
			var a: Personaje = r.a
			_avisar(&"_revivir", [q.get_path(), a.get_path(), _sitio_para_revivir(a), a.vida_maxima * VIDA_REVIVIR])


# lo que llevan encima, sobre el modelo (que es lo que se ve), en cada fotograma
func _process(_delta: float) -> void:
	for p: Personaje in con_adorno.keys():
		if is_instance_valid(p) and is_instance_valid(con_adorno[p]):
			_colocar_encima(p, con_adorno[p], 0.0)
	if is_instance_valid(portador) and is_instance_valid(_sobre_portador):
		_colocar_encima(portador, _sobre_portador, 0.0)


# (servidor) le han dado: si estaba reviviendo, se corta; si llevaba un adorno, se rompe
func _golpeado(p: Personaje) -> void:
	if not multiplayer.is_server() or p.muerto:
		return
	if _rituales.has(p):
		_avisar(&"_ritual_cortado", [p.get_path()])
	if con_adorno.has(p):
		_avisar(&"_adorno_roto", [p.get_path()])


@rpc("authority", "call_remote", "reliable")
func _ritual_cortado(ruta: NodePath) -> void:
	var q := get_node_or_null(ruta) as Personaje
	for k: Variant in _rituales.keys():
		if not is_instance_valid(k):
			_acabar_ritual(k)
	if q == null or not _rituales.has(q):
		return
	_acabar_ritual(q)
	if reglas and ReglasPartida.es_mio(q) and not q.muerto:
		reglas.avisar("Se ha cortado: la estrella sigue contigo.")


func _acabar_ritual(q: Variant) -> void:
	var r: Dictionary = _rituales.get(q, {})
	_rituales.erase(q)
	if r.has("efecto") and is_instance_valid(r.efecto):
		Efectos.irse(r.efecto, 0.4)


@rpc("authority", "call_remote", "reliable")
func _revivir(ruta_quien: NodePath, ruta: NodePath, donde: Vector3, con_vida: float) -> void:
	var quien := get_node_or_null(ruta_quien) as Personaje
	var a := get_node_or_null(ruta) as Personaje
	if quien:
		_acabar_ritual(quien)
	_quitar_de_encima()
	estrella.esconder()
	if a == null or not a.muerto:
		return
	if _almas.has(a):
		if is_instance_valid(_almas[a]):
			_almas[a].queue_free()
		_almas.erase(a)
	a.revivir(donde, con_vida)
	_destello_revivir(a)
	Sonidos.tocar(&"reaparecer", donde + Vector3.UP, 2.0)
	if reglas:
		reglas.al_revivir(a, quien)
	revivido.emit(quien, a)


## (servidor) Dónde vuelve "a": donde está su cuerpo, en el suelo de debajo, si cabe de pie; si no, el sitio más cercano
## en el que sí (en círculos cada vez más anchos, hasta 8 m; con la malla de los bots, si la hay, el punto de la malla más
## cercano).
func _sitio_para_revivir(a: Personaje) -> Vector3:
	return sitio_cerca(a, _cadera(a))


## Donde puede estar de pie "a" lo más cerca de "cuerpo" (ver _sitio_para_revivir).
func sitio_cerca(a: Personaje, cuerpo: Vector3) -> Vector3:
	var nav := get_tree().current_scene.find_child("NavBots", true, false) as NavBots
	var primero := _de_pie_en(a, cuerpo)
	if primero != Vector3.INF:
		return primero
	if nav and nav.lista:
		var p := nav.cerca_de(cuerpo)
		var ahi := _de_pie_en(a, p)
		if ahi != Vector3.INF:
			return ahi
	for anillo in range(1, 17):
		var radio := anillo * 0.5
		var mejor := Vector3.INF
		for k in 16:
			var ang := TAU * k / 16.0
			var p := _de_pie_en(a, cuerpo + Vector3(cos(ang), 0.0, sin(ang)) * radio)
			if p != Vector3.INF and (mejor == Vector3.INF or absf(p.y - cuerpo.y) < absf(mejor.y - cuerpo.y)):
				mejor = p
		if mejor != Vector3.INF:
			return mejor
	return cuerpo


func _cadera(a: Personaje) -> Vector3:
	var sk := a.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk and sk.find_bone("Hips") >= 0:
		return sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Hips")).origin
	return a.global_position


# ¿se puede estar de pie ahí (suelo debajo, a no más de 2,5 m, y cabe la cápsula)? Los pies, o INF si no
func _de_pie_en(a: Personaje, p: Vector3) -> Vector3:
	var espacio := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p + Vector3.DOWN * 2.5, 1, [a.get_rid()])
	var suelo := espacio.intersect_ray(q)
	if suelo.is_empty() or (suelo.normal as Vector3).y < 0.7:
		return Vector3.INF
	var pies: Vector3 = suelo.position + Vector3.UP * 0.02
	var forma := a.find_children("*", "CollisionShape3D", false, false)
	if forma.is_empty():
		return pies
	var f := forma[0] as CollisionShape3D
	var c := PhysicsShapeQueryParameters3D.new()
	c.shape = f.shape
	c.transform = Transform3D(f.basis, pies + f.position + Vector3.UP * 0.05)
	c.collision_mask = 1
	c.exclude = [a.get_rid()]
	return pies if espacio.intersect_shape(c, 1).is_empty() else Vector3.INF


func _suelo_bajo(p: Vector3) -> Vector3:
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5,
		p + Vector3.DOWN * 30.0, 1))
	return (r.position as Vector3) if r else p


# --- los adornos -----------------------------------------------------------------------------------------------------

## ¿Puede "quien" coger un adorno? (los lobos no; de uno en uno)
func puede_coger_adorno(quien: Personaje) -> bool:
	return not es_lobo(quien) and not quien.muerto and not con_adorno.has(quien)


## (Hallazgo.usar, en todos) "quien" coge un adorno de las casas.
func coger_adorno(quien: Personaje, color: Color) -> void:
	if con_adorno.has(quien):
		return
	var bola := Objetivos.bola(color, 0.16)
	bola.name = "AdornoEncima"
	quien.add_child(bola, true)
	con_adorno[quien] = bola
	_colocar_encima(quien, bola, 0.0)
	if reglas and ReglasPartida.es_mio(quien):
		reglas.avisar("Llevas un adorno: cuélgalo en el árbol de la plaza (E / X). Si te dan un golpe, se rompe.")


@rpc("authority", "call_remote", "reliable")
func _adorno_roto(ruta: NodePath) -> void:
	var p := get_node_or_null(ruta) as Personaje
	if p == null or not con_adorno.has(p):
		return
	var bola: Node3D = con_adorno[p]
	con_adorno.erase(p)
	if is_instance_valid(bola):
		Efectos.chispazo(get_parent(), bola.global_position, Vector3.UP, ORO, "AdornoRoto", 0.8)
		Sonidos.tocar(&"hallazgo_roto", bola.global_position, 0.0)
		bola.queue_free()
	if reglas and ReglasPartida.es_mio(p) and not p.muerto:
		reglas.avisar("¡Te han dado y se te ha roto el adorno!")


## (ArbolNavidad.usar, en todos) "quien" cuelga el adorno que lleva.
func colgar(quien: Personaje) -> void:
	if not con_adorno.has(quien):
		return
	var bola: Node3D = con_adorno[quien]
	con_adorno.erase(quien)
	var color := COLORES_ADORNO[0]
	if is_instance_valid(bola):
		color = bola.get_meta(&"color", color)
		bola.queue_free()
	adornos += 1
	_bola_en_el_arbol(adornos - 1, color)
	Sonidos.tocar(&"campana_pequena", arbol.global_position + Vector3.UP * 2.0, -4.0)
	adorno_colgado.emit(adornos)
	if reglas:
		reglas.avisar("Un adorno más en el árbol: %d de %d." % [mini(adornos, meta), meta])
		if multiplayer.is_server() and adornos >= meta:
			reglas.ganar(&"pueblo", "Han salvado la Navidad: el árbol está listo.")


# las que ya hay en el árbol, en espiral de abajo arriba (igual en todos los equipos)
func _bola_en_el_arbol(i: int, color: Color) -> void:
	if arbol == null:
		return
	var f := (i + 0.5) / float(maxi(meta, 1))
	var y := lerpf(1.6, ARBOL_ALTO - 2.2, f)
	var r := ARBOL_RADIO * (1.0 - y / ARBOL_ALTO) + 0.25
	var ang := i * 2.39996                     # ángulo de oro: bien repartidas
	var bola := Objetivos.bola(color, 0.42, 1.2)      # más grandes y con más brillo que las bolas que ya trae el árbol
	bola.name = "AdornoArbol%d" % i
	arbol.add_child(bola, true)
	bola.position = Vector3(cos(ang) * r, y, sin(ang) * r)
	bola.scale = Vector3.ONE * 0.01
	bola.create_tween().tween_property(bola, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bolas_arbol.append(bola)


# lo que lleva encima va sobre su nombre (que está a la altura de lo que se ve: un elfo, si va disfrazado)
func _colocar_encima(p: Personaje, n: Node3D, _delta: float) -> void:
	var nombre := p.get_node_or_null(^"Nombre") as Node3D
	var alto := (nombre.position.y + 0.38) if nombre else PartidaRed.alto(p) + 0.35
	if n.name == "EstrellaEncima" and con_adorno.has(p):
		alto += 0.42
	# va suelto (top_level) y sin interpolar: así sigue al modelo, que es lo que se ve, también tras un teletransporte
	n.top_level = true
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var base := p.modelo.global_position if p.modelo else p.global_position
	n.global_position = Vector3(base.x, base.y + alto, base.z)


# --- en todos los equipos --------------------------------------------------------------------------------------------

# lo hace aquí y, en red, en todos los demás
func _avisar(metodo: StringName, args: Array) -> void:
	if Red.activa():
		callv(&"rpc", [metodo] + args)
	callv(metodo, args)


# --- cómo se ven -----------------------------------------------------------------------------------------------------

## Una bola de Navidad de "radio" m, con su enganche dorado y un brillo; color en el metadato "color".
static func bola(color: Color, radio: float, brillo_extra := 0.35) -> Node3D:
	var raiz := Node3D.new()
	raiz.set_meta(&"color", color)
	var esfera := MeshInstance3D.new()
	esfera.name = "Bola"
	var sm := SphereMesh.new()
	sm.radius = radio
	sm.height = radio * 2.0
	sm.radial_segments = 20
	sm.rings = 10
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.55
	m.roughness = 0.22
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = brillo_extra
	sm.material = m
	esfera.mesh = sm
	raiz.add_child(esfera)
	var tapa := MeshInstance3D.new()
	tapa.name = "Enganche"
	var cm := CylinderMesh.new()
	cm.top_radius = radio * 0.28
	cm.bottom_radius = radio * 0.32
	cm.height = radio * 0.3
	var mo := StandardMaterial3D.new()
	mo.albedo_color = ORO
	mo.metallic = 0.8
	mo.roughness = 0.3
	cm.material = mo
	tapa.mesh = cm
	tapa.position.y = radio * 1.02
	raiz.add_child(tapa)
	var brillo := Sprite3D.new()
	brillo.name = "Brillo"
	brillo.texture = Efectos.textura_punto()
	brillo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	brillo.modulate = Color(color.lightened(0.4), 0.55)
	brillo.pixel_size = radio * 4.0 / 64.0
	brillo.shaded = false
	brillo.no_depth_test = false
	brillo.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	raiz.add_child(brillo)
	return raiz


## La estrella: una de cinco puntas dorada de cara a la cámara, con su luz.
func _icono_estrella(tamano := 0.5) -> Node3D:
	var raiz := Node3D.new()
	var s := Sprite3D.new()
	s.name = "Estrella"
	s.texture = EstrellasMareo.textura()
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.modulate = Color(1.0, 0.9, 0.45)
	s.pixel_size = tamano / 64.0
	raiz.add_child(s)
	var luz := OmniLight3D.new()
	luz.name = "Luz"
	luz.light_color = ORO
	luz.light_energy = 1.2
	luz.omni_range = 3.0
	raiz.add_child(luz)
	return raiz


# mientras revive: un aro dorado en el suelo y chispas que suben del cuerpo
func _efecto_ritual(a: Personaje) -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "Ritual"
	add_child(raiz, true)
	raiz.global_position = _suelo_bajo(_cadera(a))
	var chispas := Efectos.particulas(40, 1.6, ORO, 0.05, 0.12)
	chispas.name = "Chispas"
	chispas.one_shot = false
	chispas.explosiveness = 0.0
	chispas.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	chispas.emission_sphere_radius = 0.6
	chispas.direction = Vector3.UP
	chispas.spread = 15.0
	chispas.gravity = Vector3(0, 0.6, 0)
	chispas.initial_velocity_min = 0.3
	chispas.initial_velocity_max = 0.9
	chispas.emitting = true
	raiz.add_child(chispas)
	var fuera := _aro_suelo(raiz, 1.1, Color(0.95, 0.62, 0.05, 0.9))
	fuera.name = "Aro"
	var lleno := _aro_suelo(raiz, 1.1, Color(1.0, 0.80, 0.25, 0.95))     # crece hasta el de fuera: lo que falta
	lleno.name = "Cuenta"
	lleno.scale = Vector3.ONE * 0.05
	lleno.create_tween().tween_property(lleno, "scale", Vector3.ONE, REVIVIR_S)
	return raiz


func _aro_suelo(en: Node3D, radio: float, color: Color) -> MeshInstance3D:
	var anillo := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2.ONE * radio * 2.0
	anillo.mesh = plano
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA          # mezcla normal: sumado, sobre la nieve no se vería
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.render_priority = 1
	m.albedo_texture = Efectos.textura_aro()
	m.albedo_color = color
	anillo.material_override = m
	anillo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	anillo.position.y = 0.06
	en.add_child(anillo)
	return anillo


func _destello_revivir(a: Personaje) -> void:
	var pos := a.global_position + Vector3.UP * 0.9
	Efectos.chispazo(get_parent(), pos, Vector3.UP, ORO, "Revivido", 2.0)
	var raiz := Node3D.new()
	raiz.name = "RevividoAro"
	get_parent().add_child(raiz, true)
	raiz.global_position = a.global_position + Vector3.UP * 0.05
	Efectos.aro(raiz, ORO, 0.6, 4.0, 0.8)
	var suelo := _aro_suelo(raiz, 0.6, ORO)
	suelo.create_tween().tween_property(suelo, "scale", Vector3.ONE * 3.5, 0.8)
	Efectos.irse(raiz, 1.0)


# --- lo que se usa -----------------------------------------------------------------------------------------------------

## La estrella en el mirador o en el suelo: E / X para cogerla. Se ve desde lejos (una columna de luz).
class Estrella extends Interactuable:
	var objetivos: Objetivos
	var _cuerpo: Node3D
	var _columna: MeshInstance3D
	var _t := 0.0

	func _init() -> void:
		super()
		name = "Estrella"
		cerca = 1.9

	func _ready() -> void:
		_cuerpo = objetivos._icono_estrella(0.7)
		_cuerpo.name = "Cuerpo"
		(_cuerpo.get_node(^"Luz") as OmniLight3D).light_energy = 2.5
		(_cuerpo.get_node(^"Luz") as OmniLight3D).omni_range = 5.0
		add_child(_cuerpo)
		var forma := CollisionShape3D.new()
		var bola := SphereShape3D.new()
		bola.radius = 0.4
		forma.shape = bola
		forma.position.y = 0.6
		add_child(forma)
		_columna = MeshInstance3D.new()
		_columna.name = "Columna"
		var cm := CylinderMesh.new()
		cm.top_radius = 0.10
		cm.bottom_radius = 0.16
		cm.height = 30.0
		cm.cap_top = false
		cm.cap_bottom = false
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(Objetivos.ORO, 0.10)
		cm.material = m
		_columna.mesh = cm
		_columna.position.y = 16.5             # desde algo más arriba de la estrella: de cerca no tapa
		_columna.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_columna)

	func poner(donde: Vector3) -> void:
		global_position = donde
		disponible = true
		visible = true
		reset_physics_interpolation()

	func esconder() -> void:
		disponible = false
		visible = false

	func _process(delta: float) -> void:
		if not visible:
			return
		_t += delta
		_cuerpo.position.y = 0.65 + 0.08 * sin(_t * 2.0)

	func texto_de_uso(quien: Personaje) -> String:
		return "E / X: coger la estrella (con ella se revive a un muerto)" if usable(quien) else ""

	func usable(quien: Personaje) -> bool:
		return disponible and not quien.muerto

	func usar(quien: Personaje) -> void:
		if disponible:
			objetivos.coger_estrella(quien)

	func libre_en_red(quien: Personaje) -> bool:
		return disponible and not quien.muerto

	func punto_de_uso() -> Vector3:
		return global_position + Vector3.UP * 0.5


## Junto al cuerpo de un muerto: con la estrella, E / X para revivirlo.
class Alma extends Interactuable:
	var objetivos: Objetivos
	var muerto: Personaje

	func _init() -> void:
		super()
		cerca = 2.2

	func _ready() -> void:
		var forma := CollisionShape3D.new()
		var bola := SphereShape3D.new()
		bola.radius = 0.7
		forma.shape = bola
		add_child(forma)

	## Va con el cuerpo (el ragdoll se mueve al caer).
	func seguir() -> void:
		if is_instance_valid(muerto):
			global_position = objetivos._cadera(muerto)

	func _physics_process(_delta: float) -> void:
		seguir()

	func texto_de_uso(quien: Personaje) -> String:
		if not is_instance_valid(muerto) or quien.muerto:
			return ""
		if objetivos.portador != quien:
			return "%s (con la estrella del mirador se le revive)" % ReglasPartida.nombre_de(muerto)
		return "E / X: revivir a %s (%d s sin moverte)" % [ReglasPartida.nombre_de(muerto), Objetivos.REVIVIR_S]

	func usable(quien: Personaje) -> bool:
		return is_instance_valid(muerto) and muerto.muerto and not quien.muerto and objetivos.portador == quien \
			and objetivos.reviviendo(quien) < 0.0

	func usar(quien: Personaje) -> void:
		objetivos.empezar_ritual(quien, muerto)

	func libre_en_red(quien: Personaje) -> bool:
		return usable(quien) and not objetivos._rituales.values().any(func(r: Dictionary) -> bool: return r.a == muerto)

	func punto_de_uso() -> Vector3:
		return global_position


## El árbol gigante de la plaza: quien lleva un adorno lo cuelga (E / X).
class ArbolNavidad extends Interactuable:
	var objetivos: Objetivos

	func _init() -> void:
		super()
		name = "ArbolNavidad"
		cerca = 5.0

	func _ready() -> void:
		var forma := CollisionShape3D.new()
		var cil := CylinderShape3D.new()
		cil.radius = Objetivos.ARBOL_RADIO + 0.3
		cil.height = 3.0
		forma.shape = cil
		forma.position.y = 1.5
		add_child(forma)

	func texto_de_uso(quien: Personaje) -> String:
		var cuenta := "%d de %d adornos" % [objetivos.adornos, objetivos.meta]
		if quien.muerto:
			return ""
		if objetivos.con_adorno.has(quien):
			return "E / X: colgar el adorno (%s)" % cuenta
		return "El árbol de Navidad: %s. Los adornos están por las casas." % cuenta

	func usable(quien: Personaje) -> bool:
		return objetivos.con_adorno.has(quien) and not quien.muerto

	func usar(quien: Personaje) -> void:
		objetivos.colgar(quien)

	func libre_en_red(quien: Personaje) -> bool:
		return usable(quien) and not objetivos.reglas.terminada if objetivos.reglas else usable(quien)

	func punto_de_uso() -> Vector3:
		return global_position + Vector3.UP * 1.1
