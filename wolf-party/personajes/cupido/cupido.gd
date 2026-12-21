class_name Cupido
extends Personaje
## Cupido, el bufón cupido navideño (modelo de juego bufon_v5 del repo lobo-characters). Del alto del elfo. El movimiento y
## el salto son los de Personaje; aquí van su montaje (gorro con física, carcaj, flecha en la cuerda), sus animaciones,
## la estamina (doble salto y planeo) y el arco:
##
##   clic der. / LT   apuntar el arco (mantenido, cámara al hombro)
##   y clic izq./ RT  disparar una flecha. Quita "danio_flecha" de vida; la primera que da a alguien lo deja esperando y
##                    la segunda, a otro, los enamora (comun/vinculo.gd): el daño que recibe uno también se lo lleva el
##                    otro, hasta que enamore a otros dos. Si la segunda no llega en "espera_segunda" s, la primera se
##                    pierde; la que no da a nadie, también. Lleva hasta "max_flechas" en el carcaj, empieza con
##                    "flechas_al_empezar" y encuentra más de "por_hallazgo" en "por_hallazgo" por las casas (Hallazgo
##                    &"flechas", con E / X). No las pierde al caer
##   Espacio / A      saltar; otra vez en el aire, un aletazo (doble salto), con al menos "doble_salto_umbral" de estamina
##   Espacio mantenido, en el aire y bajando: planear con las alas, que gasta estamina (planeando también apunta y
##                    dispara; las alas siguen abiertas)
##   en el aire, contra un canto: se agarra solo (Personaje, «bordillos»). Colgado, Espacio / A sube (de un aletazo) y
##                    Ctrl / B suelta. En el canto no se ve el arco
##
## La estamina solo se recupera con los pies en el suelo (colgado, no).
##
## Apuntando se anda hacia cualquier lado mirando al frente, como Baltasar (comun/torso.gd contragira el tronco). Árbol
## de animación (montado en _crear_arbol), como el de Baltasar:
##   output <- arriba (Blend2, Spine y lo que cuelga) <- piernas (Blend2, cadera y piernas) <- estados (suelo, saltar,
##                          ^ accion_arriba                       ^ accion_piernas             doble salto, caer, planear...)
## El arco va en la mano izquierda en todas las animaciones, así que no hace falta otra capa para llevarlo.

signal flecha_disparada(flecha: Node3D)
signal flecha_clavada(quien: Node3D, posicion: Vector3)       ## quien: null si no ha dado a nadie que se pueda enamorar
signal enamorados(vinculo: Vinculo)
signal aletazo(posicion: Vector3)                             ## el doble salto
signal agotado                                                ## se ha quedado sin estamina

const Montaje = preload("montaje.gd")
const Flecha = preload("flecha.gd")
const Torso = preload("res://comun/torso.gd")

# tiempos (s) y velocidades (m/s) de bufon/export/bufon_v5/informe.json en lobo-characters
const VELOCIDADES := {&"andar": 0.93, &"trotar": 2.215, &"correr": 4.0}    ## sin que patinen los pies
const SALTO_DESPEGUE := 0.18
const SALTO_FIN := 0.55
const DOBLE_FIN := 0.50
const ATERRIZAJE_FIN := 0.50
const ENCARADO_S := 0.40              ## encarar_arco: ya se puede disparar
const SUELTA_S := 0.03                ## disparar_arco: sale la flecha
const MONTADA := {"encarar_arco": 0.30, "disparar_arco": 0.55}            ## desde aquí se ve la flecha en la cuerda
const DESPUES := {"encarar_arco": "apuntar_arco", "disparar_arco": "apuntar_arco"}
const ARCO := ["encarar_arco", "apuntar_arco", "disparar_arco"]

# estado de Personaje -> animación
const ESTADOS := {"suelo": "", "saltar": "saltar", "saltar_doble": "doble_salto", "caer": "caer", "planear": "planear",
	"aterrizar": "aterrizar", "caerse": "caerse", "levantarse": "levantarse", "aturdido": "aturdido", "agarrarse": "agarrarse",
	"colgado": "colgado", "subir": "subir", "encaramarse": "encaramarse", "colgado_lateral_der": "colgado_lateral_der",
	"colgado_lateral_izq": "colgado_lateral_izq"}

