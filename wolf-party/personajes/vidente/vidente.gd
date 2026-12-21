class_name Vidente
extends Personaje
## La vidente (modelo de juego vidente_v18 del repo lobo-characters). El movimiento y el salto son los de Personaje;
## aquí van su montaje (ropa que casi flota, ojos, carta en la mano, bola y vela), sus animaciones y el ataque:
##
##   clic der. / LT   apuntar (cámara al hombro; la carta aparece en la mano junto a la mejilla)
##   clic izq. / RT   lanzar la carta elegida, recta y rápida, al centro de la pantalla: se clava donde da
##   rueda / cruceta  elegir la carta de la mano (en el mazo de abajo a la derecha, la elegida va levantada; en el móvil,
##                    tocándola)
##
## Mano de cartas (Mazo): hasta max_cartas, y se gastan. Empieza con cartas_al_empezar, al anochecer le llegan
## cartas_por_noche (grupo "nueva_noche") y por las casas se encuentran cartas sueltas (Hallazgo &"carta"). Cada una sale al
## azar (Mazo.PROBABILIDAD) y hace lo suyo al clavarse (_al_clavar): daño, resbalón (ragdoll resbalo_s, Personaje.resbalar),
## aturdir (aturdir_s), revelación (lo que era la bola: solo ella lo ve como es, ReglasPartida) y teletransporte (va donde
## dé; si es un personaje, se cambian de sitio). Los tipos solo los sabe ella: en vuelo todos ven el dorso, y en las copias
## de la red la mano solo vale por cuántas hay.
##   en el aire, contra un canto: se agarra sola (Personaje, «bordillos»). Colgada, Espacio / A sube y Ctrl / B suelta.
##   En el canto ni apunta ni lanza (las dos manos agarradas)
##
## Apuntando se anda hacia cualquier lado mirando al frente, como el cazador: las piernas van hacia donde se va (o de
## espaldas) y el tronco se contragira (comun/torso.gd) y se inclina con la cámara.
##
## Revelación: le sale una nube de humo encima, que ven todos; la señal "inspeccion" se emite en todos los equipos y en una
## partida ReglasPartida hace que solo ella lo vea como es y le avisa a él. La vela (por las casas) la salva de noche fuera
## de la cama (Fase 3). La bola y la vela van montadas en las palmas, ocultas: accesorio("bola" | "vela", true) las enseña
## y punto_efecto(...) da dónde poner los efectos (la bola ya no se usa).
##
## Árbol de animación (montado en _crear_arbol):
##   output <- arriba (Blend2, de cintura para arriba) <- estados (piernas: suelo, saltar, caer, aterrizar, caerse,
##                                                               levantarse)
##                                                    <- brazos (apuntar y lanzar la carta)
## Sin apuntar, "arriba" está a 0 y manda la animación entera (los brazos de andar o correr).

signal carta_lanzada(carta: Node3D)                                       ## para colgar efectos
signal objeto_recogido(que: StringName)
signal inspeccion(objetivo: Personaje)   ## le ha dado con la carta de revelación a "objetivo" (en todos los equipos)
signal mano_cambiada                     ## han entrado o salido cartas, o ha elegido otra
signal carta_clavada(posicion: Vector3, normal: Vector3, quien: Node)

const Montaje = preload("montaje.gd")
const Torso = preload("res://comun/torso.gd")
const Carta = preload("carta.gd")
const MODELO := "res://personajes/vidente/modelo"

const VELOCIDADES := {&"andar": 0.917, &"trotar": 2.2, &"correr": 3.8}   ## m/s sin que patinen los pies
# tiempos (s) de vidente/export/vidente_v18/informe.json en lobo-characters
const SALTO_DESPEGUE := 0.28
const SALTO_FIN := 0.533
const ATERRIZAJE_FIN := 0.533
const SUELTA_S := 0.12               ## lanzar_carta: la carta sale de la mano
const REPUESTA_S := 0.42             ## lanzar_carta: la siguiente ya está en la mano
const ENCARADA_S := 0.2              ## encarar_carta: ya se puede lanzar

const ESTADOS := ["suelo", "saltar", "caer", "aterrizar", "caerse", "levantarse", "aturdido", "agarrarse", "colgado", "subir",
	"encaramarse", "colgado_lateral_der", "colgado_lateral_izq"]
