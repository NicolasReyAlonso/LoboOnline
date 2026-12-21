class_name ReglasPartida
extends Node
## Las reglas de la partida en red; las pone PartidaRed y las cumplen todos los equipos.
##
##  - Daño: contra los personajes se hace DANIO del normal, para que un lobo mate de cuatro zarpazos (45 × 0,6 = 27: tres
##    dejan a 19). Se pegan todos con todos. A 0 de vida se muere (Personaje._morir): el cuerpo se queda en el suelo y
##    su jugador pasa a mirar a los que siguen vivos (clic izq. / der.: el siguiente / el anterior). Al morir solo se dice
##    quién ha sido, no lo que era.
##  - Reaparecer: nadie queda fuera. El que muere vuelve con toda la vida en una de las cuatro entradas del pueblo, al azar
##    (PartidaRed.entrada). La primera vez espera ESPERA_S s, y cada una de las siguientes el doble que la anterior, hasta
##    ESPERA_TOPE (espera()).
##    Con la votación abierta, la cuenta se para. El que lleva la estrella del mirador se levanta a los ESTRELLA_S s donde ha
##    caído y la gasta: esa muerte ni alarga la espera de la siguiente ni la cuenta nadie.
##  - Disfraz: cada equipo ve a los demás como elfos (Disfraz, con los colores de su jugador: paleta()), menos:
##      · a sí mismo;
##      · los lobos se ven entre ellos; al lobo albino (que es del pueblo) lo ven como un lobo normal, y él a ellos como
##        lobos;
##      · al que se ha delatado, los que le han visto. Morir no cambia nada: el cuerpo sigue disfrazado, el que vuelve
##        también, y el que espera ve a los demás como los veía vivo.
##    Los elfos de verdad llevan también los colores de su jugador: no se distinguen de los disfrazados.
##  - Delatarse: lo decide el servidor. Si alguien usa una habilidad de su rol (Personaje.habilidades_red,
##    usando_habilidad, Interactuable.es_habilidad) y otro jugador vivo, fuera de la cama y que lo ve disfrazado lo tiene
##    en pantalla (dentro del campo de visión de su cámara, a menos de VISTA_MAX y sin paredes en medio de su cabeza, su
##    pecho o sus pies), queda delatado ante ese jugador: él (solo él) lo ve desde entonces como es, y al delatado se le
##    avisa de quién le ha visto. Los demás siguen viéndolo disfrazado hasta que también le vean.
##  - Día y noche (CicloDia, que en red lleva el servidor): el día dura Red.ajustes.dia_s y la noche, noche_s. Al
##    anochecer muere quien no esté tumbado en una cama, menos los lobos (el albino también), la vidente o Papá Noel si
##    llevan una vela (se les gasta) y el último al que Baltasar, si sigue vivo, le ha puesto el escudo. De noche no se
##    sale de la cama a propósito (solo un golpe saca de ella), y el que duerme no ve nada. Si de noche un lobo mata a
##    alguien (menos el albino a un lobo), a los SALTO_S s se hace de día.
##  - Votación: un elfo que da con la azada a la campana de la torre del reloj la abre (Votacion), de día y una vez al día.
##  - La estrella del mirador (una vida de más) y los adornos del árbol (salvar la Navidad): Objetivos.
##  - Ganar (_mirar_victoria; lo mira el servidor con cada muerte y cada uno que se va):
##      · los lobos, cuando han matado a gente del pueblo VECES veces lo que era el pueblo al empezar (6 del pueblo: 12
##        muertes). Solo cuentan las que hace un lobo: ni la noche, ni la votación, ni las caídas, ni las de otro del pueblo;
##      · el pueblo, con Objetivos.meta adornos en el árbol, o cuando ha cazado lobos VECES veces los que había al empezar
##        (2 lobos: 4). Cuentan los que mata alguien del pueblo (el albino es del pueblo) y los que echa la votación;
##      · los enamorados (y Cupido), si son de bandos distintos y en algún momento solo quedan ellos en pie;
##      · y si se van de la partida todos los de un bando, el otro.
##    Las dos cuentas salen en el reloj, pero solo se ponen al día al amanecer: si cambiaran con cada muerte, se sabría lo
##    que era el muerto.
##    Sale quién ha ganado y por qué, lo que era cada uno y cuántas veces ha muerto, y a los FIN_S s todos
##    vuelven a la sala.

enum Forma { PROPIA, ELFO, LOBO }       ## como es · disfrazado de elfo · como un lobo normal (el albino, para los lobos)

const DANIO := 0.6
const VISTA_MAX := 35.0                 ## m: más lejos no se le reconoce
const ASPECTO := 16.0 / 9.0             ## de la pantalla de los demás (el campo de visión de la cámara es el vertical)
const MIRAR_CADA := 0.1                 ## s entre miradas mientras usa una habilidad
const VENTANA := 0.6                    ## s que se le puede ver hacer lo que acaba de empezar (un zarpazo, un tiro...)
const PARECEN_LOBOS: Array[String] = ["lobo", "lobo_albino"]
const REGENERA_LOBO := 1.0              ## vida por segundo que recuperan los lobos (el albino también)...
const REGENERA_TRAS := 5.0              ## ...cuando llevan estos segundos sin perder vida
const AVISO_S := 7.0                    ## s que se ve cada aviso
const AVISO_NOCHE := 30.0               ## s antes de anochecer en que se avisa
const CUENTA_NOCHE := 5                 ## los últimos s antes de anochecer suenan uno a uno
const SALTO_S := 3.0                    ## s desde que un lobo mata de noche hasta que amanece
const FIN_S := 10.0                     ## s que se ve quién ha ganado antes de volver a la sala
const ESPERA_S := 30.0                  ## s hasta reaparecer la primera vez que se muere...
const ESPERA_POR := 2.0                 ## ...y por cuánto se multiplica cada vez más (30 s, 1 min, 2 min)...
const ESPERA_TOPE := 120.0              ## ...hasta este tope
const ESTRELLA_S := 2.0                 ## s en el suelo del que lleva la estrella antes de levantarse
const VECES := 2                        ## para ganar matando: tantas muertes como veces la gente del otro bando
const ALTO_ELFO := 1.45                 ## m: el nombre de un disfrazado va a la altura de un elfo, no a la suya
## Pelo de cada jugador (por turno), para distinguir a los elfos además de por la ropa.
const PELOS: Array[Color] = [Color(0.28, 0.42, 0.26), Color(0.50, 0.26, 0.14), Color(0.13, 0.10, 0.08),
	Color(0.74, 0.60, 0.32), Color(0.36, 0.23, 0.14), Color(0.62, 0.62, 0.60)]

