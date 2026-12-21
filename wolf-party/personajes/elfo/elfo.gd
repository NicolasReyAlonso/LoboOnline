class_name Elfo
extends Personaje
## El elfo agotado (modelo de juego elfo_v8 del repo lobo-characters). Es el más bajito y el más rápido.
## El movimiento y el salto son los de Personaje; aquí van su montaje (colores, gorro y ropa con física), sus
## animaciones, la estamina y la azada:
##
##   clic izq. / RT   sin azada: esprintar (mantenido), la cuarta marcha. Gasta estamina
##                    con azada: azadazo. Quita 15 de vida y deja aturdido al rival
##   clic der. / LT   con azada: esprintar (mantenido)
##   Espacio / A      saltar; otra vez en el aire, voltereta (doble salto), con al menos "doble_salto_umbral" de estamina
##   E / X            coger la azada que se tiene en la mira; con ella en la mano, soltarla
##   rueda / cruceta  cambiar de skin (los colores, y sin gorro)
##   en el aire, contra un canto: se agarra solo (Personaje, «bordillos»). Colgado, Espacio / A sube y Ctrl / B suelta
##
## Árbol de animación (montado en _crear_arbol):
##   output <- arriba (Blend2, Spine y lo que cuelga) <- piernas (Blend2, lo demás) <- lleva (Blend2, brazo der.) <- estados
##                ^ accion_arriba                            ^ accion_piernas              ^ llevar_azada
## Las acciones (azadazo, coger_azada) son de cuerpo entero si está parado y de cintura para arriba en marcha.

signal azadazo_dado(posicion: Vector3, alcanzados: Array)         ## para colgar efectos y sonidos
signal azada_cogida(azada: Azada)
signal azada_soltada
signal voltereta(posicion: Vector3)
signal agotado                                                    ## se ha quedado sin estamina

const Montaje = preload("res://personajes/elfo/montaje.gd")
const MarchasElfo = preload("res://personajes/elfo/marchas_elfo.gd")
const SKINS := "res://personajes/elfo/skins/%s.tres"

# tiempos (s) y zancadas (m por ciclo) de las animaciones, de elfo/export/elfo_v8/informe.json en lobo-characters
const SALTO_DESPEGUE := 0.15
const SALTO_FIN := 0.56
const VOLTERETA_FIN := 0.60
const ATERRIZAJE_FIN := 0.46
const GOLPE_S := 0.34
const GOLPE_LIBRE_S := 0.62                  ## desde aquí se puede mover o dar otro
const EN_MANO_S := 0.26
const ZANCADAS := {&"andar": 1.06, &"trotar": 1.46, &"correr": 1.96, &"esprintar": 2.52}
const ESTADOS := {"suelo": "", "saltar": "saltar", "saltar_doble": "doble_salto", "caer": "caer", "aterrizar": "aterrizar",
	"caerse": "caerse", "levantarse": "levantarse", "aturdido": "aturdido", "agarrarse": "agarrarse", "colgado": "colgado",
	"subir": "subir", "encaramarse": "encaramarse", "colgado_lateral_der": "colgado_lateral_der", "colgado_lateral_izq": "colgado_lateral_izq"}
const ACCIONES := {"azadazo": "azadazo", "coger_azada": "coger_azada"}

@export_group("Marchas")                 # m/s. Los pies no patinan aunque se cambien
@export var velocidad_andar := 0.96
@export var velocidad_trotar := 2.3
@export var velocidad_correr := 4.2
@export var velocidad_esprintar := 6.5

@export_group("Estamina")
@export var estamina_maxima := 100.0
@export var gasto_esprintar := 22.0         ## por segundo
@export var recuperacion := 16.0            ## por segundo
@export var espera_recuperar := 0.8         ## s sin gastar antes de empezar a recuperar
@export_range(0.0, 1.0) var vuelve_a_esprintar := 0.2       ## fracción que hace falta tras vaciarla del todo
@export_range(0.0, 1.0) var jadea_hasta := 0.5              ## vaciada, parado jadea hasta llegar a esta fracción