@export_group("Arco")
@export var max_flechas := 20
@export var flechas_al_empezar := 7
@export var por_hallazgo := 5           ## flechas que trae cada haz de las casas
@export var danio_flecha := 12.0        ## vida que quita cada una; en partida también (ver _flecha_clavada)
@export var espera_segunda := 5.0       ## s que espera la primera flecha a la segunda
@export var rapidez_flecha := 32.0      ## m/s
@export var alcance_flecha := 60.0      ## m
@export var fov_apuntar := 50.0
@export var sensibilidad_apuntar := 0.6

@export_group("Estamina")
@export var estamina_maxima := 100.0
@export var recuperacion := 20.0            ## por segundo, en el suelo
@export var espera_recuperar := 0.6         ## s sin gastar antes de empezar a recuperar
@export var altura_doble_salto := 0.5       ## m que sube desde donde lo da (menos que el elfo: la muralla de 1,75 m es suya)
@export_range(0.0, 1.0) var doble_salto_umbral := 0.25      ## fracción de estamina que hace falta
@export_range(0.0, 1.0) var doble_salto_coste := 0.25       ## fracción que gasta
@export var gasto_planeo := 18.0            ## por segundo
@export var caida_planeo := 1.5             ## m/s que baja planeando
@export var control_planeo := 0.7           ## fracción de la aceleración que tiene planeando (en el aire, "control_aire")

var montaje: Dictionary
var torso := Torso.new()
var arbol: AnimationTree
var accion := ""                        ## "" o la animación de ARCO en curso
var apuntando := false
var flechas := 0
var estamina := 100.0
var agotado_ := false                   ## vaciada: no planea ni da el aletazo hasta recuperar "doble_salto_umbral"
var planeando := false
var _alas: Array[NodePath] = []          # las pistas de las alas en la capa "arriba"
var _alas_planeo := false
var primera: Node3D                     ## el primero de la pareja, esperando la segunda flecha
var enlace: Vinculo                     ## su última pareja de enamorados: solo tiene una

var _t := 0.0                           # s dentro de "accion"
var _hecho := false                     # la flecha del disparo en curso ya ha salido
var _pendiente := 0.0                   # s que se recuerda el último clic
var _primera_t := 0.0                   # s que le quedan a "primera"
var _desde_gasto := 0.0
var _doble_usado := false
var _control_aire := 0.3
var _arriba := 0.0
var _abajo := 0.0
var _piernas := 0.0
var _de_espaldas := false
var _levantandose := -1.0
var _marca := Sprite3D.new()            # corazón sobre "primera"
var _arco: Array[Node3D] = []           # el arco y su cuerda: en el canto no se ven
var plumas_planeo: Node3D               ## las plumas y chispas de las alas al planear (EfectosCupido.Planeo)


## Su ragdoll (Ragdoll.activar): es rechoncho (la chaqueta mide ~0,25 m de radio y las cápsulas de serie 0,12), así que el tronco
## y la cabeza llevan cápsulas más gordas, y el arco de la mano izquierda, que si no se queda tieso en el aire.
const RAGDOLL := {
	"Hips": {"r": 0.22}, "Spine": {"r": 0.22}, "Chest": {"r": 0.23}, "UpperChest": {"r": 0.22}, "Head": {"r": 0.16, "arriba": 0.14},
	"objetos": [{"hueso": "LeftHand", "malla": "Bufon_Arco"}],
}


func _preparar_modelo() -> void:
	ragdoll_ajustes = RAGDOLL
	var zancadas := {}
	for m in Marchas.NOMBRES:
		zancadas[m] = VELOCIDADES[m] * anim_player.get_animation(m).length
	marchas = Marchas.new(anim_player, zancadas)
	montaje = Montaje.montar(modelo)
	torso.name = "Torso"
	montaje.esqueleto.add_child(torso)
	montaje.esqueleto.move_child(torso, 0)          # antes que las físicas
	plumas_planeo = EfectosCupido.Planeo.new(self, montaje.esqueleto)
	add_child(plumas_planeo)
	estamina = estamina_maxima
	flechas = clampi(flechas_al_empezar, 0, max_flechas)
	_control_aire = control_aire
	Montaje.carcaj(montaje, flechas, max_flechas)
	for n in ["Bufon_Arco", "Bufon_Cuerda"]:
		var m := modelo.find_child(n, true, false) as Node3D
		if m:
			_arco.append(m)
	_crear_arbol()
	_crear_marca()