## Lo que se multiplica el daño a los personajes (1 fuera de una partida).
static var danio := 1.0
## ¿A 0 de vida se muere? (fuera de una partida se cae y se levanta)
static var a_muerte := false
## ¿Es de noche en la partida? De la cama no se sale (Personaje._en_la_cama).
static var noche := false

var partida: PartidaRed
var ciclo: CicloDia                     ## el reloj del mapa (null si el mapa no tiene)
var votacion := Votacion.new()
var chat := ChatPartida.new()           ## el chat general y el de la manada
var minimapa := Minimapa.new()          ## dónde está cada uno (y, para los lobos, quién es lobo)
var objetivos := Objetivos.new()        ## la estrella del mirador y los adornos del árbol
var terminada := false                  ## ya ha ganado alguien
var _delatados := {}                    # peers que se han delatado ante mí (los veo como son) -> true
var _saben := {}                        # (servidor) peer -> {peer de cada testigo que le ha visto: true}
var _vistos := {}                       # (si soy la vidente) peers a los que he dado con la carta de revelación: los veo como son
var _ventana := {}                      # (servidor) Personaje -> s que aún cuenta lo último que ha empezado
var _mirar_t := 0.0
var _sin_dano := {}                     # (servidor) lobo -> [vida que tenía, s que lleva sin perderla]
var _muertes := {}                      # (servidor) peer -> veces que ha muerto (sin las que ha gastado la estrella)
var _vuelven := {}                      # peer de cada muerto -> s que le faltan para volver
var _con_estrella := {}                 # peer de los muertos a los que levanta la estrella -> true
var _echado: Personaje                  # (servidor) al que se está echando por votación (echar)
var _cuenta := {"lobos": 0, "meta_lobos": 0, "pueblo": 0, "meta_pueblo": 0}   # (servidor) muertes que lleva cada bando y las que necesita
var _marcador := {}                     # lo mismo, como se enseña (desde el último amanecer)
var _siguiendo: Personaje               # a quién se mira estando muerto
var _avisos: Array = []                 # [texto, s que lleva]
var _texto_avisos := Label.new()
var _pie := Label.new()
var _reloj := Label.new()
var _sueno := ColorRect.new()           # a oscuras mientras se duerme de noche
var _sueno_texto := Label.new()
var _avisado_noche := false
var _saltando := false
var _tic := -1                          # el último segundo de la cuenta atrás de la noche que ha sonado


func _init() -> void:
	name = "Reglas"


func _enter_tree() -> void:
	danio = DANIO
	a_muerte = true


func _exit_tree() -> void:
	danio = 1.0
	a_muerte = false
	noche = false


func _ready() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 2
	add_child(capa)
	for l: Label in [_texto_avisos, _pie]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override(&"font_size", 22)
		l.add_theme_constant_override(&"outline_size", 8)
		l.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP if l == _texto_avisos else Control.PRESET_CENTER_BOTTOM)
		l.grow_horizontal = Control.GROW_DIRECTION_BOTH
		l.grow_vertical = Control.GROW_DIRECTION_END if l == _texto_avisos else Control.GROW_DIRECTION_BEGIN
		l.position.y += 160.0 if l == _texto_avisos else -150.0
		capa.add_child(l)
	minimapa.reglas = self
	capa.add_child(minimapa)
	_preparar_reloj(capa)
	votacion.reglas = self
	add_child(votacion)
	chat.reglas = self
	add_child(chat)
	objetivos.reglas = self
	add_child(objetivos)
	if multiplayer.is_server():
		for c in get_tree().get_nodes_in_group(&"campanas_torre"):
			c.golpeada.connect(_al_tocar_campana)
		Red.jugador_fuera.connect(func(_id: int) -> void: _mirar_victoria.call_deferred())
	var mio := rol(Red.mi_id())
	if mio != "":
		_avisar("Eres %s. %s" % [Red.ficha(mio).nombre, "Los demás te ven como un elfo, si no te delatas." if mio != "elfo"
			else "Si alguien usa algo de su rol y lo ves, se delata."], &"partida_empieza")


# --- quién es quién ------------------------------------------------------------------------------------------------

## El rol (la carpeta de su personaje: "lobo", "bruja"...) del jugador "peer".
static func rol(peer: int) -> String:
	return Red.reparto.get(peer, {}).get("personaje", "")


static func rol_de(p: Personaje) -> String:
	return rol(peer_de(p))


## El bando de un rol, para ganar (Fase 3): los lobos, o el pueblo. El lobo albino es del pueblo aunque parezca un lobo.
static func bando(de_rol: String) -> StringName:
	return &"lobos" if de_rol == "lobo" else &"pueblo"


