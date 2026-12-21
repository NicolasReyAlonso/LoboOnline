class_name PapaNoel
extends Personaje
## Papá Noel (modelo de juego papanoel_v14 del repo lobo-characters). El movimiento y el salto son los de Personaje;
## aquí van su montaje (barba, gorro y faldón con física, skins), sus animaciones y la pelea, que es de boxeo:
##
##   clic izq. / RT   combo de tres puñetazos: izquierda, derecha y gancho de izquierda (pulsando seguido se encadenan)
##   clic der. / LT   cubrirse (mantenido): los golpes que vienen de frente hacen mucho menos daño y casi no empujan,
##                    y los que aturden (la azada del elfo) no lo aturden.
##                    Si el golpe llega nada más cubrirse (ventana_parry) es un parry: no hace nada y quien lo ha dado
##                    cuerpo a cuerpo sale empujado y se queda aturdido un momento
##   R / X            beberse una poción de vitalidad (las recoge por las casas, como la bruja; ver Bebedor)
##   rueda / cruceta  cambiar de skin (sin camisa, chaqueta)
##   en el aire, contra un canto: se agarra solo (Personaje, «bordillos»). Colgado, Espacio / A sube y Ctrl / B suelta.
##                    En el canto ni pega ni se cubre (las dos manos agarradas)
##
## Cubierto se anda hacia cualquier lado mirando hacia donde mira la cámara: las piernas van hacia donde se va (o de
## espaldas) y el tronco se contragira (comun/torso.gd). Pegar parado es de cuerpo entero, con un paso adelante; en
## movimiento, de cintura para arriba.
##
## Árbol de animación (montado en _crear_arbol):
##   output <- arriba (Blend2, Spine y lo que cuelga) <- piernas (Blend2, cadera y piernas) <- estados (suelo, saltar,
##                          ^ pelea_arriba                        ^ pelea_piernas              caer, aterrizar, caerse...)
## pelea_arriba y pelea_piernas van siempre a la vez con la misma animación; parado cuentan las dos.

signal punetazo(cual: int, posicion: Vector3, alcanzados: Array)          ## cada golpe del combo (1, 2, 3) al llegar
signal golpe_parado(posicion: Vector3, autor: Node)                       ## encajado con la guardia
signal parry_hecho(posicion: Vector3, autor: Node)                        ## los tres, para colgar efectos y sonidos

const Montaje = preload("montaje.gd")
const Torso = preload("res://comun/torso.gd")
const MODELO := "res://personajes/papanoel/modelo"

# tiempos (s) y velocidades (m/s) de papanoel/export/papanoel_v14/informe.json en lobo-characters
const VELOCIDADES := {&"andar": 0.983, &"trotar": 2.3, &"correr": 3.9}    ## sin que patinen los pies
const SALTO_DESPEGUE := 0.30
const SALTO_FIN := 0.567
const ATERRIZAJE_FIN := 0.633
const GOLPES := ["golpe_1", "golpe_2", "golpe_3"]
const IMPACTO := {"golpe_1": 0.17, "golpe_2": 0.20, "golpe_3": 0.27}
const ENCADENA := {"golpe_1": 0.26, "golpe_2": 0.31, "golpe_3": 0.52}     ## desde aquí sale el siguiente o se puede cubrir
const DESPUES := {"golpe_1": "recoger", "golpe_2": "recoger", "golpe_3": "recoger", "recoger": "",
	"guardia_entrar": "guardia", "guardia_golpe": "guardia", "parry": "guardia", "guardia_salir": ""}
const EN_GUARDIA := ["guardia_entrar", "guardia", "guardia_golpe", "parry"]

const ESTADOS := ["suelo", "saltar", "caer", "aterrizar", "caerse", "levantarse", "aturdido", "agarrarse", "colgado", "subir",
	"encaramarse", "colgado_lateral_der", "colgado_lateral_izq"]
## Aturdido (ver Mareo): grogui, como un boxeador tocado
const MAREO := {"periodo": 1.9, "baja": 0.075, "abre": 0.045, "vaiven": 0.05, "cadera": 6.0, "encorva": 14.0, "tronco": 11.0,
	"cabeza": 16.0, "brazos": 12.0, "separa": -9.0, "codos": 16.0}
