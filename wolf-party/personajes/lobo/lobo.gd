class_name Lobo
extends Personaje
## El lobo (modelo de juego lobo_v41 del repo Lobo, con sus 9 animaciones). El movimiento y el salto son los de
## Personaje; aquí van sus animaciones, el zarpazo y el rugido.
##
##   accion_principal: zarpazo (alterna brazo derecho / izquierdo) · accion_secundaria: rugir
##   arma_siguiente / arma_anterior (rueda, cruceta): cambiar de skin (nueve prendas, ver skins.gd)
##   en el aire, contra un canto o el alero de un tejado: se agarra solo (Personaje, «bordillos»). Colgado, Espacio / A
##   sube y Ctrl / B suelta; en el canto ni zarpazos ni rugidos (las dos manos agarradas)
## El Lobo albino (personajes/lobo_albino) es esta misma escena con pelaje = albino (pelaje.gd).
##
## Las animaciones del .glb son "en el sitio": el script mueve el cuerpo y el AnimationTree (montado en código en
## _crear_arbol) pone la pose. En el juego, el árbol se puede ver en Remoto > Lobo > AnimationTree.
##
##   output <- accion (OneShot) <- estados (máquina de estados)
##                     ^ shot: accion_tipo (rugir | zarpazo_izq | zarpazo_der)
##   estados:  suelo (ver Marchas) · saltar · saltar_carrera · caer (bucle) · pisar_suelo · aturdido (bucle) ·
##             agarrarse · colgado (bucle) · subir · encaramarse
## Acciones: quieto, de cuerpo entero (y no te mueves hasta que acaban); moviéndote, solo de cintura para arriba.

signal golpe(posicion: Vector3)   ## un zarpazo llega a su punto de golpe
signal rugido(posicion: Vector3)  ## el rugido llega a su punto más fuerte

# Zancada (m por ciclo, dos pasos) de cada ciclo: pipeline/animaciones.py, GAITS. Velocidad = zancada / duración:
# andar 1,55 m/s, trotar 3,6 m/s, correr 6 m/s (export/lobo_v41/informe.json).
const ZANCADA := {&"andar": 1.55, &"trotar": 2.40, &"correr": 3.60}
const ACCIONES: Array[StringName] = [&"rugir", &"zarpazo_izq", &"zarpazo_der"]

const SALTO_IMPULSO_S := 0.4        # saltar: los cascos dejan el suelo (informe.json, impulso_s)
const SALTO_CARRERA_DESDE := 0.3    # salto con carrerilla: se empieza aquí, sin la preparación agachado
const ZARPAZO_GOLPE_S := 0.5        # zarpazo_*: las garras cruzan por delante (informe.json, golpe_s)
const RUGIDO_FUERTE_S := 0.6        # rugir: boca abierta del todo
const RESPIRAR_HASTA_S := 1.0 / 3.0 # rugir: fin de "coger aire" (fotograma 10); el reposo respira hacia esa pose

# Aturdido (ver Mareo): pesado, con los brazos colgando, la boca abierta y las orejas gachas
const MAREO := {"periodo": 2.1, "baja": 0.07, "abre": 0.05, "vaiven": 0.05, "encorva": 16.0, "tronco": 8.0, "cabeza": 15.0,
	"brazos": 14.0, "separa": 4.0, "codos": 10.0, "boca": 9.0, "orejas": 24.0}

# Fundido al entrar en cada estado de la máquina de estados (s)
const FUNDIDO := {&"suelo": 0.3, &"aturdido": 0.18, &"saltar": 0.12, &"saltar_carrera": 0.15, &"caer": 0.3, &"pisar_suelo": 0.06,
	&"agarrarse": 0.08, &"colgado": 0.15, &"subir": 0.1, &"encaramarse": 0.1,
	&"colgado_lateral_der": 0.12, &"colgado_lateral_izq": 0.12, &"levantarse": 0.0}
## Las medidas de sus animaciones de los cantos (lobo-characters, pipeline/bordillos.py; export/lobo_v41/informe.json)
const BORDILLOS := {"pared_m": 0.52, "canto_m": 2.08, "encaramarse_canto_m": 1.05, "arriba_m": 0.62, "radio_capsula_m": 0.5,
	"lateral_anim_m_s": 0.6667}   # y a lo que avanzan por el canto sus animaciones colgado_lateral_der / _izq (una vuelta: 0,4 m en 0,6 s)
