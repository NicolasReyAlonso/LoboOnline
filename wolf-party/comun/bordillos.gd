class_name Bordillos
extends RefCounted
## Los cantos a los que se agarra un personaje (Personaje, parte «bordillos»): solo geometría, con rayos y con su cápsula
## contra el mundo (su máscara de colisión). Un canto vale si:
##  - delante del personaje (hacia donde mira, a menos de su radio + ALCANCE) hay una pared casi vertical,
##  - encima hay suelo plano a una altura sobre sus pies de entre SALTITO_MIN y "canto_m" + HOLGURA, y la pared no
##    sigue por encima,
##  - caben las dos manos (ANCHO a cada lado) y cabe él de pie encima, a "arriba_m" del borde,
##  - y no es de algo que se mueve: personajes, cajas y regalos (RigidBody3D) ni lo del grupo "sin_agarre" (puertas,
##    rejas, campanas).
## En las cornisas (grupo "cornisa") uno se cuelga aunque encima no quepa de pie o la pared siga: se va de lado por ellas hasta
## donde haya sitio para subir. Su cara tiene que bajar al menos 0,75 m, y encima bastan 0,3 m libres para las manos.
## Las plataformas que se mueven (grupo "plataformas_moviles", AnimatableBody3D) también valen: el canto trae cuál es, en "movil",
## y Personaje va con ella. La física las ve un paso por detrás del nodo: ver como_la_ve_la_fisica().
## Lo que hace con él depende de esa altura: hasta SALTITO_MAX, un saltito; hasta ENCARAMARSE_HASTA de "canto_m",
## encaramarse; más, colgarse (si cabe colgado y no tiene el suelo justo debajo).
## También valen los aleros de los tejados (_alero): el borde de una cubierta inclinada (hasta TEJADO_MAX) que vuela por
## delante, sin pared debajo, y que sube alejándose de él. Se sube encima, al faldón (Personaje anda por él: ver
## PENDIENTE_MAX en personaje.gd).

const ALCANCE := 0.30                ## m por delante de la cápsula a los que busca la pared
const HOLGURA := 0.15                ## m por encima de "canto_m" a los que aún llega con las manos
const SALTITO_MIN := 0.05
const SALTITO_MAX := 0.30
const ENCARAMARSE_HASTA := 0.72      ## fracción de "canto_m"
const ANCHO := 0.18                  ## m a cada lado donde apoya las manos
const DENTRO := 0.06                 ## m dentro de la pared a los que se mira el canto desde arriba
const SUELO_LIBRE := 0.30            ## m libres que necesita bajo los pies para colgarse
const TEJADO_MAX := 48.0             ## grados: la pendiente más fuerte de un tejado al que se sube (los del pueblo, unos 45)
const VUELO := 0.60                  ## m más allá de ALCANCE a los que busca un alero que vuela por delante de la pared
const PASO_ALERO := 0.05             ## m entre los rayos con los que busca el alero (luego lo afina)
const PASO_MOVIL := 0.10             ## y entre los que buscan el canto de una plataforma que se mueve, que son delgadas
const MOVILES := &"plataformas_moviles"


## El canto que "p" tiene delante ("frente": hacia donde mira), o {} si no hay. "d" es su _datos_trepar(). Devuelve
## {"tipo": &"saltito" | &"encaramarse" | &"colgar", "borde": el punto del borde, "normal": hacia fuera de la pared
## (horizontal), "alto": m del canto sobre los pies, "colgado": dónde se ponen los pies para colgarse o para empezar a
## encaramarse, "arriba": dónde acaban de pie encima, "pendiente": lo que sube el canto por cada m hacia dentro (0 si es
## plano; en un alero, la del tejado)}.
static func buscar(p: Personaje, d: Dictionary, frente: Vector3) -> Dictionary:
	var c := _plano_canto(p, d, frente)
	return c if not c.is_empty() else _alero(p, d, frente)