const PELEA := ["golpe_1", "golpe_2", "golpe_3", "recoger", "guardia_entrar", "guardia", "guardia_golpe", "guardia_salir", "parry"]

@export_group("Golpes")
@export var danio_1 := 14.0             ## directo de izquierda
@export var danio_2 := 16.0             ## directo de derecha
@export var danio_3 := 26.0             ## gancho de izquierda
@export var empuje_1 := 2.0             ## m/s: poco en los dos primeros, para que el siguiente llegue
@export var empuje_2 := 2.5
@export var empuje_3 := 8.0
@export var alcance := 1.9              ## m, de centro a centro
@export var angulo_golpe := 60.0        ## grados a cada lado del frente
@export var avance_golpe := 2.0         ## m/s que se echa adelante con cada golpe, parado

@export_group("Guardia")
@export var guardia_danio := 0.2        ## fracción del daño que pasa estando cubierto
@export var guardia_empuje := 0.35      ## y del empujón
@export var angulo_guardia := 75.0      ## grados a cada lado del frente que cubre
@export var ventana_parry := 0.2        ## s desde que se pulsa en los que un golpe es parry
@export var espera_parry := 0.5         ## s entre pulsaciones para que vuelva a haber parry (no vale machacar el botón)
@export var parry_aturde := 0.9         ## s que se queda aturdido quien pega
@export var parry_empuje := 5.0         ## m/s hacia atrás
@export var parry_cerca := 3.2          ## m: más lejos (cartas, tiros) solo se desvía

var montaje: Dictionary
var torso := Torso.new()
var bebedor := Bebedor.new()            ## las pociones de vitalidad que lleva, y beberlas
var vela := false                       ## ha recogido una vela (lo salva de noche fuera de la cama: Fase 3)
var arbol: AnimationTree
var pelea := ""                         ## "" o la animación de PELEA en curso
var golpe_n := 0                        ## el último golpe del combo (0: ninguno)

var _t := 0.0                           # s dentro de "pelea"
var _golpeado_ya := false
var _cuerpo_entero := false             # el golpe en curso empezó parado: piernas también
var _pendiente := 0.0                   # s que se recuerda el último clic, para encadenar
var _desde_guardia := INF               # s desde que se pulsó cubrirse
var _vale_parry := false
var _cubrirse_antes := false
var _arriba := 0.0
var _abajo := 0.0
var _piernas := 0.0
var _de_espaldas := false
var _levantandose := -1.0
var _pista_cadera := {}


func _preparar_modelo() -> void:
	var zancadas := {}
	for m in Marchas.NOMBRES:
		zancadas[m] = VELOCIDADES[m] * anim_player.get_animation(m).length
	marchas = Marchas.new(anim_player, zancadas)
	montaje = Montaje.montar(modelo, MODELO)
	torso.name = "Torso"
	montaje.esqueleto.add_child(torso)
	montaje.esqueleto.move_child(torso, 0)          # antes que los ojos y las físicas
	var lib := AnimationLibrary.new()
	lib.add_animation(&"aturdido", Mareo.crear(anim_player.get_animation(&"reposo"), montaje.esqueleto, MAREO))
	anim_player.add_animation_library(&"extra", lib)
	bebedor.preparar(anim_player, montaje.esqueleto, &"golpe_2", IMPACTO["golpe_2"], 1.2)   # con el puño derecho cerrado
	_crear_arbol()


## Skins: las de la ficha (base, chaqueta); sin ficha (o &""), sin camisa.
func _poner_skin(s: StringName) -> void:
	Montaje.skin(montaje, s)


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if not controlable:
		return
	for par in [[&"arma_siguiente", 1], [&"arma_anterior", -1]]:
		if _recien_pulsada(event, par[0]):
			cambiar_skin(par[1])
	elegir_skin(_numero_pulsado(event))
	if event.is_action_pressed(&"recargar") and puede_beber():
		en_todos(&"_empezar_a_beber")


# --- árbol de animación -------------------------------------------------------------------------------------------