@export_group("Doble salto")
@export var altura_doble_salto := 1.0       ## m que sube desde donde lo da
@export_range(0.0, 1.0) var doble_salto_umbral := 0.25      ## fracción de estamina que hace falta
@export_range(0.0, 1.0) var doble_salto_coste := 0.25       ## fracción que gasta

@export_group("Azada")                     # los golpes que aguanta y lo que tarda en reaparecer, en objetos/azada
@export var danio_azada := 15.0             ## vida que quita el azadazo
@export var aturdimiento := 1.5             ## s que deja aturdido al rival
@export var empuje_azada := 2.5             ## m/s
@export var alcance_azada := 1.9            ## m, de centro a centro
@export var angulo_azada := 45.0            ## grados a cada lado del frente
@export var avance_azada := 1.5             ## m/s que se echa adelante, parado

var montaje: Dictionary
var arbol: AnimationTree
var estamina := 100.0
var esprintando := false
var sin_aliento := false                 ## la ha vaciado: no esprinta hasta recuperar un poco
var azada: Azada                         ## la que lleva (null: ninguna)
var accion := ""                         ## "" o la de ACCIONES en curso
## Los colores que lleva. Se puede poner otra en cualquier momento, aparte de las skins.
var paleta: PaletaElfo:
	set(v):
		paleta = v
		repintar()
## En una partida en red, los colores de su jugador (ReglasPartida.paleta): la skin ya no los cambia.
var paleta_fija: PaletaElfo:
	set(v):
		paleta_fija = v
		paleta = v

var _t := 0.0                            # s dentro de "accion"
var _golpeado_ya := false
var _cuerpo_entero := false
var _pendiente := 0.0                    # s que se recuerda el último clic
var _desde_gasto := INF
var _jadea := false
var _doble_usado := false
var _levantandose := -1.0
var _azada_desde := Transform3D.IDENTITY
var _arriba := 0.0
var _abajo := 0.0
var _lleva := 0.0
var estela: Efectos.Estela      ## la de la chapa al dar el azadazo
var _hud: AzadaHud


func _preparar_modelo() -> void:
	estamina = estamina_maxima
	marchas = MarchasElfo.new(anim_player, ZANCADAS, {&"andar": velocidad_andar, &"trotar": velocidad_trotar,
		&"correr": velocidad_correr, &"esprintar": velocidad_esprintar})
	montaje = Montaje.montar(modelo)
	_crear_arbol()
	estela = EfectosAzada.poner_estela(self)


# --- skins, colores y gorro ---------------------------------------------------------------------------------------

## Skins: personajes/elfo/skins/<id>.tres. Sin ficha (o &""), los colores del modelo.
func _poner_skin(s: StringName) -> void:
	if paleta_fija:
		paleta = paleta_fija
		return
	var ruta := SKINS % s
	paleta = load(ruta) if s != &"" and ResourceLoader.exists(ruta) else PaletaElfo.new()


## Vuelve a poner los colores de "paleta" (tras cambiarle alguno).
func repintar() -> void:
	if paleta and not montaje.is_empty():
		Montaje.poner_paleta(montaje, paleta)


## Ponerse o quitarse el gorro sin cambiar de colores.
func poner_gorro(si: bool) -> void:
	Montaje.ropa(montaje, "Gorro", si)


func lleva_gorro() -> bool:
	return montaje.puestas["Gorro"]


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if not controlable:
		return
	for par in [[&"arma_siguiente", 1], [&"arma_anterior", -1]]:
		if _recien_pulsada(event, par[0]):
			cambiar_skin(par[1])
	elegir_skin(_numero_pulsado(event))


# --- árbol de animación -------------------------------------------------------------------------------------------

# filtra un nodo de mezcla al hueso "raiz" y lo que cuelga de él (o, con dentro = false, a todo lo demás)
func _filtrar(nodo: AnimationNode, raiz: String, dentro: bool) -> void:
	var sk: Skeleton3D = montaje.esqueleto
	var hasta_esqueleto := String(anim_player.get_animation(&"reposo").track_get_path(0).get_concatenated_names())
	nodo.filter_enabled = true
	for b in sk.get_bone_count():
		var h := b
		while h >= 0 and sk.get_bone_name(h) != raiz:
			h = sk.get_bone_parent(h)
		if (h >= 0) == dentro:
			nodo.set_filter_path(NodePath(hasta_esqueleto + ":" + sk.get_bone_name(b)), true)


