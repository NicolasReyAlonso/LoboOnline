class_name ReglasPartida
extends Node
## Las reglas de la partida en red; las pone PartidaRed y las cumplen todos los equipos.
##
##  - Daño: contra los personajes se hace DANIO del normal, para que un lobo mate de cuatro zarpazos (45 × 0,6 = 27: tres
##    dejan a 19). Se pegan todos con todos. A 0 de vida se muere (Personaje._morir): el cuerpo se queda en el suelo y
##    su jugador pasa a mirar a los que siguen vivos (clic izq. / der.: el siguiente / el anterior).
##  - Disfraz: cada equipo ve a los demás como elfos (Disfraz, con los colores de su jugador: paleta()), menos:
##      · a sí mismo;
##      · los lobos se ven entre ellos; al lobo albino (que es del pueblo) lo ven como un lobo normal, y él a ellos como
##        lobos;
##      · al que se ha delatado o ha muerto lo ven todos como es;
##      · los muertos ven a todos como son.
##    Los elfos de verdad llevan también los colores de su jugador: no se distinguen de los disfrazados.
##  - Delatarse: lo decide el servidor. Si alguien usa una habilidad de su rol (Personaje.habilidades_red,
##    usando_habilidad, Interactuable.es_habilidad) y otro jugador vivo, fuera de la cama y que lo ve disfrazado lo tiene
##    en pantalla (dentro del campo de visión de su cámara, a menos de VISTA_MAX y sin paredes en medio de su cabeza, su
##    pecho o sus pies), queda delatado para siempre y todos lo ven como es.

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
const ALTO_ELFO := 1.45                 ## m: el nombre de un disfrazado va a la altura de un elfo, no a la suya
## Pelo de cada jugador (por turno), para distinguir a los elfos además de por la ropa.
const PELOS: Array[Color] = [Color(0.28, 0.42, 0.26), Color(0.50, 0.26, 0.14), Color(0.13, 0.10, 0.08),
	Color(0.74, 0.60, 0.32), Color(0.36, 0.23, 0.14), Color(0.62, 0.62, 0.60)]

## Lo que se multiplica el daño a los personajes (1 fuera de una partida).
static var danio := 1.0
## ¿A 0 de vida se muere? (fuera de una partida se cae y se levanta)
static var a_muerte := false

var partida: PartidaRed
var _delatados := {}                    # peer -> peer del testigo
var _vistos := {}                       # (si soy la vidente) peers que he mirado con la bola: los veo como son
var _ventana := {}                      # (servidor) Personaje -> s que aún cuenta lo último que ha empezado
var _mirar_t := 0.0
var _sin_dano := {}                     # (servidor) lobo -> [vida que tenía, s que lleva sin perderla]
var _siguiendo: Personaje               # a quién se mira estando muerto
var _avisos: Array = []                 # [texto, s que lleva]
var _texto_avisos := Label.new()
var _pie := Label.new()


func _init() -> void:
	name = "Reglas"


func _enter_tree() -> void:
	danio = DANIO
	a_muerte = true


func _exit_tree() -> void:
	danio = 1.0
	a_muerte = false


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
		l.position.y += 130.0 if l == _texto_avisos else -150.0
		capa.add_child(l)
	var mio := rol(Red.mi_id())
	if mio != "":
		_avisar("Eres %s. %s" % [Red.ficha(mio).nombre, "Los demás te ven como un elfo, si no te delatas." if mio != "elfo"
			else "Si alguien usa algo de su rol y lo ves, se delata."])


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


## Cómo ve alguien con el rol "mira" a uno con el rol "rol" (sin contar delatados, muertos ni a uno mismo).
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


func esta_delatado(p: Personaje) -> bool:
	return _delatados.has(peer_de(p))


## Cómo se ve a "p" en este equipo.
func forma_aqui(p: Personaje) -> Forma:
	var yo := partida.personaje_de(Red.mi_id())
	if p.is_multiplayer_authority() or p.muerto or esta_delatado(p) or (yo and yo.muerto) or _vistos.has(peer_de(p)):
		return Forma.PROPIA
	return forma(rol(Red.mi_id()), rol_de(p))


