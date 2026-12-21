class_name Bruja
extends Personaje
## La bruja (modelo de juego del repo lobo-characters: exportado de la v33 y guardado como bruja_v30.glb; pecho mayor y con física). El movimiento y el salto a pie son los de Personaje;
## aquí van su montaje (física de la ropa y el pelo, ojos), sus animaciones (control.gd) y la escoba. Saltando contra un
## canto se agarra sola (BORDILLOS, Personaje), y colgada no apunta, ni lanza, ni bebe:
##
##   a pie --E sobre una escoba--> MONTANDO --> VOLANDO --E cerca del suelo--> POSANDOSE --> DESMONTANDO --> a pie
##                                              VOLANDO --E en alto, o escoba agotada--> a pie, cayendo
##
## Volando: WASD (respecto a la cámara) · Mayús más deprisa · Espacio / A sube · Ctrl / B baja
##
## Pociones (a pie o volando): accion_secundaria mantenida apunta (cámara al hombro, se ve la parábola) y
## accion_principal lanza. Apuntando se anda hacia cualquier lado mirando al frente: las piernas se orientan hacia donde
## se va (o al revés, de espaldas) y el tronco se contragira (torso.gd).
##
## La roja (daño) lleva hasta "max_rojas" y recupera una cada "recarga_roja" s. Las otras se encuentran por las casas. La azul, de vitalidad (hasta "max_vitalidad"), cura a
## todos los que pille al romperse, ella incluida, les quita el veneno y le da "mana_vitalidad" de maná a quien lo use
## (Baltasar); con R se la bebe. La verde (hasta "max_veneno") envenena a los que pille menos a ella (ver Veneno). Con la
## rueda (o 1 / 2 / 3), la cruceta o tocándola en la pantalla (PocionesHud) elige cuál lanza, de las que lleva.

const Montaje = preload("montaje.gd")
const Control_ = preload("control.gd")
const Torso = preload("res://comun/torso.gd")
const Pocion = preload("pocion.gd")
const Beber = preload("beber.gd")

signal pocion_rota(posicion: Vector3, normal: Vector3)   ## para colgar efectos
signal vitalidad_bebida
signal vitalidad_rota(posicion: Vector3, curados: Array)
signal veneno_roto(posicion: Vector3, envenenados: Array)

const POCIONES: Array[String] = ["roja", "azul", "verde"]     ## en el orden en que se eligen

# tiempos dentro de las animaciones de lanzar (s): el brazo armado atrás, la suelta y la vuelta
const ARMADO_S := 0.43
const SUELTA_S := 0.15               ## desde el brazo armado
const TIRO_S := 0.47
# desde dónde sale la botella, respecto al modelo (+Z delante, su derecha -X)
const SALIDA := Vector3(-0.30, 1.50, 0.37)
const SALIDA_VOLANDO := Vector3(-0.39, 1.46, 0.59)
const MODELO := "res://personajes/bruja/modelo/"
## Bordillos (Personaje): de las animaciones agarrarse, colgado, subir y encaramarse (bordillos.py de su pipeline)
const BORDILLOS := {"pared_m": 0.34, "canto_m": 1.72, "encaramarse_canto_m": 0.78, "arriba_m": 0.44, "radio_capsula_m": 0.32,
	"lateral_anim_m_s": 0.5833}   # y lo que avanza por el canto en un ciclo de colgado_lateral_der / _izq (0,35 m en 0,6 s)
## Aturdida (ver Mareo): se lleva la mano derecha a la frente
const MAREO := {"periodo": 1.8, "baja": 0.045, "abre": 0.02, "vaiven": 0.04, "encorva": 9.0, "tronco": 9.0, "cabeza": 14.0, "brazos": 14.0,
	"mano": "Right"}

const SALTO_IMPULSO_S := 0.28        ## saltar: los pies dejan el suelo
const ALTURA_PARA_POSARSE := 1.0     ## por debajo, al bajarse se posa y desmonta; por encima, salta de la escoba
const TECHO := 40.0                  ## altura máxima de vuelo (m)

enum Modo { A_PIE, MONTANDO, VOLANDO, POSANDOSE, DESMONTANDO }

@export_group("Escoba")
@export var vuelo := 6.0             ## m/s
@export var vuelo_rapido := 10.0     ## m/s con Mayús o el stick pulsado
@export var vuelo_vertical := 4.0    ## m/s al subir y bajar
@export var vuelo_aceleracion := 10.0
@export var vuelo_freno_vertical := 22.0  ## m/s²: la altura responde más seco que el avance
@export var cabeceo := 0.3           ## rad que se levanta o hunde el morro al subir o bajar
@export var alabeo := 0.3            ## rad que se ladea al girar

@export_group("Pociones")
@export var fuerza_tiro := 13.0      ## m/s con que sale
@export var elevacion_tiro := 0.21   ## rad por encima de donde se mira
@export var espera_tiro := 1.5       ## s entre pociones
@export var max_rojas := 5           ## pociones rojas que puede llevar (empieza con todas)
@export var recarga_roja := 7.0      ## s que tarda en recuperar una roja
@export var radio_estallido := 3.5   ## m
@export var empuje_estallido := 7.0
@export var danio_estallido := 25.0  ## en el centro; menos cuanto más lejos
@export var max_vitalidad := 3       ## pociones azules que puede llevar
@export var cura_vitalidad := 50.0
@export var radio_vitalidad := 3.0   ## m: cura igual en todo el radio
@export var mana_vitalidad := 30.0   ## maná que da la azul lanzada a quien lo tenga (Baltasar)
@export var max_veneno := 3          ## pociones verdes que puede llevar
@export var danio_veneno := 30.0     ## vida que quita en total (en partida no se rebaja)
@export var dura_veneno := 15.0      ## s
@export var radio_veneno := 3.0      ## m: envenena igual en todo el radio

