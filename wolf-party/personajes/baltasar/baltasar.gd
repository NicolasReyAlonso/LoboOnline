class_name Baltasar
extends Personaje
## El Rey Baltasar, el protector (modelo de juego baltasar_v5 del repo lobo-characters). El movimiento y el salto son los de
## Personaje; aquí van su montaje (faldas y capa con física, bastón, corona), sus animaciones y lo que sabe hacer:
##
##   clic izq. / RT   bastonazo: un barrido a dos manos que no hace daño pero aparta a todos los que haya delante y los
##                    deja aturdidos ATURDE_BASTON s. Pulsando otra vez, el de vuelta, y otra más, el remate: a quien le
##                    han dado los tres seguidos le quita "danio_remate" de vida y lo tira al suelo "derribo_remate" s.
##                    Al tirar a alguien, el remate tarda "recarga_remate" s en volver: mientras, el combo es de dos.
##                    El último del combo es el que los manda lejos
##   clic der. / LT   apuntar el escudo (mantenido, cámara al hombro). Señala al aliado que esté en la mira
##   y clic izq./ RT  se lo pone a ese aliado; si no hay ninguno señalado, a sí mismo. El escudo (comun/escudo.gd) se queda
##                    con el daño unos segundos. Gasta maná: "mana_propio" el suyo, "mana_otro" el de otro
##   R / X            beberse una poción de vitalidad (las recoge por las casas; ver Bebedor): le da "mana_pocion" de maná
##                    (no le cura). Mientras bebe guarda el bastón
##   rueda / cruceta  quitarse o ponerse la corona y el velo
##   en el aire, contra un canto: se agarra solo (Personaje, «bordillos»). Colgado, Espacio / A sube y Ctrl / B suelta.
##                    En el canto guarda el bastón (las dos manos agarradas)
##
## Apuntando se anda hacia cualquier lado mirando al frente: las piernas van hacia donde se va (o de espaldas) y el tronco
## se contragira (comun/torso.gd). Pegar parado es de cuerpo entero; en movimiento, de cintura para arriba.
##
## Árbol de animación (montado en _crear_arbol), como el de Papá Noel:
##   output <- arriba (Blend2, Spine y lo que cuelga) <- piernas (Blend2, cadera y piernas) <- estados (suelo, saltar,
##                          ^ accion_arriba                       ^ accion_piernas             caer, aterrizar, caerse...)

signal bastonazo_dado(cual: int, posicion: Vector3, alcanzados: Array)    ## 1 el primero, 2 el de vuelta, 3 el remate
signal escudo_lanzado(a: Node3D)
signal escudo_puesto(escudo: Escudo)                                      ## los tres, para colgar efectos y sonidos

const Montaje = preload("montaje.gd")
const Torso = preload("res://comun/torso.gd")

# tiempos (s) y velocidades (m/s) de baltasar/export/baltasar_v5/informe.json en lobo-characters
const VELOCIDADES := {&"andar": 0.997, &"trotar": 2.3, &"correr": 4.0}    ## sin que patinen los pies
const SALTO_DESPEGUE := 0.20
const SALTO_FIN := 0.60
const ATERRIZAJE_FIN := 0.50
const GOLPES := ["bastonazo", "bastonazo_vuelta", "bastonazo"]              ## la animación de cada golpe del combo
const IMPACTO := {"bastonazo": 0.36, "bastonazo_vuelta": 0.24}
## Desde aquí sale el siguiente, por golpe del combo. El remate sale antes de que se le pase el aturdimiento del segundo
const ENCADENA := [0.45, 0.42, 0.75]
const ENCADENA_ULTIMO := 0.60                                             ## el segundo, si el remate se está recargando
const LIBRE := {"bastonazo": 0.62, "bastonazo_vuelta": 0.50}              ## y desde aquí se puede mover o apuntar
const ENCARADO_S := 0.25                                                  ## encarar_escudo: ya se puede lanzar
const SUELTA_S := 0.28                                                    ## lanzar_escudo: sale de la mano
const DESPUES := {"bastonazo": "", "bastonazo_vuelta": "", "encarar_escudo": "apuntar_escudo", "lanzar_escudo": "apuntar_escudo"}
const ESCUDO := ["encarar_escudo", "apuntar_escudo", "lanzar_escudo"]

