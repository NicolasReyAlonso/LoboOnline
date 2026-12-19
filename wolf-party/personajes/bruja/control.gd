# Animaciones de la bruja y lo que lleva en las manos: estados, salto, escoba y lanzamiento de pociones. Quien la mueve
# es bruja.gd; esto solo anima. Copiado de lobo-characters (godot/prueba_rig/bruja_control.gd) y con el estado "suelo"
# (las marchas mezcladas, ver comun/marchas.gd).
extends Node

signal despegue
signal montada
signal desmontada
signal pocion_lanzada(tipo: String)
signal pocion_rota(tipo: String, posicion: Vector3, normal: Vector3)

const Montaje = preload("montaje.gd")
const Pocion = preload("pocion.gd")
const ESTADOS = ["reposo", "andar", "trotar", "correr", "saltar", "caer", "aterrizar", "volar", "montar", "desmontar", "suelo", "saltar_escoba", "aturdido",
	"agarrarse", "colgado", "subir", "encaramarse", "colgado_lateral_der", "colgado_lateral_izq", "levantarse"]
const VELOCIDADES = {"reposo": 0.0, "andar": 0.909, "trotar": 2.2, "correr": 3.8}      # m/s sin que patinen los pies
# tiempos de las animaciones (s), de bruja/export/*/informe.json
const SALTO_DESPEGUE = 0.28
const SALTO_FIN = 0.533
const ATERRIZAJE_FIN = 0.50
const TIRO_AGARRA = 0.22
const TIRO_SUELTA = 0.58
const TIRO_FIN = 1.10
const MONTAR_FIN = 1.50
const DESMONTAR_FIN = 1.333
const ESCOBA_APARECE = 0.18          # lo que dura el fundido: antes la escoba cruzaría el cuerpo desde su sitio de vuelo
const GESTOS = {"tiro": "lanzar", "tiro_volando": "lanzar_volando"}

var inst: Node3D
var montaje: Dictionary
var actual := "reposo"
var arbol_suelo: AnimationNodeBlendTree
var _se_puede_ver := true            # el juego puede enseñar en su lugar la escoba del mapa mientras se monta
var _puesta := false
var _apunta := false
var _pesos := {"apunta": 0.0, "apunta_volando": 0.0}
var arbol: AnimationTree
var escoba: Node3D
var capsula_escoba: SpringBoneCollisionCapsule3D
var capsula_sitio: Vector3
var mano: BoneAttachment3D
var botellas := {}
var suelo := 0.0                     # altura del suelo si las pociones no chocan con nada

var _t_estado := 0.0
var _despegado := false
var _despues := "reposo"
var _tiro := -1.0
var _gesto := "tiro"
var _tipo := ""
var _objetivo := Vector3.ZERO
var _soltada := false


func preparar(instancia: Node3D, m: Dictionary, escoba_escena: PackedScene, pociones: Dictionary, props: Dictionary,
		suelo_marchas: AnimationNodeBlendTree = null) -> void:
	arbol_suelo = suelo_marchas
	inst = instancia
	montaje = m
	var sk: Skeleton3D = m.esqueleto
	# escoba: modelada en el sitio de vuelo y colgada del hueso "Escoba", que las animaciones de subir y bajar mueven; su
	# cápsula aparta la falda y la capa mientras está puesta
	var sujecion := BoneAttachment3D.new()
	sk.add_child(sujecion)
	sujecion.bone_name = "Escoba"
	escoba = escoba_escena.instantiate()
	sujecion.add_child(escoba)
	escoba.transform = sk.get_bone_global_rest(sk.find_bone("Escoba")).affine_inverse()
	_capsula(sk, props.capsula_escoba)
	# pociones en la mano derecha
	var agarre: Dictionary = props.agarre_pocion
	mano = BoneAttachment3D.new()
	sk.add_child(mano)
	mano.bone_name = agarre.hueso
	var reposo := sk.get_bone_global_rest(sk.find_bone(agarre.hueso))
	var eje := Montaje.g(agarre.eje).normalized()
	var sitio := Transform3D(Basis(Quaternion(Vector3.UP, eje)), Montaje.g(agarre.punto))
	for tipo in pociones:
		var b: Node3D = pociones[tipo].instantiate()
		mano.add_child(b)
		b.transform = reposo.affine_inverse() * sitio
		b.visible = false
		botellas[tipo] = {"nodo": b, "escena": pociones[tipo]}
	_arbol(sk)
	volar(false)
	estado("reposo")


