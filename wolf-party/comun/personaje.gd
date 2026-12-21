class_name Personaje
extends CharacterBody3D
## Base de todos los personajes jugables: entrada (teclado y mando), movimiento relativo a la cámara, marchas, salto,
## caída, aterrizaje y empuje de cajas. Cada personaje pone su modelo y sus animaciones redefiniendo los métodos de
## "lo que pone cada personaje", y lo que sepa hacer aparte (atacar, lanzar...).
##
## La escena de un personaje: raíz con su script, un CollisionShape3D y el modelo en un hijo "Modelo" que mira a +Z,
## con su AnimationPlayer.
##
## Vida: cada golpe (recibir_golpe) quita vida y empuja el cuerpo; a 0 queda derribado DERRIBADO_S segundos, hecho un
## ragdoll, y se levanta con la vida llena (Derribo: con la animación que va con cómo ha quedado tumbado) (en una partida en red, a 0 muere: ver ReglasPartida). Los ataques buscan lo que pueden
## golpear en el grupo "golpeables" y le dan con golpear(). La recuperan las pociones de vitalidad (curar). En las camas
## se duerme (no curan): acostarse() lo tumba en una, y mientras está en ella no es controlable.
##
## En red (ver la parte «red», abajo), cada personaje es de un jugador y en los equipos de los demás hay una copia que lo
## imita; la vida y los golpes los decide el servidor.
##
## Bordillos (ver la parte «bordillos», abajo): los que tienen las animaciones (_datos_trepar) se agarran solos en el aire
## a los cantos que tienen delante, se cuelgan y se suben, o se encaraman a los más bajos.

signal sacudida(intensidad: float, duracion: float)  ## para que tiemble la cámara
signal vida_cambiada(vida: float, maxima: float)
signal derribado
signal resbalado(s: float)                ## se ha caído de un resbalón (resbalar), en todos los equipos
signal teletransportado                  ## ha aparecido en otro sitio (teletransportar), en su dueño
signal levantado
signal aturdido(segundos: float)      ## por un parry o un azadazo: ni se mueve ni actúa
signal ha_muerto                      ## en partida: se ha quedado a 0 (ver _morir)
signal revivido                       ## en partida: ha vuelto a la vida (revivir), en todos los equipos
signal habilidad_usada                ## (servidor, en partida) ha hecho algo de su rol: ver habilidades_red()
signal golpeado(autor: Node)          ## (servidor) otro le ha dado un golpe (lo usan los bots para defenderse)

enum Fase { SUELO, PREPARA_SALTO, AIRE, ATERRIZA, COLGADO, SUBIENDO }   ## COLGADO y SUBIENDO: ver «bordillos»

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
@export var peso := 1.0                 ## cuanto más, menos le mueven los golpes (y más fuerte suenan sus pasos)
## Cómo suenan sus pies (sound/efectos: paso_<pie>_<suelo>_...): pezuna, bota_pesada, bota, tacon o zapatito.
@export var pie_sonido := &"bota"
@export var derribado_s := 3.0          ## en el suelo antes de levantarse

@onready var modelo: Node3D = $Modelo
@onready var anim_player: AnimationPlayer = $Modelo/AnimationPlayer

var ficha: FichaPersonaje
## false: no hace caso a la entrada (en los menús, o tumbado en una cama)
var controlable: bool:
	get: return _mandado and cama == null and not muerto
	set(v): _mandado = v
var cama: Cama                           ## en la que está tumbado
## Si lo tiene, lee de aquí en vez del teclado (los bots: red/bot.gd). Ver mover_pedido(), tecla() y tecla_recien().
var mando: MandoVirtual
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
var sonido: SonidoCuerpo                 ## sus pasos y su caída (y el volumen y tono de sus sonidos)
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
var veneno: Veneno                       ## el de la poción verde de la bruja, mientras le dure
var muerto := false                      ## en partida: a 0 de vida, en el suelo hasta que vuelva (ver _morir, revivir)
var asesino: Node                        ## (servidor) quien le ha dado el golpe que lo ha matado (null: la noche, una votación)
var _tween_derribo: Tween                # el de _derribar (el ragdoll lo corta)
var _derribo_sim: PhysicalBoneSimulator3D   # derribado: su ragdoll
## Al levantarse: la animación (de Derribo.LEVANTARSE; vacía si no tiene) y lo que dura (hasta entonces no se mueve).
var levantarse_anim: StringName = &""
var levantarse_s := 0.0
var levantarse_error := 0.0               ## grados que le faltaban a esa animación para empezar como quedó el ragdoll
var _derribado_t := -1.0                 # >= 0: en el suelo, desde hace tanto
var _resbalado := false                  # en el suelo por un resbalón (resbalar): le siguen dando y no se levanta curado
var _aturdido_t := 0.0                   # tras un golpe, un momento casi sin control: manda el empujón
var _parado_t := 0.0                     # aturdir(): lo que le queda sin poder moverse ni actuar
var _mandado := true
var _cama_t := 0.0                       # 0 de pie .. 1 tumbado
var _cama_desde := Vector3.ZERO          # dónde estaba de pie, y hacia dónde miraba
var _cama_giro := 0.0
var _saliendo := false
var _forma_de_pie: Transform3D
var _en_hielo := false
var _dir_pedida := Vector3.ZERO          # hacia dónde pide ir (en el mundo), en este paso

## Grados: lo más empinado que sigue siendo suelo. Un poco más de los 45 de Godot, para andar por los tejados del pueblo
## (los faldones, de 44 a 46°), a los que se sube agarrándose al alero (Bordillos).
const PENDIENTE_MAX := Bordillos.TEJADO_MAX


func _ready() -> void:
	add_to_group(&"personajes")
	add_to_group(&"golpeables")
	vida = vida_maxima
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(PENDIENTE_MAX)
	_preparar_modelo()
	sonido = SonidoCuerpo.crear(self)
	Toon.vestir(modelo)
	if skin == &"" and ficha:
		skin = ficha.skin_por_defecto()
	_poner_skin(skin)
	_animar_marchas(0.0)
	_red_pos = global_position
	_red_modelo = modelo.transform
	_forma_inicial = _forma().transform
	_trepar = _datos_trepar()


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


## ¿Ahora mismo no se puede mover? (colgado o subiéndose, tampoco puede hacer nada más)
func _bloqueado() -> bool:
	return esta_derribado() or esta_aturdido() or (fase == Fase.PREPARA_SALTO and not _salto_con_carrerilla) or en_bordillo()


## Lo que hace cada personaje al caer derribado (si: cortar lo que estuviera haciendo; el cuerpo ya es un ragdoll) y al
## levantarse (no: poner la animación levantarse_anim, que dura levantarse_s; ya está colocado donde quedó).
func _derribar(_si: bool) -> void:
	pass


## A 0 de vida: el cuerpo cae hecho un ragdoll (Ragdoll), empujado hacia donde iba.
func _tumbarse() -> void:
	if _tween_derribo and _tween_derribo.is_valid():
		_tween_derribo.kill()
	modelo.rotation = Vector3(0.0, modelo.rotation.y, 0.0)
	_derribar(true)
	if _derribo_sim == null or not is_instance_valid(_derribo_sim):
		_derribo_sim = Ragdoll.activar_personaje(self)


## Se quita el ragdoll y se pone donde ha quedado, con la animación de levantarse que mejor le va (Derribo).
func _salir_del_ragdoll() -> void:
	levantarse_anim = &""
	levantarse_s = 0.0
	if _derribo_sim == null or not is_instance_valid(_derribo_sim):
		return
	var sk := _derribo_sim.get_parent() as Skeleton3D
	var mundo := Derribo.capturar(sk)
	var r := Derribo.elegir(sk, modelo, mundo, anim_player, Derribo.candidatas(anim_player))
	_ponerse_donde_cayo(r)
	Ragdoll.desactivar(_derribo_sim)
	_derribo_sim = null
	levantarse_anim = r.anim
	levantarse_error = r.error
	levantarse_s = anim_player.get_animation(levantarse_anim).length if levantarse_anim != &"" else Derribo.FUNDIDO_SIN_ANIM_S
	PoseCongelada.poner(sk, Derribo.locales(sk, mundo), Derribo.FUNDIDO_S if levantarse_anim != &"" else Derribo.FUNDIDO_SIN_ANIM_S)


