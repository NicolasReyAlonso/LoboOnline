class_name Bot
extends Node
## Un bot de Wolf Party: un jugador sin equipo que lleva el servidor (Red.poner_bot y PartidaRed). Va como hijo de su
## personaje, solo en el servidor, y lo maneja con un MandoVirtual (Personaje.mando), como si pulsara teclas: lo demás
## (moverse, golpes, camas, la red) es lo mismo que con un jugador. Anda por la malla de NavBots y abre las puertas
## cerradas que tiene delante.
##
## Solo sabe lo que sabría un jugador con su rol (_cree_lobo): los lobos ven al albino como a uno de ellos (no lo
## atacan ni lo votan), el albino conoce a los lobos, y los del pueblo solo saben que alguien es lobo si le han visto
## delatarse (ReglasPartida.sabe); entonces lo cuentan en el chat.
##
## Lo que hace:
##  - Si le pegan, se defiende (_enemigo): los que pelean cuerpo a cuerpo (CUERPO_A_CUERPO) devuelven los golpes; los
##    demás, o con poca vida, huyen. Los del pueblo que pelean van además a por los lobos que conocen que estén cerca,
##    y los que no, huyen de ellos.
##  - De día pasea, de puerta en puerta o hacia otro del pueblo.
##  - Los del pueblo, cuando falta poco para anochecer, van a una cama libre y se tumban; se levantan un rato después de
##    amanecer. Si no llegan andando a tiempo, aparecen al lado.
##  - El lobo, al caer la tarde, se acerca a la presa que ha elegido (ACECHAR) y de noche va a por ella, también a su
##    cama; los lobos se reparten las presas. De día, de vez en cuando, ataca a alguien que esté solo si no hay nadie más
##    que lo vea (emboscada).
##  - El lobo albino, de noche, caza lobos.
##  - En una votación dicen algo en el chat y votan: los del pueblo, a un lobo que conozcan o a quien les ha pegado (si
##    no, a nadie o al azar); los lobos, todos al mismo: al del pueblo que más sabe de ellos.
## No usan las habilidades especiales de su rol (ni las cartas, ni las pociones, ni el escudo, ni el arco...).

const AVISO_S := 40.0                 ## s antes de anochecer en que los del pueblo se van a la cama
const ACECHAR_S := 25.0               ## s antes de anochecer en que el lobo se acerca a su presa
const ACECHO_M := 8.0                 ## m a los que la sigue
const LLEGADO := 0.6                  ## m a un punto del camino para darlo por hecho
const ATASCO_S := 1.2                 ## s sin avanzar para saltar y volver a buscar el camino
const APARECER_S := 30.0              ## s yendo a la cama tras los que aparece al lado (no llega andando)
const A_LA_CAMA_M := 2.4              ## m (en horizontal) desde el centro de la cama a los que ya se tumba
const OBJETIVO_CADA := 1.0            ## s entre caminos nuevos hacia a quien persigue (se mueve)
const LEVANTARSE_S := Vector2(2.0, 8.0)   ## s tras amanecer en que se levanta (al azar entre los dos)
## Los que pelean cuerpo a cuerpo con accion_principal: [m en horizontal a los que pega, s entre golpes]. El cazador,
## con el hacha.
const CUERPO_A_CUERPO := {"lobo": [2.3, 0.9], "lobo_albino": [2.3, 0.9], "papanoel": [1.6, 0.45],
	"baltasar": [1.9, 0.35], "cazador": [1.8, 1.2]}
const ENFADO_S := 12.0                ## s que pelea con (o huye de) quien le ha pegado, desde el último golpe
const LEJOS_PELEA := 25.0             ## m: más lejos, deja de perseguirle
const HUIR_M := 20.0                  ## huye hasta estar a esto
const POCA_VIDA := 0.3                ## de la vida máxima: con menos, huye aunque sepa pelear (los lobos no)
const A_POR_LOBO_M := 14.0            ## m a los que uno del pueblo que pelea va a por un lobo que conoce (de día)
const MIEDO_M := 9.0                  ## m a los que uno que no pelea huye de un lobo que conoce
const EMBOSCADA_CADA := Vector2(10.0, 20.0)   ## s entre una mirada y otra a ver si hay alguien solo (lobo, de día)
const EMBOSCADA_M := 35.0             ## m a los que busca presa
const SOLO_M := 18.0                  ## nadie más del pueblo a menos de esto de la presa
const MIRAR_TESTIGOS_CADA := 0.5
const APRENDER_CADA := 0.5
const FRASES: Array[String] = ["Yo estaba durmiendo, lo juro.", "Sospecho de %s.", "A mí no me miréis.",
	"%s se ha portado raro hoy.", "No lo tengo claro, voto a nadie.", "Anoche oí algo cerca del árbol.",
	"Que hable %s, que está muy callado.", "Yo soy del pueblo, de verdad."]