## Las medidas de sus animaciones de los cantos (lobo-characters, vidente/pipeline/bordillos.py; export/vidente_v18/informe.json)
const BORDILLOS := {"pared_m": 0.37, "canto_m": 1.75, "encaramarse_canto_m": 0.8, "arriba_m": 0.47, "radio_capsula_m": 0.35,
	"lateral_anim_m_s": 0.6}   # y lo que avanza por el canto en un ciclo de colgado_lateral_der / _izq (0,36 m en 0,6 s)
## Aturdida (ver Mareo): se lleva la mano izquierda a la sien
const MAREO := {"periodo": 2.0, "baja": 0.045, "abre": 0.02, "vaiven": 0.035, "encorva": 10.0, "tronco": 8.0, "cuelga": 12.0,
	"cabeza": 13.0, "brazos": 12.0, "mano": "Left"}
const BRAZOS := ["encarar_carta", "apuntar_carta", "lanzar_carta"]
const DESPUES := {"encarar_carta": "apuntar_carta", "lanzar_carta": "apuntar_carta"}

@export_group("Cartas")
@export var max_cartas := 10         ## las que caben en la mano
@export var cartas_al_empezar := 5
@export var cartas_por_noche := 2
@export var rapidez_carta := 30.0    ## m/s
@export var danio_carta := 12.0      ## la de daño
@export var aturdir_s := 5.0         ## la de aturdir
@export var resbalo_s := 3.0         ## la del plátano: s en el suelo
@export var empuje_carta := 2.0      ## m/s (daño y aturdir)
@export var alcance := 150.0         ## m hasta donde se busca el punto de mira
@export var fov_apuntar := 52.0
@export var sensibilidad_apuntar := 0.6

var montaje: Dictionary
var torso := Torso.new()
var arbol: AnimationTree
var mano: Array[StringName] = []     ## las cartas que lleva (tipos del Mazo; en las copias de la red no valen, solo cuántas)
var seleccion := 0                   ## la que va a lanzar (índice en mano)
var cartas := 0                      ## cuántas lleva (mano.size())
var recogidos: Array[StringName] = []  ## &"vela", si la ha encontrado
var brazos := ""                     ## "" (nada: manda la animación de las piernas) o una de BRAZOS
var apuntando := false

var _estado := "suelo"
var _brazos_t := 0.0
var _soltada := false
var _pendiente := false              # se pulsó lanzar antes de tener la carta lista
var _lanzando: StringName = &""      # la que está saliendo de la mano
var _hud: MazoHud
var _piernas := 0.0
var _de_espaldas := false
var _arriba := 0.0
var _levantandose := -1.0


func _preparar_modelo() -> void:
	add_to_group(&"nueva_noche")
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
	_crear_arbol()
	_dar_cartas(cartas_al_empezar)


# filtra un nodo de mezcla a las pistas de "Spine" y lo que cuelga de él (también la carta)
func _de_cintura_arriba(nodo: AnimationNode, sk: Skeleton3D) -> void:
	nodo.filter_enabled = true
	for nombre in BRAZOS:
		var anim := anim_player.get_animation(nombre)
		for i in anim.get_track_count():
			var ruta := anim.track_get_path(i)
			var hueso := sk.find_bone(ruta.get_concatenated_subnames())
			while hueso >= 0:
				if sk.get_bone_name(hueso) == "Spine":
					nodo.set_filter_path(ruta, true)
					break
				hueso = sk.get_bone_parent(hueso)