## Para _derribar(false) de cada personaje: pone la animación elegida en el nodo "nodo" de su árbol (el del estado
## "levantarse") y devuelve el estado al que ir: "levantarse", o "suelo" si no hay animación (se funde con la de pie).
func _estado_levantarse(arbol: AnimationTree, nodo := "e_levantarse") -> String:
	var raiz := arbol.tree_root as AnimationNodeBlendTree
	if levantarse_anim == &"" or raiz == null or not raiz.has_node(nodo) or not raiz.get_node(nodo) is AnimationNodeAnimation:
		return "suelo"
	(raiz.get_node(nodo) as AnimationNodeAnimation).animation = levantarse_anim
	return "levantarse"


# el cuerpo, donde la animación de levantarse empieza como ha quedado el ragdoll: en el suelo que tenga debajo, si cabe;
# si no (la cadera ha quedado contra una pared), lo que se pueda acercar sin atravesar nada
func _ponerse_donde_cayo(r: Dictionary) -> void:
	var meta: Vector3 = r.origen - modelo.position
	var cadera: Vector3 = r.cadera
	var q := PhysicsRayQueryParameters3D.create(Vector3(meta.x, cadera.y + 0.6, meta.z), Vector3(meta.x, cadera.y - 2.5, meta.z),
		collision_mask, [get_rid()])
	var suelo := get_world_3d().direct_space_state.intersect_ray(q)
	if suelo:
		meta.y = suelo.position.y
	if _cabe_en(meta):
		global_position = meta
	else:
		move_and_collide(Vector3(meta.x - global_position.x, 0.0, meta.z - global_position.z))
	modelo.rotation = Vector3(0.0, r.giro, 0.0)
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	if es_copia():                      # hasta que llegue lo de su dueño, que ha hecho lo mismo
		_red_pos = global_position
		_red_vel = Vector3.ZERO
		_red_modelo = modelo.transform


func _cabe_en(pos: Vector3) -> bool:
	var f := _forma()
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = f.shape
	q.transform = Transform3D(f.global_basis, pos + f.position + Vector3.UP * 0.03)
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## El destello rojo al perder vida: sube de golpe y se apaga en DESTELLO_S (más fuerte cuanto más daño). Es el uniforme
## "golpe" de las superficies toon (toon_luz.gdshaderinc), puesto en cada malla del modelo; en todos los equipos, que cada
## uno lo pinta por su cuenta.
const DESTELLO_S := 0.4
const DESTELLO_MIN := 0.55               ## intensidad del golpe más flojo; el que quita DESTELLO_DANIO de vida, o más, llega a 1
const DESTELLO_DANIO := 0.25             ## fracción de la vida máxima

var _destello: Tween
var _mallas_destello: Array[GeometryInstance3D] = []


