class_name Disfraz
extends Node3D
## Lo que ven los demás de un personaje disfrazado en una partida en red: un elfo con los colores de su jugador que hace
## lo mismo que él (estar quieto, andar, correr, saltar, caer, aturdido, tumbarse en la cama, colgarse de un canto y
## subirse). Solo se ve: ni choca ni se le puede dar. Lo pone ReglasPartida en cada equipo, encima del personaje de verdad, cuyo modelo esconde; lo que
## hace con su rol no lo imita (hacerlo a la vista de alguien lo delata y entonces se quita el disfraz).

const MODELO := preload("res://personajes/elfo/modelo/elfo_v8.glb")
## Las velocidades de las marchas del Elfo (sus valores del inspector): con ellas se mezclan las animaciones.
const VELOCIDADES := {&"andar": 0.96, &"trotar": 2.3, &"correr": 4.2, &"esprintar": 6.5}

var de: Personaje                       ## el personaje de verdad
var paleta: PaletaElfo
var modelo: Node3D
var montaje: Dictionary
var marchas: Marchas
var arbol: AnimationTree
var _estado := ""
var _ragdoll: PhysicalBoneSimulator3D    # derribado: el elfo también cae hecho un ragdoll
var _levantandose := 0.0                 # > 0: se está levantando (lo que le queda)
## Las animaciones de los cantos que se estiran para durar lo mismo que las suyas.
const ESTIRADAS: Array[String] = ["agarrarse", "subir", "encaramarse"]


func _init(personaje: Personaje, colores: PaletaElfo) -> void:
	name = "Disfraz"
	de = personaje
	paleta = colores


func _ready() -> void:
	modelo = MODELO.instantiate() as Node3D
	modelo.name = "Modelo"
	add_child(modelo)
	var reproductor := modelo.get_node(^"AnimationPlayer") as AnimationPlayer
	marchas = Elfo.MarchasElfo.new(reproductor, Elfo.ZANCADAS, VELOCIDADES)
	montaje = Elfo.Montaje.montar(modelo)
	Toon.vestir(modelo)
	Elfo.Montaje.poner_paleta(montaje, paleta)
	_crear_arbol(reproductor)
	_seguir(0.0)
	Elfo.Montaje.reiniciar(montaje)


# los estados del Elfo (Elfo.ESTADOS), sin acciones: "suelo" son sus marchas
func _crear_arbol(reproductor: AnimationPlayer) -> void:
	var raiz := AnimationNodeBlendTree.new()
	var cambio := AnimationNodeTransition.new()
	cambio.xfade_time = 0.12
	cambio.allow_transition_to_self = true
	for e: String in Elfo.ESTADOS:
		cambio.add_input(e)
		if e == "suelo":
			raiz.add_node("e_suelo", marchas.crear_arbol(&"reposo"))
		elif e in ESTIRADAS:
			var a := AnimationNodeAnimation.new()
			a.animation = Elfo.ESTADOS[e]
			var lado := AnimationNodeBlendTree.new()              # la animación, a la velocidad que haga falta
			lado.add_node("a", a)
			lado.add_node("t", AnimationNodeTimeScale.new())
			lado.add_node("s", AnimationNodeTimeSeek.new())       # subiendo, a la par que el cuerpo (con pocos fps, un cuadro tarde)
			lado.connect_node("t", 0, "a")
			lado.connect_node("s", 0, "t")
			lado.connect_node("output", 0, "s")
			raiz.add_node("e_" + e, lado)
		else:
			var a := AnimationNodeAnimation.new()
			a.animation = Elfo.ESTADOS[e]
			raiz.add_node("e_" + e, a)
	raiz.add_node("estados", cambio)
	for i in Elfo.ESTADOS.size():
		raiz.connect_node("estados", i, "e_" + Elfo.ESTADOS.keys()[i])
	raiz.connect_node("output", 0, "estados")
	arbol = AnimationTree.new()
	arbol.name = "AnimationTree"
	modelo.add_child(arbol)
	arbol.anim_player = arbol.get_path_to(reproductor)
	var subir := reproductor.get_animation(&"subir")              # subiendo, lo que avanza lo pone el cuerpo de verdad
	for i in subir.get_track_count():
		if subir.track_get_type(i) == Animation.TYPE_POSITION_3D and String(subir.track_get_path(i).get_concatenated_subnames()) == "Root":
			arbol.root_motion_track = subir.track_get_path(i)
	arbol.tree_root = raiz
	arbol.active = true
	_estado = "suelo"
	arbol.set("parameters/estados/transition_request", _estado)
	arbol.advance(0.0)


func _process(delta: float) -> void:
	_seguir(delta)


# mira hacia donde mira él (y tumbado, si está en la cama), en el estado que se le parezca y a su velocidad
func _seguir(delta: float) -> void:
	var giro := de.modelo.rotation
	modelo.rotation = Vector3(giro.x if de.cama else 0.0, giro.y, 0.0)
	_derribado(delta)
	var e := "levantarse" if _levantandose > 0.0 else _estado_de(de)
	if e != _estado:
		_estado = e
		arbol.set("parameters/estados/transition_request", e)
		if e in ESTIRADAS:
			var suya := de.anim_player.get_animation(StringName(e))
			var mia := _reproductor().get_animation(StringName(e))
			arbol.set("parameters/e_%s/t/scale" % e, mia.length / suya.length if suya and suya.length > 0.0 else 1.0)
	if de.fase == Personaje.Fase.SUBIENDO and e == String(de._trepa_anim):
		var largo := de.anim_player.get_animation(de._trepa_anim).length
		var mia := _reproductor().get_animation(de._trepa_anim)
		if mia and largo > 0.0:                                    # en los segundos de su animación (al buscar, "t" no escala)
			arbol.set("parameters/e_%s/s/seek_request" % e, minf(de._trepa_t, largo) / largo * mia.length)
	modelo.position = de._desfase + _en_el_canto().rotated(Vector3.UP, giro.y) if de.en_bordillo() else Vector3.ZERO
	marchas.actualizar(arbol, "parameters/e_suelo/", de.rapidez if e == "suelo" else 0.0)
	Elfo.Montaje.estela(montaje, de.velocity)