func _crear_arbol() -> void:
	var raiz := AnimationNodeBlendTree.new()
	var estados := AnimationNodeTransition.new()
	estados.xfade_time = 0.15
	for e in ESTADOS:
		estados.add_input(e)
		if e == "suelo":
			raiz.add_node("e_suelo", marchas.crear_arbol(&"reposo"))
		elif e.begins_with("colgado_lateral"):
			nodo_lateral(raiz, "e_" + e, e)
		else:
			var a := AnimationNodeAnimation.new()
			a.animation = "extra/aturdido" if e == "aturdido" else e
			raiz.add_node("e_" + e, a)
	raiz.add_node("estados", estados)
	for i in ESTADOS.size():
		raiz.connect_node("estados", i, "e_" + ESTADOS[i])
	var cambio := AnimationNodeTransition.new()
	cambio.xfade_time = 0.08
	cambio.allow_transition_to_self = true           # lanzar una carta tras otra
	for b in BRAZOS:
		cambio.add_input(b)
		var a := AnimationNodeAnimation.new()
		a.animation = b
		raiz.add_node("b_" + b, a)
	raiz.add_node("brazos", cambio)
	for i in BRAZOS.size():
		raiz.connect_node("brazos", i, "b_" + BRAZOS[i])
	var arriba := AnimationNodeBlend2.new()
	_de_cintura_arriba(arriba, montaje.esqueleto)
	raiz.add_node("arriba", arriba)
	raiz.connect_node("arriba", 0, "estados")
	raiz.connect_node("arriba", 1, "brazos")
	raiz.connect_node("output", 0, "arriba")
	arbol = AnimationTree.new()
	arbol.name = "AnimationTree"
	modelo.add_child(arbol)
	arbol.anim_player = arbol.get_path_to(anim_player)
	arbol.root_motion_track = pista_raiz()          # subir y encaramarse: el que sube es el cuerpo (Personaje._subiendo)
	arbol.tree_root = raiz
	arbol.active = true
	arbol.set("parameters/arriba/blend_amount", 0.0)
	# las dos transiciones necesitan un estado desde el principio: sin él no sacan nada y el esqueleto se queda en su
	# reposo (la pose T) hasta que algo las pida (en el menú de elegir personaje, siempre). Los brazos no se ven
	# mientras "arriba" esté a 0
	arbol.set("parameters/estados/transition_request", "suelo")
	arbol.set("parameters/brazos/transition_request", "apuntar_carta")
	arbol.advance(0.0)


# --- lo que pide Personaje --------------------------------------------------------------------------------------

func _poner_estado(estado: StringName) -> void:
	if esta_derribado() or _levantandose >= 0.0:
		return
	var e := "suelo"
	match estado:
		&"saltar", &"saltar_corriendo": e = "saltar"
		&"caer": e = "caer"
		&"pisar_suelo": e = "aterrizar"
		&"aturdido", &"agarrarse", &"colgado", &"subir", &"encaramarse": e = String(estado)
		&"colgado_lateral_der", &"colgado_lateral_izq":
			e = String(estado)
			ritmo_lateral(arbol, "e_" + e)
	_estado = e
	arbol.set("parameters/estados/transition_request", e)


func _animar_marchas(v: float) -> void:
	marchas.actualizar(arbol, "parameters/e_suelo/", v, -1.0 if _de_espaldas else 1.0)


func _salto(_con_carrerilla: bool) -> Array:
	return [&"saltar", SALTO_DESPEGUE]


func _salto_acabado() -> bool:
	return _salto_t >= SALTO_FIN - 0.03


func _datos_trepar() -> Dictionary:
	return BORDILLOS


## Al agarrarse deja de apuntar y de lanzar: las dos manos van al canto.
func _al_agarrarse() -> void:
	_pendiente = false
	_poner_brazos("")
	_arriba = 0.0
	arbol.set("parameters/arriba/blend_amount", 0.0)


func _grueso() -> float:
	return 0.12


func _duracion_aterrizaje() -> float:
	return ATERRIZAJE_FIN - 0.18


func _bloqueado() -> bool:
	return _levantandose >= 0.0 or super()


func _physics_process(delta: float) -> void:
	_actualizar_brazos(delta)
	super(delta)
	Montaje.estela(montaje, velocity)
	_arbol_en_bordillo(arbol, delta)


# --- apuntar y lanzar ---------------------------------------------------------------------------------------------

func _poner_brazos(nombre: String) -> void:
	brazos = nombre
	_brazos_t = 0.0
	_soltada = false
	if nombre != "":
		arbol.set("parameters/brazos/transition_request", nombre)


func _lista() -> bool:
	return cartas > 0 and ((brazos == "apuntar_carta") or (brazos == "encarar_carta" and _brazos_t >= ENCARADA_S)
		or (brazos == "lanzar_carta" and _brazos_t >= REPUESTA_S))