func _destello_golpe(perdida: float) -> void:
	if DisplayServer.get_name() == "headless":       # sin pantalla no se ve, y las pruebas no tienen por qué pagarlo
		return
	var fuerza := lerpf(DESTELLO_MIN, 1.0, clampf(perdida / (vida_maxima * DESTELLO_DANIO), 0.0, 1.0))
	if _destello and _destello.is_valid():
		_destello.kill()
	if _mallas_destello.is_empty():
		for m in modelo.find_children("*", "MeshInstance3D", true, false):
			_mallas_destello.append(m)
	_destello = create_tween()
	_destello.tween_method(_poner_destello, fuerza, 0.0, DESTELLO_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _poner_destello(v: float) -> void:
	for m in _mallas_destello:
		m.set_instance_shader_parameter(&"golpe", v)


## Lo que haga cada personaje al recibir un golpe (cortar lo que estuviera haciendo...).
func _golpeado(_danio: float, _empuje: Vector3) -> void:
	pass


## Si sabe agarrarse a los cantos: {"pared_m", "canto_m", "encaramarse_canto_m", "arriba_m", "radio_capsula_m"} (ver
## ANIMACIONES.md en lobo-characters) y las animaciones agarrarse, colgado (en bucle), subir y encaramarse, con lo que avanza
## y sube en la posición del hueso Root (pista_raiz). {}: no sabe, y nunca se agarra.
func _datos_trepar() -> Dictionary:
	return {}


## Al agarrarse a un canto o empezar a encaramarse: cortar lo que estuviera haciendo.
func _al_agarrarse() -> void:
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


## ¿Lleva una vela? (la vidente y Papá Noel la recogen; de noche los salva fuera de la cama: Fase 3)
func tiene_vela() -> bool:
	return false


## (servidor) La vela que lleva se ha gastado (le ha salvado una noche): en todos los equipos.
func gastar_vela() -> void:
	if tiene_vela() and &"_gastar_vela" in metodos_red():
		del_servidor(&"_gastar_vela")


## Pulsado &"interactuar". Por defecto, usar lo apuntado.
func _interactuar() -> void:
	if apuntado and apuntado.usable(self):
		Red.usar(self, apuntado)


## Pasar a la skin siguiente (paso 1) o a la anterior (-1) de las de su ficha.
func cambiar_skin(paso: int) -> void:
	if ficha and ficha.skins.size() > 1 and not Red.en_partida:    # en partida, la que le ha tocado
		skin = ficha.skin_vecina(skin, paso)


## La skin número i de la ficha (la primera es la 0); como cambiar_skin, en partida no se cambia.
func elegir_skin(i: int) -> void:
	if ficha and i >= 0 and i < ficha.skins.size() and not Red.en_partida:
		skin = ficha.skins.keys()[i]


func tiene(habilidad: StringName) -> bool:
	return ficha != null and habilidad in ficha.habilidades


## Texto de ayuda en el centro de la pantalla.
func aviso() -> String:
	if cama:
		return "Descansando: muévete para levantarte"
	if fase == Fase.COLGADO:
		return ("Espacio / A: subir" if _canto.get("de_pie", true) else "A / D: ir de lado") + "     Ctrl / B: soltarse"
	return apuntado.texto_de_uso(self) if apuntado else ""


## Fracción de durabilidad del vehículo que se lleva; -1 si no se va en ninguno.
func vehiculo_restante() -> float:
	return -1.0


## Un panel suyo para el marcador (el mazo de la vidente), o null. Solo se enseña a quien lo juega.
func panel_hud() -> Control:
	return null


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
## En red solo cuenta en el servidor (se llega por golpear() → Red.golpe), que avisa a todas las copias (_golpe_red).
func recibir_golpe(danio: float, empuje: Vector3, _autor: Node = null, aturde := 0.0) -> void:
	if not multiplayer.is_server():
		return
	if _autor and _autor != self:
		golpeado.emit(_autor)
	var escudo_queda := -1.0
	if escudo:
		var e := escudo
		danio = e.absorber(danio, empuje)
		escudo_queda = e.queda
		empuje *= Escudo.EMPUJE
		aturde = 0.0
	var nueva := vida
	if (not esta_derribado() or _resbalado) and danio > 0.0:
		if vinculo:
			vinculo.compartir(self, danio, _autor)
		danio *= ReglasPartida.danio             # en partida, menos (cuatro zarpazos matan)
		nueva = maxf(vida - danio, 0.0)
		if nueva <= 0.0 and vida > 0.0:
			asesino = _autor
	if Red.activa():
		_golpe_red.rpc(nueva, empuje, aturde, danio, escudo_queda)
	_aplicar_golpe(nueva, empuje, aturde, danio)


## Daño por caída de "caida" m (la mide el dueño al aterrizar, ver _vigilar_caida; en red llega por Red.caida): de CAIDA_SEGURA
## m para abajo no pasa nada, y de ahí va subiendo hasta matar a CAIDA_MORTAL m. No lo frena el escudo, ni se rebaja en
## partida, ni se comparte con la pareja: cae uno solo. No empuja ni aturde (pisar_suelo ya hace su animación).
func recibir_caida(caida: float) -> void:
	if not multiplayer.is_server() or esta_derribado():
		return
	var danio := clampf((caida - CAIDA_SEGURA) / (CAIDA_MORTAL - CAIDA_SEGURA), 0.0, 1.0) * vida_maxima
	if danio <= 0.0:
		return
	var nueva := maxf(vida - danio, 0.0)
	if nueva <= 0.0 and vida > 0.0:
		asesino = null
	if Red.activa():
		_golpe_red.rpc(nueva, Vector3.ZERO, 0.0, danio, -1.0)
	_aplicar_golpe(nueva, Vector3.ZERO, 0.0, danio)


## Lo que hace un golpe ya decidido ("nueva" es la vida que le deja), en todos los equipos: al dueño lo empuja y lo
## saca de la cama; a todos les pone la vida, el aturdimiento y el derribo.
func _aplicar_golpe(nueva: float, empuje: Vector3, aturde: float, danio: float) -> void:
	var dv := empuje / peso
	if not es_copia():
		if cama:
			salir_de_la_cama()
		if en_bordillo():                               # cualquier golpe lo suelta
			_soltar_por_golpe()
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
	if danio <= 0.0:
		return
	var ya_derribado := esta_derribado() and not _resbalado
	var perdida := vida - nueva
	vida = nueva
	vida_cambiada.emit(vida, vida_maxima)
	if perdida > 0.0:
		_destello_golpe(perdida)
		_sonar_golpe(perdida)
	if ya_derribado:
		return
	_golpeado(danio, empuje)
	if vida <= 0.0:
		if veneno:
			veneno.quitar()
		_resbalado = false                              # resbalado y a 0: ya es un derribo de verdad
		_derribado_t = 0.0
		_tumbarse()
		derribado.emit()
		if ReglasPartida.a_muerte:
			_morir()


## (servidor) Un mordisco del veneno que lleva (Veneno). No es un golpe: ni empuja, ni lo saca de la cama o del bordillo, ni
## le corta lo que esté haciendo. Como la caída, no se rebaja en partida; enamorado, a su pareja le duele igual.
func perder_por_veneno(danio: float, autor: Node = null, repartir := true) -> void:
	if not multiplayer.is_server() or muerto or (esta_derribado() and not _resbalado) or danio <= 0.0:
		return
	if vinculo and repartir:
		var otro := vinculo.pareja(self)
		if is_instance_valid(otro) and otro.has_method(&"perder_por_veneno"):
			otro.call(&"perder_por_veneno", danio, autor, false)
	var nueva := maxf(vida - danio, 0.0)
	if nueva > 0.0:
		vida = nueva
		vida_cambiada.emit(vida, vida_maxima)
		_avisar_vida()
		return
	asesino = autor
	if Red.activa():
		_golpe_red.rpc(0.0, Vector3.ZERO, 0.0, danio, -1.0)
	_aplicar_golpe(0.0, Vector3.ZERO, 0.0, danio)


## En partida, a 0 de vida: se queda en el suelo hasta que reaparezca, no le dan los golpes ni las curas ni se choca nadie con
## él, y su jugador pasa a mirar a los demás (ReglasPartida). Pasa en todos los equipos a la vez (_aplicar_golpe).
func _morir() -> void:
	muerto = true
	remove_from_group(&"golpeables")
	_capa_viva = collision_layer
	collision_layer = 0
	if escudo:
		escudo.quitar()
	if cama == null:
		_cuerpo_muerto()
	ha_muerto.emit()


var _capa_viva := 0                       # la capa de choque que tenía antes de morir (para revivir)


## En partida: vuelve a la vida en "donde" (los pies) con "con_vida", levantándose del suelo como de un derribo. Lo decide
## el servidor (ReglasPartida: reaparecer, o la estrella del mirador) y pasa en todos los equipos a la vez.
func revivir(donde: Vector3, con_vida: float) -> void:
	if not muerto:
		return
	muerto = false
	add_to_group(&"golpeables")
	collision_layer = _capa_viva
	asesino = null
	_resbalado = false
	if cama:
		salir_de_la_cama()
	_derribado_t = -1.0
	vida = clampf(con_vida, 1.0, vida_maxima)
	vida_cambiada.emit(vida, vida_maxima)
	_salir_del_ragdoll()
	global_position = donde
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	if es_copia():
		_red_pos = donde
		_red_vel = Vector3.ZERO
	_derribar(false)
	levantado.emit()
	revivido.emit()


## Lo que cambia su ragdoll de la tabla general (Ragdoll.HUESOS): cápsulas y límites de cada hueso. Cada personaje lo ajusta.
var ragdoll_ajustes := {}


## Qué se le queda de cuerpo al morir: un ragdoll (comun/ragdoll.gd) que sigue de donde estuviera.
func _cuerpo_muerto() -> void:
	if _tween_derribo and _tween_derribo.is_valid():
		_tween_derribo.kill()
	modelo.rotation.x = 0.0
	if _derribo_sim == null or not is_instance_valid(_derribo_sim):     # derribado, ya lo es
		_derribo_sim = Ragdoll.activar_personaje(self)


## (servidor) Muere sin más, en todos los equipos: la noche le pilla fuera de la cama, o lo echan en una votación.
func matar() -> void:
	if not multiplayer.is_server() or muerto:
		return
	asesino = null
	var danio := maxf(vida, 1.0)
	if Red.activa():
		_golpe_red.rpc(0.0, Vector3.ZERO, 0.0, danio, -1.0)
	_aplicar_golpe(0.0, Vector3.ZERO, 0.0, danio)


## Recupera vida. Derribado no: ya se levanta con la vida llena. En red solo cuenta en el servidor (se llega por
## curar_a() → Red.curar), que avisa a las copias.
func curar(cuanto: float) -> void:
	if not multiplayer.is_server() or (esta_derribado() and not _resbalado) or vida >= vida_maxima:
		return
	vida = minf(vida + cuanto, vida_maxima)
	vida_cambiada.emit(vida, vida_maxima)
	_avisar_vida()


func esta_derribado() -> bool:
	return _derribado_t >= 0.0


## Lo deja "s" segundos sin poder moverse ni actuar (un parry, un azadazo). Cada personaje lo amplía para cortar lo que
## estuviera haciendo; la animación la pone el estado &"aturdido".
func aturdir(s: float) -> void:
	if esta_derribado():
		return
	_parado_t = maxf(_parado_t, s)
	if en_bordillo() and not es_copia():
		_soltar_por_golpe()
	aturdido.emit(s)
	sonar(&"aturdido", global_position + Vector3.UP * 1.8, -3.0, false, true)
	if s > 0.0:
		EstrellasMareo.poner(self)


func esta_aturdido() -> bool:
	return _parado_t > 0.0


## ¿En el suelo por un resbalón (y no por quedarse sin vida)?
func esta_resbalado() -> bool:
	return _resbalado and esta_derribado()


# --- efectos de otros (cartas de la vidente, pociones de la bruja): los propone quien los causa y los aplica el servidor ---------------------

## Lo que "autor" le puede hacer a este personaje con efecto() además de golpearlo, y sus límites.
const EFECTOS := [&"resbalar", &"teletransportar", &"envenenar", &"quitar_veneno"]

## (servidor; se llega por efecto() → Red.efecto) Le pasa "que" (uno de EFECTOS) con "args", en todos los equipos.
func recibir_efecto(que: StringName, args: Array, _autor: Node = null) -> void:
	if not multiplayer.is_server() or not que in EFECTOS or muerto:
		return
	if que in [&"resbalar", &"envenenar"] and escudo:    # como el aturdimiento: con escudo no se cae, ni le entra el veneno
		return
	if que == &"envenenar":
		if esta_derribado() and not _resbalado:
			return
		if _autor and _autor != self:
			golpeado.emit(_autor)
	if Red.activa():
		_efecto_red.rpc(que, args)
	_aplicar_efecto(que, args)
	if que == &"envenenar" and veneno:
		veneno.autor = _autor


@rpc("any_peer", "call_remote", "reliable")
func _efecto_red(que: StringName, args: Array) -> void:
	if multiplayer.get_remote_sender_id() == 1 and que in EFECTOS:
		_aplicar_efecto(que, args)


func _aplicar_efecto(que: StringName, args: Array) -> void:
	match que:
		&"resbalar":
			resbalar(clampf(float(args[0]), 0.1, 6.0), (args[1] as Vector3).limit_length(10.0) if args.size() > 1 else Vector3.ZERO)
		&"teletransportar":
			if not es_copia():                          # lo mueve su dueño; las copias le siguen
				teletransportar(args[0] as Vector3)
		&"envenenar":                                   # [segundos, vida que quita en total]
			if not muerto:
				Veneno.poner(self, clampf(float(args[0]), 1.0, 60.0), clampf(float(args[1]), 0.0, 100.0))
		&"quitar_veneno":
			if veneno:
				veneno.quitar()


## Le hace "que" a "n" (ver Personaje.EFECTOS). Como golpear(): en red, solo cuenta lo de quien lo hace de verdad.
func efecto(n: Node, que: StringName, args: Array) -> void:
	if not es_copia():
		Red.efecto(self, n, que, args)


## Se cae hecho un ragdoll "s" segundos, sin perder vida (un resbalón: la carta del plátano). Mientras, le siguen dando, y
## si se queda a 0 es un derribo de verdad. Se levanta como de un derribo, pero con la vida que tenía. En la cama, nada.
## Lo llama _aplicar_efecto en todos los equipos.
func resbalar(s: float, empuje := Vector3.ZERO) -> void:
	if esta_derribado() or muerto or cama:
		return
	if en_bordillo() and not es_copia():
		_soltar_por_golpe()
	if not es_copia():
		velocity += empuje / peso
	_resbalado = true
	_derribado_t = maxf(derribado_s - s, 0.0)
	_tumbarse()
	sonar(&"resbalon", global_position + Vector3.UP * 0.2, 0.0, false, true)
	resbalado.emit(s)


## Aparece en "donde" (los pies) tal cual, sin perder nada (escudo, pareja): un teletransporte. Lo hace su dueño.
func teletransportar(donde: Vector3) -> void:
	if esta_derribado() or muerto:
		return
	if cama:
		salir_de_la_cama()
	if en_bordillo():
		_soltar_por_golpe()
	global_position = donde
	velocity = Vector3.ZERO
	_canto = {}
	_agarre_espera = 0.0
	fase = Fase.AIRE
	_tiempo_en_aire = 0.0
	reset_physics_interpolation()
	teletransportado.emit()


## En red solo lo decide el servidor (pasado derribado_s), que avisa a todos.
func _levantarse() -> void:
	if Red.activa() and multiplayer.is_server():
		_levantado_red.rpc()
	_derribado_t = -1.0
	if _resbalado:
		_resbalado = false                              # de un resbalón se levanta con la vida que tenía
	else:
		vida = vida_maxima
		vida_cambiada.emit(vida, vida_maxima)
	_salir_del_ragdoll()
	_derribar(false)
	levantado.emit()


# --- camas --------------------------------------------------------------------------------------------------------

const TUMBARSE_S := 0.7                  ## lo que tarda en tumbarse, y en levantarse

## ¿Está como para tumbarse? (en el suelo, sin hacer nada más y sin ir montado)
func puede_acostarse() -> bool:
	return cama == null and fase == Fase.SUELO and not _bloqueado() and not esta_apuntando() and vehiculo_restante() < 0.0


func acostarse(en: Cama) -> void:
	if not (usando_en_red or puede_acostarse()):
		return
	cama = en
	sonar(&"cama", en.global_position + Vector3.UP * 0.5, -2.0)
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
	if _cama_t >= 1.0 and not _saliendo and not ReglasPartida.noche:      # de noche no se levanta (solo un golpe lo saca)
		_saliendo = _mandado and (mover_pedido().length() > 0.3 or tecla_recien(&"saltar") or tecla_recien(&"interactuar"))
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
	_forma().transform = _forma_tumbada() if k > 0.5 else _forma_de_pie
	rapidez = 0.0
	_animar_marchas(0.0)


## La cápsula tumbada a lo largo de la cama.
func _forma_tumbada() -> Transform3D:
	var capsula := _forma().shape as CapsuleShape3D
	var giro := cama.global_rotation.y - global_rotation.y
	return Transform3D(Basis(Vector3.UP, giro), Vector3.ZERO) \
		* Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.0, -capsula.height / 2.0))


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
	if veneno:
		veneno.quitar()
	if esta_derribado():
		_levantarse()
	global_transform = donde
	velocity = Vector3.ZERO
	_parado_t = 0.0
	_canto = {}
	_agarre_espera = 0.0
	_desfase = Vector3.ZERO
	modelo.position = Vector3.ZERO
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
	if not controlable or esta_derribado() or esta_aturdido() or en_bordillo():
		return
	if event.is_action_pressed(&"interactuar"):
		_interactuar()
	if event.is_action_pressed(&"correr_fijo"):
		_correr_fijo = not _correr_fijo
	for a: StringName in [&"accion_principal", &"accion_secundaria"]:
		if _recien_pulsada(event, a):
			_accion_pulsada(a)