const FRASES_LOBO_VISTO: Array[String] = ["¡%s es un lobo! Lo he visto.", "¡Cuidado con %s, es un lobo!",
	"He visto a %s transformarse. ¡Es lobo!"]
const FRASES_ACUSAR: Array[String] = ["¡Es %s! Lo vi con mis propios ojos.", "Votad a %s, es un lobo.",
	"%s es lobo, no tengo ninguna duda."]

enum Plan { PASEAR, A_LA_CAMA, CAZAR, ACECHAR, PELEAR, HUIR }

const OTRO_PISO := 4.0                 ## m andando por cada metro de altura hasta otro piso

static var _reservas := {}            # Cama -> id del bot que va a ella
static var _presas := {}              # id del bot lobo -> Personaje al que va (para repartírselas)

var partida: PartidaRed
var nav: NavBots
var p: Personaje
var id := 0
var rol := ""
var mando := MandoVirtual.new()

var _azar := RandomNumberGenerator.new()
var _plan := Plan.PASEAR
var _ruta := PackedVector3Array()     # lo que queda del camino
var _destino := Vector3.ZERO          # a donde va (para buscar otro camino si se atasca)
var _cama: Cama
var _presa: Personaje                 # a por quien va (CAZAR, ACECHAR)
var _enemigo: Personaje               # con quien pelea o de quien huye
var _enemigo_t := 0.0                 # s que le quedan de enfado
var _emboscando := false
var _emboscada_t := 0.0
var _testigos_t := 0.0
var _plan_t := 0.0
var _quieto_t := 0.0
var _atascos := 0
var _antes := Vector3.ZERO
var _golpe_t := 0.0
var _objetivo_t := 0.0
var _levantarse_en := -1.0
var _aprender_t := 0.0
var _conocidos := {}                  # peer -> true: los lobos que sabe que lo son (y ya ha contado)
var _sospechas := {}                  # peer -> veces que le ha pegado
var _votacion_vista := false
var _votar_en := -1.0
var _hablar_en := -1.0
var _rumbo := 0.0


func _ready() -> void:
	name = "Bot"
	p = get_parent() as Personaje
	id = ReglasPartida.peer_de(p)
	rol = ReglasPartida.rol(id)
	_azar.seed = hash(id) ^ Time.get_ticks_usec()
	_emboscada_t = _azar.randf_range(EMBOSCADA_CADA.x, EMBOSCADA_CADA.y)
	p.mando = mando
	p.controlable = true
	p.set_process_unhandled_input(false)   # el teclado del anfitrión no es suyo
	process_physics_priority = -10         # antes que el personaje: lo que pulsa cuenta en este paso
	_rumbo = p.modelo.global_rotation.y
	_antes = p.global_position
	p.golpeado.connect(_al_recibir_golpe)
	p.revivido.connect(_al_volver)
	for c: Variant in _reservas.keys():    # de otra partida
		if not is_instance_valid(c):
			_reservas.erase(c)
	_presas.erase(id)
	if nav:
		nav.hecha.connect(func() -> void: _ruta.clear())   # con la malla, caminos de verdad


func _exit_tree() -> void:
	_soltar_cama()
	_presas.erase(id)


# en las pruebas (--wp-prueba), lo que va haciendo
func _contar(que: String) -> void:
	if Red.opciones.has("wp-prueba"):
		print("BOT %s (%s) t=%.1f %s" % [_nick(id), rol, Time.get_ticks_msec() / 1000.0, que])


