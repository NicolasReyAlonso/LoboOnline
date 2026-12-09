class_name Personaje
extends CharacterBody3D
## Base de todos los personajes jugables: entrada (teclado y mando), movimiento relativo a la cámara, marchas, salto,
## caída, aterrizaje y empuje de cajas. Cada personaje pone su modelo y sus animaciones redefiniendo los métodos de
## "lo que pone cada personaje", y lo que sepa hacer aparte (atacar, lanzar...).
##
## La escena de un personaje: raíz con su script, un CollisionShape3D y el modelo en un hijo "Modelo" que mira a +Z,
## con su AnimationPlayer.
##
## Vida: cada golpe (recibir_golpe) quita vida y empuja el cuerpo; a 0 queda derribado DERRIBADO_S segundos y se
## levanta con la vida llena. Los ataques buscan lo que pueden golpear en el grupo "golpeables". La recuperan las
## pociones de vitalidad (curar) y las camas: acostarse() lo tumba en una, y mientras está en ella no es controlable.

signal sacudida(intensidad: float, duracion: float)  ## para que tiemble la cámara
signal vida_cambiada(vida: float, maxima: float)
signal derribado
signal levantado
signal aturdido(segundos: float)      ## por un parry o un azadazo: ni se mueve ni actúa

enum Fase { SUELO, PREPARA_SALTO, AIRE, ATERRIZA }

## Con el stick por debajo de esto se anda; por encima, se trota.
const STICK_TROTE := 0.7
const STICK_ANDAR_PLENO := 0.35     ## a partir de aquí el stick pide la velocidad de andar completa

## Rig de cámara: su giro (eje Y) decide hacia dónde es "adelante".
@export var camara: Node3D

@export_group("Movimiento")
@export var aceleracion := 7.0          ## m/s² al arrancar / cambiar de marcha
@export var frenado := 9.0              ## m/s² al soltar o bajar de marcha
@export var velocidad_giro := 9.0       ## lo rápido que el modelo se encara hacia donde vas
@export var gravedad := 18.0
@export var altura_salto := 1.3         ## m
@export var control_aire := 0.3         ## fracción de la aceleración que queda en el aire
@export var velocidad_salto := 0.0      ## m/s: tope al saltar, frena en la batida (0 = salta a la velocidad que lleve)
@export var empuje_cajas := 6.0
@export_range(0.0, 1.0) var agarre_hielo := 0.2    ## fracción de aceleración y de frenado que queda sobre el hielo

@export_group("Vida")
@export var vida_maxima := 100.0
@export var peso := 1.0                 ## cuanto más, menos le mueven los golpes
@export var derribado_s := 3.0          ## en el suelo antes de levantarse

@onready var modelo: Node3D = $Modelo
@onready var anim_player: AnimationPlayer = $Modelo/AnimationPlayer

var ficha: FichaPersonaje
## false: no hace caso a la entrada (en los menús, o tumbado en una cama)
var controlable: bool:
	get: return _mandado and cama == null
	set(v): _mandado = v
var cama: Cama                           ## en la que está tumbado
## Skin puesta: un id de ficha.skins (&"" = la de por defecto). Se puede cambiar en cualquier momento, también antes
## de meterlo en la escena; quien la pinta es _poner_skin.
var skin: StringName = &"":
	set(v):
		skin = v
		if is_node_ready():
			_poner_skin(skin)

var marchas: Marchas
var apuntado: Interactuable              ## lo que se tiene en la mira y se puede usar de cerca
var marcha_impuesta: StringName = &""    ## si no es "", no deja ir en otra marcha (p. ej. apuntando)
var fase := Fase.SUELO
var estado_anim: StringName = &"suelo"
var marcha: StringName = &"trotar"
var rapidez := 0.0                       ## velocidad horizontal real (m/s)
var mezcla_marchas: float:
	get: return marchas.mezcla