func _transicion(raiz: AnimationNodeBlendTree, nombre: String, animaciones: Dictionary, fundido: float, prefijo: String) -> void:
	var cambio := AnimationNodeTransition.new()
	cambio.xfade_time = fundido
	cambio.allow_transition_to_self = true
	for e in animaciones:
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
	for i in animaciones.size():
		raiz.connect_node(nombre, i, prefijo + animaciones.keys()[i])


func _mezclar(raiz: AnimationNodeBlendTree, nombre: String, abajo: String, encima: String, hueso: String, dentro := true) -> void:
	var m := AnimationNodeBlend2.new()
	_filtrar(m, hueso, dentro)
	raiz.add_node(nombre, m)
	raiz.connect_node(nombre, 0, abajo)
	raiz.connect_node(nombre, 1, encima)


func _crear_arbol() -> void:
	var raiz := AnimationNodeBlendTree.new()
	_transicion(raiz, "estados", ESTADOS, 0.12, "e_")
	_transicion(raiz, "accion_piernas", ACCIONES, 0.05, "p_")
	_transicion(raiz, "accion_arriba", ACCIONES, 0.05, "a_")
	var llevar := AnimationNodeAnimation.new()
	llevar.animation = &"llevar_azada"
	raiz.add_node("llevar_azada", llevar)
	_mezclar(raiz, "lleva", "estados", "llevar_azada", "RightShoulder")
	_mezclar(raiz, "piernas", "lleva", "accion_piernas", "Spine", false)
	_mezclar(raiz, "arriba", "piernas", "accion_arriba", "Spine")
	raiz.connect_node("output", 0, "arriba")
	arbol = AnimationTree.new()
	arbol.name = "AnimationTree"
	modelo.add_child(arbol)
	arbol.anim_player = arbol.get_path_to(anim_player)
	arbol.root_motion_track = pista_raiz()          # subir y encaramarse: el que sube es el cuerpo (Personaje._subiendo)
	arbol.tree_root = raiz
	arbol.active = true
	for m in ["lleva", "piernas", "arriba"]:
		arbol.set("parameters/%s/blend_amount" % m, 0.0)
	# las transiciones necesitan un estado desde el principio: sin él no sacan nada y el esqueleto se queda en pose T
	arbol.set("parameters/estados/transition_request", "suelo")
	arbol.set("parameters/accion_piernas/transition_request", "azadazo")
	arbol.set("parameters/accion_arriba/transition_request", "azadazo")
	arbol.advance(0.0)


# --- lo que pide Personaje --------------------------------------------------------------------------------------

func _pedir_estado(e: String) -> void:
	arbol.set("parameters/estados/transition_request", e)


func _poner_estado(estado: StringName) -> void:
	if esta_derribado() or _levantandose >= 0.0:
		return
	match estado:
		&"saltar", &"saltar_doble", &"caer", &"aturdido", &"agarrarse", &"colgado", &"subir", &"encaramarse": _pedir_estado(estado)
		&"colgado_lateral_der", &"colgado_lateral_izq":
			ritmo_lateral(arbol, "e_" + estado)
			_pedir_estado(estado)
		&"pisar_suelo": _pedir_estado("aterrizar")
		_: _pedir_estado("suelo")


func _animar_marchas(v: float) -> void:
	marchas.actualizar(arbol, "parameters/e_suelo/", v)


func _salto(_con_carrerilla: bool) -> Array:
	return [&"saltar", SALTO_DESPEGUE]


## Las medidas de sus animaciones de los cantos, de montaje.json (las saca exportar.py, en lobo-characters).
func _datos_trepar() -> Dictionary:
	return montaje.datos.get("bordillos", {})


func _al_agarrarse() -> void:
	_cortar()


func _salto_acabado() -> bool:
	return _salto_t >= (VOLTERETA_FIN if estado_anim == &"saltar_doble" else SALTO_FIN) - 0.03


func _grueso() -> float:
	return 0.09


func _duracion_aterrizaje() -> float:
	return ATERRIZAJE_FIN - 0.12