func _capsula(sk: Skeleton3D, c: Dictionary) -> void:
	var sim: SpringBoneSimulator3D = montaje.fisica
	var inv := sk.get_bone_global_rest(sk.find_bone("Escoba")).affine_inverse()
	var a: Vector3 = inv * Montaje.g(c.a)
	var z: Vector3 = inv * Montaje.g(c.b)
	capsula_escoba = SpringBoneCollisionCapsule3D.new()
	capsula_escoba.name = "escoba"
	sim.add_child(capsula_escoba)
	capsula_escoba.bone_name = "Escoba"
	capsula_escoba.radius = c.radio
	capsula_escoba.height = (z - a).length() + 2.0 * c.radio
	capsula_escoba.rotation_offset = Quaternion(Vector3.UP, (z - a).normalized())
	capsula_sitio = (a + z) / 2.0
	for i in sim.setting_count:
		var raiz := sim.get_root_bone_name(i)
		if raiz.begins_with("Falda") or raiz.begins_with("Capa") or raiz.begins_with("Panel"):
			var n := sim.get_collision_count(i)
			sim.set_collision_count(i, n + 1)
			sim.set_collision_path(i, n, sim.get_path_to(capsula_escoba))


# filtra un nodo de mezcla a las pistas de "Spine" y lo que cuelga de él
func _de_cintura_arriba(nodo: AnimationNode, anim: Animation, sk: Skeleton3D) -> void:
	nodo.filter_enabled = true
	for i in anim.get_track_count():
		var ruta := anim.track_get_path(i)
		var hueso := sk.find_bone(ruta.get_concatenated_subnames())
		while hueso >= 0:
			if sk.get_bone_name(hueso) == "Spine":
				nodo.set_filter_path(ruta, true)
				break
			hueso = sk.get_bone_parent(hueso)


## Pone o quita la pose de apuntar (la del suelo o la de la escoba según el estado).
func apuntar(si: bool) -> void:
	_apunta = si