func _physics_process(delta: float) -> void:
	mando.soltar_todo()
	var reglas := partida.reglas
	if p.muerto or reglas.terminada:
		_soltar_cama()
		_presas.erase(id)
		return
	_pensar_votacion(delta, reglas)
	if reglas.en_votacion():
		_poner_camara()
		return
	_golpe_t = maxf(_golpe_t - delta, 0.0)
	_enemigo_t = maxf(_enemigo_t - delta, 0.0)
	_aprender(delta)
	var noche := ReglasPartida.noche
	var ciclo := reglas.ciclo
	var falta := ciclo.segundos_hasta_cambio() if ciclo != null and not noche else INF
	if p.cama:
		_en_la_cama(noche or falta < AVISO_S, delta)
		_poner_camara()
		return
	_levantarse_en = -1.0
	var plan := _elegir_plan(noche, falta, delta)
	if plan != _plan:
		_contar("plan %s%s" % [Plan.keys()[plan], " contra %s" % _nick(ReglasPartida.peer_de(_enemigo))
			if plan in [Plan.PELEAR, Plan.HUIR] and _enemigo else ""])
		_plan = plan
		_plan_t = 0.0
		_ruta.clear()
		_objetivo_t = 0.0
		if plan != Plan.A_LA_CAMA:
			_soltar_cama()
		if not plan in [Plan.CAZAR, Plan.ACECHAR]:
			_soltar_presa()
	_plan_t += delta
	match _plan:
		Plan.PASEAR: _pasear()
		Plan.A_LA_CAMA: _ir_a_la_cama()
		Plan.CAZAR: _cazar()
		Plan.ACECHAR: _acechar()
		Plan.PELEAR: _atacar(_enemigo)
		Plan.HUIR: _huir()
	_andar(delta)
	_poner_camara()


func _elegir_plan(noche: bool, falta: float, delta: float) -> Plan:
	# primero, quien le ha pegado (o un lobo que conoce cerca)
	if not _enemigo_valido():
		_enemigo = null
		if not rol in ReglasPartida.PARECEN_LOBOS and not noche:
			var lobo := _lobo_conocido_cerca(A_POR_LOBO_M if _pelea() else MIEDO_M)
			if lobo:
				_enemigo = lobo
				_enemigo_t = ENFADO_S
				_contar("ve al lobo %s" % _nick(ReglasPartida.peer_de(lobo)))
	if _enemigo:
		var huye := not _pelea() or (rol != "lobo" and p.vida < p.vida_maxima * POCA_VIDA)
		return Plan.HUIR if huye else Plan.PELEAR
	match rol:
		"lobo":
			if noche:
				_emboscando = false
				return Plan.CAZAR
			if falta < ACECHAR_S:
				_emboscando = false
				return Plan.ACECHAR
			if _pensar_emboscada(delta):
				return Plan.CAZAR
			return Plan.PASEAR
		"lobo_albino":                       # no le hace falta cama: de noche, a por los lobos
			return Plan.CAZAR if noche else Plan.PASEAR
	return Plan.A_LA_CAMA if noche or falta < AVISO_S else Plan.PASEAR


# --- quién es quién (lo que sabría un jugador con su rol) ---------------------------------------------------------

## ¿Cree que "o" es un lobo? Los lobos, de los suyos (el albino, también); el albino, de los lobos de verdad; los del
## pueblo, de los lobos que se han delatado ante él.
func _cree_lobo(o: Personaje) -> bool:
	var r := ReglasPartida.rol_de(o)
	if rol == "lobo":
		return r in ReglasPartida.PARECEN_LOBOS
	if r != "lobo":
		return false
	return rol == "lobo_albino" or partida.reglas.sabe(id, ReglasPartida.peer_de(o))


# los del pueblo, cuando descubren a un lobo, lo dicen en el chat
func _aprender(delta: float) -> void:
	_aprender_t -= delta
	if _aprender_t > 0.0 or rol in ReglasPartida.PARECEN_LOBOS:
		return
	_aprender_t = APRENDER_CADA
	for o in partida.personajes():
		var peer := ReglasPartida.peer_de(o)
		if o == p or o.muerto or _conocidos.has(peer) or not _cree_lobo(o):
			continue
		_conocidos[peer] = true
		_contar("descubre que %s es lobo" % _nick(peer))
		_decir(ChatPartida.GENERAL, FRASES_LOBO_VISTO[_azar.randi() % FRASES_LOBO_VISTO.size()] % _nick(peer))


func _lobo_conocido_cerca(metros: float) -> Personaje:
	var mejor: Personaje = null
	var lejos := metros
	for o in partida.personajes():
		if o == p or o.muerto or not _cree_lobo(o):
			continue
		var d := _lejos_de(o.global_position)
		if d < lejos:
			lejos = d
			mejor = o
	return mejor