# filtra un nodo de mezcla a "Spine" y lo que cuelga de él, o a lo demás (cadera y piernas)
func _filtrar(nodo: AnimationNode, de_cintura_arriba: bool) -> void:
	var sk: Skeleton3D = montaje.esqueleto
	nodo.filter_enabled = true
	for nombre in PELEA:
		var anim := anim_player.get_animation(nombre)
		for i in anim.get_track_count():
			var ruta := anim.track_get_path(i)
			var hueso := sk.find_bone(ruta.get_concatenated_subnames())
			var arriba := false
			while hueso >= 0:
				arriba = arriba or sk.get_bone_name(hueso) == "Spine"
				hueso = sk.get_bone_parent(hueso)
			if arriba == de_cintura_arriba:
				nodo.set_filter_path(ruta, true)


func _transicion(raiz: AnimationNodeBlendTree, nombre: String, animaciones: Array, fundido: float, prefijo: String) -> void:
	var cambio := AnimationNodeTransition.new()
	cambio.xfade_time = fundido
	cambio.allow_transition_to_self = true          # encajar un golpe tras otro
	for e in animaciones:
		cambio.add_input(e)
		if e == "suelo":
			raiz.add_node(prefijo + e, marchas.crear_arbol(&"reposo"))
		elif e.begins_with("colgado_lateral"):
			nodo_lateral(raiz, prefijo + e, e)
		else:
			var a := AnimationNodeAnimation.new()
			a.animation = "extra/aturdido" if e == "aturdido" else e
			raiz.add_node(prefijo + e, a)
	raiz.add_node(nombre, cambio)
	for i in animaciones.size():
		raiz.connect_node(nombre, i, prefijo + animaciones[i])


func _crear_arbol() -> void:
	var raiz := AnimationNodeBlendTree.new()
	_transicion(raiz, "estados", ESTADOS, 0.15, "e_")
	_transicion(raiz, "pelea_piernas", PELEA, 0.07, "p_")
	_transicion(raiz, "pelea_arriba", PELEA, 0.07, "a_")
	var piernas := AnimationNodeBlend2.new()
	_filtrar(piernas, false)
	raiz.add_node("piernas", piernas)
	raiz.connect_node("piernas", 0, "estados")
	raiz.connect_node("piernas", 1, "pelea_piernas")
	var arriba := AnimationNodeBlend2.new()
	_filtrar(arriba, true)
	raiz.add_node("arriba", arriba)
	raiz.connect_node("arriba", 0, "piernas")
	raiz.connect_node("arriba", 1, "pelea_arriba")
	raiz.connect_node("output", 0, bebedor.meter(raiz, "arriba", _filtrar.bind(true)))
	arbol = AnimationTree.new()
	arbol.name = "AnimationTree"
	modelo.add_child(arbol)
	arbol.anim_player = arbol.get_path_to(anim_player)
	arbol.root_motion_track = pista_raiz()          # subir y encaramarse: el que sube es el cuerpo (Personaje._subiendo)
	arbol.tree_root = raiz
	arbol.active = true
	arbol.set("parameters/arriba/blend_amount", 0.0)
	arbol.set("parameters/piernas/blend_amount", 0.0)
	# las transiciones necesitan un estado desde el principio: sin él no sacan nada y el esqueleto se queda en pose T
	arbol.set("parameters/estados/transition_request", "suelo")
	arbol.set("parameters/pelea_arriba/transition_request", "guardia")
	arbol.set("parameters/pelea_piernas/transition_request", "guardia")
	arbol.advance(0.0)
	for nombre in PELEA:
		var anim := anim_player.get_animation(nombre)
		for i in anim.get_track_count():
			if anim.track_get_type(i) == Animation.TYPE_ROTATION_3D and anim.track_get_path(i).get_concatenated_subnames() == "Hips":
				_pista_cadera[nombre] = i


# --- lo que pide Personaje --------------------------------------------------------------------------------------

func _poner_estado(estado: StringName) -> void:
	if esta_derribado() or _levantandose >= 0.0:
		return
	var e := "suelo"
	match estado:
		&"saltar": e = "saltar"
		&"caer": e = "caer"
		&"pisar_suelo": e = "aterrizar"
		&"aturdido", &"agarrarse", &"colgado", &"subir", &"encaramarse": e = String(estado)
		&"colgado_lateral_der", &"colgado_lateral_izq":
			e = String(estado)
			ritmo_lateral(arbol, "e_" + e)
	arbol.set("parameters/estados/transition_request", e)


