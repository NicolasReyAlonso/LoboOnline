class_name Veneno
extends Node3D
## Veneno de la poción verde de la bruja: quita "danio" de vida repartido en "dura_s" segundos, un poco cada segundo, y
## puede matar (la muerte cuenta como de "autor"). Otra dosis no se suma: vuelve a contar desde el principio. Lo quita la
## poción azul, bebida o lanzada (efecto &"quitar_veneno"). Con el escudo de Baltasar puesto no entra.
##
## Lo lleva cualquiera que tenga una variable "veneno" y perder_por_veneno() (Personaje y Diana), como el escudo. En red
## está en todos los equipos (se pone y se quita con Personaje.recibir_efecto), pero la vida solo la quita el servidor.

const COLOR := Color(0.36, 0.85, 0.20)
const CADA_S := 1.0                   ## s entre un mordisco y el siguiente

var quien: Node3D
var autor: Node                       ## (servidor) quien lo ha envenenado
var danio := 30.0                     ## en total
var dura_s := 15.0
var tiempo := 0.0                     ## s que lleva de esta dosis
var _dados := 0                       # mordiscos de esta dosis
var _fuera := false


## Envenena a "a"; si ya lo estaba, la dosis nueva sustituye a la que llevaba.
static func poner(a: Node3D, segundos: float, cuanto: float, de: Node = null) -> Veneno:
	var v: Veneno = a.veneno
	if v == null:
		v = Veneno.new()
		v.name = "Veneno"
		v.quien = a
		a.veneno = v
		a.add_child(v)
	v.dura_s = maxf(segundos, CADA_S)
	v.danio = cuanto
	v.autor = de
	v.tiempo = 0.0
	v._dados = 0
	return v


## Lo que le queda (s).
func queda() -> float:
	return maxf(dura_s - tiempo, 0.0)


func quitar() -> void:
	if _fuera:
		return
	_fuera = true
	if is_instance_valid(quien) and quien.veneno == self:
		quien.veneno = null
	queue_free()


func _ready() -> void:
	var b := burbujas(0.5)
	b.position.y = 0.9
	add_child(b)


func _physics_process(delta: float) -> void:
	if _fuera:
		return
	tiempo += delta
	var cuantos := maxi(roundi(dura_s / CADA_S), 1)
	var tocan := mini(floori(tiempo / CADA_S + 0.001), cuantos)
	while _dados < tocan and not _fuera:        # si lo mata, quien lo lleva lo quita
		_dados += 1
		if multiplayer.is_server():
			quien.perder_por_veneno(danio / cuantos, autor if is_instance_valid(autor) else null)
	if tiempo >= dura_s + 0.001:
		quitar()


## Burbujas verdes que suben en una bola de "radio" m. "de_golpe": una sola nube (al romperse la poción).
static func burbujas(radio: float, de_golpe := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.local_coords = false
	p.amount = 60 if de_golpe else 26
	p.lifetime = 1.6 if de_golpe else 1.2
	p.one_shot = de_golpe
	p.explosiveness = 0.85 if de_golpe else 0.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radio
	p.direction = Vector3.UP
	p.spread = 30.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0, 0.3, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var desvanece := Gradient.new()
	desvanece.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	desvanece.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.0)])
	p.color_ramp = desvanece
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = COLOR
	var bola := SphereMesh.new()
	bola.radius = 0.05
	bola.height = 0.10
	bola.radial_segments = 10
	bola.rings = 5
	bola.material = m
	p.mesh = bola
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = true
	return p