# un canto plano encima de una pared casi vertical
static func _plano_canto(p: Personaje, d: Dictionary, frente: Vector3) -> Dictionary:
	var o := p.global_position
	var canto: float = d.canto_m
	var largo: float = float(d.radio_capsula_m) + ALCANCE
	var pared := {}
	for h in [canto + 0.05, canto * 0.7, canto * 0.4, 0.25]:
		var r := _rayo(p, o + Vector3.UP * h, o + Vector3.UP * h + frente * largo)
		if not r.is_empty():
			pared = r
			break
	if pared.is_empty() and hay_moviles(p):
		var h := canto + HOLGURA
		while pared.is_empty() and h > 0.25:
			var r := _rayo(p, o + Vector3.UP * h, o + Vector3.UP * h + frente * largo)
			if not r.is_empty() and es_movil(r.collider):
				pared = r
			h -= PASO_MOVIL
	if pared.is_empty() or not vale(pared.collider) or absf(pared.normal.y) > 0.35:
		return {}
	var n := Vector3(pared.normal.x, 0.0, pared.normal.z).normalized()
	if frente.dot(-n) < 0.6:
		return {}
	# el canto, desde arriba: si la pared es más alta que lo que alcanza, el rayo empieza dentro de ella y no la ve
	var x: Vector3 = pared.position - n * DENTRO
	var techo := o.y + canto + HOLGURA
	var encima := _rayo(p, Vector3(x.x, techo, x.z), Vector3(x.x, o.y + SALTITO_MIN, x.z))
	if encima.is_empty() or not vale(encima.collider) or encima.normal.y < 0.8:
		return {}
	var t: float = encima.position.y
	var alto := t - o.y
	# la pared no sigue por encima del canto (en una cornisa, puede)
	var cornisa: bool = (encima.collider as Node).is_in_group(&"cornisa")
	var sobre := Vector3(o.x, t + 0.10, o.z)
	if not cornisa and not _rayo(p, sobre, sobre + frente * (largo + 0.15)).is_empty():
		return {}
	# el borde, justo por debajo del canto
	var bajo := Vector3(o.x, t - 0.04, o.z)
	var borde := _rayo(p, bajo, bajo + frente * (largo + 0.15))
	if borde.is_empty() or not vale(borde.collider) or absf(borde.normal.y) > 0.35:
		return {}
	n = Vector3(borde.normal.x, 0.0, borde.normal.z).normalized()
	var e := Vector3(borde.position.x, t, borde.position.z)
	var c := {"borde": e, "normal": n, "alto": alto, "pendiente": 0.0, "cornisa": cornisa}
	if es_movil(encima.collider):
		c.movil = encima.collider
	if not sigue(p, c):
		return {}
	var lado := n.cross(Vector3.UP)
	for s in [-1.0, 1.0]:
		if not _plano(p, e - n * DENTRO + lado * (s * ANCHO), t):
			return {}
	var arriba := e - n * float(d.arriba_m)
	c.arriba = arriba
	c.de_pie = _plano(p, arriba, t) and cabe(p, arriba)
	if not c.de_pie and not cornisa:
		return {}
	return _que_hacer(p, d, c)