## Su ragdoll (Ragdoll.activar): es grande y pesado, y con los límites de un humano normal se doblaba por la espalda y
## acababa hecho un ovillo. Columna y cuello más rígidos, y los giros se frenan más.
const RAGDOLL := {
	"Spine": {"cono": [12.0, 10.0]}, "Chest": {"cono": [12.0, 10.0]}, "UpperChest": {"cono": [12.0, 10.0]},
	"Neck": {"cono": [25.0, 20.0]}, "amortiguacion": 3.0,
}
const ACCION_FUNDIDO_ENTRADA := 0.15
const ACCION_FUNDIDO_SALIDA := 0.3

@export_group("Golpes")
@export var danio_zarpazo := 45.0       ## el que más daño hace de todos
@export var danio_rugido := 10.0        ## a quemarropa; menos cuanto más lejos (empuja mucho)
@export var aturdimiento_rugido := 3.0  ## s que deja aturdido a todo el que lo oye cerca (a 6 m o menos), esté cerca o lejos

@export_group("Aspecto")
## Colores del pelo, la piel y los ojos (LoboPelaje.PELAJES): "normal" o "albino" (el Lobo albino, su propio personaje).
@export var pelaje: StringName = &"normal":
	set(v):
		pelaje = v
		if is_node_ready():
			_poner_skin(skin)

@export_group("Animación")
@export var respiracion_periodo := 3.4  ## s
@export var respiracion_amplitud := 0.35 ## fracción de "coger aire" del rugido

var arbol: AnimationTree
var fisica_paquete: FisicaPaquete
var fisica_carne: FisicaCarne
var fisica_perneras: FisicaPerneras
var reproduccion: AnimationNodeStateMachinePlayback
var estela: EstelaGarras             ## la de las garras al dar el zarpazo
var _accion_nodo: AnimationNodeOneShot

var accion: StringName = &""       # acción en curso ("" = ninguna)
var accion_cuerpo_entero := false
var _accion_t := 0.0
var _accion_duracion := 0.0
var _accion_efecto_hecho := false
var _accion_pendiente: StringName = &""
var _pendiente_t := 0.0
var _siguiente_der := true
var _levantandose := -1.0             # levantándose del derribo (levantarse_anim, que dura levantarse_s)
var _duraciones := {}


func _preparar_modelo() -> void:
	ragdoll_ajustes = RAGDOLL
	marchas = Marchas.new(anim_player, ZANCADA)
	_montar_fisica()
	_crear_animaciones_extra()
	_crear_arbol()
	estela = EstelaGarras.new(self, modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D)
	add_child(estela)                           # después del árbol: lee la pose ya puesta
	golpe.connect(func(_p: Vector3) -> void: sacudida.emit(0.025, 0.25))
	rugido.connect(func(_p: Vector3) -> void: sacudida.emit(0.06, 1.0))


## Skins: las de la ficha (las de LoboSkins); sin ficha (o &""), el calzoncillo. Con el pelaje del Lobo (LoboPelaje).
func _poner_skin(s: StringName) -> void:
	var cual := s if LoboSkins.SKINS.has(s) else &"calzon"
	LoboSkins.poner(modelo, cual, pelaje)
	_ajustar_fisica(cual)


## La física de las patas anchas solo trabaja con las prendas que las tienen, y las nalgas van más sueltas con las que las
## dejan al aire.
func _ajustar_fisica(cual: StringName) -> void:
	if fisica_carne:
		fisica_carne.soltura = LoboSkins.SOLTURA.get(cual, 1.0)
	if fisica_perneras:
		fisica_perneras.active = LoboSkins.PERNERAS.has(cual)
		fisica_perneras.reiniciar()


# --- preparación -------------------------------------------------------------------------------------------------

