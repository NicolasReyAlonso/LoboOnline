class_name Bruja
extends Personaje
## La bruja (modelo de juego bruja_v30 del repo lobo-characters). El movimiento y el salto a pie son los de Personaje;
## aquí van su montaje (física de la ropa y el pelo, ojos), sus animaciones (control.gd) y la escoba:
##
##   a pie --E sobre una escoba--> MONTANDO --> VOLANDO --E cerca del suelo--> POSANDOSE --> DESMONTANDO --> a pie
##                                              VOLANDO --E en alto, o escoba agotada--> a pie, cayendo
##
## Volando: WASD (respecto a la cámara) · Mayús más deprisa · Espacio / A sube · Ctrl / B baja

const Montaje = preload("montaje.gd")
const Control_ = preload("control.gd")
const MODELO := "res://personajes/bruja/modelo/"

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

var montaje: Dictionary
var animador: Control_
var modo := Modo.A_PIE
var escoba: Escoba                   ## la que se lleva

var _modo_t := 0.0
var _escoba_desde: Transform3D       # dónde estaba la del mapa al ir a montar
var _escoba_pose: Transform3D        # dónde está la que mueve la animación
var _giro := 0.0
var _cabeceo := 0.0
var _alabeo := 0.0


func _preparar_modelo() -> void:
	var zancadas := {}
	for m in Marchas.NOMBRES:         # zancada = velocidad sin patinar (informe.json) por lo que dura el ciclo
		zancadas[m] = Control_.VELOCIDADES[String(m)] * anim_player.get_animation(m).length
	marchas = Marchas.new(anim_player, zancadas)
	montaje = Montaje.montar(modelo, Montaje.leer(MODELO + "fisica.json"))
	animador = Control_.new()
	animador.name = "Animador"
	add_child(animador)
	animador.preparar(modelo, montaje, load("res://objetos/escoba/escoba.glb"),
		{"roja": load(MODELO + "pocion_roja.glb"), "azul": load(MODELO + "pocion_azul.glb")},
		Montaje.leer(MODELO + "props.json"), marchas.crear_arbol(&"reposo"))
	animador.montada.connect(_montada)
	animador.desmontada.connect(_desmontada)
	animador.estado("suelo")
	animador.arbol.advance(0.0)       # pose de reposo desde el primer fotograma


func _poner_estado(estado: StringName) -> void:
	match estado:
		&"saltar": animador.saltar()
		&"caer": animador.caer()
		&"pisar_suelo": animador.aterrizar("suelo")
		_: animador.estado("suelo")


func _animar_marchas(v: float) -> void:
	marchas.actualizar(animador.arbol, "parameters/a_suelo/", v)


func _salto(_con_carrerilla: bool) -> Array:
	return [&"saltar", SALTO_IMPULSO_S]


func _salto_acabado() -> bool:
	return _salto_t >= Control_.SALTO_FIN - 0.05


func _duracion_aterrizaje() -> float:
	return Control_.ATERRIZAJE_FIN - 0.18


func _physics_process(delta: float) -> void:
	if modo == Modo.A_PIE:
		super(delta)
	else:
		apuntado = null
		_modo_t += delta
		match modo:
			Modo.VOLANDO: _volar(delta)
			Modo.POSANDOSE: _posarse(delta)
			_: _quieta(delta)         # montando y desmontando: la animación lo hace todo
		rapidez = Vector2(velocity.x, velocity.z).length()
	Montaje.estela(montaje, velocity)     # el aire empuja la ropa al avanzar


# la escoba del mapa acompaña a la de la animación al montar y al desmontar (los huesos se mueven fuera de la física)
func _process(delta: float) -> void:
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


# --- subir -------------------------------------------------------------------------------------------------------

func puede_montar() -> bool:
	return modo == Modo.A_PIE and fase == Fase.SUELO and is_on_floor() and not animador.lanzando()


func montar(cual: Escoba) -> void:
	if not puede_montar():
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
	_cambiar(Modo.VOLANDO)
	camara.alejar(1.3)


func _cambiar(nuevo: Modo) -> void:
	modo = nuevo
	_modo_t = 0.0


func _quieta(delta: float) -> void:
	velocity = Vector3(0.0, velocity.y - gravedad * delta, 0.0)
	move_and_slide()


