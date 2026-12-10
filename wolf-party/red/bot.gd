class_name Bot
extends Node
## Un bot de Wolf Party: un jugador sin equipo que lleva el servidor (Red.poner_bot y PartidaRed). Va como hijo de su
## personaje, solo en el servidor, y lo maneja con un MandoVirtual (Personaje.mando), como si pulsara teclas: lo demás
## (moverse, golpes, camas, la red) es lo mismo que con un jugador. Anda por la malla de NavBots y abre las puertas
## cerradas que tiene delante.
##
## Lo que hace, para poder probar una partida con pocos:
##  - De día pasea por las calles, de puerta en puerta.
##  - Los del pueblo, cuando falta poco para anochecer, van a una cama libre y se tumban; se levantan un rato después de
##    amanecer. Si no llegan andando a tiempo, aparecen al lado.
##  - El lobo, de noche, va a por el del pueblo vivo más cercano (también a su cama) y le da zarpazos.
##  - En una votación dicen algo en el chat y votan a alguien al azar (los lobos, a uno que no sea lobo) o a nadie.
## No usan las habilidades de su rol (ni la bola, ni las pociones, ni el escudo...).

const AVISO_S := 40.0                 ## s antes de anochecer en que se van a la cama
const LLEGADO := 0.6                  ## m a un punto del camino para darlo por hecho
const ATASCO_S := 1.2                 ## s sin avanzar para saltar y volver a buscar el camino
const APARECER_S := 30.0              ## s yendo a la cama tras los que aparece al lado (no llega andando)
const A_LA_CAMA_M := 2.4              ## m (en horizontal) desde el centro de la cama a los que ya se tumba
const ALCANCE_ZARPAZO := 1.9          ## m a la presa para dar zarpazos
const ZARPAZO_CADA := 0.9
const PRESA_CADA := 1.5               ## s entre caminos nuevos hacia la presa (se mueve)
const LEVANTARSE_S := Vector2(2.0, 8.0)   ## s tras amanecer en que se levanta (al azar entre los dos)
const FRASES: Array[String] = ["Yo estaba durmiendo, lo juro.", "Sospecho de %s.", "A mí no me miréis.",
	"%s se ha portado raro hoy.", "No lo tengo claro, voto a nadie.", "Anoche oí algo cerca de la plaza.",
	"Que hable %s, que está muy callado.", "Yo soy del pueblo, de verdad."]

enum Plan { PASEAR, A_LA_CAMA, CAZAR }

static var _reservas := {}            # Cama -> id del bot que va a ella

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
var _presa: Personaje
var _plan_t := 0.0
var _quieto_t := 0.0
var _atascos := 0
var _antes := Vector3.ZERO
var _zarpazo_t := 0.0
var _presa_t := 0.0
var _levantarse_en := -1.0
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
	p.mando = mando
	p.controlable = true
	p.set_process_unhandled_input(false)   # el teclado del anfitrión no es suyo
	process_physics_priority = -10         # antes que el personaje: lo que pulsa cuenta en este paso
	_rumbo = p.modelo.global_rotation.y
	_antes = p.global_position
	if nav:
		nav.hecha.connect(func() -> void: _ruta.clear())   # con la malla, caminos de verdad


func _exit_tree() -> void:
	_soltar_cama()


# en las pruebas (--wp-prueba), lo que va haciendo
func _contar(que: String) -> void:
	if Red.opciones.has("wp-prueba"):
		print("BOT %s (%s) t=%.1f %s" % [_nick(id), rol, Time.get_ticks_msec() / 1000.0, que])


func _physics_process(delta: float) -> void:
	mando.soltar_todo()
	var reglas := partida.reglas
	if p.muerto or reglas.terminada:
		_soltar_cama()
		return
	_pensar_votacion(delta, reglas)
	if reglas.en_votacion():
		_poner_camara()
		return
	var noche := ReglasPartida.noche
	var ciclo := reglas.ciclo
	var se_acaba_el_dia := ciclo != null and not noche and ciclo.segundos_hasta_cambio() < AVISO_S
	if p.cama:
		_en_la_cama(noche or se_acaba_el_dia, delta)
		_poner_camara()
		return
	_levantarse_en = -1.0
	var plan := Plan.PASEAR
	if rol == "lobo":
		plan = Plan.CAZAR if noche else Plan.PASEAR
	elif noche or se_acaba_el_dia:
		plan = Plan.A_LA_CAMA
	if plan != _plan:
		_contar("plan %s" % Plan.keys()[plan])
		_plan = plan
		_plan_t = 0.0
		_ruta.clear()
		_presa = null
		if plan != Plan.A_LA_CAMA:
			_soltar_cama()
	_plan_t += delta
	match _plan:
		Plan.PASEAR: _pasear()
		Plan.A_LA_CAMA: _ir_a_la_cama()
		Plan.CAZAR: _cazar(delta)
	_andar(delta)
	_poner_camara()