var montaje: Dictionary
var apuntando := false
var trayectoria := Trayectoria.new()
var torso := Torso.new()
var rojas := 5                       ## pociones rojas que lleva
var vitalidades := 0                 ## pociones azules que lleva
var venenos := 0                     ## pociones verdes que lleva
var pocion := "roja"                 ## la que va a lanzar (una de POCIONES)
var _hud: PocionesHud
var _bebe_t := -1.0
var _recarga := 0.0
var _rellena := 0.0                    # s que lleva recuperando la siguiente roja
var _tiro_t := -1.0
var _levantandose := -1.0              # levantándose del derribo (levantarse_anim, que dura levantarse_s)
var _soltada := false
var _piernas := 0.0                  # lo que se desvían las piernas de la puntería (rad)
var _de_espaldas := false
var animador: Control_
var _viento: Node                       # el bucle del viento mientras vuela (Sonidos.bucle)
var modo := Modo.A_PIE
var escoba: Escoba                   ## la que se lleva

var _modo_t := 0.0
var _escoba_desde: Transform3D       # dónde estaba la del mapa al ir a montar
var _escoba_pose: Transform3D        # dónde está la que mueve la animación
var _giro := 0.0
var _cabeceo := 0.0
var _alabeo := 0.0


func _preparar_modelo() -> void:
	rojas = max_rojas                 # por si la escena cambia cuántas lleva
	var zancadas := {}
	for m in Marchas.NOMBRES:         # zancada = velocidad sin patinar (informe.json) por lo que dura el ciclo
		zancadas[m] = Control_.VELOCIDADES[String(m)] * anim_player.get_animation(m).length
	marchas = Marchas.new(anim_player, zancadas)
	_crear_animaciones_extra()
	montaje = Montaje.montar(modelo, Montaje.leer(MODELO + "fisica.json"))
	torso.name = "Torso"
	montaje.esqueleto.add_child(torso)
	montaje.esqueleto.move_child(torso, 0)      # antes que los ojos y la ropa
	add_child(trayectoria)
	animador = Control_.new()
	animador.name = "Animador"
	add_child(animador)
	animador.preparar(modelo, montaje, load("res://objetos/escoba/escoba.glb"),
		{"roja": load(MODELO + "pocion_roja.glb"), "azul": load(MODELO + "pocion_azul.glb"),
			"verde": load(MODELO + "pocion_verde.glb")},
		Montaje.leer(MODELO + "props.json"), marchas.crear_arbol(&"reposo"))
	animador.montada.connect(_montada)
	animador.desmontada.connect(_desmontada)
	animador.arbol.root_motion_track = pista_raiz()   # subir y encaramarse: el que sube es el cuerpo (Personaje._subiendo)
	animador.estado("suelo")
	animador.arbol.advance(0.0)       # pose de reposo desde el primer fotograma


## Las que el .glb no trae (biblioteca "extra"): apuntar y tirar, sacadas de las de lanzar, saltar de la escoba y aturdida.
func _crear_animaciones_extra() -> void:
	var lib := AnimationLibrary.new()
	for sufijo in ["", "_volando"]:
		var lanzar := anim_player.get_animation("lanzar" + sufijo)
		lib.add_animation("apuntar" + sufijo, Clips.respirar(lanzar, ARMADO_S, ARMADO_S - 0.07, 3.0, 0.6))
		lib.add_animation("tirar" + sufijo, Clips.recortar(lanzar, ARMADO_S, ARMADO_S + TIRO_S))
	lib.add_animation(&"saltar_escoba", _saltar_de_la_escoba())
	lib.add_animation(&"aturdido", Mareo.crear(anim_player.get_animation(&"reposo"), modelo.find_children("*", "Skeleton3D", true, false)[0], MAREO))
	var agarre: Dictionary = Montaje.leer(MODELO + "props.json").agarre_pocion
	lib.add_animation(&"beber", Beber.hacer(anim_player.get_animation(&"reposo"), anim_player.get_animation(&"lanzar"), ARMADO_S,
		modelo.find_children("*", "Skeleton3D", true, false)[0], Montaje.g(agarre.punto), Montaje.g(agarre.eje)))
	anim_player.add_animation_library(&"extra", lib)