# --- árbol de animación -------------------------------------------------------------------------------------------

# filtra un nodo de mezcla a "Spine" y lo que cuelga de él, o a lo demás (cadera y piernas)
func _filtrar(nodo: AnimationNode, de_cintura_arriba: bool) -> void:
	var sk: Skeleton3D = montaje.esqueleto
	nodo.filter_enabled = true
	for nombre in ARCO:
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
				if de_cintura_arriba and ruta.get_concatenated_subnames().begins_with("Ala") and not ruta in _alas:
					_alas.append(ruta)


func _transicion(raiz: AnimationNodeBlendTree, nombre: String, animaciones: Dictionary, fundido: float, prefijo: String) -> void:
	var cambio := AnimationNodeTransition.new()
	cambio.xfade_time = fundido
	cambio.allow_transition_to_self = true
	for e: String in animaciones:
		cambio.add_input(e)
		if e == "suelo":
			raiz.add_node(prefijo + e, marchas.crear_arbol(&"reposo"))
		elif e.begins_with("colgado_lateral"):
			nodo_lateral(raiz, prefijo + e, animaciones[e])
		else:
			var a := AnimationNodeAnimation.new()
			a.animation = animaciones[e]
			raiz.add_node(prefijo + e, a)
	raiz.add_node(nombre, cambio)
	var i := 0
	for e: String in animaciones:
		raiz.connect_node(nombre, i, prefijo + e)
		i += 1


func _crear_arbol() -> void:
	var raiz := AnimationNodeBlendTree.new()
	var arco := {}
	for a in ARCO:
		arco[a] = a
	_transicion(raiz, "estados", ESTADOS, 0.15, "e_")
	_transicion(raiz, "accion_piernas", arco, 0.08, "p_")
	_transicion(raiz, "accion_arriba", arco, 0.08, "a_")
	var piernas := AnimationNodeBlend2.new()
	_filtrar(piernas, false)
	raiz.add_node("piernas", piernas)
	raiz.connect_node("piernas", 0, "estados")
	raiz.connect_node("piernas", 1, "accion_piernas")
	var arriba := AnimationNodeBlend2.new()
	_filtrar(arriba, true)
	raiz.add_node("arriba", arriba)
	raiz.connect_node("arriba", 0, "piernas")
	raiz.connect_node("arriba", 1, "accion_arriba")
	raiz.connect_node("output", 0, "arriba")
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
	arbol.set("parameters/accion_arriba/transition_request", "apuntar_arco")
	arbol.set("parameters/accion_piernas/transition_request", "apuntar_arco")
	arbol.advance(0.0)


# --- lo que pide Personaje --------------------------------------------------------------------------------------

func _poner_estado(estado: StringName) -> void:
	if esta_derribado() or _levantandose >= 0.0:
		return
	var e := "suelo"
	match estado:
		&"saltar", &"saltar_doble", &"caer", &"planear", &"aturdido", &"agarrarse", &"colgado", &"subir", &"encaramarse":
			e = String(estado)
		&"colgado_lateral_der", &"colgado_lateral_izq":
			e = String(estado)
			ritmo_lateral(arbol, "e_" + e)
		&"pisar_suelo": e = "aterrizar"
	arbol.set("parameters/estados/transition_request", e)


func _animar_marchas(v: float) -> void:
	marchas.actualizar(arbol, "parameters/e_suelo/", v, -1.0 if _de_espaldas else 1.0)


func _salto(_con_carrerilla: bool) -> Array:
	return [&"saltar", SALTO_DESPEGUE]


func _salto_acabado() -> bool:
	return _salto_t >= (DOBLE_FIN if estado_anim == &"saltar_doble" else SALTO_FIN) - 0.03