func _pelea() -> bool:
	return CUERPO_A_CUERPO.has(rol)


func _al_recibir_golpe(autor: Node) -> void:
	var o := autor as Personaje
	if o == null or o == p or o.muerto or p.muerto:
		return
	var peer := ReglasPartida.peer_de(o)
	_sospechas[peer] = _sospechas.get(peer, 0) + 1
	if rol == "lobo" and _cree_lobo(o) and _sospechas[peer] < 2:
		return                               # uno de la manada: habrá sido sin querer (la primera vez)
	if _enemigo != o:
		_contar("le pega %s" % _nick(peer))
	_enemigo = o
	_enemigo_t = ENFADO_S


# ha reaparecido (en otro sitio): a empezar de nuevo, pero sin olvidar a quién conoce
func _al_volver() -> void:
	_ruta.clear()
	_enemigo = null
	_enemigo_t = 0.0
	_emboscando = false
	_plan = Plan.PASEAR
	_plan_t = 0.0
	_quieto_t = 0.0
	_atascos = 0
	_antes = p.global_position


func _enemigo_valido() -> bool:
	return _enemigo != null and is_instance_valid(_enemigo) and not _enemigo.muerto and _enemigo_t > 0.0 \
		and p.global_position.distance_to(_enemigo.global_position) < LEJOS_PELEA


# --- planes -----------------------------------------------------------------------------------------------------------

func _pasear() -> void:
	if not _ruta.is_empty():
		return
	var destino := p.global_position + Vector3(_azar.randf_range(-15, 15), 0, _azar.randf_range(-15, 15))
	var puertas := get_tree().get_nodes_in_group(&"puertas").filter(func(n: Node) -> bool: return _casa_de(n) != null)
	var otro := _alguien_vivo(true)
	var dado := _azar.randf()
	if otro and dado < 0.35:                 # con otro (los del pueblo, mejor acompañados)
		destino = otro.global_position
	elif puertas.is_empty() and dado < 0.8:  # sin casas (la mansión): a una sala cualquiera
		destino = _una_sala(destino)
	elif not puertas.is_empty() and dado < 0.8:   # delante de una puerta: en una calle
		destino = _delante_de(puertas[_azar.randi() % puertas.size()] as Puerta, 2.5)
	_ir_a(destino)


# algún sitio de una sala al azar, de cualquier piso, a la que se llegue andando (si no hay, "si_no")
func _una_sala(si_no: Vector3) -> Vector3:
	var salas := {}                          # sala -> uno de sus sitios para objetos (Reparto)
	for s: Node3D in get_tree().get_nodes_in_group(&"sitios_objeto"):
		if not s.get_parent().get_meta(&"dificil", false) and (not salas.has(s.get_parent()) or _azar.randf() < 0.3):
			salas[s.get_parent()] = s
	if salas.is_empty():
		return si_no
	var donde: Vector3 = (salas.values()[_azar.randi() % salas.size()] as Node3D).global_position
	return nav.cerca_de(donde) if nav else donde


# lo que cuesta llegar a "a": en línea recta y, si está en otro piso, bastante más (hay que ir a por la escalera)
func _lejos_de(a: Vector3) -> float:
	var alto := absf(a.y - p.global_position.y)
	return p.global_position.distance_to(a) + (alto * OTRO_PISO if alto > 2.5 else 0.0)


func _ir_a_la_cama() -> void:
	if _cama == null or not is_instance_valid(_cama) or (_cama.ocupada() and _cama.ocupante != p):
		_soltar_cama()
		_cama = _buscar_cama()
		_ruta.clear()
		if _cama == null:
			_pasear()                               # no quedan: a dar vueltas
			return
		_reservas[_cama] = id
		_contar("va a la cama %s/%s" % [_casa_de(_cama).name if _casa_de(_cama) else "?", _cama.name])
		_ir_a(_junto_a(_cama))
	if _plan_t > APARECER_S:                        # no llega andando: aparece al lado
		var lado := _cama.global_basis.x.normalized() * 0.9
		p.global_position = _cama.global_position + lado + Vector3.UP * 0.3
		p.velocity = Vector3.ZERO
		_contar("no llega andando: aparece junto a la cama")
		_ruta.clear()
		_plan_t = 0.0
	var plano := p.global_position - _cama.global_position
	plano.y = 0.0
	var cerca_en_alto := absf(p.global_position.y - _cama.global_position.y) < 1.5
	# ya en el sitio, o al final del camino y a menos de lo que deja usar algo (Interactuable.ALCANCE)
	if cerca_en_alto and (plano.length() < 1.6 or (_ruta.is_empty() and plano.length() < A_LA_CAMA_M + 1.0)):
		if _cama.usable(p):
			_contar("se tumba (%.0f s andando)" % _plan_t)
			Red.usar(p, _cama)
		_ruta.clear()
	elif _ruta.is_empty():
		_ir_a(_junto_a(_cama))