# de ir montada a caer: la pierna derecha pasa por encima del mango hacia su derecha mientras se abren los brazos
func _saltar_de_la_escoba() -> Animation:
	var volar := anim_player.get_animation(&"volar")
	var caer := anim_player.get_animation(&"caer")
	var montada := Clips.pose(volar, 0.0)
	var cayendo := Clips.pose(volar, 0.0)
	for i in volar.get_track_count():
		var j := caer.find_track(volar.track_get_path(i), volar.track_get_type(i))
		if j >= 0:
			cayendo[i] = Clips.pose(caer, 0.0)[j]
	var sk: Skeleton3D = modelo.find_children("*", "Skeleton3D", true, false)[0]
	var medio := Clips.mezclar(montada, cayendo, 0.45)
	var pierna := sk.find_bone("RightUpperLeg")
	var padre := sk.get_bone_global_rest(sk.get_bone_parent(pierna)).basis.orthonormalized()
	var extra := Basis(Vector3.BACK, -0.9) * Basis(Vector3.RIGHT, -0.5)
	for i in volar.get_track_count():
		if volar.track_get_type(i) == Animation.TYPE_ROTATION_3D and volar.track_get_path(i).get_concatenated_subnames() == "RightUpperLeg":
			medio[i] = (padre.inverse() * extra * padre).get_rotation_quaternion() * (medio[i] as Quaternion)
	var r := Clips.vacia_como(volar, 0.5)
	var n: Animation = r[0]
	for k in 16:
		var t := 0.5 * k / 15.0
		var p := Clips.mezclar(montada, medio, smoothstep(0.0, 0.2, t)) if t < 0.2 else Clips.mezclar(medio, cayendo, smoothstep(0.2, 0.5, t))
		Clips.poner_pose(n, r[1], t, p)
	return n


func _poner_estado(estado: StringName) -> void:
	if _levantandose >= 0.0:            # acaba de levantarse antes (_levantandose_paso)
		return
	match estado:
		&"saltar_escoba": animador.estado("saltar_escoba")
		&"saltar": animador.saltar()
		&"caer": animador.caer()
		&"pisar_suelo": animador.aterrizar("suelo")
		&"aturdido", &"agarrarse", &"colgado", &"subir", &"encaramarse": animador.estado(String(estado))
		&"colgado_lateral_der", &"colgado_lateral_izq":
			animador.estado(String(estado))
			animador.ritmo_lateral(velocidad_lateral() / float(BORDILLOS.lateral_anim_m_s))
		_: animador.estado("suelo")


func _datos_trepar() -> Dictionary:
	return BORDILLOS


## Al agarrarse deja el tiro y el trago a medias: las dos manos van al canto.
func _al_agarrarse() -> void:
	if _tiro_t >= 0.0:
		_tiro_t = -1.0
		animador.cortar_tiro()
	if _bebe_t >= 0.0:
		_bebe_t = -1.0
		animador.beber(false)


func _animar_marchas(v: float) -> void:
	marchas.actualizar(animador.arbol, "parameters/a_suelo/", v, -1.0 if _de_espaldas else 1.0)


func _salto(_con_carrerilla: bool) -> Array:
	return [&"saltar", SALTO_IMPULSO_S]


func _salto_acabado() -> bool:
	return _salto_t >= Control_.SALTO_FIN - 0.05


func _grueso() -> float:
	return 0.12


func _duracion_aterrizaje() -> float:
	return Control_.ATERRIZAJE_FIN - 0.18


func _physics_process(delta: float) -> void:
	_actualizar_punteria(delta)
	_levantandose_paso(delta)
	if es_copia():                    # va adonde diga su dueño, a pie o en la escoba
		if modo != Modo.A_PIE:
			_modo_t += delta
		super(delta)
	elif modo == Modo.A_PIE:
		super(delta)
	else:
		apuntado = null
		_parado_t = maxf(_parado_t - delta, 0.0)
		_modo_t += delta
		match modo:
			Modo.VOLANDO: _volar(delta)
			Modo.POSANDOSE: _posarse(delta)
			_: _quieta(delta)         # montando y desmontando: la animación lo hace todo
		rapidez = Vector2(velocity.x, velocity.z).length()
	Montaje.estela(montaje, velocity)     # el aire empuja la ropa al avanzar
	_actualizar_tiro(delta)
	_arbol_en_bordillo(animador.arbol, delta)


# la escoba del mapa acompaña a la de la animación al montar y al desmontar (los huesos se mueven fuera de la física)
func _process(delta: float) -> void:
	_sonar_viento(delta)
	if escoba == null:
		return
	if modo in [Modo.MONTANDO, Modo.DESMONTANDO]:
		_escoba_pose = _pose_escoba()
	if modo == Modo.MONTANDO:
		var k := smoothstep(0.18, 0.62, _modo_t)       # de donde estaba a la mano
		escoba.cuerpo.global_transform = _escoba_desde.interpolate_with(_escoba_pose, k)
		_cual_se_ve(k >= 1.0)
	elif modo == Modo.DESMONTANDO:
		var suelta := _modo_t > 0.7                    # ya no la toca: vuelve a ser la del mapa
		escoba.cuerpo.global_transform = _escoba_pose
		_cual_se_ve(not suelta)
	elif modo != Modo.A_PIE:
		_escoba_pose = _pose_escoba()


func _cual_se_ve(la_montada: bool) -> void:
	animador.mostrar_escoba(la_montada)
	escoba.cuerpo.visible = not la_montada


## El punto de giro de la escoba que lleva puesta, en el mundo.
func _pose_escoba() -> Transform3D:
	return (animador.escoba.global_transform * Transform3D(Basis.IDENTITY, Escoba.PIVOTE)).orthonormalized()


# --- pociones ----------------------------------------------------------------------------------------------------