## Las medidas de sus animaciones de los cantos, de montaje.json (las saca exportar.py, en lobo-characters).
func _datos_trepar() -> Dictionary:
	return montaje.datos.get("bordillos", {})


## Al agarrarse deja de apuntar y de planear.
func _al_agarrarse() -> void:
	_poner_accion("")
	_pendiente = 0.0
	_planear(false)


func _grueso() -> float:
	return 0.22


func _duracion_aterrizaje() -> float:
	return ATERRIZAJE_FIN - 0.18


func _bloqueado() -> bool:
	return _levantandose >= 0.0 or super()


func _antes_de_moverse(delta: float) -> void:
	if _levantandose >= 0.0:
		_levantandose += delta
		if _levantandose >= levantarse_s:
			_levantandose = -1.0
			_poner_estado(estado_anim)
	_actualizar_estamina(delta)
	if fase == Fase.SUELO or fase == Fase.ATERRIZA:
		_doble_usado = false
	elif controlable and tecla_recien(&"saltar") and puede_doble_salto():
		_doble_salto()
	_actualizar_planeo(delta)
	_actualizar_accion(delta)


func _physics_process(delta: float) -> void:
	super(delta)
	Montaje.estela(montaje, velocity)
	for m in _arco:                                             # colgado o subiendo, con las dos manos en el canto
		m.visible = not en_bordillo()
	_arbol_en_bordillo(arbol, delta)


func _process(_delta: float) -> void:
	Montaje.flecha_montada(montaje, _flecha_en_la_cuerda())
	_poner_marca()


# --- estamina, doble salto y planeo --------------------------------------------------------------------------------

func _actualizar_estamina(delta: float) -> void:
	_desde_gasto += delta
	if _desde_gasto >= espera_recuperar and fase != Fase.AIRE and not en_bordillo():
		estamina = minf(estamina + recuperacion * delta, estamina_maxima)
	if agotado_ and estamina >= doble_salto_umbral * estamina_maxima:
		agotado_ = false


func gastar_estamina(cuanta: float) -> void:
	estamina = maxf(estamina - cuanta, 0.0)
	_desde_gasto = 0.0
	if estamina <= 0.0 and not agotado_:
		agotado_ = true
		agotado.emit()


## Para la barra del marcador.
func barra_estamina() -> Dictionary:
	return {"queda": estamina / estamina_maxima, "marca": doble_salto_umbral, "agotado": agotado_}


func _libre_en_el_aire() -> bool:
	return fase == Fase.AIRE and not esta_derribado() and not esta_aturdido() and _levantandose < 0.0


func puede_doble_salto() -> bool:
	return _libre_en_el_aire() and not _doble_usado and not agotado_ and estamina >= doble_salto_umbral * estamina_maxima


## Un aletazo en el aire: vuelve a subir y, si se pide, cambia de rumbo.
func _doble_salto() -> void:
	_doble_usado = true
	_impulsado = true
	gastar_estamina(doble_salto_coste * estamina_maxima)
	velocity.y = sqrt(2.0 * gravedad * altura_doble_salto)
	var e := mover_pedido()
	if e.length() > 0.2:
		var dir := Vector3(e.x, 0.0, e.y).normalized()
		if camara:
			dir = dir.rotated(Vector3.UP, camara.global_rotation.y)
		var v := maxf(Vector2(velocity.x, velocity.z).length(), VELOCIDADES[&"trotar"])
		velocity.x = dir.x * v
		velocity.z = dir.z * v
	if accion != "":
		_poner_accion("")
	_planear(false)
	_salto_t = 0.0
	_viajar(&"saltar_doble")
	aletazo.emit(global_position)
	EfectosCupido.aletazo(self)


## Con el salto mantenido, bajando: abre las alas y cae despacio mientras le dure la estamina.
func _actualizar_planeo(delta: float) -> void:
	var pide := controlable and _libre_en_el_aire() and tecla(&"saltar") and velocity.y < 0.0 \
		and estamina > 0.0 and not agotado_ and (accion == "" or accion in ARCO)      # planeando también dispara
	if pide != planeando:
		_planear(pide)
	if planeando:
		gastar_estamina(gasto_planeo * delta)
		velocity.y = maxf(velocity.y, -caida_planeo + gravedad * delta)       # Personaje le resta la gravedad después