# El alero de un tejado: delante, a la altura de las manos, el borde de una cubierta inclinada que sube alejándose y bajo
# la que no hay nada (vuela por delante de la pared, o no hay pared). Se busca con rayos hacia abajo, de cerca a lejos: el
# primero que da en el tejado, después de uno que no da en nada, está justo pasado el borde.
static func _alero(p: Personaje, d: Dictionary, frente: Vector3) -> Dictionary:
	var o := p.global_position
	var canto: float = d.canto_m
	var techo := o.y + canto + HOLGURA
	var suelo := o.y + SALTITO_MIN
	var lejos: float = float(d.radio_capsula_m) + ALCANCE + VUELO
	var cerca := 0.0
	var dio := {}
	var s := 0.0
	while s <= lejos:
		var r := _abajo(p, o + frente * s, techo, suelo)
		if not r.is_empty():
			dio = r
			break
		cerca = s
		s += PASO_ALERO
	if dio.is_empty() or s == 0.0:                       # nada delante, o ya lo tiene encima
		return {}
	var lejos_e := s
	for i in 4:                                          # el borde, afinado entre el último que no da y el primero que da
		var m := (cerca + lejos_e) / 2.0
		var r := _abajo(p, o + frente * m, techo, suelo)
		if r.is_empty():
			cerca = m
		else:
			lejos_e = m
			dio = r
	var nt: Vector3 = dio.normal
	var min_ny := cos(deg_to_rad(TEJADO_MAX))
	if not vale(dio.collider) or nt.y < min_ny or nt.y > 0.995:
		return {}
	var n := Vector3(nt.x, 0.0, nt.z).normalized()
	if frente.dot(-n) < 0.6:                             # el tejado tiene que subir hacia donde mira (no un hastial)
		return {}
	var pend := sqrt(1.0 - nt.y * nt.y) / nt.y
	var e: Vector3 = dio.position                       # el borde (a unos mm), y su altura
	var t := e.y
	var alto := t - o.y
	if alto < SALTITO_MIN:
		return {}
	# hasta el borde, a la altura de las manos, no hay nada entre medias
	var bajo := Vector3(o.x, t - 0.05, o.z)
	var hasta := e + n * 0.04
	hasta.y = bajo.y
	if (hasta - bajo).dot(frente) > 0.0 and not _rayo(p, bajo, hasta).is_empty():
		return {}
	var c := {"borde": e, "normal": n, "alto": alto, "pendiente": pend}
	if not sigue(p, c):
		return {}
	var lado := n.cross(Vector3.UP)
	for k in [-1.0, 1.0]:
		var q: Vector3 = e - n * DENTRO + lado * (float(k) * ANCHO)
		if not _plano(p, q, t + DENTRO * pend, min_ny):
			return {}
	# de pie encima, en el faldón: la cápsula toca la pendiente un poco más arriba de lo que queda bajo sus pies
	var dentro: float = d.arriba_m
	var arriba := e - n * dentro
	var bajo_pies := _abajo(p, arriba, t + dentro * pend + 0.4, t - 0.2)
	if bajo_pies.is_empty() or (bajo_pies.normal as Vector3).y < min_ny or not vale(bajo_pies.collider):
		return {}
	arriba.y = (bajo_pies.position as Vector3).y + float(d.radio_capsula_m) * (1.0 / (bajo_pies.normal as Vector3).y - 1.0) + 0.01
	if not cabe(p, arriba):
		return {}
	c.arriba = arriba
	return _que_hacer(p, d, c)


# saltito, encaramarse o colgarse, según lo alto que esté el canto "c"; {} si no cabe
static func _que_hacer(p: Personaje, d: Dictionary, c: Dictionary) -> Dictionary:
	var o := p.global_position
	var canto: float = d.canto_m
	var alto: float = c.alto
	var e: Vector3 = c.borde
	var n: Vector3 = c.normal
	var t := e.y
	if alto < canto * ENCARAMARSE_HASTA and not c.get("de_pie", true):      # una cornisa sin sitio encima: solo colgarse
		return {}
	if alto < SALTITO_MAX:
		c.tipo = &"saltito"
		return c
	var pies := e + n * float(d.pared_m)
	if alto < canto * ENCARAMARSE_HASTA:
		pies.y = o.y
		c.tipo = &"encaramarse"
	else:
		pies.y = t - canto
		c.tipo = &"colgar"
		if not _rayo(p, pies + Vector3.UP * 0.05, pies + Vector3.DOWN * SUELO_LIBRE).is_empty():
			return {}
	if not cabe(p, pies):
		return {}
	c.colgado = pies
	return c


## ¿Sigue ahí el canto "c" (de buscar)? Se mira en cada paso mientras se está en él: una barricada se rompe.
static func sigue(p: Personaje, c: Dictionary) -> bool:
	var e: Vector3 = c.borde
	var pend: float = c.get("pendiente", 0.0)
	if pend == 0.0:
		return _plano(p, e - (c.normal as Vector3) * DENTRO, e.y)
	return _plano(p, e - (c.normal as Vector3) * DENTRO, e.y + DENTRO * pend, cos(deg_to_rad(TEJADO_MAX)))