func _actualizar_punteria(delta: float) -> void:
	var puede := (modo == Modo.A_PIE and fase == Fase.SUELO) or modo == Modo.VOLANDO
	var antes := apuntando
	var manda := controlable or es_copia()
	apuntando = manda and puede and tiene(&"pociones") and not esta_aturdido() and _levantandose < 0.0 and _bebe_t < 0.0 \
		and (pide(&"accion_secundaria") or _tiro_t >= 0.0)
	if not (puede and manda) and _tiro_t >= 0.0:     # salta, se baja o abre el menú a medio tiro
		_tiro_t = -1.0
		animador.cortar_tiro()
	marcha_impuesta = &"andar" if apuntando else &""
	if apuntando != antes:
		animador.apuntar(apuntando)
		if camara:
			camara.apuntar(apuntando)
	var suave := 1.0 - exp(-12.0 * delta)
	if not apuntando:
		_de_espaldas = false
		_piernas = lerp_angle(_piernas, 0.0, suave)
	torso.giro = -_piernas
	var arriba := 0.0
	if apuntando and camara:
		arriba = clampf(asin(clampf(-camara.vista().global_basis.z.y, -1.0, 1.0)) * 0.5, -0.45, 0.45)
	torso.inclinacion = lerpf(torso.inclinacion, arriba, suave)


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


## Posición y velocidad con las que saldría la botella ahora mismo.
func tiro() -> Array:
	var vista: Camera3D = camara.vista() if camara else get_viewport().get_camera_3d()
	var centro := get_viewport().get_visible_rect().size / 2.0
	var desde := vista.project_ray_origin(centro)
	var hacia := vista.project_ray_normal(centro)
	var rayo := PhysicsRayQueryParameters3D.create(desde, desde + hacia * 60.0, 1, [get_rid()])
	var choque := get_world_3d().direct_space_state.intersect_ray(rayo)
	var mira: Vector3 = choque.position if not choque.is_empty() else desde + hacia * 25.0
	var origen := modelo.global_transform * (SALIDA_VOLANDO if modo == Modo.VOLANDO else SALIDA)
	var d := mira - origen
	var rumbo := atan2(d.x, d.z) if Vector2(d.x, d.z).length() > 1.0 else _rumbo_punteria()
	var alto := clampf(asin(clampf(hacia.y, -1.0, 1.0)) + elevacion_tiro, -1.4, 1.3)
	var v := Vector3(sin(rumbo) * cos(alto), sin(alto), cos(rumbo) * cos(alto)) * fuerza_tiro
	return [origen, v + velocity]


func _actualizar_tiro(delta: float) -> void:
	_recarga = maxf(_recarga - delta, 0.0)
	_rellenar_rojas(delta)
	if _tiro_t >= 0.0:
		_tiro_t += delta
		if not _soltada and _tiro_t >= SUELTA_S and not es_copia():      # sale hacia donde apunta su dueño
			var t := tiro()
			en_todos(&"_soltar_pocion", [t[0], t[1], pocion])
		if _tiro_t >= TIRO_S:
			_tiro_t = -1.0
	var en_la_mano := apuntando and ((_tiro_t >= 0.0 and not _soltada) or (_tiro_t < 0.0 and _recarga <= 0.0 and cuantas(pocion) > 0))
	if _bebe_t >= 0.0:
		_tragar(delta)
	for cual: String in animador.botellas:
		animador.botellas[cual].nodo.visible = (en_la_mano and cual == pocion) or (cual == "azul" and _bebe_t > 0.12 and _bebe_t < Beber.DURA - 0.15)
	if apuntando and camara and not es_copia():
		var t := tiro()
		trayectoria.mostrar(t[0], t[1], [get_rid()])
	else:
		trayectoria.ocultar()


func _accion_pulsada(cual: StringName) -> void:
	if cual == &"accion_principal" and apuntando and _recarga <= 0.0 and _tiro_t < 0.0 and cuantas(pocion) > 0:
		en_todos(&"_tirar")


# recupera una roja cada "recarga_roja" s mientras le falte alguna (en todos los equipos, como el gasto)
func _rellenar_rojas(delta: float) -> void:
	if rojas >= max_rojas:
		_rellena = 0.0
		return
	_rellena += delta
	if _rellena >= recarga_roja:
		_rellena -= recarga_roja
		rojas += 1


## Lo que lleva recuperado de la siguiente roja, de 0 a 1 (0 si las tiene todas).
func rellenando() -> float:
	return 0.0 if rojas >= max_rojas else clampf(_rellena / recarga_roja, 0.0, 1.0)


func _tirar() -> void:
	_tiro_t = 0.0
	_soltada = false
	_recarga = espera_tiro
	animador.tirar()


func metodos_red() -> Array[StringName]:
	return [&"_tirar", &"_soltar_pocion", &"_empezar_a_beber", &"_elegir_pocion", &"_posar", &"_bajar_al_suelo",
		&"_soltar_en_el_aire"]


## Lo que lo delata si lo ven (ReglasPartida).
func habilidades_red() -> Array[StringName]:
	return [&"_tirar", &"_empezar_a_beber"]


func usando_habilidad() -> bool:
	return modo != Modo.A_PIE


## Hacia dónde van las piernas apuntando, y el rumbo de la escoba (para enderezarse al bajar).
func propiedades_red() -> Array[StringName]:
	return [&"_piernas", &"_de_espaldas", &"_giro"]