func _cazar() -> void:
	if not _presa_valida():
		_presa = _buscar_presa()
		if _presa == null:
			_emboscando = false
			_soltar_presa()
			_pasear()
			return
		_presas[id] = _presa
		_contar("va a por %s%s" % [_nick(ReglasPartida.peer_de(_presa)), " (emboscada)" if _emboscando else ""])
		if rol == "lobo" and not _emboscando:
			_decir(ChatPartida.LOBOS, "Voy a por %s." % _nick(ReglasPartida.peer_de(_presa)))
	_atacar(_presa)


# al caer la tarde, el lobo se acerca a su presa (sin que se note: andando y a unos metros)
func _acechar() -> void:
	if not _presa_valida():
		_presa = _buscar_presa()
		if _presa == null:
			_pasear()
			return
		_presas[id] = _presa
		_contar("acecha a %s" % _nick(ReglasPartida.peer_de(_presa)))
	_objetivo_t -= get_physics_process_delta_time()
	var d := p.global_position.distance_to(_presa.global_position)
	if d < ACECHO_M * 0.6:
		_ruta.clear()
	elif d > ACECHO_M and (_ruta.is_empty() or _objetivo_t <= 0.0):
		_objetivo_t = OBJETIVO_CADA * 2.0
		_ir_a(_presa.global_position)


# va a por "o" y, al alcance, le pega (CUERPO_A_CUERPO)
func _atacar(o: Personaje) -> void:
	if o == null or not is_instance_valid(o):
		return
	var cfg: Array = CUERPO_A_CUERPO.get(rol, [1.8, 1.0])
	mando.pulsar(&"correr")
	_objetivo_t -= get_physics_process_delta_time()
	var hacia := o.global_position - p.global_position
	var alto := hacia.y
	hacia.y = 0.0
	if hacia.length() < cfg[0] and absf(alto) < 1.8:
		_ruta = PackedVector3Array([o.global_position])   # se le echa encima: así lo encara
		_destino = o.global_position
		_rumbo = atan2(-hacia.x, -hacia.z)
		if _golpe_t <= 0.0 and not p.esta_derribado() and not p.esta_aturdido():
			_golpe_t = cfg[1]
			if rol == "cazador" and p.get(&"arma") != &"hacha":
				p.en_todos(&"_coger", [&"hacha"])
			_contar("golpe a %s" % _nick(ReglasPartida.peer_de(o)))
			p._accion_pulsada(&"accion_principal")
		return
	if _ruta.is_empty() or _objetivo_t <= 0.0:
		_objetivo_t = OBJETIVO_CADA
		_ir_a(o.global_position)
		# si el camino se queda corto (una cama contra la pared), lo último, en línea recta
		if _ruta[_ruta.size() - 1].distance_to(o.global_position) > cfg[0] * 0.7:
			_ruta.append(o.global_position)


func _huir() -> void:
	if _enemigo == null or not is_instance_valid(_enemigo):
		return
	mando.pulsar(&"correr")
	_objetivo_t -= get_physics_process_delta_time()
	var lejos := p.global_position - _enemigo.global_position
	lejos.y = 0.0
	if lejos.length() > HUIR_M:
		_ruta.clear()
		return
	if _ruta.is_empty() or _objetivo_t <= 0.0:
		_objetivo_t = OBJETIVO_CADA
		var hacia := lejos.normalized() if lejos.length() > 0.1 else Vector3.FORWARD
		hacia = hacia.rotated(Vector3.UP, _azar.randf_range(-0.6, 0.6))
		_ir_a(p.global_position + hacia * 12.0)


func _en_la_cama(quedarse: bool, delta: float) -> void:
	if quedarse:
		_levantarse_en = -1.0
		return
	if _levantarse_en < 0.0:
		_levantarse_en = _azar.randf_range(LEVANTARSE_S.x, LEVANTARSE_S.y)
	_levantarse_en -= delta
	if _levantarse_en <= 0.0:
		mando.pulsar(&"saltar")
		_contar("se levanta")
		_ruta.clear()
		_soltar_cama()