## ¿Se ve aquí el vínculo de dos enamorados (hilo y corazones)? Fuera de una partida, siempre; en una, solo lo ven los
## dos enamorados y Cupido, que lo ha puesto.
static func ve_vinculo(v: Vinculo) -> bool:
	if not Red.en_partida:
		return true
	for n in [v.a, v.b, v.autor]:
		if n is Personaje and peer_de(n) == Red.mi_id():
			return true
	return false


static func peer_de(p: Personaje) -> int:
	return int(String(p.name))


## Cómo se nombra a "p" en lo que se enseña a los demás: en partida su nick (su personaje no se sabe), fuera el personaje.
static func nombre_de(p: Personaje) -> String:
	if Red.en_partida:
		return Red.reparto.get(peer_de(p), {}).get("nick", "?")
	return p.ficha.nombre if p.ficha else String(p.name)


## Cómo ve alguien con el rol "mira" a uno con el rol "rol" (sin contar delatados ni a uno mismo).
static func forma(mira: String, de_rol: String) -> Forma:
	if de_rol == "elfo":
		return Forma.PROPIA                # ya va de lo que es
	if mira in PARECEN_LOBOS and de_rol == "lobo":
		return Forma.PROPIA
	if mira == "lobo" and de_rol == "lobo_albino":
		return Forma.LOBO
	return Forma.ELFO


## Los colores de elfo del jugador "peer": la ropa del color de su nombre (Red.COLORES) y el pelo por turno.
static func paleta(peer: int) -> PaletaElfo:
	var ids := Red.reparto.keys()
	ids.sort()
	var i := maxi(ids.find(peer), 0)
	var color: Color = Red.reparto.get(peer, {}).get("color", Red.COLORES[i % Red.COLORES.size()])
	var p := PaletaElfo.new()
	var ropa := Color.from_hsv(color.h, minf(color.s * 0.8, 0.7), 0.46)
	p.gorro = ropa
	p.chaleco = ropa
	p.faldon = ropa
	p.gorro_remiendo = Color.from_hsv(color.h, ropa.s * 0.8, 0.56)
	p.pelo = PELOS[i % PELOS.size()]
	p.cejas = p.pelo.darkened(0.12)
	return p


## (servidor) ¿Ha visto "testigo" a "peer" delatarse (sabe lo que es)?
func sabe(testigo: int, peer: int) -> bool:
	return _saben.get(peer, {}).has(testigo)


func esta_delatado(p: Personaje) -> bool:
	return _delatados.has(peer_de(p))


## ¿Es "p" el personaje del jugador de este equipo? (Los bots los lleva el anfitrión, pero no son suyos.)
static func es_mio(p: Personaje) -> bool:
	return peer_de(p) == Red.mi_id()


## Cómo se ve a "p" en este equipo.
func forma_aqui(p: Personaje) -> Forma:
	if es_mio(p) or esta_delatado(p) or _vistos.has(peer_de(p)):
		return Forma.PROPIA
	return forma(rol(Red.mi_id()), rol_de(p))


## ¿Se ve aquí a "p" como un lobo? (El minimapa se lo marca a los lobos: es lo mismo que ven en el pueblo.)
func parece_lobo_aqui(p: Personaje) -> bool:
	return rol_de(p) in PARECEN_LOBOS and forma_aqui(p) != Forma.ELFO


## (PartidaRed) Ha aparecido "p" en este equipo.
func nuevo(p: Personaje) -> void:
	if p is Elfo:
		(p as Elfo).paleta_fija = paleta(peer_de(p))
	p.ha_muerto.connect(_al_morir.bind(p))
	objetivos.nuevo(p)
	if p.has_signal(&"inspeccion"):
		p.inspeccion.connect(_al_inspeccionar.bind(p))
	if multiplayer.is_server():
		p.habilidad_usada.connect(_al_usar_habilidad.bind(p))
		if p.has_signal(&"enamorados"):          # Cupido: ¿ya solo quedan los enamorados?
			p.connect(&"enamorados", func(_v: Variant) -> void: _mirar_victoria.call_deferred())
		_cuenta["meta_pueblo" if bando(rol_de(p)) == &"lobos" else "meta_lobos"] += VECES
		_publicar_cuenta.call_deferred()
	_vestir(p)


# lo enseña como se le tiene que ver aquí: su modelo, o el elfo de Disfraz encima; el albino, de lobo normal o no
func _vestir(p: Personaje) -> void:
	var f := forma_aqui(p)
	var disfraz := p.get_node_or_null(^"Disfraz") as Disfraz
	if f == Forma.ELFO and disfraz == null:
		p.add_child(Disfraz.new(p, paleta(peer_de(p))))
	elif f != Forma.ELFO and disfraz:
		p.remove_child(disfraz)
		disfraz.queue_free()
	p.modelo.visible = f != Forma.ELFO
	var nombre := p.get_node_or_null(^"Nombre") as Label3D
	if nombre:
		nombre.position.y = (ALTO_ELFO if f == Forma.ELFO else PartidaRed.alto(p)) + 0.4
	if p is Lobo:
		var pelaje := &"albino" if rol_de(p) == "lobo_albino" and f != Forma.LOBO else &"normal"
		if (p as Lobo).pelaje != pelaje:
			(p as Lobo).pelaje = pelaje


# --- delatarse (servidor) ------------------------------------------------------------------------------------------

func _al_usar_habilidad(p: Personaje) -> void:
	_ventana[p] = VENTANA
	_mirar(p)


func _physics_process(delta: float) -> void:
	_pasar_avisos(delta)
	_contar_vueltas(delta)
	if _siguiendo != null and not is_instance_valid(_siguiendo):
		_siguiendo = null              # se ha ido de la partida: a mirar a otro
		_mirar_a_otro(1)
	if not multiplayer.is_server():
		return
	_regenerar(delta)
	for p: Variant in _ventana.keys():
		if is_instance_valid(p):
			_ventana[p] -= delta
		if not is_instance_valid(p) or _ventana[p] <= 0.0:
			_ventana.erase(p)
	_mirar_t -= delta
	if _mirar_t > 0.0:
		return
	_mirar_t = MIRAR_CADA
	for p in partida.personajes():
		if _ventana.has(p) or p.usando_habilidad():
			_mirar(p)