func info_red() -> String:
	return "modo=%s pocion=%s rojas=%d vitalidades=%d venenos=%d" % [Modo.keys()[modo], pocion, rojas, vitalidades, venenos]


## La botella "cual" sale de "desde" con velocidad "v" (las de tiro() de su dueño). Solo hacen daño las de su dueño.
func _soltar_pocion(desde := Vector3.INF, v := Vector3.ZERO, cual := "") -> void:
	_soltada = true
	if desde == Vector3.INF:
		var t := tiro()
		desde = t[0]
		v = t[1]
	if cual == "":
		cual = pocion
	var p := Pocion.new()
	p.tipo = cual
	p.suelo = -100.0
	p.excluir = [get_rid()]
	p.add_child((load(MODELO + "pocion_%s.glb" % cual) as PackedScene).instantiate())
	Toon.vestir(p)
	get_parent().add_child(p)
	p.global_position = desde
	p.reset_physics_interpolation()
	p.lanzar(v)
	p.rota.connect({"azul": _estallido_azul, "verde": _estallido_verde}.get(cual, _estallido))
	if cual == "roja":
		EfectosPocion.poner(p, radio_estallido)
	sonar(&"pocion_lanzar", desde, -2.0)
	_gastar(cual)


# la poción roja empuja lo que haya cerca y hace daño; los efectos (fuego, cristales, anillo, quemadura), EfectosPocion
func _estallido(_tipo: String, donde: Vector3, normal: Vector3) -> void:
	pocion_rota.emit(donde, normal)
	sonar(&"pocion_roja", donde)
	for par in golpeables_cerca(donde, radio_estallido + 1.0):
		var n: Node3D = par[0]
		var d := n.global_position + Vector3.UP - donde
		var dist := d.length()
		if dist < radio_estallido:
			var f := 1.0 - dist / radio_estallido
			golpear(n, danio_estallido * f,
				(d / maxf(dist, 0.01)) * empuje_estallido * f + Vector3.UP * empuje_estallido * f * 0.5)
	for cuerpo in get_tree().get_nodes_in_group(&"empujable"):
		var rb := cuerpo as RigidBody3D
		if rb == null:
			continue
		var d := rb.global_position - donde
		var dist := d.length()
		if dist < radio_estallido:
			var f := (1.0 - dist / radio_estallido) * empuje_estallido
			empujar(rb, ((d / maxf(dist, 0.01)) * f + Vector3.UP * f * 0.5) * rb.mass)
	if donde.distance_to(global_position) < 8.0:
		sacudida.emit(0.03, 0.3)


# la azul cura a todos los que estén cerca, también a ella
func _estallido_azul(_tipo: String, donde: Vector3, normal: Vector3) -> void:
	var curados := []
	for n: Node3D in get_tree().get_nodes_in_group(&"golpeables"):
		if n.has_method(&"curar") and (n.global_position + Vector3.UP).distance_to(donde) < radio_vitalidad:
			curar_a(n, cura_vitalidad)
			if n.has_method(&"recibir_mana"):
				dar_mana_a(n, mana_vitalidad)
			efecto(n, &"quitar_veneno", [])
			curados.append(n)
	vitalidad_rota.emit(donde, curados)
	sonar(&"pocion_azul", donde)
	_mancha(donde, normal, Color(0.15, 0.45, 1.0, 0.75), 1.1)


# la verde envenena a todos los que estén cerca, menos a ella
func _estallido_verde(_tipo: String, donde: Vector3, normal: Vector3) -> void:
	var envenenados := []
	for par in golpeables_cerca(donde, radio_veneno + 1.5):
		var n: Node3D = par[0]
		if n.has_method(&"recibir_efecto") and (n.global_position + Vector3.UP).distance_to(donde) < radio_veneno:
			efecto(n, &"envenenar", [dura_veneno, danio_veneno])
			envenenados.append(n)
	veneno_roto.emit(donde, envenenados)
	Sonidos.tocar(&"pocion_azul", donde, -1.0, 0.7)        # provisional: la azul, más grave
	var nube := Veneno.burbujas(radio_veneno * 0.5, true)
	get_parent().add_child(nube)
	nube.global_position = donde + Vector3.UP * 0.5
	nube.finished.connect(nube.queue_free)
	_mancha(donde, normal, Color(0.30, 0.75, 0.12, 0.8), 1.1)


func _mancha(donde: Vector3, normal: Vector3, color: Color, radio: float) -> void:
	var disco := CylinderMesh.new()
	disco.top_radius = radio
	disco.bottom_radius = radio
	disco.height = 0.01
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	disco.material = mat
	var mancha := MeshInstance3D.new()
	mancha.name = "Mancha"
	mancha.mesh = disco
	mancha.add_to_group(&"manchas")
	get_parent().add_child(mancha)
	mancha.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, normal.normalized())), donde + normal * 0.02)
	var fundido := mancha.create_tween()
	fundido.tween_interval(3.0)
	fundido.tween_property(mat, "albedo_color:a", 0.0, 1.5)
	fundido.tween_callback(mancha.queue_free)


func esta_apuntando() -> bool:
	return apuntando


func recarga() -> float:
	return _recarga / espera_tiro


# --- pociones azules y verdes ----------------------------------------------------------------------------------------