func _actualizar_brazos(delta: float) -> void:
	_brazos_t += delta
	if _levantandose >= 0.0:
		_levantandose += delta
		if _levantandose >= levantarse_s:
			_levantandose = -1.0
			_poner_estado(estado_anim)

	if brazos == "lanzar_carta" and not _soltada and _brazos_t >= SUELTA_S:
		_soltada = true
		if not es_copia():            # sale hacia donde mira su dueño; a las copias les llega por dónde
			var objetivo := punto_de_mira()
			var desde := _mano()
			en_todos(&"_soltar_carta", [desde, (objetivo - desde).normalized()])
	if DESPUES.has(brazos) and _brazos_t >= anim_player.get_animation(brazos).length:
		_poner_brazos(DESPUES[brazos])

	# apuntar: en el suelo, sin estar derribada, aturdida ni levantándose
	var pide := pide(&"accion_secundaria") and not esta_derribado() and not esta_aturdido() and _levantandose < 0.0
	var puede := fase == Fase.SUELO or fase == Fase.ATERRIZA
	if pide and puede and brazos == "":
		_poner_brazos("encarar_carta")
	elif (not pide or not puede) and brazos in ["encarar_carta", "apuntar_carta"]:
		_poner_brazos("")
		_pendiente = false
	if _pendiente and _lista():
		en_todos(&"_lanzar")

	var antes := apuntando
	apuntando = brazos != ""
	marcha_impuesta = &"andar" if apuntando else &""
	if apuntando != antes and camara:
		camara.apuntar(apuntando, fov_apuntar, sensibilidad_apuntar)
	var quiere_arriba := 1.0 if apuntando and not esta_derribado() else 0.0
	_arriba = move_toward(_arriba, quiere_arriba, delta / 0.15)
	arbol.set("parameters/arriba/blend_amount", _arriba)
	# la carta de la mano: apuntando, si queda alguna (o la que está saliendo)
	var en_mano := _arriba > 0.02 and (cartas > 0 or (brazos == "lanzar_carta" and not _soltada))
	Montaje.carta_en_mano(montaje, en_mano)

	var suave := 1.0 - exp(-12.0 * delta)
	if not apuntando:
		_de_espaldas = false
		_piernas = lerp_angle(_piernas, 0.0, suave)
	torso.giro = -_piernas
	var arriba := 0.0
	if apuntando and camara:
		arriba = clampf(asin(clampf(-camara.vista().global_basis.z.y, -1.0, 1.0)), -0.9, 0.9)
	torso.inclinacion = lerpf(torso.inclinacion, arriba, suave)


func _accion_pulsada(cual: StringName) -> void:
	if en_bordillo():
		return
	if cual != &"accion_principal" or not apuntando or _levantandose >= 0.0:
		return
	if _lista():
		en_todos(&"_lanzar")
	elif cartas > 0:
		_pendiente = true               # en cuanto esté la carta en la mano


func _lanzar() -> void:
	_pendiente = false
	_lanzando = &""
	if not mano.is_empty():
		var i := clampi(seleccion, 0, mano.size() - 1)
		_lanzando = mano[i]
		mano.remove_at(i)
		cartas = mano.size()
		seleccion = clampi(i, 0, maxi(mano.size() - 1, 0))
		mano_cambiada.emit()
	_poner_brazos("lanzar_carta")


func metodos_red() -> Array[StringName]:
	return [&"_lanzar", &"_soltar_carta", &"_inspeccionar", &"_gastar_vela", &"_destello_teleporte"]


## Lo que lo delata si lo ven (ReglasPartida).
func habilidades_red() -> Array[StringName]:
	return [&"_lanzar", &"_inspeccionar"]


## Hacia dónde van las piernas apuntando (las decide el dueño en _encarar).
func propiedades_red() -> Array[StringName]:
	return [&"_piernas", &"_de_espaldas"]


func info_red() -> String:
	return "brazos=%s mano=%s sel=%d objetos=%s" % [brazos, ",".join(mano), seleccion, ",".join(recogidos)]


# el hueso Carta (la de la mano), en el mundo
func _mano() -> Vector3:
	var sk: Skeleton3D = montaje.esqueleto
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Carta"))).origin