# --- emboscadas (lobo, de día) ------------------------------------------------------------------------------------

# ¿sigue (o empieza) una emboscada? Solo a alguien que esté solo y sin que le vea nadie más; si aparece un testigo
# antes de llegar, la deja
func _pensar_emboscada(delta: float) -> bool:
	if _emboscando:
		if not _presa_valida():
			_emboscando = false
		else:
			_testigos_t -= delta
			if _testigos_t <= 0.0:
				_testigos_t = MIRAR_TESTIGOS_CADA
				var lejos := p.global_position.distance_to(_presa.global_position)
				if lejos > 3.5 and (_hay_testigos(_presa) or _hay_alguien_cerca_de(_presa)):
					_contar("deja la emboscada: hay testigos")
					_emboscando = false
					_soltar_presa()
		return _emboscando
	_emboscada_t -= delta
	if _emboscada_t > 0.0:
		return false
	_emboscada_t = _azar.randf_range(EMBOSCADA_CADA.x, EMBOSCADA_CADA.y)
	if _azar.randf() < 0.4:
		return false
	var presa := _presa_sola()
	if presa == null:
		return false
	_presa = presa
	_emboscando = true
	_testigos_t = MIRAR_TESTIGOS_CADA
	return true


func _presa_sola() -> Personaje:
	var mejor: Personaje = null
	var lejos := EMBOSCADA_M
	for o in partida.personajes():
		if o == p or o.muerto or o.cama or _cree_lobo(o):
			continue
		var d := _lejos_de(o.global_position)
		if d < lejos and not _hay_alguien_cerca_de(o) and not _hay_testigos(o):
			lejos = d
			mejor = o
	return mejor


# ¿hay alguien del pueblo (menos "presa") cerca de "presa"?
func _hay_alguien_cerca_de(presa: Personaje) -> bool:
	for o in partida.personajes():
		if o == p or o == presa or o.muerto or _cree_lobo(o):
			continue
		if o.global_position.distance_to(presa.global_position) < SOLO_M:
			return true
	return false


# ¿le está viendo alguien del pueblo despierto (menos "presa")?
func _hay_testigos(presa: Personaje) -> bool:
	for o in partida.personajes():
		if o == p or o == presa or o.muerto or o.cama or _cree_lobo(o):
			continue
		if partida.reglas.ve(o, p):
			return true
	return false


# --- andar ------------------------------------------------------------------------------------------------------------

func _ir_a(destino: Vector3) -> void:
	_destino = destino
	_ruta = nav.camino(p.global_position, destino) if nav else PackedVector3Array([destino])
	_quieto_t = 0.0


# sigue el camino: gira la "cámara" hacia el siguiente punto y empuja el stick hacia delante; abre las puertas cerradas
# que tiene delante; si se atasca, salta y busca otro camino
func _andar(delta: float) -> void:
	if _ruta.is_empty():
		_quieto_t = 0.0
		return
	var hacia := _ruta[0] - p.global_position
	var alto := hacia.y
	hacia.y = 0.0
	if hacia.length() < LLEGADO and absf(alto) < 2.0:
		_ruta.remove_at(0)
		return
	_rumbo = atan2(-hacia.x, -hacia.z)
	mando.eje = Vector2(0.0, -1.0)
	_abrir_puertas(hacia.normalized())
	var movido := p.global_position.distance_to(_antes)
	_antes = p.global_position
	_quieto_t = _quieto_t + delta if movido < 0.8 * delta else maxf(_quieto_t - delta * 0.5, 0.0)
	if _quieto_t > ATASCO_S:
		_quieto_t = 0.0
		_atascos += 1
		mando.pulsar(&"saltar")
		if _plan == Plan.PASEAR and _atascos % 3 == 0:
			_ruta.clear()                            # a otro sitio
		else:
			_ir_a(_destino)


func _abrir_puertas(adelante: Vector3) -> void:
	for n in get_tree().get_nodes_in_group(&"puertas"):
		var pu := n as Puerta
		if pu == null or pu.abierta:
			continue
		var a := _centro(pu) - p.global_position
		if absf(a.y) > 1.5:                      # la de otro piso (la mansión)
			continue
		a.y = 0.0
		if a.length() < 1.9 and a.normalized().dot(adelante) > 0.2 and pu.usable(p):
			_contar("abre una puerta")
			Red.usar(p, pu)
			return