var _hay_entrada := false
var _salto_t := 0.0
var _salto_impulso_en := 0.0
var _salto_con_carrerilla := false
var _impulsado := false
var _tiempo_en_aire := 0.0
var _aterriza_t := 0.0
var _correr_fijo := false                ## con mando: pulsar el stick izquierdo deja puesto el correr hasta soltarlo
var _pulsadas := {}
var vida := 100.0
var escudo: Escudo                       ## el que le ha puesto Baltasar, mientras le dure
var vinculo: Vinculo                     ## enamorado por Cupido: el daño que recibe se lo lleva también su pareja
var _derribado_t := -1.0                 # >= 0: en el suelo, desde hace tanto
var _aturdido_t := 0.0                   # tras un golpe, un momento casi sin control: manda el empujón
var _parado_t := 0.0                     # aturdir(): lo que le queda sin poder moverse ni actuar
var _mandado := true
var _cama_t := 0.0                       # 0 de pie .. 1 tumbado
var _cama_desde := Vector3.ZERO          # dónde estaba de pie, y hacia dónde miraba
var _cama_giro := 0.0
var _saliendo := false
var _forma_de_pie: Transform3D
var _en_hielo := false


func _ready() -> void:
	add_to_group(&"personajes")
	add_to_group(&"golpeables")
	vida = vida_maxima
	floor_snap_length = 0.3
	_preparar_modelo()
	Toon.vestir(modelo)
	if skin == &"" and ficha:
		skin = ficha.skin_por_defecto()
	_poner_skin(skin)
	_animar_marchas(0.0)


# --- lo que pone cada personaje ------------------------------------------------------------------------------------

## Montar el modelo y sus animaciones; tiene que dejar creado "marchas".
func _preparar_modelo() -> void:
	pass


## Ponerse la skin (uno de los ids de ficha.skins). Solo los personajes que tienen skins lo redefinen.
func _poner_skin(_skin: StringName) -> void:
	pass


## Poner la animación de un estado: &"suelo", &"aturdido", &"caer", &"pisar_suelo" o lo que devuelva _empezar_animacion_salto.
func _poner_estado(_estado: StringName) -> void:
	pass


## Mezcla de las marchas para la velocidad v.
func _animar_marchas(_v: float) -> void:
	pass


## Devuelve el nombre del estado de salto y cuánto tardan los pies en dejar el suelo (s).
func _salto(_con_carrerilla: bool) -> Array:
	return [&"saltar", 0.3]


## Ya en el aire: ¿ha acabado la animación de salto y toca la de caída?
func _salto_acabado() -> bool:
	return true


func _duracion_aterrizaje() -> float:
	return 0.3


## ¿Ahora mismo no se puede mover?
func _bloqueado() -> bool:
	return esta_derribado() or esta_aturdido() or (fase == Fase.PREPARA_SALTO and not _salto_con_carrerilla)


## Caer al suelo (si) o levantarse (no) con la vida a 0. Por defecto se tumba el modelo de espaldas.
func _derribar(si: bool) -> void:
	var t := create_tween()
	t.tween_property(modelo, "rotation:x", -PI / 2.0 if si else 0.0, 0.45 if si else 0.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if si else Tween.EASE_IN_OUT)


## Lo que haga cada personaje al recibir un golpe (cortar lo que estuviera haciendo...).
func _golpeado(_danio: float, _empuje: Vector3) -> void:
	pass


## Al principio de cada paso de física, antes de leer la entrada.
func _antes_de_moverse(_delta: float) -> void:
	pass


## Se ha pulsado &"accion_principal" o &"accion_secundaria".
func _accion_pulsada(_accion: StringName) -> void:
	pass


## ¿Está como para subirse a un vehículo?
func puede_montar() -> bool:
	return false


## Subirse a una escoba (solo quien tenga la habilidad &"escoba" lo redefine).
func montar(_escoba: Escoba) -> void:
	pass


## ¿Puede coger ahora algo del mapa con las manos?
func puede_coger() -> bool:
	return false


## Coger algo del mapa (solo quien tenga la habilidad que pida el objeto lo redefine).
func coger(_cosa: Interactuable) -> void:
	pass


## ¿Le cabe un objeto de los que aparecen por las casas (Hallazgo.TIPOS)? Solo se pregunta a quien tiene su habilidad.
func puede_recoger(_que: StringName) -> bool:
	return false


## Quedárselo. Devuelve si lo ha cogido.
func recoger(_que: StringName) -> bool:
	return false


## Lo que lleva encima, para el marcador ("" si nada).
func objetos() -> String:
	return ""