func _planear(si: bool) -> void:
	if si == planeando:
		return
	planeando = si
	control_aire = control_planeo if si else _control_aire
	if si:
		_viajar(&"planear")
	elif fase == Fase.AIRE and estado_anim == &"planear":
		_viajar(&"caer")


# --- el arco --------------------------------------------------------------------------------------------------------

func _poner_accion(nombre: String) -> void:
	accion = nombre
	_t = 0.0
	_hecho = false
	if nombre != "":
		arbol.set("parameters/accion_arriba/transition_request", nombre)
		arbol.set("parameters/accion_piernas/transition_request", nombre)


func _accion_pulsada(cual: StringName) -> void:
	if cual == &"accion_principal":
		_pendiente = 0.4


func _puede() -> bool:
	return _levantandose < 0.0 and not esta_derribado() and not esta_aturdido() and not en_bordillo()


func _actualizar_accion(delta: float) -> void:
	_t += delta
	_pendiente = maxf(_pendiente - delta, 0.0)
	if primera:
		_primera_t -= delta
		if _primera_t <= 0.0 or not is_instance_valid(primera) or not primera.is_inside_tree() \
				or (primera is Personaje and primera.muerto):
			primera = null

	if accion == "disparar_arco" and not _hecho and _t >= SUELTA_S:
		_hecho = true
		if not es_copia():            # sale hacia donde apunta su dueño; a las copias les llega por dónde (en_todos)
			_soltar()

	var pide := _puede() and pide(&"accion_secundaria")
	if DESPUES.has(accion) and _t >= anim_player.get_animation(accion).length - 0.01:
		_poner_accion(DESPUES[accion])
	if not pide and (accion in ["encarar_arco", "apuntar_arco"] or (accion == "disparar_arco" and _hecho)):
		_poner_accion("")
	elif pide and accion == "":
		_poner_accion("encarar_arco")
	if _pendiente > 0.0 and _puede() and (accion == "apuntar_arco" or (accion == "encarar_arco" and _t >= ENCARADO_S)):
		_pendiente = 0.0
		if flechas > 0:
			en_todos(&"_poner_accion", ["disparar_arco"])

	_alas_abiertas(estado_anim == &"planear")
	var antes := apuntando
	apuntando = accion in ARCO
	marcha_impuesta = &"andar" if apuntando else &"trotar" if planeando else &""
	if apuntando != antes and camara:
		camara.apuntar(apuntando, fov_apuntar, sensibilidad_apuntar)

	# cuánto manda la acción: arriba, siempre; en las piernas, parado en el suelo
	var parado := fase == Fase.SUELO and not _hay_entrada
	_arriba = move_toward(_arriba, 1.0 if accion != "" else 0.0, delta / 0.15)
	_abajo = move_toward(_abajo, 1.0 if accion != "" and parado else 0.0, delta / 0.18)
	arbol.set("parameters/arriba/blend_amount", _arriba)
	arbol.set("parameters/piernas/blend_amount", _abajo)

	var suave := 1.0 - exp(-12.0 * delta)
	if not apuntando:
		_de_espaldas = false
		_piernas = lerp_angle(_piernas, 0.0, suave)
	torso.giro = -_piernas
	var sube := 0.0
	if apuntando and camara:
		sube = clampf(asin(clampf(-camara.vista().global_basis.z.y, -1.0, 1.0)), -0.5, 0.6)
	torso.inclinacion = lerpf(torso.inclinacion, sube, suave)


# planeando, las alas son las de planear aunque los brazos apunten el arco (se quitan del filtro de "arriba")
func _alas_abiertas(si: bool) -> void:
	if si == _alas_planeo:
		return
	_alas_planeo = si
	var arriba := (arbol.tree_root as AnimationNodeBlendTree).get_node(&"arriba")
	for ruta in _alas:
		arriba.set_filter_path(ruta, not si)


func _flecha_en_la_cuerda() -> bool:
	if flechas <= 0 or not MONTADA.has(accion) and accion != "apuntar_arco":
		return false
	return accion == "apuntar_arco" or _t >= MONTADA[accion]