func _animar_marchas(v: float) -> void:
	marchas.actualizar(arbol, "parameters/e_suelo/", v, -1.0 if _de_espaldas else 1.0)


func _salto(_con_carrerilla: bool) -> Array:
	return [&"saltar", SALTO_DESPEGUE]


func _salto_acabado() -> bool:
	return _salto_t >= SALTO_FIN - 0.03


## Las medidas de sus animaciones de los cantos, de montaje.json (las saca bordillos.py, en lobo-characters).
func _datos_trepar() -> Dictionary:
	return montaje.datos.get("bordillos", {})


## Al agarrarse deja el combo y la guardia de golpe: con las dos manos en el canto no se puede mezclar la pelea encima.
func _al_agarrarse() -> void:
	_pendiente = 0.0
	_poner_pelea("")
	_arriba = 0.0
	_abajo = 0.0
	arbol.set("parameters/arriba/blend_amount", 0.0)
	arbol.set("parameters/piernas/blend_amount", 0.0)


func _grueso() -> float:
	return 0.13


func _duracion_aterrizaje() -> float:
	return ATERRIZAJE_FIN - 0.22


## Pegando parado no se mueve hasta que el golpe ha llegado.
func _bloqueado() -> bool:
	return _levantandose >= 0.0 or (_cuerpo_entero and pelea in GOLPES and _t < ENCADENA[pelea]) or super()


func _physics_process(delta: float) -> void:
	_actualizar_pelea(delta)
	super(delta)
	Montaje.estela(montaje, velocity)
	_arbol_en_bordillo(arbol, delta)


# --- pelea ---------------------------------------------------------------------------------------------------------

func _poner_pelea(nombre: String) -> void:
	pelea = nombre
	_t = 0.0
	if nombre != "":
		arbol.set("parameters/pelea_arriba/transition_request", nombre)
		arbol.set("parameters/pelea_piernas/transition_request", nombre)


func esta_cubierto() -> bool:
	return pelea in EN_GUARDIA


func _accion_pulsada(cual: StringName) -> void:
	if cual == &"accion_principal":
		_pendiente = 0.35


# ¿puede salir ya un golpe?
func _puede_pegar() -> bool:
	return _levantandose < 0.0 and not esta_derribado() and not esta_aturdido() and not bebedor.bebiendo() and not en_bordillo() \
		and (pelea == "" or pelea in ["recoger", "guardia_salir", "guardia_entrar", "guardia"]
		or (pelea in GOLPES and _t >= ENCADENA[pelea]) or (pelea in ["parry", "guardia_golpe"] and _t >= 0.2))


func metodos_red() -> Array[StringName]:
	return [&"_pegar", &"_parada", &"_empezar_a_beber", &"_gastar_vela"]


## Lo que lo delata si lo ven (ReglasPartida).
func habilidades_red() -> Array[StringName]:
	return [&"_pegar", &"_empezar_a_beber"]


func usando_habilidad() -> bool:
	return esta_cubierto()


## Hacia dónde van las piernas cubriéndose (las decide el dueño en _encarar).
func propiedades_red() -> Array[StringName]:
	return [&"_piernas", &"_de_espaldas"]


func info_red() -> String:
	return "pelea=%s combo=%d pociones=%d%s%s" % [pelea, golpe_n, bebedor.cuantas, " BEBE" if bebedor.bebiendo() else "",
		" VELA" if vela else ""]


# --- pociones de vitalidad -----------------------------------------------------------------------------------------

func puede_recoger(que: StringName) -> bool:
	return (que == &"vitalidad" and bebedor.cuantas < bebedor.maximo) or (que == &"vela" and not vela)


func recoger(que: StringName) -> bool:
	if not puede_recoger(que):
		return false
	if que == &"vela":
		vela = true
	else:
		bebedor.cuantas += 1
	return true


func tiene_vela() -> bool:
	return vela


func _gastar_vela() -> void:
	vela = false