## La tecla numérica recién pulsada (fila de arriba o teclado numérico), contando desde 0 la del 1 (la del 0 es la 9, la
## décima); -1 si no es ninguna.
## Elige directamente lo mismo que se recorre con la rueda, que con un trackpad no hay.
func _numero_pulsado(event: InputEvent) -> int:
	var tecla := event as InputEventKey
	if tecla == null or not tecla.pressed or tecla.echo:
		return -1
	for primera: Key in [KEY_1, KEY_KP_1]:
		var i := tecla.physical_keycode - primera
		if i >= 0 and i < 9:
			return i
	return 9 if tecla.physical_keycode in [KEY_0, KEY_KP_0] else -1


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
	if es_copia():
		_imitar(delta)
		return
	if cama:
		_en_la_cama(delta)
		return
	var estaba_en_suelo := is_on_floor()
	if esta_derribado():
		_derribado_t += delta
		if _derribado_t >= derribado_s and multiplayer.is_server() and not muerto:
			_levantarse()
	_aturdido_t = maxf(_aturdido_t - delta, 0.0)
	_parado_t = maxf(_parado_t - delta, 0.0)
	_agarre_espera = maxf(_agarre_espera - delta, 0.0)
	apuntado = Interactuable.apuntado_por(self) if controlable and not en_bordillo() else null
	_antes_de_moverse(delta)
	var en_el_aire := fase == Fase.AIRE
	if en_el_aire:
		_buscar_bordillo()   # después de _antes_de_moverse: un doble salto pedido en este frame gana al agarre
	else:
		_saltito_usado = false
	if en_bordillo():
		# recién agarrado (en este paso): sin adelantar el tiempo, que su animación también empieza en 0 y si no iría un
		# paso por detrás del cuerpo todo el rato (encaramándose, las manos un par de cm por encima del canto)
		_en_bordillo(0.0 if en_el_aire else delta)
		return

	# entrada, relativa a la cámara
	var entrada := Vector2.ZERO
	if controlable:
		entrada = mover_pedido()
	var dir := Vector3(entrada.x, 0.0, entrada.y)
	if camara:
		dir = dir.rotated(Vector3.UP, camara.global_rotation.y)
	if _bloqueado():
		dir = Vector3.ZERO
	_dir_pedida = dir
	_hay_entrada = dir.length_squared() > 0.0001
	var fuerza := minf(entrada.length(), 1.0)
	if fuerza < 0.01:
		_correr_fijo = false
	if controlable and (tecla(&"correr") or _correr_fijo):
		marcha = &"correr"
	elif controlable and tecla(&"caminar"):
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
	if _derribo_sim and is_instance_valid(_derribo_sim):     # derribado: la cápsula (y la cámara) va con el ragdoll
		var h: Dictionary = Derribo.huesos_fisicos(_derribo_sim.get_parent() as Skeleton3D)
		var sk := _derribo_sim.get_parent() as Skeleton3D
		if h.has(sk.find_bone("Hips")):
			var c: Vector3 = (h[sk.find_bone("Hips")] as Transform3D).origin
			var ir := (Vector3(c.x - global_position.x, 0.0, c.z - global_position.z) * 0.25 / maxf(delta, 0.001)).limit_length(8.0)
			velocity.x = ir.x
			velocity.z = ir.z

	# vertical: gravedad y salto
	if not estaba_en_suelo:
		velocity.y -= gravedad * delta
	if controlable and tecla_recien(&"saltar") and estaba_en_suelo and not _bloqueado() \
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
	_vigilar_caida(en_suelo)

	_encarar(dir, delta)

	rapidez = Vector2(velocity.x, velocity.z).length()
	_actualizar_fase(delta, en_suelo)
	if _desfase != Vector3.ZERO:
		_seguir_desfase(delta)
	_animar_marchas(rapidez)