## Física del paquete, de las nalgas y de las patas anchas del bóxer (fisica_*.gd): modificadores del esqueleto que van
## encima de las animaciones.
func _montar_fisica() -> void:
	var esqueleto := modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	fisica_paquete = FisicaPaquete.new()
	fisica_paquete.name = "FisicaPaquete"
	esqueleto.add_child(fisica_paquete)
	fisica_carne = FisicaCarne.new()
	fisica_carne.name = "FisicaCarne"
	esqueleto.add_child(fisica_carne)
	fisica_perneras = FisicaPerneras.new()
	fisica_perneras.name = "FisicaPerneras"
	esqueleto.add_child(fisica_perneras)
	_ajustar_fisica(skin)


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if not controlable:
		return
	for par in [[&"arma_siguiente", 1], [&"arma_anterior", -1]]:
		if _recien_pulsada(event, par[0]):
			cambiar_skin(par[1])
	elegir_skin(_numero_pulsado(event))


## Tres animaciones que el .glb no trae, hechas con las suyas (biblioteca "extra" del AnimationPlayer):
##   reposo:          la pose de pie con la que empiezan todas las acciones, respirando (va y viene hacia el
##                    "coger aire" del rugido).
##   saltar_carrera:  saltar desde SALTO_CARRERA_DESDE (con carrerilla no se agacha antes).
##   aturdido:        la de reposo, tambaleándose (ver Mareo).
func _crear_animaciones_extra() -> void:
	var lib := AnimationLibrary.new()
	lib.add_animation(&"reposo", Clips.respirar(anim_player.get_animation(&"rugir"), 0.0, RESPIRAR_HASTA_S,
		respiracion_periodo, respiracion_amplitud))
	lib.add_animation(&"saltar_carrera", Clips.recortar(anim_player.get_animation(&"saltar"), SALTO_CARRERA_DESDE))
	lib.add_animation(&"aturdido", Mareo.crear(lib.get_animation(&"reposo"),
		modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D, MAREO))
	anim_player.add_animation_library(&"extra", lib)
	for n in [&"saltar", &"caer", &"pisar_suelo"] + ACCIONES:
		_duraciones[n] = anim_player.get_animation(n).length
	_duraciones[&"saltar_carrera"] = lib.get_animation(&"saltar_carrera").length


func _nodo_anim(nombre: StringName) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = nombre
	return a