func puede_recoger(que: StringName) -> bool:
	return (que == &"vitalidad" and vitalidades < max_vitalidad) or (que == &"veneno" and venenos < max_veneno)


func recoger(que: StringName) -> bool:
	if not puede_recoger(que):
		return false
	if que == &"veneno":
		venenos += 1
	else:
		vitalidades += 1
	return true


## Las que lleva de "cual".
func cuantas(cual: String) -> int:
	return {"azul": vitalidades, "verde": venenos}.get(cual, rojas)


## Las que puede llevar de "cual".
func caben(cual: String) -> int:
	return {"azul": max_vitalidad, "verde": max_veneno}.get(cual, max_rojas)


## Elige la que va a lanzar: de las que lleva (la roja, siempre: se recupera sola), y no a medio tiro.
func elegir(cual: String) -> void:
	if cual != pocion and cual in POCIONES and _elegible(cual) and _tiro_t < 0.0:
		en_todos(&"_elegir_pocion", [cual])


func puede_beber() -> bool:
	return vitalidades > 0 and (vida < vida_maxima or veneno != null) and _bebe_t < 0.0 and _tiro_t < 0.0 and modo == Modo.A_PIE \
		and fase == Fase.SUELO and not _bloqueado()


func beber() -> void:
	if puede_beber():
		en_todos(&"_empezar_a_beber")


func _empezar_a_beber() -> void:
	_bebe_t = 0.0
	animador.beber()
	sonar(&"beber", Vector3.INF, -4.0, false, true)


func _elegir_pocion(cual: String) -> void:
	pocion = cual


# la vida sube al empinarla; si le pegan antes, no se gasta
func _tragar(delta: float) -> void:
	var antes := _bebe_t
	_bebe_t += delta
	if esta_derribado() or esta_aturdido() or modo != Modo.A_PIE or fase == Fase.AIRE or en_bordillo():
		_bebe_t = -1.0
		animador.beber(false)
	elif antes < Beber.LLEGA + 0.35 and _bebe_t >= Beber.LLEGA + 0.35:
		_gastar("azul")
		recibir_efecto(&"quitar_veneno", [])       # (como curar, solo cuenta en el servidor)
		curar(cura_vitalidad)
		vitalidad_bebida.emit()
		sonar(&"curar", Vector3.INF, -3.0, false, true)
	elif _bebe_t >= Beber.DURA:
		_bebe_t = -1.0


func _elegible(cual: String) -> bool:
	return cual == "roja" or cuantas(cual) > 0


func _gastar(cual: String) -> void:
	if cual == "roja":
		rojas = maxi(rojas - 1, 0)
	elif cual == "azul":
		vitalidades = maxi(vitalidades - 1, 0)
	elif cual == "verde":
		venenos = maxi(venenos - 1, 0)
	if cuantas(pocion) <= 0:
		pocion = "roja"


func usa_rueda() -> bool:
	return vitalidades > 0 or venenos > 0


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if not controlable or esta_derribado() or esta_aturdido():
		return
	if event.is_action_pressed(&"arma_siguiente"):
		_pasar_de_pocion(1)
	elif event.is_action_pressed(&"arma_anterior"):
		_pasar_de_pocion(-1)
	elif event.is_action_pressed(&"recargar"):
		beber()
	var n := _numero_pulsado(event)                # 1, 2, 3: en el orden de POCIONES
	if n >= 0 and n < POCIONES.size():
		elegir(POCIONES[n])


# la siguiente de las que lleva (salta las que no tiene)
func _pasar_de_pocion(paso: int) -> void:
	var n := POCIONES.size()
	for k in range(1, n):
		var cual := POCIONES[wrapi(POCIONES.find(pocion) + paso * k, 0, n)]
		if _elegible(cual):
			elegir(cual)
			return


## Cuántas lleva y cuál va a lanzar lo enseña PocionesHud; aquí, solo que puede beberse una.
func municion() -> String:
	return "R / X: beber la azul" if puede_beber() else ""


func panel_hud() -> Control:
	if _hud == null or not is_instance_valid(_hud):
		_hud = PocionesHud.new(self)
	return _hud


# --- subir -------------------------------------------------------------------------------------------------------

func puede_montar() -> bool:
	return modo == Modo.A_PIE and fase == Fase.SUELO and is_on_floor() and not apuntando and _bebe_t < 0.0 and _levantandose < 0.0


func montar(cual: Escoba) -> void:
	if not (usando_en_red or puede_montar()):
		return
	escoba = cual
	escoba.ocupar()
	_escoba_desde = cual.cuerpo.global_transform
	velocity = Vector3.ZERO
	# la animación trae la escoba por su derecha: se pone de modo que la del mapa le quede a ese lado
	var hacia := cual.cuerpo.global_position - global_position
	hacia.y = 0.0
	if hacia.length() > 0.05:
		modelo.rotation.y = atan2(hacia.x, hacia.z) + PI / 2.0
	_giro = modelo.rotation.y
	_cambiar(Modo.MONTANDO)
	estado_anim = &"suelo"
	animador.estado("suelo")
	animador.mostrar_escoba(false)
	animador.subir()


func _montada() -> void:
	_cual_se_ve(true)
	sonar(&"escoba_montar", Vector3.INF, -2.0, false, true)
	_cambiar(Modo.VOLANDO)
	camara.alejar(1.3)