func _bloqueado() -> bool:
	return _levantandose >= 0.0 or (_cuerpo_entero and accion != "" and _t < GOLPE_LIBRE_S) or super()


func _physics_process(delta: float) -> void:
	super(delta)
	Montaje.estela(montaje, velocity)
	montaje.azada.get_parent().visible = not en_bordillo()      # colgado o subiendo, con las dos manos libres
	_arbol_en_bordillo(arbol, delta)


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
	_actualizar_accion(delta)


# --- estamina ------------------------------------------------------------------------------------------------------

func _boton_esprintar() -> StringName:
	return &"accion_secundaria" if azada else &"accion_principal"


func _actualizar_estamina(delta: float) -> void:
	if not es_copia():                # la estamina es del dueño; a las copias solo les llega si jadea
		var pide := controlable and _hay_entrada and tecla(_boton_esprintar())
		esprintando = pide and not sin_aliento and estamina > 0.0 and accion != "coger_azada" and not _bloqueado()
		marcha_impuesta = &"esprintar" if esprintando else &""
		_desde_gasto += delta
		if esprintando:
			gastar_estamina(gasto_esprintar * delta)
		elif _desde_gasto >= espera_recuperar:
			estamina = minf(estamina + recuperacion * delta, estamina_maxima)
		var queda := estamina / estamina_maxima
		if sin_aliento and queda >= vuelve_a_esprintar:
			sin_aliento = false
		if _jadea and queda >= jadea_hasta:
			_jadea = false
	var m := marchas as MarchasElfo
	m.jadeo = move_toward(m.jadeo, 1.0 if _jadea else 0.0, delta / 0.45)


func gastar_estamina(cuanta: float) -> void:
	estamina = maxf(estamina - cuanta, 0.0)
	_desde_gasto = 0.0
	if estamina <= 0.0 and not sin_aliento:
		sin_aliento = true
		_jadea = true
		agotado.emit()


## Para la barra del marcador.
func barra_estamina() -> Dictionary:
	return {"queda": estamina / estamina_maxima, "marca": doble_salto_umbral, "agotado": sin_aliento}


# --- doble salto ---------------------------------------------------------------------------------------------------

func puede_doble_salto() -> bool:
	return fase == Fase.AIRE and not _doble_usado and not esta_derribado() and not esta_aturdido() and _levantandose < 0.0 \
		and estamina >= doble_salto_umbral * estamina_maxima


## Voltereta hacia delante en el aire: vuelve a subir y, si se pide, cambia de rumbo.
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
		var v := maxf(Vector2(velocity.x, velocity.z).length(), velocidad_trotar)
		velocity.x = dir.x * v
		velocity.z = dir.z * v
	if accion != "":
		_poner_accion("")
	_salto_t = 0.0
	_viajar(&"saltar_doble")
	voltereta.emit(global_position)


# --- azada ---------------------------------------------------------------------------------------------------------

func puede_coger() -> bool:
	return azada == null and accion == "" and (fase == Fase.SUELO or fase == Fase.ATERRIZA) and not _bloqueado()


func coger(cosa: Interactuable) -> void:
	if not cosa is Azada or not (usando_en_red or puede_coger()):
		return
	azada = cosa
	azada.ocupar()
	_azada_desde = azada.cuerpo.global_transform
	var d := azada.global_position - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		modelo.rotation.y = atan2(d.x, d.z)
	_poner_accion("coger_azada")
	_cuerpo_entero = true


func _interactuar() -> void:
	if apuntado and apuntado.usable(self):          # una puerta o una cama, también con la azada en la mano
		super()
	elif azada:
		if accion == "" or _t >= GOLPE_LIBRE_S:
			_dejar_azada()
	else:
		super()


# la suelta delante de él; dónde, lo dice el dueño para que quede en el mismo sitio en todos los equipos
func _dejar_azada() -> void:
	if azada and not es_copia():
		en_todos(&"soltar_azada", [global_position + _frente() * 0.45, modelo.global_rotation.y])