## La carta sale de "desde" (la mano) hacia "dir" (lo que hay en el centro de la pantalla de su dueño).
func _soltar_carta(desde: Vector3, dir: Vector3) -> void:
	var c := Carta.new()
	c.name = "Carta"
	c.rapidez = rapidez_carta
	c.tipo = _lanzando if not es_copia() else &""
	c.danio = danio_carta if c.tipo == &"danio" else 0.0
	c.aturde = aturdir_s if c.tipo == &"aturdir" else 0.0
	c.empuje = empuje_carta if c.tipo in [&"danio", &"aturdir"] else 0.0
	c.autor = self
	c.excluir = [get_rid()]
	get_parent().add_child(c)
	c.lanzar(desde, dir)
	EfectosCarta.poner(c)
	var tipo := c.tipo
	c.clavada.connect(func(p: Vector3, n: Vector3, q: Node) -> void:
		carta_clavada.emit(p, n, q)
		Sonidos.tocar(&"carta_clavada", p, -3.0)
		if not es_copia():
			_al_clavar(tipo, p, n, q, dir))
	carta_lanzada.emit(c)
	sonar(&"carta_lanzar", desde, -2.0)
	sacudida.emit(0.008, 0.1)


## Lo que hay en el centro de la pantalla (lo primero delante de ella, no lo que quede entre la cámara y ella).
func punto_de_mira() -> Vector3:
	var vista: Camera3D = camara.vista() if camara else get_viewport().get_camera_3d()
	if vista == null:
		return global_position + modelo.global_basis.z * alcance + Vector3.UP * 1.4
	var centro := get_viewport().get_visible_rect().size / 2.0
	var hacia := vista.project_ray_normal(centro)
	var desde := vista.project_ray_origin(centro)
	desde += hacia * maxf((global_position - desde).dot(hacia), 0.0)
	var rayo := PhysicsRayQueryParameters3D.create(desde, desde + hacia * alcance, 1, [get_rid()])
	var choque := get_world_3d().direct_space_state.intersect_ray(rayo)
	return choque.position if not choque.is_empty() else desde + hacia * alcance


# hacia donde mira la cámara
func _rumbo_punteria() -> float:
	return camara.global_rotation.y + PI if camara else modelo.rotation.y


func _encarar(dir: Vector3, delta: float) -> void:
	if not apuntando:
		super(dir, delta)
		return
	var rumbo := _rumbo_punteria()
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


# --- la mano de cartas (Mazo) -------------------------------------------------------------------------------------

## Le entran "n" cartas al azar, las que quepan (en todos los equipos: al empezar, cada noche y al recoger una suelta).
func _dar_cartas(n: int) -> void:
	var antes := mano.size()
	for i in n:
		if mano.size() >= max_cartas:
			break
		mano.append(Mazo.al_azar())
	cartas = mano.size()
	if cartas != antes:
		mano_cambiada.emit()


## Anochece: le llegan cartas_por_noche (lo llama CicloDia, grupo "nueva_noche").
func nueva_noche() -> void:
	if not muerto:
		_dar_cartas(cartas_por_noche)


## Elige la carta "i" de la mano (desde el mazo de la pantalla, tocándola).
func elegir(i: int) -> void:
	if mano.is_empty():
		return
	seleccion = clampi(i, 0, mano.size() - 1)
	mano_cambiada.emit()


## La que va a lanzar (o &"" sin cartas).
func elegida() -> StringName:
	return mano[clampi(seleccion, 0, mano.size() - 1)] if not mano.is_empty() else &""


func _unhandled_input(event: InputEvent) -> void:
	super(event)                        # interactuar, correr fijo, lanzar y apuntar
	if not controlable or mano.size() < 2:
		return
	for par in [[&"arma_siguiente", 1], [&"arma_anterior", -1]]:
		if event.is_action_pressed(par[0]):
			elegir(wrapi(seleccion + par[1], 0, mano.size()))
			get_viewport().set_input_as_handled()
	var n := _numero_pulsado(event)                # 1 a 9 y 0: la carta de ese puesto del mazo
	if n >= 0 and n < mano.size():
		elegir(n)


## El mazo de la pantalla (MazoHud), para el marcador.
func panel_hud() -> Control:
	if _hud == null or not is_instance_valid(_hud):
		_hud = MazoHud.new(self)
	return _hud


func _exit_tree() -> void:
	if _hud and is_instance_valid(_hud) and _hud.get_parent() == null:
		_hud.free()