const ESTADOS := ["suelo", "saltar", "caer", "aterrizar", "caerse", "levantarse", "aturdido", "agarrarse", "colgado", "subir",
	"encaramarse", "colgado_lateral_der", "colgado_lateral_izq"]
const ACCIONES := ["bastonazo", "bastonazo_vuelta", "encarar_escudo", "apuntar_escudo", "lanzar_escudo"]
const ATURDE_BASTON := 0.5              ## s que deja aturdido el bastonazo

@export_group("Bastonazo")
@export var danio_1 := 0.0              ## el bastonazo no hace daño: aparta y aturde
@export var danio_2 := 0.0              ## el de vuelta
@export var empuje_1 := 1.2             ## m/s de los que tienen otro detrás: poco, para que el siguiente llegue
@export var empuje_ultimo := 8.5        ## y del último del combo
@export var danio_remate := 10.0        ## vida que quita el tercero seguido al mismo (en partida, la misma)
@export var derribo_remate := 3.0       ## s que lo deja en el suelo (ragdoll)
@export var recarga_remate := 5.0       ## s hasta poder volver a rematar, desde que tira a alguien
@export var alcance_baston := 2.7       ## m, de centro a centro
@export var angulo_baston := 80.0       ## grados a cada lado del frente

@export_group("Escudo")
@export var escudo_aguanta := 60.0      ## daño que para antes de romperse
@export var escudo_dura := 6.0          ## s
@export var escudo_recarga := 1.5       ## s desde que lo lanza hasta el siguiente (además, gasta maná)
@export var escudo_alcance := 18.0      ## m a los que llega a un aliado
@export var escudo_angulo := 7.0        ## grados que puede desviarse la mira del aliado
@export var escudo_rapidez := 26.0      ## m/s a los que va hasta él
@export var fov_apuntar := 54.0
@export var sensibilidad_apuntar := 0.7

@export_group("Maná")
@export var mana_maximo := 100.0
@export var mana_propio := 30.0         ## lo que gasta ponerse el escudo a sí mismo
@export var mana_otro := 40.0           ## y dárselo a otro
@export var mana_pocion := 50.0         ## lo que le da una poción de vitalidad (no le cura)

var montaje: Dictionary
var torso := Torso.new()
var arbol: AnimationTree
var accion := ""                        ## "" o la animación de ACCIONES en curso
var apuntando := false
var senalado: Node3D                    ## el aliado al que iría ahora el escudo (null: a sí mismo)
var mana := 100.0
## El último personaje al que le ha puesto el escudo (él incluido), aunque ya se le haya gastado: esa noche no muere
## fuera de la cama (ReglasPartida). Lo decide el servidor (_poner_escudo_en).
var protegido: Personaje
var bebedor := Bebedor.new()            ## las pociones de vitalidad que lleva, y beberlas

var _t := 0.0                           # s dentro de "accion"
var _golpe := 0                         # el golpe del combo en curso (1 a 3), si la acción es uno de GOLPES
var _ultimo := false                    # y no tiene otro detrás: el tercero, o el segundo con el remate recargándose
var _seguidos := []                     # a los que han dado todos los golpes de este combo
var _remate_espera := 0.0               # s para poder volver a rematar
var _hecho := false                     # el golpe o el lanzamiento en curso ya ha llegado
var _cuerpo_entero := false             # el golpe en curso empezó parado: piernas también
var _pendiente := 0.0                   # s que se recuerda el último clic
var _para: Node3D                       # a quién va el escudo que se está lanzando
var _espera := 0.0                      # s para poder lanzar otro
var _arriba := 0.0
var _abajo := 0.0
var _piernas := 0.0
var _de_espaldas := false
var _levantandose := -1.0
var _marca := MeshInstance3D.new()      # aro a los pies del señalado
var estela: Efectos.Estela              ## la de la cabeza del bastón al barrer