## La deja clavada en "donde" (por defecto, delante de él).
func soltar_azada(donde := Vector3.INF, giro := INF) -> void:
	if azada == null:
		return
	var dejada := azada
	_sin_azada()
	dejada.dejar(global_position + _frente() * 0.45 if donde == Vector3.INF else donde,
		modelo.global_rotation.y if is_inf(giro) else giro)
	azada_soltada.emit()


func metodos_red() -> Array[StringName]:
	return [&"_azadazo", &"soltar_azada", &"_gastar_azada"]


## Lo que lo delata si lo ven (ReglasPartida).
func habilidades_red() -> Array[StringName]:
	return [&"_azadazo", &"soltar_azada"]


## Si jadea (la estamina es del dueño), para que las copias jadeen también.
func propiedades_red() -> Array[StringName]:
	return [&"_jadea"]


func info_red() -> String:
	return "accion=%s azada=%s" % [accion, azada.name if azada else "-"]


func _sin_azada() -> void:
	azada = null
	montaje.azada.visible = false
	if accion != "":
		_poner_accion("")


## La azada en la pantalla (AzadaHud), para el marcador.
func panel_hud() -> Control:
	if _hud == null or not is_instance_valid(_hud):
		_hud = AzadaHud.new(self)
	return _hud


func municion() -> String:
	return "Azada: %d golpe%s" % [azada.quedan, "" if azada.quedan == 1 else "s"] if azada else ""


func _accion_pulsada(cual: StringName) -> void:
	if cual == &"accion_principal" and azada:
		_pendiente = 0.3


func _poner_accion(nombre: String) -> void:
	accion = nombre
	_t = 0.0
	_golpeado_ya = false
	_cuerpo_entero = false
	if nombre != "":
		arbol.set("parameters/accion_arriba/transition_request", nombre)
		arbol.set("parameters/accion_piernas/transition_request", nombre)


func _actualizar_accion(delta: float) -> void:
	_t += delta
	_pendiente = maxf(_pendiente - delta, 0.0)
	if accion == "coger_azada" and not montaje.azada.visible:
		# la del mapa va a la mano mientras él la alcanza, y al cogerla se cambia por la suya
		var w := smoothstep(0.0, 1.0, _t / EN_MANO_S)
		azada.cuerpo.global_transform = _azada_desde.interpolate_with((montaje.azada as Node3D).global_transform, w)
		if _t >= EN_MANO_S:
			azada.cuerpo.visible = false
			montaje.azada.visible = true
			azada_cogida.emit(azada)
	elif accion == "azadazo" and not _golpeado_ya and _t >= GOLPE_S:
		_golpeado_ya = true
		_dar()
	if accion != "" and _t >= anim_player.get_animation(ACCIONES[accion]).length - 0.02:
		_poner_accion("")

	var libre := accion == "" or (accion == "azadazo" and _t >= GOLPE_LIBRE_S)
	if _pendiente > 0.0 and azada and montaje.azada.visible and libre and controlable and estado_anim != &"saltar_doble" \
			and not esta_derribado() and not esta_aturdido() and _levantandose < 0.0:
		_pendiente = 0.0
		en_todos(&"_azadazo", [fase == Fase.SUELO and not _hay_entrada and rapidez < 0.8])

	# cuánto manda la acción: arriba, siempre; en las piernas, si empezó parado y no se ha vuelto a mover
	var parado := accion != "" and _cuerpo_entero and (fase == Fase.SUELO or fase == Fase.ATERRIZA) \
		and (_t < GOLPE_LIBRE_S or not _hay_entrada)
	_arriba = move_toward(_arriba, 1.0 if accion != "" else 0.0, delta / (0.07 if accion != "" else 0.16))
	_abajo = move_toward(_abajo, 1.0 if parado else 0.0, delta / (0.08 if parado else 0.16))
	_lleva = move_toward(_lleva, 1.0 if montaje.azada.visible and not en_bordillo() else 0.0, delta / 0.15)
	arbol.set("parameters/arriba/blend_amount", _arriba)
	arbol.set("parameters/piernas/blend_amount", _abajo)
	arbol.set("parameters/lleva/blend_amount", _lleva)


## Da un azadazo, parado (de cuerpo entero) o en marcha.
func _azadazo(cuerpo_entero: bool) -> void:
	_pendiente = 0.0
	_poner_accion("azadazo")
	_cuerpo_entero = cuerpo_entero
	if _cuerpo_entero and not es_copia():
		velocity += _frente() * avance_azada