func puede_beber() -> bool:
	return bebedor.puede(self, vida < vida_maxima) and pelea == "" and _levantandose < 0.0


func _empezar_a_beber() -> void:
	_pendiente = 0.0
	bebedor.empezar(arbol)


func objetos() -> String:
	var t := PackedStringArray()
	if bebedor.cuantas > 0:
		t.append("Vitalidad  %d / %d%s" % [bebedor.cuantas, bebedor.maximo, "   R / X: beber" if puede_beber() else ""])
	if vela:
		t.append("Vela")
	return " · ".join(t)


## Pega el golpe "n" del combo (1 a 3; -1: el que toca), parado (de cuerpo entero) o no. Lo decide el dueño y se pega
## igual en todos (en_todos).
func _pegar(n := -1, cuerpo_entero := false) -> void:
	if n < 0:
		n = golpe_n % 3 + 1 if pelea in GOLPES or pelea == "recoger" else 1
		cuerpo_entero = fase == Fase.SUELO and not _hay_entrada and rapidez < 0.8
	_pendiente = 0.0
	golpe_n = n
	_cuerpo_entero = cuerpo_entero
	_golpeado_ya = false
	_poner_pelea(GOLPES[golpe_n - 1])
	if _cuerpo_entero:
		velocity += _frente() * avance_golpe


func _actualizar_pelea(delta: float) -> void:
	if bebedor.pasar(self, delta):
		curar(bebedor.cura)
	_t += delta
	_pendiente = maxf(_pendiente - delta, 0.0)
	_desde_guardia += delta
	if _levantandose >= 0.0:
		_levantandose += delta
		if _levantandose >= levantarse_s:
			_levantandose = -1.0
			_poner_estado(estado_anim)

	if pelea in GOLPES and not _golpeado_ya and _t >= IMPACTO[pelea]:
		_golpeado_ya = true
		_dar(golpe_n)

	# cubrirse: en el suelo, y pegando solo cuando el golpe ya ha llegado
	var puede := not esta_derribado() and not esta_aturdido() and _levantandose < 0.0 and not bebedor.bebiendo() and not en_bordillo()
	var pide := puede and pide(&"accion_secundaria")
	var en_suelo := fase == Fase.SUELO or fase == Fase.ATERRIZA
	if pide and not _cubrirse_antes:                # recién pulsado: empieza la ventana del parry
		_vale_parry = _desde_guardia >= espera_parry
		_desde_guardia = 0.0
	_cubrirse_antes = pide
	if _pendiente > 0.0 and puede and controlable and _puede_pegar():
		en_todos(&"_pegar", [golpe_n % 3 + 1 if pelea in GOLPES or pelea == "recoger" else 1,
			fase == Fase.SUELO and not _hay_entrada and rapidez < 0.8])
	elif pide and en_suelo and not esta_cubierto() and (not pelea in GOLPES or _t >= ENCADENA[pelea]):
		_poner_pelea("guardia_entrar")
	elif esta_cubierto() and (not pide or not en_suelo) and not (pelea == "parry" and _t < 0.3):
		_poner_pelea("guardia_salir" if en_suelo else "")
	elif DESPUES.has(pelea) and _t >= anim_player.get_animation(pelea).length - 0.01:
		_poner_pelea(DESPUES[pelea])
	if pelea == "" or pelea in EN_GUARDIA:
		golpe_n = 0
	marcha_impuesta = &"andar" if esta_cubierto() else &""

	# cuánto manda la pelea: arriba, siempre; en las piernas, parado
	var parado := fase == Fase.SUELO and not _hay_entrada
	if pelea in GOLPES:
		parado = _cuerpo_entero and (parado or _t < ENCADENA[pelea])
	_arriba = move_toward(_arriba, 1.0 if pelea != "" else 0.0, delta / (0.06 if pelea != "" else 0.18))
	_abajo = move_toward(_abajo, 1.0 if pelea != "" and parado else 0.0, delta / (0.08 if parado else 0.18))
	arbol.set("parameters/arriba/blend_amount", _arriba)
	arbol.set("parameters/piernas/blend_amount", _abajo)

	if not esta_cubierto():
		_de_espaldas = false
		_piernas = lerp_angle(_piernas, 0.0, 1.0 - exp(-12.0 * delta))
	# sin las piernas de la pelea falta el giro de su cadera: se lo da el tronco, para que el puño vaya al frente
	var falta := 0.0
	if pelea != "":
		falta = angle_difference(_giro_cadera_ahora(), _giro_cadera(pelea, _t)) * _arriba * (1.0 - _abajo)
	torso.giro = lerpf(torso.giro, falta - _piernas, 1.0 - exp(-30.0 * delta))