## Su ragdoll (Ragdoll.activar): el bastón de la mano derecha, que si no se queda tieso en el aire.
const RAGDOLL := {"objetos": [{"hueso": "RightHand", "nodo": "Baston"}]}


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
	bebedor.preparar(anim_player, montaje.esqueleto, &"reposo", 0.0, 1.15)    # la mano derecha agarra el bastón
	_crear_arbol()
	_crear_marca()
	estela = EfectosBaltasar.poner_estela(self)


## Skins: las de la ficha (con corona, sin corona).
func _poner_skin(s: StringName) -> void:
	Montaje.corona(montaje, s != &"sin_corona")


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

# filtra un nodo de mezcla a "Spine" y lo que cuelga de él, o a lo demás (cadera, piernas y faldas)
func _filtrar(nodo: AnimationNode, de_cintura_arriba: bool) -> void:
	var sk: Skeleton3D = montaje.esqueleto
	nodo.filter_enabled = true
	for nombre in ACCIONES:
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
	cambio.allow_transition_to_self = true
	for e in animaciones:
		cambio.add_input(e)
		if e == "suelo":
			raiz.add_node(prefijo + e, marchas.crear_arbol(&"reposo"))
		elif e.begins_with("colgado_lateral"):
			nodo_lateral(raiz, prefijo + e, e)
		else:
			var a := AnimationNodeAnimation.new()
			a.animation = e
			raiz.add_node(prefijo + e, a)
	raiz.add_node(nombre, cambio)
	for i in animaciones.size():
		raiz.connect_node(nombre, i, prefijo + animaciones[i])


func _crear_arbol() -> void:
	var raiz := AnimationNodeBlendTree.new()
	_transicion(raiz, "estados", ESTADOS, 0.15, "e_")
	_transicion(raiz, "accion_piernas", ACCIONES, 0.08, "p_")
	_transicion(raiz, "accion_arriba", ACCIONES, 0.08, "a_")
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
	arbol.set("parameters/accion_arriba/transition_request", "apuntar_escudo")
	arbol.set("parameters/accion_piernas/transition_request", "apuntar_escudo")
	arbol.advance(0.0)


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


## Las medidas de sus animaciones de los cantos, de montaje.json (las saca exportar.py, en lobo-characters).
func _datos_trepar() -> Dictionary:
	return montaje.datos.get("bordillos", {})


## Al agarrarse deja de pegar y de apuntar el escudo (la poción la corta el Bebedor).
func _al_agarrarse() -> void:
	_poner_accion("")
	_pendiente = 0.0


func _grueso() -> float:
	return 0.16


func _duracion_aterrizaje() -> float:
	return ATERRIZAJE_FIN - 0.18


## Pegando parado no se mueve hasta que el bastón ha pasado.
func _bloqueado() -> bool:
	return _levantandose >= 0.0 or (_cuerpo_entero and accion in GOLPES and _t < LIBRE[accion]) or super()


func _physics_process(delta: float) -> void:
	_actualizar_accion(delta)
	super(delta)
	Montaje.estela(montaje, velocity)
	_arbol_en_bordillo(arbol, delta)


# --- lo que hace ---------------------------------------------------------------------------------------------------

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
	return _levantandose < 0.0 and not esta_derribado() and not esta_aturdido() and not bebedor.bebiendo() and not en_bordillo()