## Pulsado &"interactuar". Por defecto, usar lo apuntado.
func _interactuar() -> void:
	if apuntado and apuntado.usable(self):
		apuntado.usar(self)


## Pasar a la skin siguiente (paso 1) o a la anterior (-1) de las de su ficha.
func cambiar_skin(paso: int) -> void:
	if ficha and ficha.skins.size() > 1:
		skin = ficha.skin_vecina(skin, paso)


func tiene(habilidad: StringName) -> bool:
	return ficha != null and habilidad in ficha.habilidades


## Texto de ayuda en el centro de la pantalla.
func aviso() -> String:
	if cama:
		return "Descansando: muévete para levantarte"
	return apuntado.texto_de_uso(self) if apuntado else ""


## Fracción de durabilidad del vehículo que se lleva; -1 si no se va en ninguno.
func vehiculo_restante() -> float:
	return -1.0


## La barra de estamina del marcador: {} si no tiene, o {"queda": 0 a 1, "marca": fracción con una raya, "agotado": bool}.
func barra_estamina() -> Dictionary:
	return {}


## ¿Está apuntando algo que lanzar? (la cámara se pone al hombro y sale la mira)
func esta_apuntando() -> bool:
	return false


## Fracción que falta para poder volver a lanzar; 0 si ya se puede.
func recarga() -> float:
	return 0.0


## La mira mientras apunta: {} para el punto de siempre, o {"forma": &"cruz" | &"circulo", "abertura": rad} (la
## abertura, semiángulo del cono de dispersión: el círculo se dibuja de ese tamaño).
func mira() -> Dictionary:
	return {}


## Texto de la munición para el marcador ("" si no lleva).
func municion() -> String:
	return ""


## ¿Usa la rueda del ratón (y no la cámara para el zoom)?
func usa_rueda() -> bool:
	return false


# --- vida ---------------------------------------------------------------------------------------------------------

## Un golpe: quita "danio" de vida y empuja con "empuje" (m/s que se suman a la velocidad, divididos por el peso).
## Con un escudo puesto, el daño se lo queda él (ver Escudo); enamorado, el daño que entra le llega también a su pareja
## (ver Vinculo).
## "aturde" son los segundos que deja aturdido; quien para el golpe (la guardia de Papá Noel) tampoco queda aturdido.
func recibir_golpe(danio: float, empuje: Vector3, _autor: Node = null, aturde := 0.0) -> void:
	if cama:
		salir_de_la_cama()
	if escudo:
		danio = escudo.absorber(danio, empuje)
		empuje *= Escudo.EMPUJE
		aturde = 0.0
	var dv := empuje / peso
	velocity += dv
	_aturdido_t = clampf(dv.length() * 0.06, 0.1, 0.6)
	if dv.y > 1.0 and fase != Fase.AIRE:            # lo levanta del suelo
		fase = Fase.AIRE
		_impulsado = true
		_salto_t = 999.0
		_tiempo_en_aire = 0.4
		if not esta_derribado():
			_viajar(&"caer")
	if aturde > 0.0:
		aturdir(aturde)
	if esta_derribado() or danio <= 0.0:
		return
	if vinculo:
		vinculo.compartir(self, danio, _autor)
	vida = maxf(vida - danio, 0.0)
	vida_cambiada.emit(vida, vida_maxima)
	_golpeado(danio, empuje)
	if vida <= 0.0:
		_derribado_t = 0.0
		_derribar(true)
		derribado.emit()


## Recupera vida. Derribado no: ya se levanta con la vida llena.
func curar(cuanto: float) -> void:
	if esta_derribado() or vida >= vida_maxima:
		return
	vida = minf(vida + cuanto, vida_maxima)
	vida_cambiada.emit(vida, vida_maxima)


func esta_derribado() -> bool:
	return _derribado_t >= 0.0


## Lo deja "s" segundos sin poder moverse ni actuar (un parry, un azadazo). Cada personaje lo amplía para cortar lo que
## estuviera haciendo; la animación la pone el estado &"aturdido".
func aturdir(s: float) -> void:
	if esta_derribado():
		return
	_parado_t = maxf(_parado_t, s)
	aturdido.emit(s)