# (servidor) los lobos recuperan vida poco a poco si llevan un rato sin que les den
func _regenerar(delta: float) -> void:
	for p: Variant in _sin_dano.keys():
		if not is_instance_valid(p):
			_sin_dano.erase(p)
	for p in partida.personajes():
		if p.muerto or not rol_de(p) in PARECEN_LOBOS:
			continue
		var antes: Array = _sin_dano.get(p, [p.vida, 0.0])
		var t: float = 0.0 if p.vida < antes[0] else antes[1] + delta
		if t >= REGENERA_TRAS and p.vida < p.vida_maxima:
			p.curar(REGENERA_LOBO * delta)
		_sin_dano[p] = [p.vida, t]


# ¿lo está viendo alguien que no sepa lo que es? Entonces queda delatado ante él (solo ante los que le ven)
func _mirar(p: Personaje) -> void:
	if p.muerto:
		return
	var peer := peer_de(p)
	var saben: Dictionary = _saben.get_or_add(peer, {})
	for testigo in partida.personajes():
		var t := peer_de(testigo)
		if testigo == p or saben.has(t) or testigo.muerto or testigo.cama \
				or forma(rol_de(testigo), rol_de(p)) != Forma.ELFO:
			continue
		if not ve(testigo, p):
			continue
		saben[t] = true
		if t == Red.mi_id():
			_delatado(peer)
		elif Red.activa() and not Red.es_bot(t):
			_delatado.rpc_id(t, peer)
		_avisar_a(peer, "¡%s te ha visto! Ya sabe que eres: %s" % [_nick(t), Red.ficha(rol(peer)).nombre], &"partida_delatado")


## ¿Tiene "testigo" a "p" en pantalla? Su cámara (Personaje.red_camara): la cabeza, el pecho o los pies de "p" dentro
## de su campo de visión, a menos de VISTA_MAX y sin nada del mapa en medio (los personajes no tapan).
func ve(testigo: Personaje, p: Personaje) -> bool:
	var ojo := testigo.red_camara
	if ojo == Transform3D.IDENTITY:
		return false                    # aún no ha llegado su cámara
	var tan_v := tan(deg_to_rad(testigo.red_fov) / 2.0)
	var tan_h := tan_v * ASPECTO
	var a_ojos := ojo.affine_inverse()
	var alto := PartidaRed.alto(p)
	var fuera: Array[RID] = []
	for o in partida.personajes():
		fuera.append(o.get_rid())
	var espacio := p.get_world_3d().direct_space_state
	for k: float in [0.15, 0.55, 0.9]:
		var punto := p.global_position + Vector3.UP * alto * k
		if ojo.origin.distance_to(punto) > VISTA_MAX:
			continue
		var l := a_ojos * punto
		var z := -l.z
		if z < 0.2 or absf(l.y) > z * tan_v or absf(l.x) > z * tan_h:
			continue
		if espacio.intersect_ray(PhysicsRayQueryParameters3D.create(ojo.origin, punto, 1, fuera)).is_empty():
			return true
	return false


# en el testigo: le ha visto usar algo de su rol a "peer"; desde ahora lo ve como es
@rpc("authority", "call_remote", "reliable")
func _delatado(peer: int) -> void:
	if _delatados.has(peer):
		return
	_delatados[peer] = true
	var p := partida.personaje_de(peer)
	if p:
		NubeRevelar.lanzar(p, _vestir.bind(p))
	_avisar("¡Has visto a %s usar su habilidad! Es: %s" % [_nick(peer), Red.ficha(rol(peer)).nombre], &"partida_descubres")


# --- la carta de revelación de la vidente ---------------------------------------------------------------------------------------------

# en todos: la carta de revelación de "vidente" le ha dado a "objetivo". Solo ella lo ve desde ahora como es; a él se le avisa
func _al_inspeccionar(objetivo: Personaje, vidente: Personaje) -> void:
	if es_mio(vidente):
		_vistos[peer_de(objetivo)] = true
		NubeRevelar.lanzar(objetivo, _vestir.bind(objetivo), false)   # la nube morada de la revelación ya lo tapa
		_avisar("La carta te enseña lo que es %s: %s" % [_nick(peer_de(objetivo)), Red.ficha(rol_de(objetivo)).nombre],
			&"partida_descubres")
	elif es_mio(objetivo):
		_avisar("¡La vidente te ha descubierto! Sabe lo que eres.", &"partida_delatado")


# --- muertes ---------------------------------------------------------------------------------------------------------

func _al_morir(p: Personaje) -> void:
	_ventana.erase(p)
	if multiplayer.is_server():
		var peer := peer_de(p)
		var estrella := objetivos.gastar_estrella(p)
		if not estrella:
			_muertes[peer] = _muertes.get(peer, 0) + 1
			_apuntar_muerte(p)
			if noche and not _saltando and _lo_ha_cazado_un_lobo(p):
				_saltando = true
				get_tree().create_timer(SALTO_S).timeout.connect(func() -> void:
					_saltando = false
					if noche and ciclo and not terminada:
						ciclo.saltar_a(CicloDia.AMANECE))
		var falta := ESTRELLA_S if estrella else espera(_muertes[peer])
		if Red.activa():
			_ha_muerto.rpc(peer, falta, estrella)
		_ha_muerto(peer, falta, estrella)
		_mirar_victoria.call_deferred()
	objetivos.al_morir(p)