# (dueña) lo que hace la carta "tipo" al clavarse en "quien" (el daño y el aturdimiento ya los ha hecho la carta)
func _al_clavar(tipo: StringName, punto: Vector3, normal: Vector3, quien: Node, dir: Vector3) -> void:
	var otro := quien as Personaje
	if otro and otro.muerto:
		otro = null
	match tipo:
		&"resbalo":
			if otro:
				efecto(otro, &"resbalar", [resbalo_s, dir * 3.0])
		&"revelar":
			if otro and otro != self:
				en_todos(&"_inspeccionar", [otro.get_path()])
		&"teleporte":
			_teleporte(punto, normal, otro, dir)


# va donde ha dado la carta: a un personaje, se cambian de sitio (si está en el suelo derribado, solo va a su lado); a otra
# cosa, al pie, del lado desde el que la ha lanzado
func _teleporte(punto: Vector3, normal: Vector3, otro: Personaje, dir: Vector3) -> void:
	var desde := global_position
	var a := Vector3.INF
	if otro and not otro.esta_derribado() and otro.cama == null:
		a = otro.global_position
		efecto(otro, &"teletransportar", [desde])
	else:
		a = sitio_teleporte(punto, normal if not otro else -dir)
	if a == Vector3.INF:
		return
	teletransportar(a)
	en_todos(&"_destello_teleporte", [desde, a])


## Dónde quedarse de pie si la carta da en "punto" (de normal "normal"): un poco hacia fuera, en el suelo de debajo, donde
## quepa. Vector3.INF si no hay sitio (debajo no hay suelo).
func sitio_teleporte(punto: Vector3, normal: Vector3) -> Vector3:
	var espacio := get_world_3d().direct_space_state
	var fuera := Vector3(normal.x, 0.0, normal.z)
	fuera = fuera.normalized() if fuera.length_squared() > 0.01 else Vector3.ZERO
	var forma := _forma()
	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = forma.shape
	consulta.exclude = [get_rid()]
	consulta.collision_mask = collision_mask
	consulta.margin = 0.02
	var radio := (forma.shape as CapsuleShape3D).radius if forma.shape is CapsuleShape3D else 0.4
	for paso in 6:
		var base := punto + fuera * (radio + 0.08 + 0.2 * paso)
		if normal.y < -0.5:                             # un techo: debajo
			base = punto + Vector3.DOWN * 1.0
		var rayo := PhysicsRayQueryParameters3D.create(base + Vector3.UP * 0.4, base + Vector3.DOWN * 30.0, collision_mask, [get_rid()])
		var suelo := espacio.intersect_ray(rayo)
		if suelo.is_empty():
			continue
		# en una cuesta (un tejado) la cápsula, redonda por abajo, no cabe con los pies en el punto del suelo: se mete en la
		# cubierta lo que sube esta, así que se queda un poco más arriba, lo que tarda en apoyarse (y cae el resto)
		var alza := radio * (1.0 / maxf((suelo.normal as Vector3).y, 0.5) - 1.0)
		var pies: Vector3 = suelo.position + Vector3.UP * (0.02 + alza)
		consulta.transform = Transform3D(forma.global_basis, pies + Vector3.UP * 0.06 + (forma.global_position - global_position))
		if espacio.intersect_shape(consulta, 1).is_empty():
			return pies
	return Vector3.INF


# los destellos de irse y llegar (en todos los equipos)
func _destello_teleporte(desde: Vector3, hasta: Vector3) -> void:
	EfectosCarta.teleporte(get_parent(), desde)
	EfectosCarta.teleporte(get_parent(), hasta)
	Sonidos.tocar(&"teleporte", desde + Vector3.UP, -4.0)
	Sonidos.tocar(&"teleporte", hasta + Vector3.UP, -2.0)


# --- la vela ------------------------------------------------------------------------------------------------------

func tiene_vela() -> bool:
	return recogidos.has(&"vela")


func _gastar_vela() -> void:
	recogidos.erase(&"vela")


# la carta de revelación le ha dado al de "ruta" (lo decide la dueña y se hace en todos: en_todos)
func _inspeccionar(ruta: NodePath) -> void:
	sonar(&"inspeccion", Vector3.INF, -6.0, false, true)    # flojo: que no la delate de lejos
	var o := get_node_or_null(ruta) as Personaje
	if o == null:
		return
	humo(o)
	inspeccion.emit(o)


