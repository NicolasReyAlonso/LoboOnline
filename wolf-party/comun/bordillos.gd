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
## Lo que hace con él depende de esa altura: hasta SALTITO_MAX, un saltito; hasta ENCARAMARSE_HASTA de "canto_m",
## encaramarse; más, colgarse (si cabe colgado y no tiene el suelo justo debajo).

const ALCANCE := 0.30                ## m por delante de la cápsula a los que busca la pared
const HOLGURA := 0.15                ## m por encima de "canto_m" a los que aún llega con las manos
const SALTITO_MIN := 0.05
const SALTITO_MAX := 0.30
const ENCARAMARSE_HASTA := 0.72      ## fracción de "canto_m"
const ANCHO := 0.18                  ## m a cada lado donde apoya las manos
const DENTRO := 0.06                 ## m dentro de la pared a los que se mira el canto desde arriba
const SUELO_LIBRE := 0.30            ## m libres que necesita bajo los pies para colgarse


## El canto que "p" tiene delante ("frente": hacia donde mira), o {} si no hay. "d" es su _datos_trepar(). Devuelve
## {"tipo": &"saltito" | &"encaramarse" | &"colgar", "borde": el punto del borde, "normal": hacia fuera de la pared
## (horizontal), "alto": m del canto sobre los pies, "colgado": dónde se ponen los pies para colgarse o para empezar a
## encaramarse, "arriba": dónde acaban de pie encima}.
static func buscar(p: Personaje, d: Dictionary, frente: Vector3) -> Dictionary:
	var o := p.global_position
	var canto: float = d.canto_m
	var largo: float = float(d.radio_capsula_m) + ALCANCE
	var pared := {}
	for h in [canto + 0.05, canto * 0.7, canto * 0.4, 0.25]:
		var r := _rayo(p, o + Vector3.UP * h, o + Vector3.UP * h + frente * largo)
		if not r.is_empty():
			pared = r
			break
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
	# la pared no sigue por encima del canto
	var sobre := Vector3(o.x, t + 0.10, o.z)
	if not _rayo(p, sobre, sobre + frente * (largo + 0.15)).is_empty():
		return {}
	# el borde, justo por debajo del canto
	var bajo := Vector3(o.x, t - 0.04, o.z)
	var borde := _rayo(p, bajo, bajo + frente * (largo + 0.15))
	if borde.is_empty() or not vale(borde.collider) or absf(borde.normal.y) > 0.35:
		return {}
	n = Vector3(borde.normal.x, 0.0, borde.normal.z).normalized()
	var e := Vector3(borde.position.x, t, borde.position.z)
	var c := {"borde": e, "normal": n, "alto": alto}
	if not sigue(p, c):
		return {}
	var lado := n.cross(Vector3.UP)
	for s in [-1.0, 1.0]:
		if not _plano(p, e - n * DENTRO + lado * (s * ANCHO), t):
			return {}
	var arriba := e - n * float(d.arriba_m)
	if not _plano(p, arriba, t) or not cabe(p, arriba):
		return {}
	c.arriba = arriba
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
	return _plano(p, e - (c.normal as Vector3) * DENTRO, e.y)


## ¿Cabe la cápsula de "p" con los pies en "pies"? (un pelín más arriba, para que no cuente el suelo que pisa)
static func cabe(p: Personaje, pies: Vector3) -> bool:
	var forma := p._forma()
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forma.shape
	q.transform = Transform3D(forma.transform.basis, pies + Vector3.UP * 0.04 + forma.transform.origin)
	q.collision_mask = p.collision_mask
	q.exclude = [p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## ¿Se puede agarrar a esto? (lo que se mueve, no)
static func vale(cosa: Object) -> bool:
	return cosa != null and not (cosa is CharacterBody3D or cosa is RigidBody3D) \
		and not (cosa is Node and (cosa as Node).is_in_group(&"sin_agarre"))


# ¿hay suelo plano y quieto en "punto" a la altura "t"?
static func _plano(p: Personaje, punto: Vector3, t: float) -> bool:
	var r := _rayo(p, Vector3(punto.x, t + 0.25, punto.z), Vector3(punto.x, t - 0.10, punto.z))
	return not r.is_empty() and vale(r.collider) and r.normal.y > 0.8 and absf(r.position.y - t) < 0.06


static func _rayo(p: Personaje, desde: Vector3, hasta: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(desde, hasta, p.collision_mask, [p.get_rid()])
	return p.get_world_3d().direct_space_state.intersect_ray(q)