func esta_aturdido() -> bool:
	return _parado_t > 0.0


func _levantarse() -> void:
	_derribado_t = -1.0
	vida = vida_maxima
	vida_cambiada.emit(vida, vida_maxima)
	_derribar(false)
	levantado.emit()


# --- camas --------------------------------------------------------------------------------------------------------

const TUMBARSE_S := 0.7                  ## lo que tarda en tumbarse, y en levantarse

## ¿Está como para tumbarse? (en el suelo, sin hacer nada más y sin ir montado)
func puede_acostarse() -> bool:
	return cama == null and fase == Fase.SUELO and not _bloqueado() and not esta_apuntando() and vehiculo_restante() < 0.0


func acostarse(en: Cama) -> void:
	if not puede_acostarse():
		return
	cama = en
	en.ocupante = self
	_cama_t = 0.0
	_saliendo = false
	_cama_desde = global_position
	_cama_giro = modelo.rotation.y
	_forma_de_pie = _forma().transform
	velocity = Vector3.ZERO
	apuntado = null
	_viajar(&"suelo")


## Se levanta de golpe, donde estaba antes de tumbarse.
func salir_de_la_cama() -> void:
	if cama == null:
		return
	cama.ocupante = null
	cama = null
	global_position = _cama_desde
	modelo.rotation = Vector3(0.0, _cama_giro, 0.0)
	_forma().transform = _forma_de_pie
	reset_physics_interpolation()


func _forma() -> CollisionShape3D:
	return find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D


func _en_la_cama(delta: float) -> void:
	var capsula := _forma().shape as CapsuleShape3D
	if _cama_t >= 1.0 and not _saliendo:
		curar(cama.cura_por_s * delta)
		_saliendo = _mandado and (Input.get_vector(&"mover_izquierda", &"mover_derecha", &"mover_adelante", &"mover_atras").length() > 0.3
			or Input.is_action_just_pressed(&"saltar") or Input.is_action_just_pressed(&"interactuar"))
	_cama_t = clampf(_cama_t + (-delta if _saliendo else delta) / TUMBARSE_S, 0.0, 1.0)
	if _saliendo and _cama_t <= 0.0:
		_cama_giro = cama.global_rotation.y + (PI / 2.0 if cama.to_local(_cama_desde).x > 0.0 else -PI / 2.0)
		salir_de_la_cama()
		return
	# se sienta en el borde y se echa hacia atrás: primero gira y se acerca, y luego se tumba
	var k := smoothstep(0.0, 1.0, _cama_t)
	var giro := cama.global_rotation.y - global_rotation.y
	global_position = _cama_desde.lerp(cama.sitio(capsula.height * _alto_tumbado(), _grueso()), k) + Vector3.UP * 0.35 * sin(PI * k)
	modelo.rotation = Vector3(-PI / 2.0 * smoothstep(0.25, 1.0, _cama_t), lerp_angle(_cama_giro, giro, smoothstep(0.0, 0.7, _cama_t)), 0.0)
	_forma().transform = Transform3D(Basis(Vector3.UP, giro), Vector3.ZERO) * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.0, -capsula.height / 2.0)) \
		if k > 0.5 else _forma_de_pie
	rapidez = 0.0
	_animar_marchas(0.0)


## Lo que mide hasta la coronilla (fracción de la cápsula) y lo que hay del eje a la espalda (m): para tumbarlo.
func _alto_tumbado() -> float:
	return 1.0


func _grueso() -> float:
	return 0.15


## Lo que hay a menos de "radio" de "centro" que se puede golpear (sin uno mismo): [nodo, distancia].
func golpeables_cerca(centro: Vector3, radio: float) -> Array:
	var r := []
	for n in get_tree().get_nodes_in_group(&"golpeables"):
		if n == self or not n.has_method(&"recibir_golpe"):
			continue
		var d: float = (n as Node3D).global_position.distance_to(centro)
		if d < radio:
			r.append([n, d])
	return r


## Al volver al inicio o cambiar de sitio de golpe.
func recolocar(donde: Transform3D) -> void:
	salir_de_la_cama()
	if escudo:
		escudo.quitar()
	if vinculo:
		vinculo.quitar()
	if esta_derribado():
		_levantarse()
	global_transform = donde
	velocity = Vector3.ZERO
	_parado_t = 0.0
	fase = Fase.SUELO
	_viajar(&"suelo")
	reset_physics_interpolation()