## Los s que espera para reaparecer quien muere por vez número "vez" (1, 2...): cada una, el doble que la anterior, con tope.
static func espera(vez: int) -> float:
	return minf(float(Red.opciones.get("wp-reaparecer", ESPERA_S)) * pow(ESPERA_POR, maxi(vez, 1) - 1), ESPERA_TOPE)


# (servidor) ¿cuenta esta muerte para que gane alguien? (ver "Ganar" arriba)
func _apuntar_muerte(p: Personaje) -> void:
	var quien := (p.asesino as Personaje) if is_instance_valid(p.asesino) else null
	var suyo := bando(rol_de(p))
	var de_quien := bando(rol_de(quien)) if quien else &""
	if suyo == &"pueblo" and de_quien == &"lobos":
		_cuenta.lobos += 1
	elif suyo == &"lobos" and (de_quien == &"pueblo" or p == _echado):
		_cuenta.pueblo += 1


## (servidor, Votacion) Echan a "p" en la votación: muere, y si era un lobo cuenta como cazado.
func echar(p: Personaje) -> void:
	_echado = p
	p.matar()
	_echado = null


# (servidor) enseña a todos las cuentas de las muertes como van ahora
func _publicar_cuenta() -> void:
	if not is_inside_tree() or terminada:
		return
	if Red.activa():
		_poner_marcador.rpc(_con_metas())
	_poner_marcador(_con_metas())


# las cuentas, con las metas de las pruebas si las hay (--wp-meta-lobos, --wp-meta-pueblo)
func _con_metas() -> Dictionary:
	var c := _cuenta.duplicate()
	for cual: String in ["lobos", "pueblo"]:
		c["meta_" + cual] = int(Red.opciones.get("wp-meta-" + cual, c["meta_" + cual]))
	return c


@rpc("authority", "call_remote", "reliable")
func _poner_marcador(c: Dictionary) -> void:
	_marcador = c
	if Red.opciones.has("wp-prueba"):
		print("MARCADOR %d %s" % [Red.mi_id(), c])


# en todos: "peer" ha muerto y vuelve en "falta" s; "estrella": lo levanta la que llevaba
@rpc("authority", "call_remote", "reliable")
func _ha_muerto(peer: int, falta: float, estrella: bool) -> void:
	_vuelven[peer] = falta
	if estrella:
		_con_estrella[peer] = true
	var mio := peer == Red.mi_id()
	if estrella:
		_avisar("¡La estrella te salva! Ya no la llevas." if mio else "La estrella ha salvado a %s." % _nick(peer))
	elif mio:
		_avisar("Has muerto. Vuelves en %s por una de las entradas del pueblo." % _tiempo(falta), &"partida_muerte")
		_mirar_a_otro(1)
	else:
		_avisar("%s ha muerto." % _nick(peer), &"partida_muerte")


# en todos baja la cuenta (se ve en la pantalla); al que le toca, lo devuelve el servidor
func _contar_vueltas(delta: float) -> void:
	if terminada or votacion.abierta:
		return
	for peer: int in _vuelven.keys():
		var p := partida.personaje_de(peer)
		if p == null or p.is_queued_for_deletion():      # se ha ido de la partida
			_vuelven.erase(peer)
			_con_estrella.erase(peer)
			continue
		_vuelven[peer] = maxf(_vuelven[peer] - delta, 0.0)
		if _vuelven[peer] > 0.0 or not multiplayer.is_server():
			continue
		var estrella := _con_estrella.has(peer)
		var sitio := Transform3D(Basis.IDENTITY, objetivos.sitio_para_revivir(p)) if estrella else _entrada_para(p)
		if Red.activa():
			_ha_vuelto.rpc(peer, sitio, estrella)
		_ha_vuelto(peer, sitio, estrella)


# (servidor) una de las cuatro entradas, al azar; cada uno en su hueco, que pueden volver varios a la vez
func _entrada_para(p: Personaje) -> Transform3D:
	var t := partida.entrada(randi() % PartidaRed.ENTRADAS, peer_de(p))
	t.origin = objetivos.sitio_cerca(p, t.origin)
	return t


# en todos: "peer" vuelve a la vida en "sitio", con toda la vida y tan disfrazado como antes. Con la estrella, donde ha caído
@rpc("authority", "call_remote", "reliable")
func _ha_vuelto(peer: int, sitio: Transform3D, estrella: bool) -> void:
	_vuelven.erase(peer)
	_con_estrella.erase(peer)
	var p := partida.personaje_de(peer)
	if p == null or not p.muerto:
		return
	p.revivir(sitio.origin, p.vida_maxima)
	var giro := sitio.basis.get_euler().y + PI            # mirando al pueblo, como al empezar
	if not estrella:
		p.modelo.rotation.y = giro
		if p.es_copia():
			p._red_modelo = p.modelo.transform
		var disfraz := p.get_node_or_null(^"Disfraz")      # uno nuevo: el ragdoll del viejo se ha quedado donde murió
		if disfraz:
			p.remove_child(disfraz)
			disfraz.queue_free()
		_vestir(p)
	objetivos.destello(p)
	Sonidos.tocar(&"reaparecer", sitio.origin + Vector3.UP, 2.0)
	if Red.opciones.has("wp-prueba"):
		print("VUELVE %d %d (%.1f,%.1f,%.1f) estrella=%s" % [Red.mi_id(), peer, sitio.origin.x, sitio.origin.y, sitio.origin.z, estrella])
	if not es_mio(p):
		return
	_pie.text = ""
	if chat.abierto:
		chat._pintar_abierto()                              # ya puede escribir
	if not estrella:
		_siguiendo = null
		partida.entorno.camara.seguir(p, p.ficha.camara_altura, p.ficha.camara_distancia)
		partida.entorno.camara.detras(giro)
		_avisar("Has vuelto al pueblo.", &"partida_amanecer")