## (PartidaRed) Ha aparecido "p" en este equipo.
func nuevo(p: Personaje) -> void:
	if p is Elfo:
		(p as Elfo).paleta_fija = paleta(peer_de(p))
	p.ha_muerto.connect(_al_morir.bind(p))
	if p.has_signal(&"inspeccion"):
		p.inspeccion.connect(_al_inspeccionar.bind(p))
	if multiplayer.is_server():
		p.habilidad_usada.connect(_al_usar_habilidad.bind(p))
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


# ¿lo está viendo alguien que no sepa lo que es? Entonces queda delatado
func _mirar(p: Personaje) -> void:
	if p.muerto or esta_delatado(p):
		return
	for testigo in partida.personajes():
		if testigo == p or testigo.muerto or testigo.cama or forma(rol_de(testigo), rol_de(p)) != Forma.ELFO:
			continue
		if ve(testigo, p):
			_delatado.rpc(peer_de(p), peer_de(testigo))
			_delatado(peer_de(p), peer_de(testigo))
			return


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


# en todos: "peer" se ha delatado (lo ha visto "testigo")
@rpc("authority", "call_remote", "reliable")
func _delatado(peer: int, testigo: int) -> void:
	if _delatados.has(peer):
		return
	_delatados[peer] = testigo
	var p := partida.personaje_de(peer)
	if p:
		_vestir(p)
	_avisar("¡%s se ha delatado! Es: %s" % [_nick(peer), Red.ficha(rol(peer)).nombre])


# --- la bola de la vidente ---------------------------------------------------------------------------------------------

# en todos: "vidente" ha mirado con la bola a "objetivo". Solo ella lo ve desde ahora como es; a él se le avisa
func _al_inspeccionar(objetivo: Personaje, vidente: Personaje) -> void:
	if vidente.is_multiplayer_authority():
		_vistos[peer_de(objetivo)] = true
		_vestir(objetivo)
		_avisar("La bola te enseña lo que es %s: %s" % [_nick(peer_de(objetivo)), Red.ficha(rol_de(objetivo)).nombre])
	elif objetivo.is_multiplayer_authority():
		_avisar("¡La vidente te ha descubierto! Sabe lo que eres.")


# --- muertes ---------------------------------------------------------------------------------------------------------

func _al_morir(p: Personaje) -> void:
	_ventana.erase(p)
	if p.is_multiplayer_authority():
		for o in partida.personajes():   # los muertos ven a todos como son
			_vestir(o)
		_mirar_a_otro(1)
	else:
		_vestir(p)
	_avisar("%s ha muerto. Era: %s" % [_nick(peer_de(p)), Red.ficha(rol_de(p)).nombre])


func _unhandled_input(event: InputEvent) -> void:
	var yo := partida.personaje_de(Red.mi_id())
	if yo == null or not yo.muerto:
		return
	if event.is_action_pressed(&"accion_principal"):
		_mirar_a_otro(1)
	elif event.is_action_pressed(&"accion_secundaria"):
		_mirar_a_otro(-1)


# muerto: la cámara sigue al siguiente (paso 1) o al anterior (-1) de los que siguen vivos
func _mirar_a_otro(paso: int) -> void:
	var vivos := partida.personajes().filter(func(o: Personaje) -> bool: return not o.muerto)
	if vivos.is_empty():
		_pie.text = "Has muerto."
		return
	var i := vivos.find(_siguiendo)
	_siguiendo = vivos[posmod(i + paso, vivos.size())] if i >= 0 else vivos[0]
	partida.entorno.camara.seguir(_siguiendo, _siguiendo.ficha.camara_altura, _siguiendo.ficha.camara_distancia)
	_pie.text = "Has muerto. Miras a %s  ·  clic izq. / der.: otro jugador" % _nick(peer_de(_siguiendo))
	if Red.opciones.has("wp-prueba"):
		print("PARTIDA %d %s" % [Red.mi_id(), _pie.text])


# --- avisos en pantalla ----------------------------------------------------------------------------------------------

func _avisar(texto: String) -> void:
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