## Resumen para el HUD de pruebas.
func info() -> String:
	var nombre_marcha := "andar"
	if mezcla_marchas > 0.5:
		nombre_marcha = "correr"
	elif mezcla_marchas > -0.5:
		nombre_marcha = "trotar"
	return "estado: %s   fase: %s   vida: %d / %d%s\nvelocidad: %.2f m/s   pide: %s   marchas: %s (%+.2f)   ritmo: %.2f ciclos/s" \
		% [estado_anim, Fase.keys()[fase], ceili(vida), ceili(vida_maxima), "  DERRIBADO" if esta_derribado() else "  ATURDIDO" if esta_aturdido() else "",
		rapidez, marcha, nombre_marcha, mezcla_marchas, marchas.ritmo]


# --- bucle ---------------------------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not controlable or esta_derribado() or esta_aturdido():
		return
	if event.is_action_pressed(&"interactuar"):
		_interactuar()
	if event.is_action_pressed(&"correr_fijo"):
		_correr_fijo = not _correr_fijo
	for a: StringName in [&"accion_principal", &"accion_secundaria"]:
		if _recien_pulsada(event, a):
			_accion_pulsada(a)


## Como is_action_pressed, pero una sola vez por pulsación también con los gatillos (que mandan muchos eventos).
func _recien_pulsada(event: InputEvent, accion: StringName) -> bool:
	if event.is_action_pressed(accion):
		var nueva: bool = not (event is InputEventJoypadMotion and _pulsadas.get(accion, false))
		_pulsadas[accion] = true
		return nueva
	if event.is_action_released(accion):
		_pulsadas[accion] = false
	return false


func _physics_process(delta: float) -> void:
	if cama:
		_en_la_cama(delta)
		return
	var estaba_en_suelo := is_on_floor()
	if esta_derribado():
		_derribado_t += delta
		if _derribado_t >= derribado_s:
			_levantarse()
	_aturdido_t = maxf(_aturdido_t - delta, 0.0)
	_parado_t = maxf(_parado_t - delta, 0.0)
	apuntado = Interactuable.apuntado_por(self) if controlable else null
	_antes_de_moverse(delta)

	# entrada, relativa a la cámara
	var entrada := Vector2.ZERO
	if controlable:
		entrada = Input.get_vector(&"mover_izquierda", &"mover_derecha", &"mover_adelante", &"mover_atras")
	var dir := Vector3(entrada.x, 0.0, entrada.y)
	if camara:
		dir = dir.rotated(Vector3.UP, camara.global_rotation.y)
	if _bloqueado():
		dir = Vector3.ZERO
	_hay_entrada = dir.length_squared() > 0.0001
	var fuerza := minf(entrada.length(), 1.0)
	if fuerza < 0.01:
		_correr_fijo = false
	if controlable and (Input.is_action_pressed(&"correr") or _correr_fijo):
		marcha = &"correr"
	elif controlable and Input.is_action_pressed(&"caminar"):
		marcha = &"andar"
	elif fuerza > 0.01 and fuerza < STICK_TROTE:  # solo pasa con stick: las teclas dan 1
		marcha = &"andar"
		fuerza = minf(fuerza / STICK_ANDAR_PLENO, 1.0)
	else:
		marcha = &"trotar"
	if marcha_impuesta != &"":
		marcha = marcha_impuesta
	var objetivo := Vector3.ZERO
	if _hay_entrada:
		objetivo = dir.normalized() * marchas.velocidad(marcha) * fuerza
	if velocidad_salto > 0.0 and (fase == Fase.PREPARA_SALTO or fase == Fase.AIRE):
		objetivo = objetivo.limit_length(velocidad_salto)

	# velocidad horizontal
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var acel := aceleracion if objetivo.length_squared() >= hv.length_squared() else frenado
	if not estaba_en_suelo:
		acel *= control_aire
	if _aturdido_t > 0.0:
		acel *= 0.25
	elif _en_hielo and estaba_en_suelo:
		acel *= agarre_hielo * (1.0 if _hay_entrada else 0.5)
	hv = hv.move_toward(objetivo, acel * delta)
	velocity.x = hv.x
	velocity.z = hv.z

	# vertical: gravedad y salto
	if not estaba_en_suelo:
		velocity.y -= gravedad * delta
	if controlable and Input.is_action_just_pressed(&"saltar") and estaba_en_suelo and not _bloqueado() \
			and (fase == Fase.SUELO or (fase == Fase.ATERRIZA and _aterriza_t > 0.1)):
		_empezar_salto(hv.length())
	if fase == Fase.PREPARA_SALTO:
		_salto_t += delta
		if _salto_t >= _salto_impulso_en:
			velocity.y = sqrt(2.0 * gravedad * altura_salto)
			_impulsado = true
			fase = Fase.AIRE
			_tiempo_en_aire = 0.0
	elif fase == Fase.AIRE:
		_salto_t += delta

	move_and_slide()
	_empujar_cuerpos(delta)
	_mirar_si_hay_hielo()
	var en_suelo := is_on_floor()

	_encarar(dir, delta)

	rapidez = Vector2(velocity.x, velocity.z).length()
	_actualizar_fase(delta, en_suelo)
	_animar_marchas(rapidez)