## El golpe "cual" del combo (1 a 3; 0, el que toque), parado (de cuerpo entero) o no. En red lo decide el dueño y se da
## igual en todos (en_todos), con lo que él ha decidido.
func _pegar(cuerpo_entero := false, cual := 0) -> void:
	if cual == 0:
		cuerpo_entero = fase == Fase.SUELO and not _hay_entrada and rapidez < 0.8
		cual = _siguiente()
	_pendiente = 0.0
	_cuerpo_entero = cuerpo_entero
	_golpe = cual
	_ultimo = cual == 3 or (cual == 2 and _remate_espera > 0.0)
	_poner_accion(GOLPES[cual - 1])


# el golpe del combo que toca ahora
func _siguiente() -> int:
	return _golpe + 1 if accion in GOLPES and not _ultimo else 1


# s desde los que el golpe en curso deja salir el siguiente
func _encadena() -> float:
	return ENCADENA_ULTIMO if _ultimo and _golpe == 2 else ENCADENA[_golpe - 1]


## Lanza el escudo a "para" (vacío: a sí mismo).
func _lanzar(para := NodePath()) -> void:
	_pendiente = 0.0
	_para = get_node_or_null(para) as Node3D if not para.is_empty() else null
	if _para == null:
		_para = self
	mana = maxf(mana - coste_escudo(_para), 0.0)
	_espera = escudo_recarga
	_poner_accion("lanzar_escudo")


func metodos_red() -> Array[StringName]:
	return [&"_pegar", &"_lanzar", &"_poner_escudo_en", &"_empezar_a_beber", &"_sumar_mana"]


## Lo que lo delata si lo ven (ReglasPartida).
func habilidades_red() -> Array[StringName]:
	return [&"_pegar", &"_lanzar", &"_empezar_a_beber"]


## Hacia dónde van las piernas apuntando (las decide el dueño en _encarar).
func propiedades_red() -> Array[StringName]:
	return [&"_piernas", &"_de_espaldas"]


func info_red() -> String:
	return "accion=%s escudo=%s mana=%d pociones=%d%s" % [accion, "si" if escudo else "no", roundi(mana), bebedor.cuantas,
		" BEBE" if bebedor.bebiendo() else ""]


# --- maná y pociones -------------------------------------------------------------------------------------------------

## El maná que cuesta ponerle el escudo a "a" (null o él mismo: a sí mismo).
func coste_escudo(a: Node3D) -> float:
	return mana_propio if a == null or a == self else mana_otro


## (servidor) Le dan maná (la poción azul de la bruja: Red.dar_mana); se suma en todos los equipos.
func recibir_mana(cuanto: float) -> void:
	del_servidor(&"_sumar_mana", [cuanto])


func _sumar_mana(cuanto: float) -> void:
	mana = minf(mana + cuanto, mana_maximo)


func puede_recoger(que: StringName) -> bool:
	return que == &"vitalidad" and bebedor.cuantas < bebedor.maximo


func recoger(que: StringName) -> bool:
	if not puede_recoger(que):
		return false
	bebedor.cuantas += 1
	return true


func puede_beber() -> bool:
	return bebedor.puede(self, mana < mana_maximo) and accion == "" and _levantandose < 0.0


func _empezar_a_beber() -> void:
	_pendiente = 0.0
	bebedor.empezar(arbol)


func objetos() -> String:
	if bebedor.cuantas <= 0:
		return ""
	return "Vitalidad  %d / %d%s" % [bebedor.cuantas, bebedor.maximo, "   R / X: beber (maná)" if puede_beber() else ""]


## La barra del marcador (como la estamina de Cupido), en azul: el maná, con la marca de lo que cuesta su escudo.
func barra_estamina() -> Dictionary:
	return {"queda": mana / mana_maximo, "marca": mana_propio / mana_maximo, "agotado": mana < mana_propio,
		"color": Color(0.26, 0.48, 0.95)}