func _frente() -> Vector3:
	return Vector3(0, 0, 1).rotated(Vector3.UP, modelo.global_rotation.y)


## Llega el azadazo: quita danio_azada, empuja un poco y deja aturdido a quien haya delante. Solo gasta la azada si le da a alguien.
func _dar() -> void:
	var frente := _frente()
	var tope := cos(deg_to_rad(angulo_azada))
	var alcanzados := []
	for par in golpeables_cerca(global_position, alcance_azada + 1.0):
		var quien: Node3D = par[0]
		var d := quien.global_position - global_position
		var alto := absf(d.y)
		d.y = 0.0
		if alto > 1.6 or d.length() > alcance_azada or (d.length() > 0.2 and d.normalized().dot(frente) < tope):
			continue
		alcanzados.append(quien)
		golpear(quien, danio_azada, frente * empuje_azada, aturdimiento)
	var punto := global_position + frente * 1.1 + Vector3.UP * 0.7
	azadazo_dado.emit(punto, alcanzados)
	EfectosAzada.golpe(self, alcanzados)
	sonar(&"azadazo", punto, -1.0)
	if alcanzados.is_empty() or es_copia():         # si ha dado a alguien lo dice el dueño
		return
	sacudida.emit(0.02, 0.15)
	en_todos(&"_gastar_azada", [punto])


## Ha dado a alguien: la azada pierde un golpe, y con el último se rompe.
func _gastar_azada(punto: Vector3) -> void:
	if azada and azada.gastar():
		var se_rompe := azada
		azada = null
		montaje.azada.visible = false
		se_rompe.romper(punto)


# --- golpes que recibe, aturdido y derribo --------------------------------------------------------------------------

func aturdir(s: float) -> void:
	super(s)
	if esta_aturdido():
		_cortar()


# deja a medias lo que estuviera haciendo; si aún no tenía la azada en la mano, se queda donde estaba
func _cortar() -> void:
	_pendiente = 0.0
	if accion == "coger_azada" and azada and not montaje.azada.visible:
		var a := azada
		_sin_azada()
		a.dejar(a.global_position, a.global_rotation.y)
	elif accion != "":
		_poner_accion("")


func _derribar(si: bool) -> void:
	_pedir_estado("caerse" if si else _estado_levantarse(arbol))
	if si:
		_cortar()
		if not Red.activa():
			soltar_azada()
		else:
			_dejar_azada()            # en red la suelta el dueño, donde la tiene él
	else:
		_levantandose = 0.0


# --- marcador y cambios de golpe -------------------------------------------------------------------------------------

func info() -> String:
	var t := super()
	if mezcla_marchas > 1.5:
		t = t.replace("marchas: correr", "marchas: esprintar")
	return t + "\nestamina: %d / %d%s%s   azada: %s   acción: %s" % [roundi(estamina), roundi(estamina_maxima),
		"  ESPRINTA" if esprintando else "", "  SIN ALIENTO" if sin_aliento else "",
		"%d golpes" % azada.quedan if azada else "no", accion if accion != "" else "-"]


func recolocar(donde: Transform3D) -> void:
	if azada:
		var a := azada
		_sin_azada()
		a.devolver()
	super(donde)
	_levantandose = -1.0
	_poner_accion("")
	estamina = estamina_maxima
	sin_aliento = false
	_jadea = false
	_pedir_estado("suelo")
	Montaje.reiniciar(montaje)


## Si el personaje desaparece (se elige otro), la azada se queda donde estaba.
func _exit_tree() -> void:
	if azada and is_instance_valid(azada) and azada.is_inside_tree():
		azada.dejar(global_position, global_rotation.y + modelo.rotation.y)
		azada = null
	if _hud and is_instance_valid(_hud) and _hud.get_parent() == null:
		_hud.free()


# el doble salto suena a voltereta (en todos: el estado viaja por la red)
func _sonar_estado(estado: StringName) -> void:
	super(estado)
	if estado == &"saltar_doble":
		sonar(&"voltereta", Vector3.INF, 0.0, true, true)