func _crear_arbol() -> void:
	var suelo := marchas.crear_arbol(&"extra/reposo")

	# estados: suelo y aire, todos conectados entre sí (travel() va directo con el fundido del estado destino)
	var estados := AnimationNodeStateMachine.new()
	estados.add_node(&"suelo", suelo, Vector2(300, 100))
	estados.add_node(&"saltar", _nodo_anim(&"saltar"), Vector2(600, 0))
	estados.add_node(&"saltar_carrera", _nodo_anim(&"extra/saltar_carrera"), Vector2(600, 200))
	estados.add_node(&"caer", _nodo_anim(&"caer"), Vector2(900, 100))
	estados.add_node(&"pisar_suelo", _nodo_anim(&"pisar_suelo"), Vector2(600, 350))
	estados.add_node(&"aturdido", _nodo_anim(&"extra/aturdido"), Vector2(300, 350))
	for i in 4:
		var e: StringName = [&"agarrarse", &"colgado", &"subir", &"encaramarse"][i]
		estados.add_node(e, _nodo_anim(e), Vector2(1200, 100 * i))
	for i in 2:                                  # de lado por el canto: a la velocidad a la que va el cuerpo (ver _poner_estado)
		var e: StringName = [&"colgado_lateral_der", &"colgado_lateral_izq"][i]
		var ritmo := AnimationNodeBlendTree.new()
		var marcha := AnimationNodeTimeScale.new()
		ritmo.add_node(&"anim", _nodo_anim(e), Vector2(0, 0))
		ritmo.add_node(&"ritmo", marcha, Vector2(250, 0))
		ritmo.connect_node(&"ritmo", 0, &"anim")
		ritmo.connect_node(&"output", 0, &"ritmo")
		estados.add_node(e, ritmo, Vector2(1500, 100 * i))
	# levantarse del derribo: la animación la elige Derribo según cómo ha quedado el ragdoll (_derribar)
	estados.add_node(&"levantarse", _nodo_anim(&"levantarse_boca_arriba"), Vector2(300, 550))
	var nombres: Array[StringName] = [&"suelo", &"saltar", &"saltar_carrera", &"caer", &"pisar_suelo", &"aturdido",
		&"agarrarse", &"colgado", &"subir", &"encaramarse", &"colgado_lateral_der", &"colgado_lateral_izq", &"levantarse"]
	for a in nombres:
		for b in nombres:
			if a == b:
				continue
			var transicion := AnimationNodeStateMachineTransition.new()
			transicion.xfade_time = FUNDIDO[b]
			estados.add_transition(a, b, transicion)
	var inicio := AnimationNodeStateMachineTransition.new()
	inicio.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	estados.add_transition(&"Start", &"suelo", inicio)

	# acciones por encima: OneShot con filtro de cintura para arriba (se activa solo si te mueves)
	var raiz := AnimationNodeBlendTree.new()
	raiz.add_node(&"estados", estados, Vector2(0, 0))
	var tipo := AnimationNodeTransition.new()
	tipo.input_count = ACCIONES.size()
	for i in ACCIONES.size():
		tipo.set_input_name(i, ACCIONES[i])
		raiz.add_node(ACCIONES[i], _nodo_anim(ACCIONES[i]), Vector2(0, 200 + 140 * i))
	raiz.add_node(&"accion_tipo", tipo, Vector2(300, 300))
	for i in ACCIONES.size():
		raiz.connect_node(&"accion_tipo", i, ACCIONES[i])
	_accion_nodo = AnimationNodeOneShot.new()
	_accion_nodo.fadein_time = ACCION_FUNDIDO_ENTRADA
	_accion_nodo.fadeout_time = ACCION_FUNDIDO_SALIDA
	var esqueleto := modelo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ruta_esqueleto := String(modelo.get_path_to(esqueleto))
	for b in esqueleto.get_bone_count():
		var hueso := esqueleto.get_bone_name(b)
		if hueso in ["Root", "Hips"] or hueso.contains("Leg") or hueso.contains("Foot") or hueso.contains("Toes"):
			continue
		_accion_nodo.set_filter_path(NodePath(ruta_esqueleto + ":" + hueso), true)
	raiz.add_node(&"accion", _accion_nodo, Vector2(600, 0))
	raiz.connect_node(&"accion", 0, &"estados")
	raiz.connect_node(&"accion", 1, &"accion_tipo")
	raiz.connect_node(&"output", 0, &"accion")

	arbol = AnimationTree.new()
	arbol.name = "AnimationTree"
	arbol.tree_root = raiz
	add_child(arbol)
	arbol.anim_player = arbol.get_path_to(anim_player)
	arbol.root_node = arbol.get_path_to(modelo)  # las pistas son "Lobo_Esqueleto/Skeleton3D:<hueso>" desde el modelo
	arbol.root_motion_track = pista_raiz()       # subir y encaramarse: el que sube es el cuerpo (Personaje._subiendo)
	arbol.active = true
	reproduccion = arbol.get(&"parameters/estados/playback")
	reproduccion.start(&"suelo")
	_animar_marchas(0.0)
	arbol.advance(0.0)  # pose de reposo desde el primer fotograma (si no, se ve un instante la T-pose)


# --- lo que pide Personaje --------------------------------------------------------------------------------------

func _poner_estado(estado: StringName) -> void:
	if _levantandose >= 0.0:                     # acaba de levantarse antes (_levantandose_paso)
		return
	if estado.begins_with("colgado_lateral"):    # el ciclo avanza lo que el cuerpo: más lento o más rápido según su velocidad
		arbol.set("parameters/estados/%s/ritmo/scale" % estado, velocidad_lateral() / float(BORDILLOS.lateral_anim_m_s))
	if estado == &"subir":                       # empieza en la pose de colgado: ya, sin esperar al viaje de la máquina
		reproduccion.start(estado)               # (si no, el esqueleto va por detrás del cuerpo y las manos se despegan)
	else:
		reproduccion.travel(estado)


func _animar_marchas(v: float) -> void:
	marchas.actualizar(arbol, "parameters/estados/suelo/", v)


func _salto(con_carrerilla: bool) -> Array:
	if con_carrerilla:
		return [&"saltar_carrera", SALTO_IMPULSO_S - SALTO_CARRERA_DESDE]
	return [&"saltar", SALTO_IMPULSO_S]


func _salto_acabado() -> bool:
	return _salto_t + (SALTO_CARRERA_DESDE if _salto_con_carrerilla else 0.0) >= _duraciones[&"saltar"] - 0.05


func _duracion_aterrizaje() -> float:
	return _duraciones[&"pisar_suelo"] - FUNDIDO[&"suelo"]