# la cámara del bot (CamaraRemota): detrás de él, mirando hacia donde va; de ella sale "adelante"
func _poner_camara() -> void:
	var c := p.camara as CamaraRemota
	if c == null:
		return
	var giro := Basis(Vector3.UP, _rumbo)
	var desde := p.global_position + giro * Vector3(0.0, 1.8, 3.2)
	var mira := p.global_position + giro * Vector3(0.0, 1.0, -6.0)
	c.poner(_rumbo, Transform3D(Basis.IDENTITY, desde).looking_at(mira, Vector3.UP), 70.0)


# --- camas, presas, puertas -------------------------------------------------------------------------------------------

# la cama libre más cercana a la que se llega por la malla
func _buscar_cama() -> Cama:
	var libres: Array = []
	for c: Cama in get_tree().get_nodes_in_group(&"camas"):
		if not c.ocupada() and not (_reservas.has(c) and _reservas[c] != id):
			libres.append(c)
	libres.sort_custom(func(a: Cama, b: Cama) -> bool:
		return _lejos_de(a.global_position) < _lejos_de(b.global_position))
	for c: Cama in libres.slice(0, 6):
		if nav == null or not nav.lista:
			return c
		var r := nav.camino(p.global_position, _junto_a(c))
		var fin := r[r.size() - 1] - c.global_position
		if Vector2(fin.x, fin.z).length() < A_LA_CAMA_M and absf(fin.y) < 1.5:
			return c
	return libres[0] if not libres.is_empty() else null


# a un lado de la cama, en el suelo de la malla (el lado al que se llega)
func _junto_a(c: Cama) -> Vector3:
	return al_lado_de_la_cama(c, nav, p.global_position)


## Dónde ponerse para tumbarse en "c", viniendo de "desde": a un lado o, si están contra la pared o contra otra cama, a los
## pies. Tiene que ser en el suelo (la malla también pasa por encima de las camas) y donde se llegue andando.
static func al_lado_de_la_cama(c: Cama, malla: NavBots, desde: Vector3) -> Vector3:
	var x := c.global_basis.x.normalized()
	var z := c.global_basis.z.normalized()
	var mejor := c.global_position + x
	var lejos := INF
	for lado: Vector3 in [x, -x, z * 1.8, -z * 1.8]:
		var punto := c.global_position + lado
		var en_malla := malla.cerca_de(punto) if malla else punto
		if malla and malla.lista:
			var ruta := malla.camino(desde, en_malla)
			if absf(en_malla.y - c.global_position.y) > 0.5 or ruta[ruta.size() - 1].distance_to(en_malla) > 0.5:
				continue
		var d := en_malla.distance_to(punto) + (0.5 if lado.length() > 1.5 else 0.0)
		if d < lejos:
			lejos = d
			mejor = en_malla
	return mejor


func _soltar_cama() -> void:
	if _cama and _reservas.get(_cama) == id:
		_reservas.erase(_cama)
	_cama = null


func _presa_valida() -> bool:
	return _presa != null and is_instance_valid(_presa) and not _presa.muerto


func _soltar_presa() -> void:
	_presa = null
	_presas.erase(id)


# la más cercana de las que le tocan (el lobo: los que no cree lobos; el albino: los lobos), mejor una a la que no
# vaya ya otro bot
func _buscar_presa() -> Personaje:
	var cogidas := []
	for otro: int in _presas:
		var n: Variant = _presas[otro]
		if otro != id and is_instance_valid(n):
			cogidas.append(n)
	var mejor: Personaje = null
	var lejos := INF
	for o in partida.personajes():
		if o == p or o.muerto:
			continue
		var es_presa := _cree_lobo(o) if rol == "lobo_albino" else not _cree_lobo(o)
		if not es_presa:
			continue
		var d := _lejos_de(o.global_position)
		if o in cogidas:
			d += 40.0                         # si no hay otra, también
		if d < lejos:
			lejos = d
			mejor = o
	return mejor


# el centro de la hoja de una puerta (el nodo está en la bisagra y la hoja va hacia +X; fuera es +Z)
static func _centro(pu: Puerta) -> Vector3:
	return pu.global_position + pu.global_basis.x.normalized() * Puerta.HOJA.x * 0.5