# En el canto: dónde va el elfo respecto al cuerpo de verdad (en sus ejes: +Z delante), que se cuelga con otras medidas.
# El elfo va donde lo pondría su propia animación respecto al canto (colgado, con sus medidas; subiendo, con lo que haya
# avanzado su hueso Root a la par que el de él): así tiene las manos en el canto y acaba de pie donde él.
func _en_el_canto() -> Vector3:
	var suyas: Dictionary = de._trepar
	var mias: Dictionary = montaje.datos.get("bordillos", {})
	if suyas.is_empty() or mias.is_empty():
		return Vector3.ZERO
	var alto := float(suyas.canto_m) - float(mias.canto_m)       # cuánto más arriba que los pies del elfo está el canto
	var suyo := Vector3.ZERO                                       # lo que ha subido (y) y avanzado (z) él
	var mio := Vector3.ZERO                                        # y el elfo
	var anim: StringName = de._trepa_anim
	# en una copia, la fase puede llegar antes que la animación: sin mirarlo, el juego exportado se cerraba
	if de.fase == Personaje.Fase.SUBIENDO and de.anim_player.has_animation(anim) and _reproductor().has_animation(anim):
		var largo := de.anim_player.get_animation(anim).length
		var t := minf(de._trepa_t, largo)
		suyo = de.raiz_en(anim, t)
		var mi_largo := _reproductor().get_animation(anim).length
		mio = _raiz(anim, t / largo * mi_largo)
		if anim == &"encaramarse":                               # él sube a escala hasta el canto que haya (_subiendo)
			var cuanto := float(de._canto.get("alto", de.raiz_en(anim, largo).y))      # (una copia no sabe qué canto es)
			alto = cuanto - float(mias.encaramarse_canto_m)
			suyo.y *= cuanto / de.raiz_en(anim, largo).y
	return Vector3(0.0, alto - suyo.y + mio.y, float(suyas.pared_m) - float(mias.pared_m) + mio.z - suyo.z)


# derribado, el elfo es un ragdoll; al levantarse él, se levanta con la misma animación (si la tiene; si no, la que
# mejor le vaya), desde como haya quedado el suyo: el cuerpo ya está donde ha decidido él
func _derribado(delta: float) -> void:
	_levantandose = maxf(_levantandose - delta, 0.0)
	var sk := montaje.esqueleto as Skeleton3D
	if de.esta_derribado() and _ragdoll == null:
		var arboles: Array[Node] = [arbol]
		_ragdoll = Ragdoll.activar(sk, arboles, Vector3(de.velocity.x, 0.0, de.velocity.z), {})
		for f in _ragdoll.get_children():
			if f is PhysicalBone3D:
				(f as PhysicalBone3D).add_collision_exception_with(de)
	elif not de.esta_derribado() and _ragdoll != null:
		var mundo := Derribo.capturar(sk)
		var rp := _reproductor()
		var anim := de.levantarse_anim
		if not rp.has_animation(anim):
			anim = Derribo.elegir(sk, modelo, mundo, rp, Derribo.candidatas(rp)).anim
		Ragdoll.desactivar(_ragdoll)
		_ragdoll = null
		var nodo := (arbol.tree_root as AnimationNodeBlendTree).get_node(&"e_levantarse") as AnimationNodeAnimation
		if nodo and anim != &"":
			nodo.animation = anim
			_levantandose = rp.get_animation(anim).length
		PoseCongelada.poner(sk, Derribo.locales(sk, mundo), Derribo.FUNDIDO_S if anim != &"" else Derribo.FUNDIDO_SIN_ANIM_S)


func _reproductor() -> AnimationPlayer:
	return arbol.get_node(arbol.anim_player) as AnimationPlayer


var _raices := {}

# lo que han avanzado (z) y subido (y) los pies del elfo en "anim" a los t s (como Personaje.raiz_en)
func _raiz(anim: StringName, t: float) -> Vector3:
	if not _raices.has(anim):
		var rp := _reproductor()
		var a := rp.get_animation(anim)
		var i := -1
		for k in a.get_track_count():
			if a.track_get_type(k) == Animation.TYPE_POSITION_3D and String(a.track_get_path(k).get_concatenated_subnames()) == "Root":
				i = k
		var sk := rp.get_node(rp.root_node).get_node(NodePath(String(a.track_get_path(i).get_concatenated_names()))) as Node3D
		_raices[anim] = [a, i, (modelo.global_transform.affine_inverse() * sk.global_transform).basis]
	var r: Array = _raices[anim]
	return (r[2] as Basis) * (r[0] as Animation).position_track_interpolate(r[1], t)


static func _estado_de(p: Personaje) -> String:
	if p.esta_derribado():
		return "caerse"
	if p.cama:
		return "suelo"
	var e := String(p.estado_anim)
	if e.begins_with("saltar"):
		return "saltar_doble" if e == "saltar_doble" else "saltar"
	match e:
		"suelo", "caer", "aturdido", "agarrarse", "colgado", "subir", "encaramarse":
			return e
		"pisar_suelo":
			return "aterrizar"
		"planear":
			return "caer"
	return "caer" if p.fase == Personaje.Fase.AIRE else "suelo"