## ¿Puede subirse ahora al canto "c", del que está colgado? En una cornisa, solo donde hay suelo y sitio encima.
static func se_sube(p: Personaje, c: Dictionary) -> bool:
	return (not c.get("cornisa", false) or _plano(p, c.arriba, (c.borde as Vector3).y)) and cabe(p, c.arriba, c.get("movil"))


static func es_movil(cosa: Object) -> bool:
	return cosa is AnimatableBody3D and (cosa as Node).is_in_group(MOVILES)


## ¿Hay en el mapa plataformas que se mueven?
static func hay_moviles(p: Personaje) -> bool:
	return p.get_tree().get_first_node_in_group(MOVILES) != null


## Dónde tiene la física a una plataforma que se mueve: hasta que acaba el paso, donde estaba en el anterior.
static func como_la_ve_la_fisica(movil: AnimatableBody3D) -> Transform3D:
	return PhysicsServer3D.body_get_state(movil.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM)


## Colgado del canto "c": ¿lo descuelga un golpe? Si le da una plataforma que se mueve (o una de sus cuerdas), o si la suya lo
## lleva contra una pared, un suelo...
static func se_da_un_golpe(p: Personaje, c: Dictionary) -> bool:
	var movil: Object = c.get("movil")
	var forma := p._forma()
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forma.shape
	q.transform = Transform3D(forma.transform.basis, p.global_position + forma.transform.origin)
	q.collision_mask = p.collision_mask
	q.exclude = [p.get_rid()]
	for r: Dictionary in p.get_world_3d().direct_space_state.intersect_shape(q, 8):
		var con := r.collider as StaticBody3D              # AnimatableBody3D lo es también; los personajes y las cajas, no
		if con and con != movil and (movil == null or con.get_parent() != movil) \
				and (movil != null or con is AnimatableBody3D and (es_movil(con) or es_movil(con.get_parent()))):
			return true
	return false


## ¿Cabe la cápsula de "p" con los pies en "pies"? (un pelín más arriba, para que no cuente el suelo que pisa)
## Sin contar "menos" (la plataforma a la que sube).
static func cabe(p: Personaje, pies: Vector3, menos: Object = null) -> bool:
	var forma := p._forma()
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forma.shape
	q.transform = Transform3D(forma.transform.basis, pies + Vector3.UP * 0.04 + forma.transform.origin)
	q.collision_mask = p.collision_mask
	q.exclude = [p.get_rid(), (menos as CollisionObject3D).get_rid()] if menos else [p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## ¿Se puede agarrar a esto? (lo que se mueve, no)
static func vale(cosa: Object) -> bool:
	return cosa != null and not (cosa is CharacterBody3D or cosa is RigidBody3D) \
		and not (cosa is Node and (cosa as Node).is_in_group(&"sin_agarre"))


# ¿hay suelo plano (o con la normal al menos "min_ny" hacia arriba) y quieto en "punto" a la altura "t"?
static func _plano(p: Personaje, punto: Vector3, t: float, min_ny := 0.8) -> bool:
	var r := _rayo(p, Vector3(punto.x, t + 0.25, punto.z), Vector3(punto.x, t - 0.10, punto.z))
	return not r.is_empty() and vale(r.collider) and r.normal.y > min_ny and absf(r.position.y - t) < 0.06


# lo primero que hay bajo "punto" entre las alturas "desde" y "hasta"
static func _abajo(p: Personaje, punto: Vector3, desde: float, hasta: float) -> Dictionary:
	return _rayo(p, Vector3(punto.x, desde, punto.z), Vector3(punto.x, hasta, punto.z))


static func _rayo(p: Personaje, desde: Vector3, hasta: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(desde, hasta, p.collision_mask, [p.get_rid()])
	return p.get_world_3d().direct_space_state.intersect_ray(q)