# hacia dónde mira el tronco (las piernas pueden ir de lado)
func _frente() -> Vector3:
	return Vector3(0, 0, 1).rotated(Vector3.UP, modelo.global_rotation.y - _piernas)


func metodos_red() -> Array[StringName]:
	return [&"_poner_accion", &"_lanzar_flecha", &"_clavada"]


## Lo que lo delata si lo ven (ReglasPartida).
func habilidades_red() -> Array[StringName]:
	return [&"_poner_accion", &"_lanzar_flecha"]


func usando_habilidad() -> bool:
	return planeando or estado_anim == &"saltar_doble"


## Hacia dónde van las piernas apuntando (las decide el dueño en _encarar).
func propiedades_red() -> Array[StringName]:
	return [&"_piernas", &"_de_espaldas"]


func info_red() -> String:
	return "accion=%s flechas=%d primera=%s" % [accion, flechas, primera.name if primera else "-"]


## Sale la flecha de la cuerda hacia lo que haya en el centro de la pantalla.
func _soltar() -> void:
	if flechas <= 0:
		return
	var cola: Vector3 = Montaje.montada_en(montaje).origin
	var objetivo := cola + _frente() * alcance_flecha
	var vista: Camera3D = camara.vista() if camara else get_viewport().get_camera_3d()
	if vista:
		var centro := get_viewport().get_visible_rect().size / 2.0
		var desde := vista.project_ray_origin(centro)
		var hacia := desde + vista.project_ray_normal(centro) * alcance_flecha
		var choque := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(desde, hacia, 1, [get_rid()]))
		objetivo = choque.position if not choque.is_empty() else hacia
	en_todos(&"_lanzar_flecha", [cola, (objetivo - cola).normalized() * rapidez_flecha])


## La flecha sale de "cola" con velocidad "vel" (las que ha calculado su dueño).
func _lanzar_flecha(cola: Vector3, vel: Vector3) -> void:
	if flechas <= 0 and not es_copia():          # las copias se fían de su dueño, aunque no le lleven bien la cuenta
		return
	flechas = maxi(flechas - 1, 0)
	Montaje.carcaj(montaje, flechas, max_flechas)
	var f := Flecha.new()
	f.name = "Flecha"
	f.alcance = alcance_flecha
	f.largo = montaje.largo_flecha
	get_parent().add_child(f)
	f.preparar(montaje.flecha, self, cola, vel)
	f.clavada.connect(_flecha_clavada)
	EfectosCupido.flecha(f)
	f.clavada.connect(func(quien: Node3D, punto: Vector3) -> void:
		EfectosCupido.clavada(get_parent(), quien, punto, vel.normalized()))
	sacudida.emit(0.006, 0.1)
	flecha_disparada.emit(f)
	sonar(&"arco", Vector3.INF, -2.0)


# solo cuenta la flecha de su dueño, que dice a todos a quién ha dado; las de las copias son de adorno
func _flecha_clavada(quien: Node3D, punto: Vector3) -> void:
	if es_copia():
		return
	var ruta := quien.get_path() if quien and quien.is_inside_tree() else NodePath()
	# el daño va antes que el vínculo: la segunda flecha no le duele al primero. ReglasPartida.danio rebaja todos los golpes
	# en partida; aquí se descuenta, para que quite lo que dice también en una
	if quien and quien != self and Vinculo.vale_para(quien):
		golpear(quien, danio_flecha / ReglasPartida.danio, Vector3.ZERO)
	en_todos(&"_clavada", [ruta, punto])


## La flecha ha dado a "ruta" (vacía: a nada): la primera señala a uno, y la segunda, a otro, los enamora. Pasa igual en
## todos los equipos, en el mismo orden, así que todos tienen el mismo vínculo (el daño lo comparte el del servidor). Si la
## flecha ha matado a uno, no se mira aquí (cada equipo se entera en un momento distinto): el vínculo se quita solo.
func _clavada(ruta: NodePath, punto: Vector3) -> void:
	var quien := get_node_or_null(ruta) as Node3D if not ruta.is_empty() else null
	sonar(&"flecha_clavada", punto, -3.0)
	if quien == null or quien == self or not Vinculo.vale_para(quien):
		flecha_clavada.emit(null, punto)
		return
	flecha_clavada.emit(quien, punto)
	if primera and primera != quien:
		if is_instance_valid(enlace):
			enlace.quitar()
		var v := Vinculo.unir(primera, quien, self)
		enlace = v
		primera = null
		enamorados.emit(v)
		EfectosCupido.enamorar(v)
		for n: Node3D in [v.a, v.b]:
			if is_instance_valid(n):
				sonar(&"enamorados", n.global_position + Vector3.UP * 1.8, -2.0)
	else:
		primera = quien
		_primera_t = espera_segunda