func _unhandled_input(event: InputEvent) -> void:
	var yo := partida.personaje_de(Red.mi_id())
	if yo == null or not yo.muerto or _con_estrella.has(Red.mi_id()):
		return
	if event.is_action_pressed(&"accion_principal"):
		_mirar_a_otro(1)
	elif event.is_action_pressed(&"accion_secundaria"):
		_mirar_a_otro(-1)


# muerto: la cámara sigue al siguiente (paso 1) o al anterior (-1) de los que siguen vivos
func _mirar_a_otro(paso: int) -> void:
	var vivos := partida.personajes().filter(func(o: Personaje) -> bool: return not o.muerto)
	if vivos.is_empty():
		_siguiendo = null
		return
	var i := vivos.find(_siguiendo)
	_siguiendo = vivos[posmod(i + paso, vivos.size())] if i >= 0 else vivos[0]
	partida.entorno.camara.seguir(_siguiendo, _siguiendo.ficha.camara_altura, _siguiendo.ficha.camara_distancia)
	if Red.opciones.has("wp-prueba"):
		print("PARTIDA %d %s" % [Red.mi_id(), _texto_pie()])


# lo que sale abajo mientras se está muerto: cuánto falta y a quién se mira
func _texto_pie() -> String:
	var yo := partida.personaje_de(Red.mi_id())
	if yo == null or not yo.muerto or terminada or not _vuelven.has(Red.mi_id()) or _con_estrella.has(Red.mi_id()):
		return ""
	var t := "Vuelves en %s" % _tiempo(_vuelven[Red.mi_id()])
	if is_instance_valid(_siguiendo) and not _a_oscuras():
		t += "\nMiras a %s  ·  clic izq. / der.: otro jugador" % _nick(peer_de(_siguiendo))
	return t


## ¿No se ve nada en este equipo? De noche, el que duerme y el muerto que no es de la manada: viendo quién anda por el
## pueblo mientras los demás duermen, volvería sabiendo quiénes son los lobos.
func _a_oscuras() -> bool:
	var yo := partida.personaje_de(Red.mi_id())
	if not noche or yo == null or terminada:
		return false
	if yo.muerto:
		return not rol_de(yo) in PARECEN_LOBOS and not _con_estrella.has(Red.mi_id())
	return yo.cama != null


# "45 s", "1 min", "2 min 5 s"
static func _tiempo(s: float) -> String:
	var n := ceili(s)
	if n < 60:
		return "%d s" % n
	return "%d min%s" % [n / 60, " %d s" % (n % 60) if n % 60 else ""]


# (servidor) ¿lo ha matado un lobo (o el albino, si no era otro lobo)?
func _lo_ha_cazado_un_lobo(p: Personaje) -> bool:
	var quien := (p.asesino as Personaje) if is_instance_valid(p.asesino) else null
	if quien == null or quien == p or not rol_de(quien) in PARECEN_LOBOS:
		return false
	return not (rol_de(quien) == "lobo_albino" and rol_de(p) == "lobo")


# --- el día y la noche -----------------------------------------------------------------------------------------------

func _preparar_reloj(capa: CanvasLayer) -> void:
	_reloj.add_theme_font_size_override(&"font_size", 22)
	_reloj.add_theme_constant_override(&"outline_size", 8)
	_reloj.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_reloj.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_reloj.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_reloj.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_reloj.position += Vector2(-24.0, 18.0)
	capa.add_child(_reloj)
	_sueno.color = Color(0.0, 0.0, 0.02, 0.0)
	_sueno.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sueno.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sueno_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sueno_texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sueno_texto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sueno_texto.add_theme_font_size_override(&"font_size", 26)
	_sueno_texto.add_theme_color_override(&"font_color", Color(0.75, 0.78, 0.95))
	_sueno.add_child(_sueno_texto)
	_sueno.visible = false
	capa.add_child(_sueno)
	capa.move_child(_sueno, 0)           # debajo de los avisos
	ciclo = partida.entorno.get_node_or_null(^"CicloDia") as CicloDia
	if ciclo == null:
		_reloj.visible = false
		return
	ciclo.dia_s = float(Red.ajustes.get("dia_s", Red.DIA_S))
	ciclo.noche_s = float(Red.ajustes.get("noche_s", Red.NOCHE_S))
	ciclo.hora = float(Red.ajustes.get("hora", Red.HORA_INICIO))
	ciclo.dia = 1
	ciclo.avanza = true
	noche = ciclo.es_de_noche()
	ciclo.anochecer.connect(_al_anochecer)
	ciclo.amanecer.connect(_al_amanecer)


# en todos (lo dice el reloj del servidor)
func _al_anochecer() -> void:
	noche = true
	_avisar("Anochece. Quien no estaba en una cama no ha pasado la noche.", &"partida_anochecer")
	if multiplayer.is_server():
		_noche()


func _al_amanecer() -> void:
	noche = false
	_avisado_noche = false
	votacion.hoy = false
	_avisar("Amanece: día %d." % ciclo.dia, &"partida_amanecer")
	if multiplayer.is_server():
		_publicar_cuenta()


# (servidor) muere quien no esté a salvo
func _noche() -> void:
	for p in partida.personajes():
		if p.muerto:
			continue
		match a_salvo(p):
			&"vela":
				p.gastar_vela()
				_avisar_a(peer_de(p), "La vela te ha salvado esta noche (se ha gastado).")
			&"":
				p.matar()