func _actualizar_accion(delta: float) -> void:
	if bebedor.pasar(self, delta):
		mana = minf(mana + mana_pocion, mana_maximo)
	montaje.baston.visible = not bebedor.bebiendo() and not en_bordillo()      # en el canto, las dos manos agarradas
	_t += delta
	_pendiente = maxf(_pendiente - delta, 0.0)
	_espera = maxf(_espera - delta, 0.0)
	_remate_espera = maxf(_remate_espera - delta, 0.0)
	if _levantandose >= 0.0:
		_levantandose += delta
		if _levantandose >= levantarse_s:
			_levantandose = -1.0
			_poner_estado(estado_anim)

	if accion in GOLPES and not _hecho and _t >= IMPACTO[accion]:
		_hecho = true
		_dar(_golpe)
	elif accion == "lanzar_escudo" and not _hecho and _t >= SUELTA_S:
		_hecho = true
		_soltar_escudo()

	var pide := _puede() and pide(&"accion_secundaria") and (fase == Fase.SUELO or fase == Fase.ATERRIZA)
	if DESPUES.has(accion) and _t >= anim_player.get_animation(accion).length - 0.01:
		_poner_accion(DESPUES[accion])
	if accion in ["encarar_escudo", "apuntar_escudo"] and not pide:
		_poner_accion("")
	elif pide and not accion in ESCUDO and (accion == "" or _t >= LIBRE[accion]):
		_poner_accion("encarar_escudo")
	if _pendiente > 0.0 and _puede():
		if accion == "apuntar_escudo" or (accion == "encarar_escudo" and _t >= ENCARADO_S):
			if _espera <= 0.0 and mana >= coste_escudo(senalado):
				en_todos(&"_lanzar", [senalado.get_path() if senalado else NodePath()])
		elif not pide and (accion == "" or (accion in GOLPES and _t >= _encadena())):
			en_todos(&"_pegar", [fase == Fase.SUELO and not _hay_entrada and rapidez < 0.8, _siguiente()])

	var antes := apuntando
	apuntando = accion in ESCUDO
	marcha_impuesta = &"andar" if apuntando else &""
	if apuntando != antes and camara:
		camara.apuntar(apuntando, fov_apuntar, sensibilidad_apuntar)
	_senalar()

	# cuánto manda la acción: arriba, siempre; en las piernas, parado
	var parado := fase == Fase.SUELO and not _hay_entrada
	if accion in GOLPES:
		parado = _cuerpo_entero and (parado or _t < LIBRE[accion])
	_arriba = move_toward(_arriba, 1.0 if accion != "" else 0.0, delta / (0.08 if accion in GOLPES else 0.18))
	_abajo = move_toward(_abajo, 1.0 if accion != "" and parado else 0.0, delta / (0.08 if parado and accion in GOLPES else 0.18))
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


# hacia dónde mira el tronco (las piernas pueden ir de lado)
func _frente() -> Vector3:
	return Vector3(0, 0, 1).rotated(Vector3.UP, modelo.global_rotation.y - _piernas)