# --- planes -----------------------------------------------------------------------------------------------------------

func _pasear() -> void:
	if not _ruta.is_empty():
		return
	var puertas := get_tree().get_nodes_in_group(&"puertas")
	var destino := p.global_position + Vector3(_azar.randf_range(-15, 15), 0, _azar.randf_range(-15, 15))
	if not puertas.is_empty() and _azar.randf() < 0.6:     # delante de una puerta: en una calle
		destino = _delante_de(puertas[_azar.randi() % puertas.size()] as Puerta, 2.5)
	_ir_a(destino)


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


func _cazar(delta: float) -> void:
	_zarpazo_t = maxf(_zarpazo_t - delta, 0.0)
	_presa_t -= delta
	if _presa == null or not is_instance_valid(_presa) or _presa.muerto:
		_presa = _buscar_presa()
		_presa_t = 0.0
		if _presa == null:
			_pasear()
			return
		_contar("va a por %s" % _nick(ReglasPartida.peer_de(_presa)))
	mando.pulsar(&"correr")
	var hacia := _presa.global_position - p.global_position
	hacia.y = 0.0
	if hacia.length() < ALCANCE_ZARPAZO:
		_ruta = PackedVector3Array([_presa.global_position])
		_destino = _presa.global_position
		_rumbo = atan2(-hacia.x, -hacia.z)
		if _zarpazo_t <= 0.0 and not p.esta_derribado() and not p.esta_aturdido():
			_zarpazo_t = ZARPAZO_CADA
			_contar("zarpazo a %s" % _nick(ReglasPartida.peer_de(_presa)))
			p._accion_pulsada(&"accion_principal")
		return
	if _ruta.is_empty() or _presa_t <= 0.0:
		_presa_t = PRESA_CADA
		_ir_a(_presa.global_position)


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
		return p.global_position.distance_squared_to(a.global_position) < p.global_position.distance_squared_to(b.global_position))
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
	var lado := c.global_basis.x.normalized()
	var mejor := c.global_position
	var lejos := INF
	for s: float in [1.0, -1.0]:
		var punto := c.global_position + lado * s * 1.0
		var en_malla := nav.cerca_de(punto) if nav else punto
		var d := en_malla.distance_to(punto)
		if d < lejos:
			lejos = d
			mejor = en_malla
	return mejor


func _soltar_cama() -> void:
	if _cama and _reservas.get(_cama) == id:
		_reservas.erase(_cama)
	_cama = null


func _buscar_presa() -> Personaje:
	var mejor: Personaje = null
	var lejos := INF
	for o in partida.personajes():
		if o == p or o.muerto or ReglasPartida.rol_de(o) == "lobo":
			continue
		var d := p.global_position.distance_squared_to(o.global_position)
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


# --- votación ---------------------------------------------------------------------------------------------------------

func _pensar_votacion(delta: float, reglas: ReglasPartida) -> void:
	var v := reglas.votacion
	if not v.abierta:
		_votacion_vista = false
		return
	if not _votacion_vista:
		_votacion_vista = true
		_votar_en = _azar.randf_range(4.0, 14.0)
		_hablar_en = _azar.randf_range(1.0, 6.0) if _azar.randf() < 0.6 else -1.0
	if _hablar_en > 0.0:
		_hablar_en -= delta
		if _hablar_en <= 0.0:
			var frase: String = FRASES[_azar.randi() % FRASES.size()]
			if frase.contains("%s"):
				var otro := _alguien_vivo(false)
				frase = frase % (_nick(ReglasPartida.peer_de(otro)) if otro else "alguien")
			v._oir(id, frase)
	if _votar_en > 0.0:
		_votar_en -= delta
		if _votar_en <= 0.0:
			var elegido := _alguien_vivo(rol == "lobo")
			v._anotar(id, Votacion.NADIE if elegido == null or _azar.randf() < 0.3 else ReglasPartida.peer_de(elegido))


# uno vivo que no sea él, al azar ("sin_lobos": que no sea lobo)
func _alguien_vivo(sin_lobos: bool) -> Personaje:
	var vivos := partida.personajes().filter(func(o: Personaje) -> bool:
		return o != p and not o.muerto and not (sin_lobos and ReglasPartida.rol_de(o) == "lobo"))
	return vivos[_azar.randi() % vivos.size()] if not vivos.is_empty() else null