## Una nube de humo morado encima de "n", que se va con él.
static func humo(n: Node3D) -> void:
	var nube := CPUParticles3D.new()
	nube.name = "Humo"
	nube.one_shot = true
	nube.amount = 36
	nube.lifetime = 1.8
	nube.explosiveness = 0.6
	nube.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	nube.emission_sphere_radius = 0.45
	nube.direction = Vector3.UP
	nube.spread = 60.0
	nube.initial_velocity_min = 0.2
	nube.initial_velocity_max = 0.7
	nube.gravity = Vector3(0, 0.4, 0)
	nube.damping_min = 0.3
	nube.damping_max = 0.6
	nube.scale_amount_min = 0.8
	nube.scale_amount_max = 1.5
	var crece := Curve.new()
	crece.add_point(Vector2(0.0, 0.4))
	crece.add_point(Vector2(1.0, 1.6))
	nube.scale_amount_curve = crece
	var colores := Gradient.new()
	colores.set_color(0, Color(0.72, 0.6, 0.95, 0.8))
	colores.set_color(1, Color(0.55, 0.55, 0.62, 0.0))
	nube.color_ramp = colores
	var bola := SphereMesh.new()
	bola.radius = 0.16
	bola.height = 0.32
	bola.radial_segments = 8
	bola.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	bola.material = mat
	nube.mesh = bola
	n.add_child(nube)
	nube.position = Vector3.UP * 1.7
	nube.emitting = true
	nube.finished.connect(nube.queue_free)


# --- (accesorios) --------------------------------------------------------------------------------------------------

## Enseña u oculta la bola de cristal ("bola", mano izquierda) o la vela ("vela", mano derecha).
func accesorio(cual: String, si: bool) -> void:
	Montaje.accesorio(montaje, cual, si)


## Dónde van los efectos del accesorio (centro de la bola, mecha de la vela): un Node3D que sigue a la mano.
func punto_efecto(cual: String) -> Node3D:
	return Montaje.punto_efecto(montaje, cual)


# --- golpes y derribo ---------------------------------------------------------------------------------------------

## Deja de apuntar; si tenía una carta a medio lanzar, no sale.
func aturdir(s: float) -> void:
	super(s)
	if esta_aturdido():
		_pendiente = false
		_poner_brazos("")


func _derribar(si: bool) -> void:
	if si:
		_estado = "caerse"
		arbol.set("parameters/estados/transition_request", "caerse")
		if apuntando and camara:
			camara.apuntar(false)
		_poner_brazos("")
		apuntando = false
		_pendiente = false
		marcha_impuesta = &""
		_piernas = 0.0
	else:
		_estado = _estado_levantarse(arbol)
		arbol.set("parameters/estados/transition_request", _estado)
		_levantandose = 0.0


# --- HUD y cambios de golpe ---------------------------------------------------------------------------------------

func esta_apuntando() -> bool:
	return apuntando


## Las cartas no se reponen solas.
func recarga() -> float:
	return 0.0


func mira() -> Dictionary:
	return {"forma": &"cruz", "abertura": 0.0}


func municion() -> String:
	return "Cartas  %d / %d" % [cartas, max_cartas]


# --- lo que se encuentra por las casas: cartas sueltas y la vela ---------------------------------------------------

func puede_recoger(que: StringName) -> bool:
	return (que == &"vela" and not recogidos.has(que)) or (que == &"carta" and cartas < max_cartas)


func recoger(que: StringName) -> bool:
	if not puede_recoger(que):
		return false
	if que == &"carta":
		_dar_cartas(1)
	else:
		recogidos.append(que)
	objeto_recogido.emit(que)
	return true


func objetos() -> String:
	return "Vela" if recogidos.has(&"vela") else ""


func aviso() -> String:
	if apuntando and cartas <= 0:
		return "Sin cartas: se encuentran por las casas, y cada noche llegan dos"
	return super()


func info() -> String:
	return super() + "\nbrazos: %s (%.2f s)   cartas: %d / %d (%s)" % [brazos if brazos != "" else "-", _brazos_t, cartas,
		max_cartas, Mazo.nombre(elegida())]


func recolocar(donde: Transform3D) -> void:
	super(donde)
	recogidos.clear()
	mano.clear()
	seleccion = 0
	_dar_cartas(cartas_al_empezar)
	accesorio("bola", false)
	_levantandose = -1.0
	_estado = "suelo"
	arbol.set("parameters/estados/transition_request", "suelo")
	Montaje.reiniciar(montaje)