## Llega el bastón: a todo lo que haya delante, y lo aparta hacia fuera y hacia donde va el barrido. El tercero remata a los
## que se han llevado también los otros dos; un golpe parado (la guardia de Papá Noel) no cuenta.
func _dar(cual: int) -> void:
	var frente := _frente()
	var barrido := Vector3.UP.cross(frente) * (-1.0 if cual == 2 else 1.0)       # hacia su izquierda; el de vuelta, al revés
	var fuerza := empuje_ultimo if _ultimo else empuje_1
	var tope := cos(deg_to_rad(angulo_baston))
	var alcanzados := []
	var seguidos := []
	var candidatos := golpeables_cerca(global_position, alcance_baston + 1.0).map(func(par): return par[0])
	for n in candidatos + get_tree().get_nodes_in_group(&"empujable"):
		var d: Vector3 = n.global_position - global_position
		d.y = 0.0
		if d.length() > alcance_baston or (d.length() > 0.2 and d.normalized().dot(frente) < tope):
			continue
		var fuera := d.normalized() if d.length() > 0.2 else frente
		var empuje := (fuera + barrido * 0.4).normalized() * fuerza + Vector3.UP * fuerza * 0.25
		if n.has_method(&"recibir_golpe"):
			alcanzados.append(n)
			if not (n is Personaje and (n as Personaje).para_golpe(empuje, self)) and (cual == 1 or n in _seguidos):
				seguidos.append(n)
			if cual == 3 and n in seguidos:
				golpear(n, danio_remate / ReglasPartida.danio, empuje)       # en partida quita lo mismo, como una flecha
				efecto(n, &"resbalar", [derribo_remate])
				_remate_espera = recarga_remate
			else:
				golpear(n, danio_2 if cual == 2 else danio_1, empuje, ATURDE_BASTON)
		elif n is RigidBody3D:
			alcanzados.append(n)
			empujar(n, empuje * n.mass * 0.5)
	_seguidos = seguidos
	if not alcanzados.is_empty():
		sacudida.emit([0.014, 0.020, 0.032][cual - 1], [0.15, 0.18, 0.25][cual - 1])
	bastonazo_dado.emit(cual, global_position + frente * 1.6 + Vector3.UP * 1.1, alcanzados)
	EfectosBaltasar.golpe(self, cual, frente, alcanzados)
	sonar(&"bastonazo", global_position + frente * 1.2 + Vector3.UP * 1.2, [0.0, 1.0, 3.0][cual - 1], true)
	if not alcanzados.is_empty():           # el palo que da (la carne la pone quien lo recibe)
		sonar(&"bastonazo_da", global_position + frente * 1.6 + Vector3.UP * 1.1, -2.0)


# --- escudo --------------------------------------------------------------------------------------------------------

## El aliado que está más cerca del centro de la pantalla, sin nada en medio (null si ninguno).
func _buscar_aliado() -> Node3D:
	var vista: Camera3D = camara.vista() if camara else get_viewport().get_camera_3d()
	if vista == null:
		return null
	var mejor: Node3D = null
	var menos := deg_to_rad(escudo_angulo)
	for n in get_tree().get_nodes_in_group(&"golpeables"):
		if n == self or not Escudo.vale_para(n) or not (n as Node3D).is_visible_in_tree():
			continue
		var pies: Vector3 = n.global_position
		if pies.distance_to(global_position) > escudo_alcance:
			continue
		# el punto del cuerpo (de las rodillas a la cabeza) que más cerca le pasa a la mira
		for alto: float in [0.5, 1.0, 1.5]:
			var d := pies + Vector3.UP * alto - vista.global_position
			var a := (-vista.global_basis.z).angle_to(d)
			if a < menos and d.dot(-vista.global_basis.z) > vista.global_position.distance_to(global_position) * 0.5 and _a_la_vista(n, pies + Vector3.UP * 1.2):
				menos = a
				mejor = n
	return mejor


func _a_la_vista(n: Node3D, punto: Vector3) -> bool:
	var rayo := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.5, punto, 1, [get_rid()])
	var choque := get_world_3d().direct_space_state.intersect_ray(rayo)
	return choque.is_empty() or choque.collider == n or choque.position.distance_to(punto) < 0.5


func _senalar() -> void:
	senalado = _buscar_aliado() if apuntando and _espera <= 0.0 and not es_copia() else null
	_marca.visible = senalado != null
	if senalado:
		_marca.global_position = senalado.global_position + Vector3.UP * 0.06
		_marca.scale = Vector3.ONE * (1.0 + 0.06 * sin(Time.get_ticks_msec() * 0.008))


func _crear_marca() -> void:
	var aro := TorusMesh.new()
	aro.inner_radius = 0.56
	aro.outer_radius = 0.64
	aro.material = _luz(Color(1.0, 0.72, 0.18))
	_marca.mesh = aro
	_marca.top_level = true
	_marca.visible = false
	_marca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marca.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_marca)