## Lo más alto que ha estado desde que pisó suelo por última vez. Colgado, subiendo o con una habilidad que lo sostiene en
## el aire (la escoba) se empieza de cero; al volver a pisar suelo se mide lo que ha caído.
const CAIDA_SEGURA := 4.5      ## m que se puede caer sin hacerse daño (un salto doble del elfo, un muro de 3 m...)
const CAIDA_MORTAL := 12.0     ## m a los que la caída mata a quien tenga la vida llena
var _y_alto := -1.0e9
var _en_el_aire := false       # el cuadro anterior estaba en el aire (si no, un teletransporte a un suelo más bajo no cuenta como caída)


func _vigilar_caida(en_suelo: bool) -> void:
	var y := global_position.y
	if en_suelo:
		var caida := _y_alto - y
		_y_alto = y
		if _en_el_aire and caida > CAIDA_SEGURA and not muerto and not esta_derribado():
			Red.caida(self, caida)
	elif en_bordillo() or usando_habilidad() or cama:
		_y_alto = y
	else:
		_y_alto = maxf(_y_alto, y)
	_en_el_aire = not en_suelo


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


# --- sonidos -------------------------------------------------------------------------------------------------------

## Lo que suena al cambiar de estado (aquí pasan también las copias de la red): despegar al saltar (cuando el pie deja el
## suelo), aterrizar, agarrarse al canto y subirse. Los pasos y la caída del ragdoll los suena SonidoCuerpo.
func _sonar_estado(estado: StringName) -> void:
	if sonido == null:
		return
	var aqui := global_position
	match estado:
		&"pisar_suelo":
			if esta_derribado():         # el cuerpo cae hecho un ragdoll: ya suena él (SonidoCuerpo)
				return
			Sonidos.tocar(&"aterrizar_%s_%s" % [pie_sonido, _suelo_sonido()], aqui, sonido.volumen(), sonido.tono())
		&"agarrarse":
			Sonidos.tocar(&"agarrar", aqui + Vector3.UP * 1.6, sonido.volumen(-2.0), sonido.tono())
		&"subir", &"encaramarse":
			Sonidos.tocar(&"trepar", aqui + Vector3.UP, sonido.volumen(-3.0), sonido.tono(), self)
		_:
			if String(estado).begins_with("saltar") and estado != &"saltar_doble" and estado != &"saltar_escoba":   # del suelo
				var s := _salto(estado != &"saltar")
				var espera: float = s[1] if s[0] == estado else 0.0
				var suelo := _suelo_sonido()
				if espera > 0.02:
					await get_tree().create_timer(espera, false, true).timeout
				if is_inside_tree():
					Sonidos.tocar(&"saltar_%s" % suelo, global_position, sonido.volumen(-2.0), sonido.tono())


## Suena "nombre" (Sonidos) en "donde" (si no, a media altura del personaje). "del_cuerpo": el volumen y el tono van con
## su peso (un rugido, un aletazo); si no, suena igual en todos (un disparo, una poción). "sigue": va pegado a él.
## Lo hacen todos los equipos: los sonidos de las acciones se cuelgan de lo que ya se hace en todos (en_todos).
func sonar(nombre: StringName, donde := Vector3.INF, extra_db := 0.0, del_cuerpo := false, sigue := false) -> void:
	if sonido == null:
		return
	var aqui := global_position + Vector3.UP if donde == Vector3.INF else donde
	Sonidos.tocar(nombre, aqui, sonido.volumen(extra_db) if del_cuerpo else extra_db, sonido.tono() if del_cuerpo else 1.0,
		self if sigue else null)


func _suelo_sonido() -> StringName:
	var s := Suelos.debajo(get_world_3d(), global_position, [get_rid()])
	return s if s != &"" else Suelos.NIEVE


## Un golpe que le quita "perdida" de vida: más fuerte cuanto más quita (en todos los equipos, como el destello).
func _sonar_golpe(perdida: float) -> void:
	var fuerza := "debil" if perdida < 15.0 else "medio" if perdida < 35.0 else "fuerte"
	Sonidos.tocar(&"golpe_%s" % fuerza, global_position + Vector3.UP * 1.2, clampf((perdida - 20.0) * 0.1, -4.0, 3.0))


## Cambia de estado de animación (y en red, también en las copias).
func _viajar(estado: StringName) -> void:
	if estado == estado_anim:
		return
	estado_anim = estado
	_poner_estado(estado)
	_sonar_estado(estado)
	if Red.activa() and not es_copia():
		_estado_red.rpc(estado)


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
			empujar(rb, n.normalized() * empuje_cajas * minf(rb.mass, 60.0) * delta)


# --- bordillos ----------------------------------------------------------------------------------------------------
## Con _datos_trepar(), en el aire (bajando: subiendo aún le da tiempo a un doble salto; sin pedir ir hacia atrás ni
## mantener Ctrl / B) se agarra solo al canto que tiene delante (Bordillos.buscar). Según lo alto que le quede de los pies:
##  - poco (Bordillos.SALTITO_MAX): un saltito que lo sube encima, sin animación propia;
##  - hasta la altura del pecho: se encarama (SUBIENDO, animación "encaramarse");
##  - más: se cuelga (COLGADO: "agarrarse" y luego "colgado"), sin límite de tiempo. Con Espacio / A, o empujando hacia
##    la pared EMPUJA_S, se sube (SUBIENDO, "subir"); con Ctrl / B, o tirando hacia atrás, se suelta.
## Subiendo, el cuerpo sigue lo que avanza y sube el hueso Root de la animación (que el AnimationTree no aplica al
## modelo: ver pista_raiz) y acaba de pie encima. Cualquier golpe lo suelta (si va subiendo y le queda poco, acaba arriba),
## y si el canto desaparece (una barricada rota), se cae.

const AGARRE_ESPERA := 0.4               ## s sin volver a agarrarse después de soltarse
const EMPUJA_S := 0.3                    ## s empujando hacia la pared, ya colgado, para subirse sin pulsar nada
const LATERAL_POR_ALCANCE := 0.34        ## m/s por cada m que alcanza colgado (el lobo, 2,08 m: 0,7 m/s; el elfo, 1,5: 0,5)
const LATERAL_MIN := 0.3                 ## lo que tiene que empujar hacia un lado, colgado, para ir por el canto
const LATERAL_HACIA_MAX := 0.7           ## y lo poco que puede empujar a la vez contra la pared (subirse) o hacia atrás (soltarse)
const LATERAL_ALTURA_MAX := 0.12         ## m que puede cambiar el canto de altura de un paso al siguiente, yendo de lado
const SUBIR_ACABA := 0.6                 ## si le dan subiendo después de esta fracción, acaba arriba; antes, se cae

var _trepar := {}                        # _datos_trepar()
var _canto := {}                         # el canto en el que está (lo que dio Bordillos.buscar)
var _canto_en := Transform3D.IDENTITY     # si el canto es de una plataforma que se mueve, dónde estaba ella al apuntarlo
var _trepa_anim: StringName = &""        # SUBIENDO: "subir" o "encaramarse" (en una copia puede llegar un poco después que la fase)
var _trepa_t := 0.0                      # s desde que se agarró, o desde que empezó a subir
var _trepa_desde := Vector3.ZERO         # SUBIENDO: dónde empezó
var _empuja_t := 0.0
var _agarre_espera := 0.0
var _saltito_usado := false
var _desfase := Vector3.ZERO             # el modelo, apartado del cuerpo (para que no salte al colocar el cuerpo): se va solo
var _raices := {}                        # animación -> [Animation, pista del hueso Root, ejes del esqueleto en el modelo]


## ¿Está colgado de un canto o subiéndose a él?
func en_bordillo() -> bool:
	return fase == Fase.COLGADO or fase == Fase.SUBIENDO


## ¿Sabe agarrarse a los cantos?
func sabe_trepar() -> bool:
	return not _trepar.is_empty()


## Para el final del _physics_process de cada personaje, con su AnimationTree. Subiendo, el cuerpo avanza lo que el hueso
## Root de la animación en cada paso de física: el árbol avanza a mano en ese mismo paso, justo después, para que las manos
## no se despeguen del canto (al dibujar, con pocos fps, iría por detrás).
func _arbol_en_bordillo(arbol: AnimationTree, delta: float) -> void:
	if en_bordillo():
		arbol.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		arbol.advance(delta)
	elif arbol.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE:
		arbol.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE


## La pista de posición del hueso Root (para AnimationTree.root_motion_track: así no mueve el modelo, lo mueve el cuerpo).
func pista_raiz() -> NodePath:
	var a := anim_player.get_animation(&"subir")
	return a.track_get_path(_pista_raiz(a)) if a else NodePath()


func _pista_raiz(a: Animation) -> int:
	for i in a.get_track_count():
		if a.track_get_type(i) == Animation.TYPE_POSITION_3D and String(a.track_get_path(i).get_concatenated_subnames()) == "Root":
			return i
	return -1


## Lo que han avanzado (z) y subido (y) los pies en "anim" a los t s, en metros y en los ejes del modelo (+Z delante).
func raiz_en(anim: StringName, t: float) -> Vector3:
	if not _raices.has(anim):
		var a := anim_player.get_animation(anim)
		var i := _pista_raiz(a)
		var raiz := anim_player.get_node(anim_player.root_node)
		var sk := raiz.get_node(NodePath(String(a.track_get_path(i).get_concatenated_names()))) as Node3D
		var ejes := Basis.from_scale(modelo.scale) * (modelo.global_transform.affine_inverse() * sk.global_transform).basis
		_raices[anim] = [a, i, ejes]
	var r: Array = _raices[anim]
	return (r[2] as Basis) * (r[0] as Animation).position_track_interpolate(r[1], t)


func _buscar_bordillo() -> void:
	if _trepar.is_empty() or _agarre_espera > 0.0 or velocity.y > 0.0 or not controlable or _bloqueado() or pide(&"descender"):
		return
	var frente := Vector3(0, 0, 1).rotated(Vector3.UP, modelo.global_rotation.y)
	if _dir_pedida.dot(frente) < -0.2:                    # pide ir hacia atrás
		return
	var c := Bordillos.buscar(self, _trepar, frente)
	if c.is_empty():
		return
	_apuntar_canto(c)
	match c.tipo:
		&"saltito":
			if not _saltito_usado:
				_saltito_usado = true
				velocity.y = maxf(velocity.y, sqrt(2.0 * gravedad * (float(c.alto) + 0.15)))
				var n: Vector3 = c.normal
				var hacia := -Vector3(velocity.x, 0.0, velocity.z).dot(n)
				if hacia < 1.5:
					velocity -= n * (1.5 - hacia)
		&"colgar":
			_agarrarse(c)
		&"encaramarse":
			_empezar_subida(c, &"encaramarse")


# Un canto recién buscado, si es de una plataforma que se mueve: la física la ve donde estaba en el paso anterior; se pasa a
# donde está ya el nodo (que es donde se dibuja) y se apunta dónde está, para ir con ella (_ir_con_el_canto)
func _apuntar_canto(c: Dictionary) -> void:
	if c.has("movil"):
		_canto_en = Bordillos.como_la_ve_la_fisica(c.movil)
		_mover_canto(c)


# lleva el canto "c" a donde está ahora su plataforma. Devuelve lo que se ha movido
func _mover_canto(c: Dictionary) -> Transform3D:
	var ahora: Transform3D = (c.movil as Node3D).global_transform
	var paso := ahora * _canto_en.affine_inverse()
	_canto_en = ahora
	for k: String in ["borde", "colgado", "arriba"]:
		if c.has(k):
			c[k] = paso * (c[k] as Vector3)
	c.normal = paso.basis * (c.normal as Vector3)
	return paso


# colgado de una plataforma que se mueve, o subiéndose a ella: el cuerpo va con ella
func _ir_con_el_canto() -> void:
	var paso := _mover_canto(_canto)
	global_position = paso * global_position
	_trepa_desde = paso * _trepa_desde


func _agarrarse(c: Dictionary) -> void:
	_poner_en(c.colgado)
	_canto = c
	fase = Fase.COLGADO
	velocity = Vector3.ZERO
	rapidez = 0.0
	_trepa_t = 0.0
	_empuja_t = 0.0
	_al_agarrarse()
	_viajar(&"agarrarse")


func _empezar_subida(c: Dictionary, anim: StringName) -> void:
	if fase != Fase.COLGADO:
		_poner_en(c.colgado)
		_al_agarrarse()
	_canto = c
	fase = Fase.SUBIENDO
	velocity = Vector3.ZERO
	rapidez = 0.0
	_trepa_anim = anim
	_trepa_desde = global_position
	_trepa_t = 0.0
	_viajar(anim)


# pone el cuerpo en "donde" sin mover el modelo de sitio: el desfase se va en un momento (_seguir_desfase)
func _poner_en(donde: Vector3) -> void:
	_desfase = modelo.position + global_position - donde
	global_position = donde
	modelo.position = _desfase


func _seguir_desfase(delta: float, encima := 0.0) -> void:
	_desfase *= exp(-12.0 * delta)
	if _desfase.length_squared() < 1e-6:
		_desfase = Vector3.ZERO
	modelo.position = _desfase + Vector3.UP * encima


func _en_bordillo(delta: float) -> void:
	_trepa_t += delta
	velocity = Vector3.ZERO
	var movil: Variant = _canto.get("movil")
	if movil != null and is_instance_valid(movil) and (movil as Node).is_inside_tree():
		_ir_con_el_canto()
	var n: Vector3 = _canto.normal
	modelo.rotation.y = lerp_angle(modelo.rotation.y, atan2(-n.x, -n.z), 1.0 - exp(-14.0 * delta))
	if not (is_instance_valid(movil) if movil != null else Bordillos.sigue(self, _canto)) \
			or fase == Fase.COLGADO and Bordillos.hay_moviles(self) and Bordillos.se_da_un_golpe(self, _canto):
		_soltarse()
		return
	if fase == Fase.SUBIENDO:
		_subiendo(delta)
		return
	if estado_anim == &"agarrarse" and _trepa_t >= anim_player.get_animation(&"agarrarse").length:
		_viajar(&"colgado")
	var hacia := 0.0
	var de_lado := 0.0
	if controlable:
		var e := mover_pedido()
		var dir := Vector3(e.x, 0.0, e.y)
		if camara:
			dir = dir.rotated(Vector3.UP, camara.global_rotation.y)
		hacia = -dir.dot(n)
		de_lado = dir.dot(Vector3.UP.cross(n))
	var quieto_colgado := estado_anim == &"colgado" or estado_anim.begins_with("colgado_lateral")
	_empuja_t = _empuja_t + delta if hacia > 0.5 and quieto_colgado else 0.0
	if controlable and (tecla(&"descender") or hacia < -0.5):
		_soltarse()
	elif controlable and (tecla_recien(&"saltar") or _empuja_t >= EMPUJA_S) and Bordillos.se_sube(self, _canto):
		_empezar_subida(_canto, &"subir")
	else:
		var movio := false
		if controlable and quieto_colgado and absf(hacia) < LATERAL_HACIA_MAX and absf(de_lado) > LATERAL_MIN:
			movio = _desplazarse_colgado(de_lado * velocidad_lateral() * delta)
		if quieto_colgado and _trepar.has("lateral_anim_m_s"):      # con animaciones propias para ir de lado
			_viajar((&"colgado_lateral_der" if de_lado > 0.0 else &"colgado_lateral_izq") if movio else &"colgado")
		_seguir_desfase(delta)


## m/s a los que va por el canto colgado: "lateral_m_s" de sus medidas (_datos_trepar), o, si no lo dice, LATERAL_POR_ALCANCE
## de lo que alcanza con los brazos ("canto_m"). 0 = no se mueve de lado.
func velocidad_lateral() -> float:
	return float(_trepar.get("lateral_m_s", LATERAL_POR_ALCANCE * float(_trepar.get("canto_m", 0.0))))


## Para los árboles con un nodo por estado (Transition): el nodo de un estado de ir de lado colgado (colgado_lateral_der /
## _izq), que es su animación con un TimeScale detrás para llevarla al paso del cuerpo (ritmo_lateral).
func nodo_lateral(raiz: AnimationNodeBlendTree, nombre: String, animacion: String) -> void:
	var a := AnimationNodeAnimation.new()
	a.animation = animacion
	raiz.add_node(nombre + "_anim", a)
	raiz.add_node(nombre, AnimationNodeTimeScale.new())
	raiz.connect_node(nombre, 0, nombre + "_anim")