static func _delante_de(pu: Puerta, metros: float) -> Vector3:
	var fuera := pu.global_basis.z
	fuera.y = 0.0
	return _centro(pu) + fuera.normalized() * metros


static func _casa_de(n: Node) -> Node3D:
	while n and n.get_parent():
		if n.get_parent().name == &"Casas":
			return n as Node3D
		n = n.get_parent()
	return null


func _nick(peer: int) -> String:
	return Red.reparto.get(peer, {}).get("nick", str(peer))


func _decir(canal: int, texto: String) -> void:
	partida.reglas.chat._oir(id, canal, texto)


# --- votación ---------------------------------------------------------------------------------------------------------

func _pensar_votacion(delta: float, reglas: ReglasPartida) -> void:
	var v := reglas.votacion
	if not v.abierta:
		_votacion_vista = false
		return
	if not _votacion_vista:
		_votacion_vista = true
		_votar_en = _azar.randf_range(4.0, 14.0)
		_hablar_en = _azar.randf_range(1.0, 6.0) if _azar.randf() < 0.7 else -1.0
	var elegido := _a_quien_votar()
	if _hablar_en > 0.0:
		_hablar_en -= delta
		if _hablar_en <= 0.0:
			v._oir(id, _que_decir(elegido))
	if _votar_en > 0.0:
		_votar_en -= delta
		if _votar_en <= 0.0:
			var a := Votacion.NADIE if elegido == null else ReglasPartida.peer_de(elegido)
			_contar("vota a %s" % ("nadie" if elegido == null else _nick(a)))
			v._anotar(id, a)


## A quién vota (null: a nadie). Los del pueblo (el albino también), a un lobo que conozcan; si no, a quien más les ha
## pegado; si no, a nadie o al azar. Los lobos, todos al mismo: al del pueblo que sabe de más lobos (si no, al de id
## más bajo), para sumar sus votos.
func _a_quien_votar() -> Personaje:
	var vivos := partida.personajes().filter(func(o: Personaje) -> bool: return o != p and not o.muerto)
	if vivos.is_empty():
		return null
	if rol == "lobo":
		var mejor: Personaje = null
		var sabe := -1
		for o: Personaje in vivos:
			if _cree_lobo(o):
				continue
			var cuantos := 0
			for l: Personaje in vivos + [p]:
				if _cree_lobo(l) and partida.reglas.sabe(ReglasPartida.peer_de(o), ReglasPartida.peer_de(l)):
					cuantos += 1
			if mejor == null or cuantos > sabe \
					or (cuantos == sabe and ReglasPartida.peer_de(o) < ReglasPartida.peer_de(mejor)):
				sabe = cuantos
				mejor = o
		return mejor
	for o: Personaje in vivos:
		if _cree_lobo(o):
			return o
	var sospechoso: Personaje = null
	var veces := 0
	for o: Personaje in vivos:
		if _sospechas.get(ReglasPartida.peer_de(o), 0) > veces:
			veces = _sospechas[ReglasPartida.peer_de(o)]
			sospechoso = o
	if sospechoso:
		return sospechoso
	if _azar.randf() < 0.5:
		return null
	# siempre el mismo en una votación (no cambia de opinión entre lo que dice y lo que vota)
	return vivos[absi(hash([id, partida.reglas.votacion.get_instance_id()])) % vivos.size()]


func _que_decir(elegido: Personaje) -> String:
	if elegido:
		var nombre := _nick(ReglasPartida.peer_de(elegido))
		if rol == "lobo":
			return "Yo voto a %s, se ha portado raro." % nombre
		if _cree_lobo(elegido):
			return FRASES_ACUSAR[_azar.randi() % FRASES_ACUSAR.size()] % nombre
	var frase: String = FRASES[_azar.randi() % FRASES.size()]
	if frase.contains("%s"):
		var otro := elegido if elegido else _alguien_vivo(false)
		frase = frase % (_nick(ReglasPartida.peer_de(otro)) if otro else "alguien")
	return frase


# uno vivo que no sea él, al azar ("del_pueblo": que no crea que es lobo)
func _alguien_vivo(del_pueblo: bool) -> Personaje:
	var vivos := partida.personajes().filter(func(o: Personaje) -> bool:
		return o != p and not o.muerto and not (del_pueblo and _cree_lobo(o)))
	return vivos[_azar.randi() % vivos.size()] if not vivos.is_empty() else null