# --- vuelo -------------------------------------------------------------------------------------------------------

func _volar(delta: float) -> void:
	var entrada := Vector2.ZERO
	var vertical := 0.0
	var rapido := false
	if controlable:
		entrada = Input.get_vector(&"mover_izquierda", &"mover_derecha", &"mover_adelante", &"mover_atras")
		vertical = Input.get_action_strength(&"saltar") - Input.get_action_strength(&"descender")
		rapido = Input.is_action_pressed(&"correr") or _correr_fijo
	if entrada.length() < 0.01:
		_correr_fijo = false
	var dir := Vector3(entrada.x, 0.0, entrada.y)
	if camara:
		dir = dir.rotated(Vector3.UP, camara.global_rotation.y)
	if global_position.y >= TECHO:
		vertical = minf(vertical, 0.0)
	var objetivo := dir * (vuelo_rapido if rapido else vuelo) + Vector3.UP * vertical * vuelo_vertical
	var plano := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3(objetivo.x, 0.0, objetivo.z), vuelo_aceleracion * delta)
	velocity = Vector3(plano.x, move_toward(velocity.y, objetivo.y, vuelo_freno_vertical * delta), plano.z)
	move_and_slide()
	_empujar_cuerpos(delta)

	# se encara hacia donde vuela, levanta o hunde el morro y se ladea en los giros
	var antes := _giro
	if dir.length() > 0.1:
		_giro = lerp_angle(_giro, atan2(dir.x, dir.z), 1.0 - exp(-4.0 * delta))
	var gira := angle_difference(antes, _giro) / delta
	var suave := 1.0 - exp(-6.0 * delta)
	_cabeceo = lerpf(_cabeceo, -clampf(velocity.y / vuelo_vertical, -1.0, 1.0) * cabeceo, suave)
	_alabeo = lerpf(_alabeo, -clampf(gira / 2.5, -1.0, 1.0) * alabeo, suave)
	_inclinar()

	if controlable and escoba.gastar(delta):
		_soltar_en_el_aire(true)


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
			super()
		Modo.VOLANDO:
			if _altura() <= ALTURA_PARA_POSARSE:
				_cambiar(Modo.POSANDOSE)
			else:
				_soltar_en_el_aire(false)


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
	if is_on_floor() and animador.bajar():
		velocity = Vector3.ZERO
		_enderezar()
		_cambiar(Modo.DESMONTANDO)
		camara.alejar(0.0)
	elif _modo_t > 1.5:               # no había suelo donde posarse
		_soltar_en_el_aire(false)


func _desmontada() -> void:
	var dejada := escoba
	_cual_se_ve(false)
	_a_pie()
	dejada.dejar(_escoba_pose)
	animador.estado("suelo")


## Salta de la escoba (o se le rompe) y cae. Entera, se queda flotando donde estaba.
func _soltar_en_el_aire(rota: bool) -> void:
	var dejada := escoba
	var pose := _pose_escoba()
	_enderezar()
	animador.volar(false)
	_a_pie()
	if rota:
		dejada.romper(pose.origin)
	else:
		dejada.dejar(pose)
	fase = Fase.AIRE
	estado_anim = &"suelo"
	_viajar(&"caer")
	_salto_t = 999.0
	_tiempo_en_aire = 1.0
	_impulsado = true
	velocity = Vector3(velocity.x * 0.5, minf(velocity.y, 0.0), velocity.z * 0.5)


func _a_pie() -> void:
	escoba = null
	modo = Modo.A_PIE
	fase = Fase.SUELO
	animador.mostrar_escoba(true)
	if camara:
		camara.alejar(0.0)


# --- HUD y cambios de golpe ---------------------------------------------------------------------------------------

func aviso() -> String:
	match modo:
		Modo.A_PIE: return super()
		Modo.VOLANDO: return "Espacio / A: subir · Ctrl / B: bajar · E / X: bajarse"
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
	super(donde)
	montaje.fisica.reset()


## Si el personaje desaparece montado (se elige otro), la escoba se queda donde estaba.
func _exit_tree() -> void:
	if escoba and is_instance_valid(escoba) and escoba.is_inside_tree():
		escoba.dejar(Transform3D(Basis(Vector3.UP, _giro), global_position + Vector3.UP * Escoba.ALTURA))