func _grueso() -> float:
	return 0.20


func _datos_trepar() -> Dictionary:
	return BORDILLOS


## Al agarrarse corta el zarpazo o el rugido: con las dos manos en el canto no puede.
func _al_agarrarse() -> void:
	_accion_pendiente = &""
	if accion != &"":
		accion = &""
		arbol.set(&"parameters/accion/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)


func _physics_process(delta: float) -> void:
	super(delta)
	_arbol_en_bordillo(arbol, delta)
	_levantandose_paso(delta)


## Derribado (si): corta el zarpazo o el rugido. Al levantarse (no): la animación que mejor le va a cómo ha quedado el
## ragdoll (Personaje.levantarse_anim), desde su primer fotograma; mientras dura no se mueve ni ataca.
func _derribar(si: bool) -> void:
	if si:
		_al_agarrarse()
		_levantandose = -1.0
		return
	var nodo := (arbol.tree_root as AnimationNodeBlendTree).get_node(&"estados") as AnimationNodeStateMachine
	if levantarse_anim == &"" or nodo == null or not nodo.has_node(&"levantarse"):
		return
	(nodo.get_node(&"levantarse") as AnimationNodeAnimation).animation = levantarse_anim
	reproduccion.start(&"levantarse")
	_levantandose = 0.0


func _levantandose_paso(delta: float) -> void:
	if _levantandose < 0.0:
		return
	_levantandose += delta
	if _levantandose >= levantarse_s or esta_derribado():
		_levantandose = -1.0
		reproduccion.travel(&"suelo" if estado_anim == &"" else estado_anim)


func _bloqueado() -> bool:
	if _levantandose >= 0.0:
		return true
	if accion != &"" and accion_cuerpo_entero and _accion_t < _accion_duracion - ACCION_FUNDIDO_SALIDA:
		return true
	return super()


func _antes_de_moverse(delta: float) -> void:
	_actualizar_accion(delta)


func _accion_pulsada(cual: StringName) -> void:
	if cual == &"accion_principal":
		_pedir_accion(&"zarpazo_der" if _siguiente_der else &"zarpazo_izq")
		_siguiente_der = not _siguiente_der
	else:
		_pedir_accion(&"rugir")


func info() -> String:
	var txt := super() + "\n"
	if accion != &"":
		txt += "acción: %s (%s)  %.2f / %.2f s" % [accion, "cuerpo entero" if accion_cuerpo_entero else "torso",
			_accion_t, _accion_duracion]
	else:
		txt += "acción: -"
	return txt


# --- acciones ------------------------------------------------------------------------------------------------------

func _pedir_accion(nombre: StringName) -> void:
	if _puede_empezar_accion():
		_lanzar_accion(nombre)
	else:
		_accion_pendiente = nombre  # se guarda un momento, para encadenar
		_pendiente_t = 0.4


func _puede_empezar_accion() -> bool:
	return not en_bordillo() and _levantandose < 0.0 and (accion == &"" or _accion_t >= _accion_duracion - ACCION_FUNDIDO_SALIDA)


# la empieza aquí y en las copias (quieto o no lo decide el dueño, que es quien sabe si se está moviendo)
func _lanzar_accion(nombre: StringName) -> void:
	en_todos(&"_empezar_accion", [nombre, fase == Fase.SUELO and rapidez < 0.35 and not _hay_entrada])


func metodos_red() -> Array[StringName]:
	return [&"_empezar_accion"]


## Lo que lo delata si lo ven (ReglasPartida).
func habilidades_red() -> Array[StringName]:
	return [&"_empezar_accion"]


func info_red() -> String:
	return "accion=%s" % accion


func _empezar_accion(nombre: StringName, quieto: bool) -> void:
	_accion_nodo.filter_enabled = not quieto
	arbol.set(&"parameters/accion_tipo/transition_request", String(nombre))
	arbol.set(&"parameters/accion/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	accion = nombre
	accion_cuerpo_entero = quieto
	_accion_t = 0.0
	_accion_duracion = _duraciones[nombre]
	_accion_efecto_hecho = false
	estela.empezar(nombre)
	if nombre == &"rugir":     # crece hasta la boca abierta del todo (RUGIDO_FUERTE_S)
		sonar(&"rugido", global_position + Vector3.UP * 1.8, 0.0, true, true)


func _actualizar_accion(delta: float) -> void:
	if accion != &"":
		_accion_t += delta
		if not _accion_efecto_hecho:
			if accion == &"rugir" and _accion_t >= RUGIDO_FUERTE_S:
				_accion_efecto_hecho = true
				_onda_rugido()
			elif accion != &"rugir" and _accion_t >= ZARPAZO_GOLPE_S:
				_accion_efecto_hecho = true
				_golpe_zarpazo(accion == &"zarpazo_der")
		if _accion_t >= _accion_duracion:
			accion = &""
	if _accion_pendiente != &"":
		_pendiente_t -= delta
		if _pendiente_t <= 0.0:
			_accion_pendiente = &""
		elif _puede_empezar_accion():
			_lanzar_accion(_accion_pendiente)
			_accion_pendiente = &""


## Corta el zarpazo o el rugido que estuviera dando.
func aturdir(s: float) -> void:
	super(s)
	if esta_aturdido():
		_accion_pendiente = &""
		if accion != &"":
			accion = &""
			arbol.set(&"parameters/accion/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


## Zarpazo: empuja lo que haya delante, en el sentido del barrido (el brazo derecho cruza hacia la izquierda).
func _golpe_zarpazo(brazo_derecho: bool) -> void:
	var frente := modelo.global_basis.z.normalized()
	var izquierda := modelo.global_basis.x.normalized()  # +X del modelo = izquierda del personaje
	var barrido := izquierda if brazo_derecho else -izquierda
	var centro := global_position + frente * 1.1 + Vector3.UP * 1.2
	golpe.emit(centro)
	sonar(&"zarpazo", centro, 0.0, true)
	for par in golpeables_cerca(global_position, 3.0):
		var n: Node3D = par[0]
		var d := n.global_position - global_position
		d.y = 0.0
		if d.length() < 2.6 and d.normalized().dot(frente) > 0.2:
			golpear(n, danio_zarpazo, frente * 9.0 + barrido * 4.0 + Vector3.UP * 4.5)
	# los objetos del mapa no los puede recoger, pero los rompe (Hallazgo, Azada)
	for n: Node3D in get_tree().get_nodes_in_group(&"rompibles"):
		var d := n.global_position - global_position
		var alto := d.y
		d.y = 0.0
		if d.length() < 2.2 and alto > -1.0 and alto < 2.2 and (d.length() < 0.5 or d.normalized().dot(frente) > 0.2):
			golpear(n, danio_zarpazo, Vector3.ZERO)
	for cuerpo in get_tree().get_nodes_in_group(&"empujable"):
		var rb := cuerpo as RigidBody3D
		if rb == null:
			continue
		var d := rb.global_position - global_position
		d.y = 0.0
		if d.length() < 2.6 and d.normalized().dot(frente) > 0.2:
			empujar(rb, (frente * 5.0 + barrido * 3.0 + Vector3.UP * 3.0) * rb.mass)


## Rugido: onda que empuja lo que haya cerca, más cuanto más cerca, y lo deja aturdido aturdimiento_rugido s (igual a
## cualquier distancia dentro del alcance; el escudo de Baltasar lo para, como cualquier aturdimiento).
func _onda_rugido() -> void:
	rugido.emit(global_position + Vector3.UP * 1.8)
	sonar(&"rugido_onda", global_position + Vector3.UP * 1.2, 0.0, true)
	for par in golpeables_cerca(global_position, 6.0):
		var n: Node3D = par[0]
		var d := n.global_position - global_position
		d.y = 0.0
		var dist := maxf(d.length(), 0.01)
		var k := 1.0 - dist / 6.0
		golpear(n, danio_rugido * k, d / dist * 9.0 * k + Vector3.UP * 3.0 * k, aturdimiento_rugido)
	for cuerpo in get_tree().get_nodes_in_group(&"empujable"):
		var rb := cuerpo as RigidBody3D
		if rb == null:
			continue
		var d := rb.global_position - global_position
		d.y = 0.0
		var dist := d.length()
		if dist < 6.0 and dist > 0.01:
			var fuerza := (1.0 - dist / 6.0) * 6.0
			empujar(rb, (d / dist * fuerza + Vector3.UP * fuerza * 0.4) * rb.mass)


func recolocar(donde: Transform3D) -> void:
	_levantandose = -1.0
	super(donde)