func _cambiar(nuevo: Modo) -> void:
	modo = nuevo
	_modo_t = 0.0
	if nuevo == Modo.VOLANDO and not is_instance_valid(_viento):
		_viento = Sonidos.bucle(&"bucle_escoba", self, -40.0, Vector3.UP)
	elif nuevo != Modo.VOLANDO and is_instance_valid(_viento):
		_viento.queue_free()
		_viento = null


# el viento de ir en escoba: más fuerte y más agudo cuanto más deprisa
func _sonar_viento(delta: float) -> void:
	if not is_instance_valid(_viento):
		return
	var r := clampf(velocity.length() / 14.0, 0.0, 1.3)
	var p := _viento as AudioStreamPlayer3D
	p.volume_db = move_toward(p.volume_db, lerpf(-22.0, 0.0, minf(r, 1.0)), 40.0 * delta)
	p.pitch_scale = lerpf(0.8, 1.25, minf(r, 1.0))


func _quieta(delta: float) -> void:
	velocity = Vector3(0.0, velocity.y - gravedad * delta, 0.0)
	move_and_slide()


# --- vuelo -------------------------------------------------------------------------------------------------------

func _volar(delta: float) -> void:
	var entrada := Vector2.ZERO
	var vertical := 0.0
	var rapido := false
	if controlable:
		entrada = mover_pedido()
		vertical = fuerza_tecla(&"saltar") - fuerza_tecla(&"descender")
		rapido = tecla(&"correr") or _correr_fijo
	if entrada.length() < 0.01:
		_correr_fijo = false
	var dir := Vector3(entrada.x, 0.0, entrada.y)
	if camara:
		dir = dir.rotated(Vector3.UP, camara.global_rotation.y)
	if global_position.y >= TECHO:
		vertical = minf(vertical, 0.0)
	var objetivo := dir * (vuelo_rapido if rapido else vuelo) + Vector3.UP * vertical * vuelo_vertical
	if apuntando:
		objetivo = Vector3(objetivo.x * 0.5, objetivo.y, objetivo.z * 0.5)
	var plano := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3(objetivo.x, 0.0, objetivo.z), vuelo_aceleracion * delta)
	velocity = Vector3(plano.x, move_toward(velocity.y, objetivo.y, vuelo_freno_vertical * delta), plano.z)
	move_and_slide()
	_empujar_cuerpos(delta)

	# se encara hacia donde vuela, levanta o hunde el morro y se ladea en los giros
	var antes := _giro
	if apuntando:
		_giro = lerp_angle(_giro, _rumbo_punteria(), 1.0 - exp(-14.0 * delta))
		_piernas = 0.0
	elif dir.length() > 0.1:
		_giro = lerp_angle(_giro, atan2(dir.x, dir.z), 1.0 - exp(-4.0 * delta))
	var gira := 0.0 if apuntando else angle_difference(antes, _giro) / delta
	var suave := 1.0 - exp(-6.0 * delta)
	_cabeceo = lerpf(_cabeceo, -clampf(velocity.y / vuelo_vertical, -1.0, 1.0) * cabeceo, suave)
	_alabeo = lerpf(_alabeo, -clampf(gira / 2.5, -1.0, 1.0) * alabeo, suave)
	_inclinar()

	if controlable and escoba.gastar(delta):
		en_todos(&"_soltar_en_el_aire", [true, 0.0])


# gira el modelo sobre el punto de giro de la escoba, no sobre los pies
func _inclinar() -> void:
	var b := Basis(Vector3.UP, _giro) * Basis(Vector3.RIGHT, _cabeceo) * Basis(Vector3.BACK, _alabeo)
	var p := Escoba.PIVOTE
	modelo.transform = Transform3D(b, Basis(Vector3.UP, _giro) * p - b * p)


func _enderezar() -> void:
	_cabeceo = 0.0
	_alabeo = 0.0
	modelo.transform = Transform3D(Basis(Vector3.UP, _giro), Vector3.ZERO)


# --- bajar -------------------------------------------------------------------------------------------------------

func _interactuar() -> void:
	match modo:
		Modo.A_PIE:
			if apuntado and apuntado.usable(self):
				super()
			else:
				beber()
		Modo.VOLANDO:
			if _altura() <= ALTURA_PARA_POSARSE:
				en_todos(&"_posar")
			else:
				en_todos(&"_soltar_en_el_aire", [false, escoba.durabilidad])


func _posar() -> void:
	if modo == Modo.VOLANDO:
		_cambiar(Modo.POSANDOSE)


## Metros que hay de los pies al suelo.
func _altura() -> float:
	var rayo := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3,
		global_position + Vector3.DOWN * 100.0, 1, [get_rid()])
	var suelo := get_world_3d().direct_space_state.intersect_ray(rayo)
	return INF if suelo.is_empty() else global_position.y - suelo.position.y


func _posarse(delta: float) -> void:
	velocity = Vector3(0.0, -3.0, 0.0)
	move_and_slide()
	var suave := 1.0 - exp(-12.0 * delta)
	_cabeceo = lerpf(_cabeceo, 0.0, suave)
	_alabeo = lerpf(_alabeo, 0.0, suave)
	_inclinar()
	if is_on_floor() and not animador.lanzando() and animador.actual == "volar":
		en_todos(&"_bajar_al_suelo", [escoba.durabilidad])
	elif _modo_t > 1.5:               # no había suelo donde posarse
		en_todos(&"_soltar_en_el_aire", [false, escoba.durabilidad])