## (servidor) Por qué "p" pasa la noche fuera de peligro: &"cama", &"lobo", &"vela", &"escudo" o &"" (no lo está).
func a_salvo(p: Personaje) -> StringName:
	if p.cama:
		return &"cama"
	if rol_de(p) in PARECEN_LOBOS:
		return &"lobo"
	if p.tiene_vela():
		return &"vela"
	for b in partida.personajes():
		if b is Baltasar and not b.muerto and (b as Baltasar).protegido == p:
			return &"escudo"
	return &""


func _process(delta: float) -> void:
	_pie.text = _texto_pie()
	if ciclo == null:
		return
	_reloj.visible = not terminada
	var hora := ciclo.hora
	var falta := ceili(ciclo.segundos_hasta_cambio())
	var texto := "Día %d · %02d:%02d" % [ciclo.dia, int(hora), int(fposmod(hora, 1.0) * 60.0)]
	if objetivos.arbol:
		texto += "\nÁrbol: %d/%d adornos" % [mini(objetivos.adornos, objetivos.meta), objetivos.meta]
	if not _marcador.is_empty():
		texto += "\nMuertes del pueblo: %d/%d · Lobos cazados: %d/%d" % [_marcador.lobos, _marcador.meta_lobos,
			_marcador.pueblo, _marcador.meta_pueblo]
	if votacion.abierta:
		texto += "\nVotación: %d s" % ceili(votacion.queda)
	elif noche:
		texto += "\nNoche · amanece en %d s" % falta
	elif falta <= AVISO_NOCHE:
		texto += "\n¡Anochece en %d s: a la cama!" % falta
	_reloj.text = texto
	_reloj.add_theme_color_override(&"font_color", Color(1.0, 0.55, 0.45) if not noche and falta <= AVISO_NOCHE
		and not votacion.abierta else Color(0.93, 0.92, 0.97))
	if not noche and not _avisado_noche and falta <= AVISO_NOCHE and not ciclo.parado:
		_avisado_noche = true
		_avisar("Anochece en %d s: quien no esté en una cama morirá." % falta, &"partida_aviso_noche")
	if falta != _tic:
		_tic = falta
		if not noche and falta > 0 and falta <= CUENTA_NOCHE and not ciclo.parado:
			Sonidos.avisar(&"partida_cuenta")
	# durmiendo de noche no se ve nada (ni muerto, si no se es de la manada)
	var yo := partida.personaje_de(Red.mi_id())
	var duerme := _a_oscuras()
	_sueno.visible = duerme or _sueno.color.a > 0.01
	_sueno.color.a = move_toward(_sueno.color.a, 0.94 if duerme else 0.0, delta * 1.5)
	_sueno_texto.text = "" if not duerme else ("Estás muerto…" if yo.muerto else "Duermes…") + "\nAmanecerá en %d s" % falta


# --- la campana y las votaciones -------------------------------------------------------------------------------------

# (servidor) le han dado a la campana de la torre: con la azada, a votar
func _al_tocar_campana(autor: Node) -> void:
	if not CampanaTorre.con_azada(autor) or not autor is Personaje:
		return
	var por_que := votacion.por_que_no(autor)
	if por_que != "":
		_avisar_a(peer_de(autor), por_que)
		return
	votacion.abrir(peer_de(autor))


## ¿Se está votando? (nadie se mueve)
func en_votacion() -> bool:
	return votacion.abierta


# --- quién gana --------------------------------------------------------------------------------------------------------

# (servidor) ¿ha ganado alguien? (ver "Ganar" arriba; los adornos los mira Objetivos)
func _mirar_victoria() -> void:
	if terminada or not is_inside_tree():
		return
	var lobos := 0
	var pueblo := 0
	var vivos: Array[Personaje] = []
	for p in partida.personajes():
		if bando(rol_de(p)) == &"lobos":
			lobos += 1
		else:
			pueblo += 1
		if not p.muerto:
			vivos.append(p)
	var c := _con_metas()
	if lobos == 0 and pueblo == 0:
		ganar(&"nadie", "No queda nadie.")
	elif lobos == 0:
		ganar(&"pueblo", "No queda ningún lobo en la partida.")
	elif pueblo == 0:
		ganar(&"lobos", "No queda nadie del pueblo en la partida.")
	elif _ganan_enamorados(vivos):
		ganar(&"enamorados", "Solo quedan en pie los enamorados.")
	elif c.lobos >= c.meta_lobos:
		ganar(&"lobos", "Han matado %d veces a la gente del pueblo." % c.lobos)
	elif c.pueblo >= c.meta_pueblo:
		ganar(&"pueblo", "Han cazado %d veces a los lobos." % c.pueblo)


# los enamorados (de bandos distintos) ganan si los vivos son ellos dos y, como mucho, Cupido
func _ganan_enamorados(vivos: Array[Personaje]) -> bool:
	for p in vivos:
		var v := p.vinculo
		if v == null or not is_instance_valid(v.a) or not is_instance_valid(v.b):
			continue
		var a := v.a as Personaje
		var b := v.b as Personaje
		if a == null or b == null or a.muerto or b.muerto or bando(rol_de(a)) == bando(rol_de(b)):
			continue
		return vivos.all(func(o: Personaje) -> bool: return o == a or o == b or o == v.autor)
	return false


## (servidor) Se acaba: ganan "ganan" (&"pueblo", &"lobos", &"enamorados" o &"nadie") porque "por".
func ganar(ganan: StringName, por: String) -> void:
	if terminada or not multiplayer.is_server():
		return
	var ganadores: Array[int] = []
	for p in partida.personajes():
		if ganan == &"enamorados":
			var v := p.vinculo
			if v and (p == v.a or p == v.b):
				ganadores.append(peer_de(p))
				if v.autor is Personaje and not peer_de(v.autor) in ganadores:
					ganadores.append(peer_de(v.autor))
	for peer: int in Red.reparto:
		if ganan in [&"pueblo", &"lobos"] and bando(rol(peer)) == ganan and not peer in ganadores:
			ganadores.append(peer)
	var muertes := {}
	for p in partida.personajes():
		muertes[peer_de(p)] = _muertes.get(peer_de(p), 0)
	if Red.activa():
		_fin.rpc(ganan, muertes, ganadores, por)
	_fin(ganan, muertes, ganadores, por)
	get_tree().create_timer(FIN_S).timeout.connect(Red.volver_a_la_sala)


