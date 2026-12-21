extends AnimatableBody3D
## Una plataforma que se mueve sola y lleva encima a quien la pise. Dónde está depende solo de la hora del reloj de las
## plataformas (mecanismos.gd, su nodo padre), así que con la misma hora está en el mismo sitio en todos los equipos.
## El nodo se pone donde queda en reposo (la noria, en el eje de la rueda). Se choca con ella por todos lados y se agarra uno a sus
## cantos (grupo "plataformas_moviles": Bordillos); de no aplastar a nadie se encarga mecanismos.gd.
## Un péndulo puede llevar cuerdas: hijas del grupo "cuerdas", que también chocan y se inclinan con él.

enum Tipo {
	PENDULO,      ## cuelga de una cuerda de "largo" m y va "recorrido" m a cada lado, por "eje"
	VAIVEN,       ## "recorrido" m a cada lado, por "eje" (vale hacia arriba)
	NORIA,        ## da vueltas a "recorrido" m del nodo, sin inclinarse; por el lado de "eje" sube
	GIRO,         ## gira en el sitio alrededor de "eje"
	ESCONDIDA,    ## sale, se queda, tiembla para avisar y se mete "recorrido" m hacia "eje"
}

const FUERA := 0.55                 ## ESCONDIDA: parte del periodo que está fuera, quieta
const MOVERSE := 0.10               ## ESCONDIDA: parte del periodo que tarda en meterse, y en salir
const AVISO := 0.15                 ## ESCONDIDA: parte del periodo, al final de FUERA, que tiembla
const TEMBLOR := 0.03               ## m

@export var movimiento := Tipo.PENDULO
@export var eje := Vector3.RIGHT
@export var recorrido := 1.0
@export var periodo := 5.0
@export_range(0.0, 1.0) var fase := 0.0
@export var largo := 10.0
@export var cara := 0.1             ## m del centro a la cara de arriba, la que se pisa

var _reposo: Transform3D
var _cuerdas: Array[Node3D] = []
var _planta := Vector2.ONE          # medio ancho y medio fondo
var _redonda := false
@onready var _malla := get_node_or_null(^"Malla") as Node3D


func _ready() -> void:
	sync_to_physics = false
	_reposo = transform
	for n in get_children():
		if n.is_in_group(&"cuerdas"):
			_cuerdas.append(n)
		elif n is CollisionShape3D and (n as CollisionShape3D).shape is BoxShape3D:
			var lados := ((n as CollisionShape3D).shape as BoxShape3D).size
			_planta = Vector2(lados.x, lados.z) / 2.0
		elif n is CollisionShape3D and (n as CollisionShape3D).shape is CylinderShape3D:
			_redonda = true
			_planta = Vector2.ONE * ((n as CollisionShape3D).shape as CylinderShape3D).radius


## La altura (en el mundo) de la cara que se pisa.
func altura() -> float:
	return global_position.y + cara


## La de la cara de abajo.
func bajo() -> float:
	return global_position.y - cara


## Lo que hay, en llano, desde "punto" hasta el borde de la plataforma: negativo, si está encima o debajo de ella.
func a_su_borde(punto: Vector3) -> float:
	var q := to_local(punto)
	if _redonda:
		return Vector2(q.x, q.z).length() - _planta.x
	var d := Vector2(absf(q.x), absf(q.z)) - _planta
	return Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length() + minf(maxf(d.x, d.y), 0.0)


## Hacia dónde se sale antes de debajo de ella, en orden: direcciones en llano, con lo que falta para salir.
func salidas(punto: Vector3) -> Array:
	var q := to_local(punto)
	var todas := []
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		todas.append([global_basis * d, (_planta.x if d.x != 0.0 else _planta.y) - q.dot(d)])
	todas.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	return todas


## Dónde está a la hora "t" (s).
func sitio_en(t: float) -> Transform3D:
	var vuelta := fposmod(t / periodo + fase, 1.0)
	var a := vuelta * TAU
	match movimiento:
		Tipo.PENDULO:
			var inclina := _inclinacion(a)
			return _reposo.translated(eje * largo * sin(inclina) + Vector3.UP * largo * (1.0 - cos(inclina)))
		Tipo.VAIVEN:
			return _reposo.translated(eje * recorrido * sin(a))
		Tipo.NORIA:
			return _reposo.translated((eje * cos(a) + Vector3.UP * sin(a)) * recorrido)
		Tipo.GIRO:
			return Transform3D(Basis(eje.normalized(), a) * _reposo.basis, _reposo.origin)
		_:
			return _reposo.translated(eje * recorrido * _metida(vuelta))


func poner_en(t: float) -> void:
	transform = sitio_en(t)
	var vuelta := fposmod(t / periodo + fase, 1.0)
	for c in _cuerdas:
		c.basis = Basis(Vector3.UP.cross(eje).normalized(), -_inclinacion(vuelta * TAU))
	if _malla and movimiento == Tipo.ESCONDIDA:
		var avisa := vuelta > FUERA - AVISO and vuelta < FUERA
		_malla.position = Vector3.UP * TEMBLOR * sin(t * 60.0) if avisa else Vector3.ZERO


func _inclinacion(a: float) -> float:
	return asin(clampf(recorrido / largo, 0.0, 1.0)) * sin(a)


# 0, fuera del todo; 1, metida del todo
func _metida(vuelta: float) -> float:
	if vuelta < FUERA:
		return 0.0
	return smoothstep(FUERA, FUERA + MOVERSE, vuelta) - smoothstep(1.0 - MOVERSE, 1.0, vuelta)