## Hacia dónde mira el modelo (+Z = delante): hacia donde se va.
func _encarar(dir: Vector3, delta: float) -> void:
	if _hay_entrada:
		modelo.rotation.y = lerp_angle(modelo.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-velocidad_giro * delta))


func _empezar_salto(v: float) -> void:
	fase = Fase.PREPARA_SALTO
	_salto_t = 0.0
	_impulsado = false
	_salto_con_carrerilla = v > 1.5
	var s := _salto(_salto_con_carrerilla)
	_salto_impulso_en = s[1]
	_viajar(s[0])


func _actualizar_fase(delta: float, en_suelo: bool) -> void:
	match fase:
		Fase.SUELO:
			if en_suelo:
				_tiempo_en_aire = 0.0
				_viajar(&"aturdido" if esta_aturdido() and not esta_derribado() else &"suelo")
			else:
				_tiempo_en_aire += delta
				if _tiempo_en_aire > 0.15:  # se ha caído de un borde (no por un bache)
					fase = Fase.AIRE
					_salto_t = 999.0
					_viajar(&"caer")
		Fase.PREPARA_SALTO:
			pass
		Fase.AIRE:
			_tiempo_en_aire += delta
			if en_suelo and velocity.y <= 0.0:
				if _impulsado or _tiempo_en_aire > 0.35:
					fase = Fase.ATERRIZA
					_aterriza_t = 0.0
					_viajar(&"pisar_suelo")
				else:
					fase = Fase.SUELO
					_viajar(&"suelo")
				_impulsado = false
			elif estado_anim.begins_with("saltar") and _salto_acabado():
				_viajar(&"caer")
		Fase.ATERRIZA:
			_aterriza_t += delta
			if not en_suelo:
				fase = Fase.SUELO  # vuelve a comprobar el borde
			elif _aterriza_t >= _duracion_aterrizaje() or (_hay_entrada and _aterriza_t >= 0.22):
				fase = Fase.SUELO
				_viajar(&"suelo")


func _viajar(estado: StringName) -> void:
	if estado == estado_anim:
		return
	estado_anim = estado
	_poner_estado(estado)


# el suelo del grupo "hielo" resbala
func _mirar_si_hay_hielo() -> void:
	if not is_on_floor():
		return                       # en el aire da igual, y al caer se vuelve a mirar
	var rayo := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.2, global_position + Vector3.DOWN * 0.25, 1, [get_rid()])
	var suelo := get_world_3d().direct_space_state.intersect_ray(rayo)
	_en_hielo = not suelo.is_empty() and (suelo.collider as Node).is_in_group(&"hielo")


## Las cajas no se mueven solas al chocar con un CharacterBody3D: se empujan aquí.
func _empujar_cuerpos(delta: float) -> void:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var rb := c.get_collider() as RigidBody3D
		if rb:
			var n := -c.get_normal()
			n.y = 0.0
			rb.apply_central_impulse(n.normalized() * empuje_cajas * minf(rb.mass, 60.0) * delta)