## Al entrar en un estado de ir de lado, el ritmo de su animación: lo que avanza el cuerpo (velocidad_lateral) entre lo que
## avanza la animación en un ciclo (lateral_anim_m_s de sus medidas).
func ritmo_lateral(arbol: AnimationTree, nodo: String) -> void:
	arbol.set("parameters/%s/scale" % nodo, velocidad_lateral() / maxf(float(_trepar.get("lateral_anim_m_s", 1.0)), 0.01))


## Colgado, un paso de "paso" m a lo largo del canto (con signo: hacia la derecha de quien mira la pared es el sentido de
## Vector3.UP.cross(normal)): si en el sitio nuevo sigue habiendo un canto del que colgarse, a la misma altura y en la
## misma pared (se mira con los mismos rayos que al agarrarse), se pasa a él; si no (se acaba el canto, una esquina, algo
## en medio), se queda donde está. Devuelve si se ha movido.
func _desplazarse_colgado(paso: float) -> bool:
	if paso == 0.0:
		return false
	var antes := global_position
	var n: Vector3 = _canto.normal
	var movil: AnimatableBody3D = _canto.get("movil")
	var fisica := Bordillos.como_la_ve_la_fisica(movil) * movil.global_transform.affine_inverse() if movil else Transform3D.IDENTITY
	global_position = fisica * (antes + Vector3.UP.cross(n) * paso)
	var c := Bordillos.buscar(self, _trepar, fisica.basis * -n)
	global_position = antes
	if not c.is_empty():
		_apuntar_canto(c)
	if c.is_empty() or c.tipo != &"colgar" or (c.normal as Vector3).dot(n) < 0.9 \
			or absf((c.colgado as Vector3).y - antes.y) > LATERAL_ALTURA_MAX:
		return false
	_canto = c
	global_position = c.colgado
	return true


func _subiendo(delta: float) -> void:
	var largo := anim_player.get_animation(_trepa_anim).length
	var r := raiz_en(_trepa_anim, minf(_trepa_t, largo))
	var fin := raiz_en(_trepa_anim, largo)
	var alto: float = float(_canto.alto) if _trepa_anim == &"encaramarse" else fin.y
	# encaramándose a un canto más alto o más bajo que el de la animación, sube a escala, y el modelo se aparta lo que haga
	# falta para que las manos sigan en el canto
	var n: Vector3 = _canto.normal
	global_position = _trepa_desde - n * r.z + Vector3.UP * (r.y * alto / fin.y)
	_seguir_desfase(delta, (alto - fin.y) * (1.0 - r.y / fin.y))
	if _trepa_t >= largo:
		_acabar_subida()


func _acabar_subida() -> void:
	_poner_en(_canto.arriba)
	_canto = {}
	fase = Fase.SUELO
	_tiempo_en_aire = 0.0
	velocity = Vector3.ZERO
	_viajar(&"suelo")


func _soltarse() -> void:
	var n: Vector3 = _canto.normal
	_canto = {}
	fase = Fase.AIRE
	_impulsado = false
	_salto_t = 999.0
	_tiempo_en_aire = 0.0
	velocity = n * 1.0
	_agarre_espera = AGARRE_ESPERA
	_viajar(&"caer")


# le han dado: subiendo y casi arriba, acaba arriba; si no, vuelve a donde empezó y se cae
func _soltar_por_golpe() -> void:
	_desfase = modelo.position
	if fase == Fase.SUBIENDO:
		if _trepa_t >= SUBIR_ACABA * anim_player.get_animation(_trepa_anim).length:
			_acabar_subida()
			return
		_poner_en(_trepa_desde)
	_soltarse()


# --- red ----------------------------------------------------------------------------------------------------------
## En una partida en red cada personaje es de un jugador, que es su autoridad: él lo mueve y lo anima con su entrada, y
## en los equipos de los demás hay una copia (es_copia()) que no lee la entrada ni se mueve por su cuenta: imita lo que
## le llega de su dueño.
##  - Continuo, por el MultiplayerSynchronizer que le pone PartidaRed: las propiedades red_* (dónde está, el modelo, las
##    teclas que mantiene, su cámara...) y las que añada cada personaje en propiedades_red(); al cambiar, PROPIEDADES_RED_CAMBIOS.
##  - Por pasos: los cambios de estado de animación (_viajar) y lo que cada personaje mande hacer también en sus copias
##    con en_todos() (empezar un ataque, cambiar de arma...).
## Con eso las copias hacen sus propias animaciones, y pide() les dice qué teclas tiene pulsadas su dueño (apuntar,
## cubrirse...) y su CamaraRemota hacia dónde mira. Los golpes y las curas los propone el dueño (golpear, curar_a) y los
## decide el servidor (Red.golpe), que lleva la vida de todos y avisa a cada copia (_golpe_red, _vida_red).

## Se mandan sin parar (unas 30 veces por segundo).
const PROPIEDADES_RED: Array[StringName] = [&"red_pos", &"red_vel", &"red_modelo", &"red_teclas", &"red_camara",
	&"red_rumbo", &"red_fov"]
## Se mandan solo cuando cambian.
const PROPIEDADES_RED_CAMBIOS: Array[StringName] = [&"fase", &"skin", &"red_cama"]
## Las teclas mantenidas que las copias tienen que saber (pide()).
const TECLAS_RED: Array[StringName] = [&"accion_principal", &"accion_secundaria", &"saltar", &"descender", &"correr",
	&"caminar"]

var _red_pos := Vector3.ZERO
var _red_vel := Vector3.ZERO
var _red_modelo := Transform3D.IDENTITY
var _red_teclas := 0
var _red_camara := Transform3D.IDENTITY
var _red_rumbo := 0.0
var _red_fov := 60.0
var _red_llegada := 0                 # Time.get_ticks_usec() de lo último que llegó
var _forma_inicial: Transform3D       # la cápsula de pie, para las copias que se levantan de la cama
var _replicando := false
## En red: está usando algo porque el servidor ha dicho que sí (Red.usar); no se vuelve a mirar si puede, que en las
## copias no se sabe bien (en el suelo, apuntando...).
var usando_en_red := false
var _vida_pendiente := false

## Dónde está (en el dueño, lo de verdad; en las copias, lo último que ha llegado).
var red_pos: Vector3:
	get: return _red_pos if es_copia() else global_position
	set(v): _red_pos = v
var red_vel: Vector3:
	get: return _red_vel if es_copia() else velocity
	set(v): _red_vel = v
var red_modelo: Transform3D:
	get: return _red_modelo if es_copia() else modelo.transform
	set(v): _red_modelo = v
var red_teclas: int:
	get:
		if es_copia():
			return _red_teclas
		var t := 0
		for i in TECLAS_RED.size():
			if pide(TECLAS_RED[i]):
				t |= 1 << i
		return t
	set(v): _red_teclas = v
## La vista del jugador (también, para saber qué ve).
var red_camara: Transform3D:
	get:
		if es_copia() or camara == null or not camara.has_method(&"vista"):
			return _red_camara
		return camara.vista().global_transform
	set(v): _red_camara = v
## El giro del rig de la cámara: hacia dónde es «adelante» y hacia dónde apunta.
var red_rumbo: float:
	get: return _red_rumbo if es_copia() or camara == null else camara.global_rotation.y
	set(v): _red_rumbo = v
var red_fov: float:
	get:
		if es_copia() or camara == null or not camara.has_method(&"vista"):
			return _red_fov
		return camara.vista().fov
	set(v): _red_fov = v
## La cama en la que está tumbado (vacío si ninguna): las copias la ocupan también, para que nadie más se meta.
var red_cama: NodePath:
	get: return cama.get_path() if cama else NodePath()
	set(v):
		if es_copia():
			_cama_de_copia(v)


## ¿Es la copia del personaje de otro jugador? (sin red, nunca)
func es_copia() -> bool:
	return not is_multiplayer_authority() and Red.activa()


## ¿Mantiene pulsada esa tecla? En las copias, la que tenía pulsada su dueño (solo las de TECLAS_RED).
func pide(accion: StringName) -> bool:
	if es_copia():
		var i := TECLAS_RED.find(accion)
		return i >= 0 and (_red_teclas >> i) & 1 == 1
	return controlable and tecla(accion)