# giro de la cadera (rad, alrededor de la vertical) que pone la animación de pelea en el instante t
func _giro_cadera(nombre: String, t: float) -> float:
	if not _pista_cadera.has(nombre):
		return 0.0
	var anim := anim_player.get_animation(nombre)
	var s := fmod(t, anim.length) if anim.loop_mode != Animation.LOOP_NONE else minf(t, anim.length)
	return _giro_de(anim.rotation_track_interpolate(_pista_cadera[nombre], s))


func _giro_cadera_ahora() -> float:
	var sk: Skeleton3D = montaje.esqueleto
	return _giro_de(sk.get_bone_pose_rotation(sk.find_bone("Hips")))


func _giro_de(q: Quaternion) -> float:
	var sk: Skeleton3D = montaje.esqueleto
	var b := sk.find_bone("Hips")
	var raiz := sk.get_bone_global_rest(sk.get_bone_parent(b)).basis.orthonormalized()
	var d := raiz * Basis(q) * sk.get_bone_global_rest(b).basis.orthonormalized().inverse() * Vector3(0, 0, 1)
	return atan2(d.x, d.z)


# hacia dónde mira el tronco (las piernas pueden ir de lado)
func _frente() -> Vector3:
	return Vector3(0, 0, 1).rotated(Vector3.UP, modelo.global_rotation.y - _piernas)


## Llega el golpe "cual" (1, 2 o 3): a todo lo que haya delante al alcance del puño.
func _dar(cual: int) -> void:
	var frente := _frente()
	var izquierda := Vector3.UP.cross(frente)                # la izquierda del personaje
	var empuje: Vector3 = frente * [empuje_1, empuje_2, empuje_3][cual - 1]
	if cual == 3:                                            # el gancho barre hacia su derecha y levanta un poco
		empuje += -izquierda * empuje_3 * 0.35 + Vector3.UP * empuje_3 * 0.35
	var tope := cos(deg_to_rad(angulo_golpe))
	var delante := func(n: Node3D) -> bool:
		var d := n.global_position - global_position
		d.y = 0.0
		return d.length() < alcance and (d.length() < 0.2 or d.normalized().dot(frente) > tope)
	var alcanzados := []
	for par in golpeables_cerca(global_position, alcance + 1.0):
		if delante.call(par[0]):
			alcanzados.append(par[0])
			golpear(par[0], [danio_1, danio_2, danio_3][cual - 1], empuje)
	for n in get_tree().get_nodes_in_group(&"empujable"):
		var rb := n as RigidBody3D
		if rb and delante.call(rb):
			alcanzados.append(rb)
			empujar(rb, empuje * rb.mass * 0.6)
	if not alcanzados.is_empty():
		sacudida.emit([0.012, 0.016, 0.035][cual - 1], 0.12 if cual < 3 else 0.25)
	sonar(&"punetazo_fuerte" if cual == 3 else &"punetazo", global_position + frente * 0.8 + Vector3.UP * 1.5, 0.0, true)
	punetazo.emit(cual, global_position + frente * 1.1 + Vector3.UP * 1.6, alcanzados)


# --- guardia y parry ----------------------------------------------------------------------------------------------