func _crear_marca() -> void:
	_marca.texture = Vinculo.corazon()
	_marca.pixel_size = 0.004
	_marca.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marca.shaded = false
	_marca.no_depth_test = true
	_marca.modulate = Vinculo.COLOR
	_marca.top_level = true
	_marca.visible = false
	_marca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marca.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_marca)


func _poner_marca() -> void:
	_marca.visible = primera != null and not es_copia() and (_primera_t > 1.5 or fmod(_primera_t, 0.3) > 0.12)
	if primera:
		_marca.global_position = primera.global_position + Vector3.UP * 2.0
		_marca.scale = Vector3.ONE * (1.0 + 0.15 * sin(Time.get_ticks_msec() * 0.01))


## Apuntando, mira hacia donde la cámara y las piernas van hacia donde se va.
func _encarar(dir: Vector3, delta: float) -> void:
	if not apuntando:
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


# --- flechas de las casas --------------------------------------------------------------------------------------------

func puede_recoger(que: StringName) -> bool:
	return que == &"flechas" and flechas < max_flechas


func recoger(que: StringName) -> bool:
	if not puede_recoger(que):
		return false
	flechas = mini(flechas + por_hallazgo, max_flechas)
	Montaje.carcaj(montaje, flechas, max_flechas)
	return true


# --- golpes que recibe, derribo y cambios de golpe -----------------------------------------------------------------

func _dejarlo() -> void:
	_pendiente = 0.0
	_poner_accion("")
	_planear(false)


func _derribar(si: bool) -> void:
	arbol.set("parameters/estados/transition_request", "caerse" if si else _estado_levantarse(arbol))
	if si:
		_dejarlo()
		_piernas = 0.0
	else:
		_levantandose = 0.0


func aturdir(s: float) -> void:
	super(s)
	if esta_aturdido():
		_dejarlo()


func recolocar(donde: Transform3D) -> void:
	super(donde)
	_levantandose = -1.0
	_dejarlo()
	estamina = estamina_maxima
	agotado_ = false
	primera = null
	arbol.set("parameters/estados/transition_request", "suelo")
	Montaje.reiniciar(montaje)


# --- HUD -----------------------------------------------------------------------------------------------------------

func esta_apuntando() -> bool:
	return apuntando


func mira() -> Dictionary:
	return {"forma": &"cruz", "abertura": 0.0}


func municion() -> String:
	return "Flechas  %d / %d" % [flechas, max_flechas]


func aviso() -> String:
	if apuntando:
		if flechas <= 0 and accion != "disparar_arco":
			return "No te quedan flechas: búscalas en las casas"
		if primera:
			return "Ahora, la pareja de %s (%d s)" % [_nombre(primera), ceili(_primera_t)]
		return "Dispara a dos para enamorarlos"
	return super()


func _nombre(n: Node3D) -> String:
	if n is Personaje:
		return ReglasPartida.nombre_de(n)
	return "la diana" if n is Diana else String(n.name)


func info() -> String:
	return super() + "\nacción: %s (%.2f s)   flechas: %d   estamina: %d%s%s" % [accion if accion != "" else "-", _t, flechas,
		roundi(estamina), "  PLANEA" if planeando else "", "   espera: %s %.1f s" % [_nombre(primera), _primera_t] if primera else ""]


# el doble salto suena a aletazo (en todos: el estado viaja por la red)
func _sonar_estado(estado: StringName) -> void:
	super(estado)
	if estado == &"saltar_doble":
		sonar(&"aletazo", Vector3.INF, 0.0, true, true)