## Lo que pide el stick o las teclas de moverse (como Input.get_vector de mover_*), del mando si lo tiene.
func mover_pedido() -> Vector2:
	if mando:
		return mando.eje
	return Input.get_vector(&"mover_izquierda", &"mover_derecha", &"mover_adelante", &"mover_atras")


## ¿Tiene pulsada la acción? (del mando si lo tiene; si no, del teclado o el mando de verdad)
func tecla(accion: StringName) -> bool:
	return mando.pulsada(accion) if mando else Input.is_action_pressed(accion)


## ¿La acaba de pulsar? (como Input.is_action_just_pressed)
func tecla_recien(accion: StringName) -> bool:
	return mando.recien_pulsada(accion) if mando else Input.is_action_just_pressed(accion)


func fuerza_tecla(accion: StringName) -> float:
	return mando.fuerza(accion) if mando else Input.get_action_strength(accion)


## ¿Pararía ahora un golpe de "autor" que empuja con "empuje" (la guardia de Papá Noel)?
func para_golpe(_empuje: Vector3, _autor: Node) -> bool:
	return false


## Le da un golpe a "n" (de los "golpeables"). Solo cuenta el que da el dueño; en las copias no hace nada, porque ya lo
## ha mandado él (ver Red.golpe).
func golpear(n: Node, danio: float, empuje: Vector3, aturde := 0.0) -> void:
	if not es_copia():
		Red.golpe(self, n, danio, empuje, aturde)


## Cura a "n" (una poción de vitalidad). Como golpear().
func curar_a(n: Node, cuanto: float) -> void:
	if not es_copia():
		Red.curar(self, n, cuanto)


## Le da maná a "n" (la poción azul de la bruja, a Baltasar: recibir_mana). Como golpear().
func dar_mana_a(n: Node, cuanto: float) -> void:
	if not es_copia():
		Red.dar_mana(self, n, cuanto)


## Empuja una caja (grupo "empujable"); "en" es dónde, respecto a su centro. Como golpear().
func empujar(rb: RigidBody3D, impulso: Vector3, en := Vector3.ZERO) -> void:
	if not es_copia():
		Red.empujar(self, rb, impulso, en)


## Hace "metodo" en este personaje y, si es el dueño y hay red, también en sus copias de los demás equipos (tiene que
## estar en metodos_red()). Lo que se haga dentro ya no se vuelve a mandar.
func en_todos(metodo: StringName, args := []) -> Variant:
	if _replicando or not Red.activa() or es_copia():
		return callv(metodo, args)
	_avisar_habilidad(metodo)
	_replicando = true
	_en_copias.rpc(metodo, args)
	var r: Variant = callv(metodo, args)
	_replicando = false
	return r


## (servidor) Hace "metodo" aquí y en todos los demás equipos (tiene que estar en metodos_red()): para lo que decide
## el servidor, como parar un golpe.
func del_servidor(metodo: StringName, args := []) -> Variant:
	if Red.activa() and multiplayer.is_server():
		_del_servidor.rpc(metodo, args)
	return callv(metodo, args)


## Los métodos que el dueño puede mandar hacer a sus copias con en_todos(), y el servidor a todos con del_servidor().
func metodos_red() -> Array[StringName]:
	return []


## Los de metodos_red() que son habilidades de su rol (atacar, lanzar, beber...): hacerlos a la vista de otro jugador lo
## delata (ver ReglasPartida). Usar lo que solo puede usar su rol (la azada, la escoba...) también: Interactuable.es_habilidad.
func habilidades_red() -> Array[StringName]:
	return []


## ¿Está haciendo ahora algo de su rol que dura (volar en escoba, planear, cubrirse...)? Mientras, también lo delata que
## lo vean. Se mira en el servidor, en el original o en la copia.
func usando_habilidad() -> bool:
	return false


# (servidor) si "metodo" es una habilidad de su rol, avisa: ReglasPartida mira si alguien lo está viendo
func _avisar_habilidad(metodo: StringName) -> void:
	if multiplayer.is_server() and metodo in habilidades_red():
		habilidad_usada.emit()


## Más propiedades que las copias tienen que tener al día, de las que cambian sin parar (p. ej. hacia dónde van las
## piernas apuntando). Las lee PartidaRed al crearlo.
func propiedades_red() -> Array[StringName]:
	return []


## Ha llegado una actualización de su dueño.
func al_sincronizar() -> void:
	_red_llegada = Time.get_ticks_usec()


## La copia: va hacia donde dice su dueño, con su modelo, su cámara y sus marchas.
func _imitar(delta: float) -> void:
	if esta_derribado():
		_derribado_t += delta
		if _derribado_t >= derribado_s and multiplayer.is_server() and not muerto:
			_levantarse()
	_aturdido_t = maxf(_aturdido_t - delta, 0.0)
	_parado_t = maxf(_parado_t - delta, 0.0)
	if en_bordillo():
		_trepa_t += delta
	_antes_de_moverse(delta)
	var hace := minf((Time.get_ticks_usec() - _red_llegada) / 1000000.0, 0.2)
	var meta := _red_pos + _red_vel * hace
	if global_position.distance_squared_to(meta) > 9.0:
		global_position = meta
		reset_physics_interpolation()
	else:
		global_position = global_position.lerp(meta, 1.0 - exp(-15.0 * delta))
	velocity = _red_vel
	modelo.transform = modelo.transform.interpolate_with(_red_modelo, 1.0 - exp(-20.0 * delta))
	if camara is CamaraRemota:
		(camara as CamaraRemota).poner(_red_rumbo, _red_camara, _red_fov)
	rapidez = Vector2(velocity.x, velocity.z).length()
	_animar_marchas(rapidez)


func _cama_de_copia(ruta: NodePath) -> void:
	var nueva: Cama = get_node_or_null(ruta) as Cama if not ruta.is_empty() else null
	if nueva == cama:
		return
	if cama and cama.ocupante == self:
		cama.ocupante = null
	cama = nueva
	if cama:
		cama.ocupante = self
		_forma().transform = _forma_tumbada()
	else:
		_forma().transform = _forma_inicial


@rpc("authority", "call_remote", "reliable")
func _en_copias(metodo: StringName, args: Array) -> void:
	if metodo in metodos_red():
		_avisar_habilidad(metodo)
		callv(metodo, args)
	else:
		push_warning("%s: %s no está en metodos_red()" % [name, metodo])


@rpc("any_peer", "call_remote", "reliable")
func _del_servidor(metodo: StringName, args: Array) -> void:
	if multiplayer.get_remote_sender_id() == 1 and metodo in metodos_red():
		callv(metodo, args)


@rpc("authority", "call_remote", "reliable")
func _estado_red(estado: StringName) -> void:
	_viajar(estado)
	if estado in [&"agarrarse", &"subir", &"encaramarse"]:        # la copia lleva la cuenta de por dónde va (la usa Disfraz)
		_trepa_t = 0.0
		if estado != &"agarrarse":
			_trepa_anim = estado


@rpc("any_peer", "call_remote", "reliable")
func _golpe_red(nueva: float, empuje: Vector3, aturde: float, danio: float, escudo_queda: float) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	if escudo and escudo_queda >= 0.0:
		escudo.reflejar(escudo_queda, empuje)
	_aplicar_golpe(nueva, empuje, aturde, danio)


@rpc("any_peer", "call_remote", "reliable")
func _vida_red(nueva: float) -> void:
	if multiplayer.get_remote_sender_id() != 1 or (esta_derribado() and not _resbalado):
		return
	vida = nueva
	vida_cambiada.emit(vida, vida_maxima)


@rpc("any_peer", "call_remote", "reliable")
func _levantado_red() -> void:
	if multiplayer.get_remote_sender_id() == 1 and esta_derribado():
		_levantarse()


# (servidor) manda la vida a las copias, como mucho diez veces por segundo (lo que cura poco a poco la cambia a cada paso)
func _avisar_vida() -> void:
	if not Red.activa() or _vida_pendiente:
		return
	_vida_pendiente = true
	get_tree().create_timer(0.1).timeout.connect(func() -> void:
		_vida_pendiente = false
		if is_inside_tree() and Red.activa():
			_vida_red.rpc(vida))