## Cubierto y de frente lo para todo: parry si acaba de cubrirse; si no, encaja el golpe con la guardia y nada lo aturde.
## Lo decide el servidor (como todos los golpes) y avisa a todos de cómo lo ha parado (_parada).
func recibir_golpe(danio: float, empuje: Vector3, autor: Node = null, aturde := 0.0) -> void:
	if not multiplayer.is_server():
		return
	if (danio <= 0.0 and aturde <= 0.0) or not para_golpe(empuje, autor):
		super(danio, empuje, autor, aturde)
		return
	var de := autor.get_path() if autor and autor.is_inside_tree() else NodePath()
	if _vale_parry and _desde_guardia <= ventana_parry:
		del_servidor(&"_parada", [true, de])
		var quien := autor as Node3D
		if quien and quien.global_position.distance_to(global_position) < parry_cerca and quien.has_method(&"recibir_golpe"):
			var atras := quien.global_position - global_position
			atras.y = 0.0
			quien.recibir_golpe(0.0, atras.normalized() * parry_empuje, self, parry_aturde)
		return
	super(danio * guardia_danio, empuje * Vector3(guardia_empuje, 0.0, guardia_empuje), autor)
	if not esta_derribado():
		del_servidor(&"_parada", [false, de])


func para_golpe(empuje: Vector3, autor: Node) -> bool:
	return esta_cubierto() and not esta_derribado() and _viene_de_frente(empuje, autor)


## Ha parado un golpe de "de": con parry (parry) o con la guardia.
func _parada(parry: bool, de: NodePath) -> void:
	var autor := get_node_or_null(de) if not de.is_empty() else null
	var punto := global_position + _frente() * 0.5 + Vector3.UP * 1.7
	if parry:
		_poner_pelea("parry")
		sacudida.emit(0.02, 0.15)
		parry_hecho.emit(punto, autor)
		sonar(&"parry", punto)
	elif not esta_derribado():
		_poner_pelea("guardia_golpe")
		golpe_parado.emit(punto, autor)
		sonar(&"parada", punto, 0.0, true)


# de dónde viene: al revés de hacia donde empuja (vale para lo que se lanza y lo que estalla); si no empuja, de su autor
func _viene_de_frente(empuje: Vector3, autor: Node) -> bool:
	var de := -Vector3(empuje.x, 0.0, empuje.z)
	if de.length() < 0.1 and autor is Node3D:
		de = (autor as Node3D).global_position - global_position
		de.y = 0.0
	return de.length() < 0.01 or rad_to_deg(de.angle_to(_frente())) <= angulo_guardia


## Cubierto, mira hacia donde la cámara y las piernas van hacia donde se va.
func _encarar(dir: Vector3, delta: float) -> void:
	if not esta_cubierto():
		super(dir, delta)
		return
	var rumbo := camara.global_rotation.y + PI if camara else modelo.rotation.y - _piernas
	var desvio := 0.0
	_de_espaldas = false
	if _hay_entrada:
		desvio = angle_difference(rumbo, atan2(dir.x, dir.z))
		if absf(desvio) > deg_to_rad(100.0):
			_de_espaldas = true
			desvio = wrapf(desvio - PI, -PI, PI)
		desvio = clampf(desvio, -deg_to_rad(80.0), deg_to_rad(80.0))
	_piernas = lerp_angle(_piernas, desvio, 1.0 - exp(-12.0 * delta))
	modelo.rotation.y = lerp_angle(modelo.rotation.y, rumbo + _piernas, 1.0 - exp(-18.0 * delta))


# --- golpes que recibe, derribo y cambios de golpe -----------------------------------------------------------------

func _derribar(si: bool) -> void:
	arbol.set("parameters/estados/transition_request", "caerse" if si else _estado_levantarse(arbol))
	if si:
		_poner_pelea("")
		_pendiente = 0.0
		_piernas = 0.0
		marcha_impuesta = &""
	else:
		_levantandose = 0.0


func aturdir(s: float) -> void:
	super(s)
	if esta_aturdido() and pelea != "":
		_pendiente = 0.0
		_poner_pelea("")


func info() -> String:
	return super() + "\npelea: %s (%.2f s)   combo: %d   %s" % [pelea if pelea != "" else "-", _t, golpe_n,
		"CUBIERTO" + (" · parry" if _vale_parry and _desde_guardia <= ventana_parry else "") if esta_cubierto() else ""]


func recolocar(donde: Transform3D) -> void:
	super(donde)
	bebedor.cortar()
	vela = false
	_levantandose = -1.0
	_poner_pelea("")
	arbol.set("parameters/estados/transition_request", "suelo")
	Montaje.reiniciar(montaje)