# en todos: ha ganado "ganan" (ver ganar); "muertes": peer -> cuántas veces ha muerto (los que siguen aquí); "ganadores": los peers
# que ganan; "por": por qué
@rpc("authority", "call_remote", "reliable")
func _fin(ganan: StringName, muertes: Dictionary, ganadores: Array, por: String) -> void:
	terminada = true
	if votacion.abierta:
		votacion._cerrar(Votacion.NADIE)
	if ciclo:
		ciclo.parado = true
	var titulo := "No gana nadie"
	if ganan == &"pueblo":
		titulo = "¡Gana el pueblo!"
	elif ganan == &"lobos":
		titulo = "¡Ganan los lobos!"
	elif ganan == &"enamorados":
		titulo = "¡Ganan los enamorados!"
	var yo_gano := Red.mi_id() in ganadores
	Sonidos.musica.callar(FIN_S)
	Sonidos.avisar(&"partida_ganar" if yo_gano else &"partida_perder")
	if Red.opciones.has("wp-prueba"):
		print("FIN %d %s %s" % [Red.mi_id(), ganan, "gano" if yo_gano else "pierdo"])
	var yo := partida.personaje_de(Red.mi_id())
	if yo:
		yo.controlable = false
	partida.entorno.camara.bloqueada = true
	var capa := CanvasLayer.new()
	capa.layer = 5
	add_child(capa)
	var fondo := ColorRect.new()
	fondo.color = Color(0.02, 0.03, 0.08, 0.7)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capa.add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.theme = TemaLobo.tema()
	capa.add_child(centro)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 560
	panel.add_theme_stylebox_override(&"panel", fondo_panel())
	centro.add_child(panel)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override(&"separation", 10)
	panel.add_child(caja)
	caja.add_child(TemaLobo.texto(titulo, 38, TemaLobo.ACENTO))
	if por != "":
		caja.add_child(TemaLobo.texto(por, 20, TemaLobo.TEXTO))
	if rol(Red.mi_id()) != "":
		caja.add_child(TemaLobo.texto("Has ganado." if yo_gano else "Has perdido.", 22,
			TemaLobo.BIEN if yo_gano else TemaLobo.PELIGRO))
	var ids := Red.reparto.keys()
	ids.sort()
	for peer: int in ids:
		var r := rol(peer)
		var n: int = muertes.get(peer, 0)
		var estado := ("ninguna muerte" if n == 0 else "1 muerte" if n == 1 else "%d muertes" % n) if muertes.has(peer) else "se fue"
		var l := TemaLobo.texto("%s  ·  %s  ·  %s" % [_nick(peer), Red.ficha(r).nombre if r != "" else "?", estado], 19,
			Red.reparto[peer].get("color", TemaLobo.TEXTO))
		if peer in ganadores:
			l.text = "★ " + l.text
		caja.add_child(l)
	var vuelta := TemaLobo.texto("", 16, TemaLobo.APAGADO)
	caja.add_child(vuelta)
	var t := FIN_S
	while t > 0.0 and is_instance_valid(vuelta) and is_inside_tree():
		vuelta.text = "Volviendo a la sala en %d s…" % ceili(t)
		await get_tree().create_timer(0.25).timeout
		t -= 0.25


## El fondo de los paneles de la partida (votación, final): opaco, para que no se lean a través los avisos.
static func fondo_panel() -> StyleBoxFlat:
	var c := StyleBoxFlat.new()
	c.bg_color = Color(TemaLobo.FONDO, 0.96)
	c.border_color = TemaLobo.BORDE
	c.set_border_width_all(1)
	c.set_corner_radius_all(16)
	c.set_content_margin_all(24)
	return c


# --- avisos en pantalla ----------------------------------------------------------------------------------------------

## Pone un aviso en la pantalla de este equipo, con su sonido (Sonidos.avisar).
func avisar(texto: String, son := &"partida_aviso") -> void:
	_avisar(texto, son)


# (servidor) un aviso solo para el jugador "peer"
func _avisar_a(peer: int, texto: String, son := &"partida_aviso") -> void:
	if peer == Red.mi_id():
		_avisar(texto, son)
	elif Red.activa() and not Red.es_bot(peer):
		_aviso_red.rpc_id(peer, texto, son)


@rpc("authority", "call_remote", "reliable")
func _aviso_red(texto: String, son: StringName) -> void:
	_avisar(texto, son)


func _avisar(texto: String, son := &"partida_aviso") -> void:
	if not terminada:                    # al acabar solo suena quién ha ganado
		Sonidos.avisar(son)
	_avisos.append([texto, 0.0])
	if _avisos.size() > 4:
		_avisos.pop_front()
	_texto_avisos.text = "\n".join(_avisos.map(func(a: Array) -> String: return a[0]))
	if Red.opciones.has("wp-prueba"):
		print("PARTIDA %d %s" % [Red.mi_id(), texto])


func _pasar_avisos(delta: float) -> void:
	if _avisos.is_empty():
		return
	for a: Array in _avisos:
		a[1] += delta
	if _avisos[0][1] > AVISO_S:
		_avisos.pop_front()
		_texto_avisos.text = "\n".join(_avisos.map(func(a: Array) -> String: return a[0]))


func _nick(peer: int) -> String:
	return Red.reparto.get(peer, {}).get("nick", "?")