## El tiro desde la pose de apuntar: la botella sale a los 0,15 s (la lanza quien llama).
func tirar() -> void:
	var nombre := "tira_volando" if actual == "volar" else "tira"
	arbol.set("parameters/%s/request" % nombre, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Beberse la que tiene en la mano (clip que prepara bruja.gd). Solo de cintura para arriba: se puede andar.
func beber(si := true) -> void:
	arbol.set("parameters/beber/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE if si else AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)


func cortar_tiro() -> void:
	for nombre in ["tira", "tira_volando"]:
		arbol.set("parameters/%s/request" % nombre, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)


# estados con fundido, y encima los lanzamientos (en el suelo y en la escoba) solo en los huesos de cintura para arriba
func _arbol(sk: Skeleton3D) -> void:
	var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
	var raiz := AnimationNodeBlendTree.new()
	var cambio := AnimationNodeTransition.new()
	cambio.xfade_time = 0.18
	for i in ESTADOS.size():
		cambio.add_input(ESTADOS[i])
		if ESTADOS[i] == "suelo" and arbol_suelo:
			raiz.add_node("a_suelo", arbol_suelo)
			continue
		var a := AnimationNodeAnimation.new()
		a.animation = {"suelo": "reposo", "saltar_escoba": "extra/saltar_escoba", "aturdido": "extra/aturdido"}.get(ESTADOS[i], ESTADOS[i])
		if ESTADOS[i].begins_with("colgado_lateral"):       # con un TimeScale detrás, para llevarla al paso del cuerpo (ritmo_lateral)
			raiz.add_node("a_" + ESTADOS[i] + "_anim", a)
			raiz.add_node("a_" + ESTADOS[i], AnimationNodeTimeScale.new())
			raiz.connect_node("a_" + ESTADOS[i], 0, "a_" + ESTADOS[i] + "_anim")
			continue
		raiz.add_node("a_" + ESTADOS[i], a)
	raiz.add_node("estado", cambio)
	for i in ESTADOS.size():
		raiz.connect_node("estado", i, "a_" + ESTADOS[i])
	var antes := "estado"
	for nombre in GESTOS:
		var gesto := AnimationNodeAnimation.new()
		gesto.animation = GESTOS[nombre]
		raiz.add_node("a_" + GESTOS[nombre], gesto)
		var encima := AnimationNodeOneShot.new()
		encima.fadein_time = 0.12
		encima.fadeout_time = 0.22
		encima.filter_enabled = true
		_de_cintura_arriba(encima, ap.get_animation(GESTOS[nombre]), sk)
		raiz.add_node(nombre, encima)
		raiz.connect_node(nombre, 0, antes)
		raiz.connect_node(nombre, 1, "a_" + GESTOS[nombre])
		antes = nombre
	# apuntando: la pose de apuntar y, encima, el tiro (clips que prepara bruja.gd)
	for sufijo in ["", "_volando"]:
		var pose := AnimationNodeAnimation.new()
		pose.animation = "extra/apuntar" + sufijo
		raiz.add_node("p_apunta" + sufijo, pose)
		var capa := AnimationNodeBlend2.new()
		_de_cintura_arriba(capa, ap.get_animation("extra/apuntar" + sufijo), sk)
		raiz.add_node("apunta" + sufijo, capa)
		raiz.connect_node("apunta" + sufijo, 0, antes)
		raiz.connect_node("apunta" + sufijo, 1, "p_apunta" + sufijo)
		var clip := AnimationNodeAnimation.new()
		clip.animation = "extra/tirar" + sufijo
		raiz.add_node("p_tira" + sufijo, clip)
		var tiro := AnimationNodeOneShot.new()
		tiro.fadein_time = 0.05
		tiro.fadeout_time = 0.22
		_de_cintura_arriba(tiro, ap.get_animation("extra/tirar" + sufijo), sk)
		raiz.add_node("tira" + sufijo, tiro)
		raiz.connect_node("tira" + sufijo, 0, "apunta" + sufijo)
		raiz.connect_node("tira" + sufijo, 1, "p_tira" + sufijo)
		antes = "tira" + sufijo
	var trago := AnimationNodeAnimation.new()
	trago.animation = "extra/beber"
	raiz.add_node("p_beber", trago)
	var bebe := AnimationNodeOneShot.new()
	bebe.fadein_time = 0.12
	bebe.fadeout_time = 0.2
	_de_cintura_arriba(bebe, ap.get_animation("extra/beber"), sk)
	raiz.add_node("beber", bebe)
	raiz.connect_node("beber", 0, antes)
	raiz.connect_node("beber", 1, "p_beber")
	raiz.connect_node("output", 0, "beber")
	arbol = AnimationTree.new()
	inst.add_child(arbol)
	arbol.anim_player = arbol.get_path_to(ap)
	arbol.tree_root = raiz
	arbol.active = true


## Derribada: se levanta con la animación "anim" (una de las levantarse_* del .glb). false si no la trae.
func levantarse(anim: StringName) -> bool:
	var raiz := arbol.tree_root as AnimationNodeBlendTree
	if anim == &"" or not raiz.has_node("a_levantarse"):
		return false
	(raiz.get_node("a_levantarse") as AnimationNodeAnimation).animation = anim
	estado("levantarse")
	return true


func estado(nombre: String) -> void:
	actual = nombre
	_t_estado = 0.0
	arbol.set("parameters/estado/transition_request", nombre)


## Colgado y yendo de lado: el ritmo de la animación (lo que avanza el cuerpo entre lo que avanza ella en un ciclo).
func ritmo_lateral(escala: float) -> void:
	arbol.set("parameters/a_%s/scale" % actual, escala)


func saltar() -> void:
	_despegado = false
	estado("saltar")


func caer() -> void:
	estado("caer")


func aterrizar(despues := "reposo") -> void:
	_despues = despues
	estado("aterrizar")


func volar(si: bool) -> void:
	_cancelar_tiro()
	_poner_escoba(si)
	if si:
		estado("volar")
	elif actual in ["volar", "montar", "desmontar"]:
		estado("reposo")


# false si no está en el suelo o tiene una poción a medio lanzar. El juego la para antes de llamar
func subir() -> bool:
	if lanzando() or not (actual == "suelo" or actual in VELOCIDADES):
		return false
	estado("montar")
	return true


# false si no va volando o tiene una poción a medio lanzar. El juego la baja a ras de suelo antes de llamar
func bajar() -> bool:
	if lanzando() or actual != "volar":
		return false
	estado("desmontar")
	return true


func lanzando() -> bool:
	return _tiro >= 0.0


# false si ya está lanzando o está subiendo o bajando de la escoba
func lanzar(tipo: String, objetivo: Vector3) -> bool:
	if lanzando() or actual in ["montar", "desmontar"] or not botellas.has(tipo):
		return false
	_tipo = tipo
	_objetivo = objetivo
	_tiro = 0.0
	_soltada = false
	_gesto = "tiro_volando" if actual == "volar" else "tiro"
	arbol.set("parameters/%s/request" % _gesto, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	return true


func _cancelar_tiro() -> void:
	if not lanzando():
		return
	arbol.set("parameters/%s/request" % _gesto, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	botellas[_tipo].nodo.visible = false
	_tiro = -1.0


func mostrar_escoba(si: bool) -> void:
	_se_puede_ver = si
	escoba.visible = _puesta and si


func _poner_escoba(si: bool) -> void:
	_puesta = si
	escoba.visible = si and _se_puede_ver
	capsula_escoba.position_offset = capsula_sitio if si else Vector3(0, -100, 0)


func _process(delta: float) -> void:
	if arbol == null:
		return
	_t_estado += delta
	for nombre in _pesos:
		var quiere := 1.0 if _apunta and (actual == "volar") == (nombre == "apunta_volando") else 0.0
		_pesos[nombre] = move_toward(_pesos[nombre], quiere, delta / 0.18)
		arbol.set("parameters/%s/blend_amount" % nombre, smoothstep(0.0, 1.0, _pesos[nombre]))
	if actual == "saltar":
		if not _despegado and _t_estado >= SALTO_DESPEGUE:
			_despegado = true
			despegue.emit()
		if _t_estado >= SALTO_FIN:
			caer()
	elif actual == "aterrizar" and _t_estado >= ATERRIZAJE_FIN:
		estado(_despues)
	elif actual == "montar":
		if not _puesta and _t_estado >= ESCOBA_APARECE:
			_poner_escoba(true)
		if _t_estado >= MONTAR_FIN:
			estado("volar")
			montada.emit()
	elif actual == "desmontar" and _t_estado >= DESMONTAR_FIN:
		_poner_escoba(false)
		estado("reposo")
		desmontada.emit()
	if _tiro >= 0.0:
		_tiro += delta
		var botella: Node3D = botellas[_tipo].nodo
		if not _soltada:
			botella.visible = _tiro >= TIRO_AGARRA
			if _tiro >= TIRO_SUELTA:
				_soltar(botella)
		if _tiro >= TIRO_FIN:
			_tiro = -1.0


func _soltar(botella: Node3D) -> void:
	_soltada = true
	botella.visible = false
	var p := Pocion.new()
	p.tipo = _tipo
	p.suelo = suelo
	p.add_child(botellas[_tipo].escena.instantiate())
	inst.get_parent().add_child(p)
	p.global_transform = botella.global_transform.orthonormalized()
	p.lanzar_a(_objetivo)
	p.rota.connect(func(t, pos, n): pocion_rota.emit(t, pos, n))
	pocion_lanzada.emit(_tipo)