func _luz(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 1.5
	return m


## Sale de la palma: para sí mismo es al momento; para un aliado, un escudito de oro que vuela hasta él
## (EfectosBaltasar.vuelo). Al llegar, o al ponérselo él, un destello.
func _soltar_escudo() -> void:
	sacudida.emit(0.010, 0.15)
	sonar(&"escudo_lanzar", Vector3.INF, -3.0, false, true)
	if not is_instance_valid(_para) or not Escudo.vale_para(_para):
		_para = self
	escudo_lanzado.emit(_para)
	if _para == self:
		EfectosBaltasar.destello(get_parent(), global_position + Vector3.UP * 1.1)
		_poner_escudo(self)
		return
	var sk: Skeleton3D = montaje.esqueleto
	var desde := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("LeftMiddleProximal"))).origin
	var mapa := get_parent()
	var chispa := EfectosBaltasar.vuelo(mapa, desde)
	var a := _para
	var t := chispa.create_tween()
	t.tween_method(func(k: float) -> void:
		if is_instance_valid(a):
			chispa.global_position = desde.lerp(a.global_position + Vector3.UP * 1.1, k) + Vector3.UP * 0.5 * sin(PI * k),
		0.0, 1.0, maxf(desde.distance_to(a.global_position) / escudo_rapidez, 0.1))
	t.tween_callback(func() -> void:
		var llega := chispa.global_position
		if is_instance_valid(a) and Escudo.vale_para(a):
			llega = a.global_position + Vector3.UP * 1.1
			_poner_escudo(a)
		EfectosBaltasar.llegar(chispa, mapa, llega))


## Le pone el escudo a "a". En red lo pone el servidor, en todos a la vez (los demás solo ven la luz que va hasta él).
func _poner_escudo(a: Node3D) -> void:
	if not Red.activa():
		escudo_puesto.emit(Escudo.poner(a, escudo_aguanta, escudo_dura, self))
	elif multiplayer.is_server():
		del_servidor(&"_poner_escudo_en", [a.get_path()])


func _poner_escudo_en(ruta: NodePath) -> void:
	var a := get_node_or_null(ruta) as Node3D
	if a and Escudo.vale_para(a):
		if a is Personaje:
			protegido = a
		escudo_puesto.emit(Escudo.poner(a, escudo_aguanta, escudo_dura, self))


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


# --- golpes que recibe, derribo y cambios de golpe -----------------------------------------------------------------

func _dejarlo() -> void:
	_pendiente = 0.0
	_poner_accion("")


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
	_espera = 0.0
	_remate_espera = 0.0
	mana = mana_maximo
	bebedor.cortar()
	_dejarlo()
	arbol.set("parameters/estados/transition_request", "suelo")
	Montaje.reiniciar(montaje)


# --- HUD -----------------------------------------------------------------------------------------------------------

func esta_apuntando() -> bool:
	return apuntando


func recarga() -> float:
	return _espera / escudo_recarga


func municion() -> String:
	return "Maná  %d / %d" % [floori(mana), roundi(mana_maximo)] + ("" if _espera <= 0.0 else "   Escudo  %d s" % ceili(_espera)) \
		+ ("" if _remate_espera <= 0.0 else "   Remate  %d s" % ceili(_remate_espera))


func aviso() -> String:
	if apuntando and accion != "lanzar_escudo":
		if _espera > 0.0:
			return "El escudo se está recargando"
		if mana < coste_escudo(senalado):
			return "Te falta maná: el escudo cuesta %d (para ti) o %d (para otro)" % [roundi(mana_propio), roundi(mana_otro)]
		if senalado == null:
			return "Escudo para ti (señala a un aliado para dárselo)"
		return "Escudo para %s" % (ReglasPartida.nombre_de(senalado) if senalado is Personaje else "el aliado")
	return super()


func info() -> String:
	return super() + "\nacción: %s (%.2f s)   escudo: %s" % [accion if accion != "" else "-", _t, municion()]