## Ha tocado el suelo posándose: se baja de la escoba. "durabilidad": el vuelo que le queda, según su dueño (en las
## copias no se gasta).
func _bajar_al_suelo(durabilidad := -1.0) -> void:
	if escoba == null:
		return
	if durabilidad >= 0.0:
		escoba.durabilidad = durabilidad
	animador.cortar_tiro()            # en las copias puede que aún no haya acabado un tiro: se baja igual
	animador.estado("desmontar")
	velocity = Vector3.ZERO
	_enderezar()
	_cambiar(Modo.DESMONTANDO)
	if camara:
		camara.alejar(0.0)


func _desmontada() -> void:
	sonar(&"escoba_bajar", Vector3.INF, -2.0, false, true)
	var dejada := escoba
	_cual_se_ve(false)
	_a_pie()
	dejada.dejar(_escoba_pose)
	animador.estado("suelo")


## Salta de la escoba (o se le rompe) y cae. Entera, se queda flotando donde estaba.
func _soltar_en_el_aire(rota: bool, durabilidad := -1.0) -> void:
	if escoba == null:
		return
	if durabilidad >= 0.0:
		escoba.durabilidad = durabilidad
	var dejada := escoba
	var pose := _pose_escoba()
	var derecha := Basis(Vector3.UP, _giro) * Vector3.LEFT
	_enderezar()
	animador.volar(false)
	_a_pie()
	if rota:
		dejada.romper(pose.origin)
	else:
		dejada.dejar(pose, derecha * 1.8)    # se aparta para dejarle sitio
	fase = Fase.AIRE
	estado_anim = &"suelo"
	_viajar(&"saltar_escoba")
	_salto_t = Control_.SALTO_FIN - 0.5     # a los 0,45 s sigue con la de caer
	_tiempo_en_aire = 1.0
	_impulsado = true
	var arriba := minf(velocity.y, 0.0) if rota else maxf(velocity.y, 0.0) + 2.5   # un saltito para salir de ella
	velocity = Vector3(velocity.x * 0.5, arriba, velocity.z * 0.5)


## Se le va el tiro, y si iba en la escoba se cae de ella.
func aturdir(s: float) -> void:
	super(s)
	if not esta_aturdido():
		return
	if _tiro_t >= 0.0:
		_tiro_t = -1.0
		animador.cortar_tiro()
	if modo == Modo.VOLANDO or modo == Modo.POSANDOSE:
		_soltar_en_el_aire(false)


func _derribar(si: bool) -> void:
	if si:
		_tiro_t = -1.0
		animador.cortar_tiro()
		if modo == Modo.VOLANDO or modo == Modo.POSANDOSE:
			_soltar_en_el_aire(false)
		_levantandose = -1.0
	elif animador.levantarse(levantarse_anim):      # la de levantarse que mejor le va a cómo ha quedado (Derribo)
		_levantandose = 0.0
	super(si)


func _bloqueado() -> bool:
	return _levantandose >= 0.0 or super()


func _levantandose_paso(delta: float) -> void:
	if _levantandose < 0.0:
		return
	_levantandose += delta
	if _levantandose >= levantarse_s or esta_derribado():
		_levantandose = -1.0
		_poner_estado(estado_anim)


func _a_pie() -> void:
	escoba = null
	modo = Modo.A_PIE
	fase = Fase.SUELO
	animador.mostrar_escoba(true)
	if camara:
		camara.alejar(0.0)


# --- HUD y cambios de golpe ---------------------------------------------------------------------------------------

func aviso() -> String:
	if apuntando and cuantas(pocion) <= 0:
		return "Sin pociones rojas: llega una en %d s" % ceili(recarga_roja * (1.0 - rellenando()))
	if apuntando:
		return "Clic izq. / RT: lanzar"
	match modo:
		Modo.A_PIE: return super()
		Modo.VOLANDO: return "Espacio / A: subir · Ctrl / B: bajar · E / X: bajarse · clic der. / LT: apuntar"
	return ""


func vehiculo_restante() -> float:
	return escoba.durabilidad / escoba.duracion if escoba else -1.0


func info() -> String:
	var txt := super()
	if escoba:
		txt += "\nescoba: %s   %.1f s de vuelo   altura %.1f m" % [Modo.keys()[modo], escoba.durabilidad, global_position.y]
	return txt


func recolocar(donde: Transform3D) -> void:
	if escoba:
		var dejada := escoba
		_enderezar()
		animador.volar(false)
		_a_pie()
		dejada.devolver()
		estado_anim = &""
	_levantandose = -1.0
	super(donde)
	rojas = max_rojas
	_rellena = 0.0
	vitalidades = 0
	venenos = 0
	pocion = "roja"
	montaje.fisica.reset()


## Si el personaje desaparece montado (se elige otro), la escoba se queda donde estaba.
func _exit_tree() -> void:
	if _hud and is_instance_valid(_hud) and _hud.get_parent() == null:
		_hud.free()
	if escoba and is_instance_valid(escoba) and escoba.is_inside_tree():
		escoba.dejar(Transform3D(Basis(Vector3.UP, _giro), global_position + Vector3.UP * Escoba.ALTURA))
