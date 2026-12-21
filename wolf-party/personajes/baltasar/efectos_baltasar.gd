class_name EfectosBaltasar
extends RefCounted
## Los efectos de Baltasar:
##   - Estela del bastón: una cinta dorada con el borde morado detrás de la cabeza del bastón mientras barre (BARRE: el tramo
##     de cada golpe en que la cabeza va a más de 18 m/s; medido con el bastón en la mano). Es una Efectos.Estela.
##   - Golpe: chispazo dorado y morado en cada uno al que da (más grande cuanto más lejos va el combo).
##   - El escudo volando hacia el aliado: un escudito de oro con el fondo morado que da vueltas, con una luz y una cola de
##     chispas, y al llegar (o al ponérselo él mismo) un destello: dos aros que se abren y chispas que suben.
## Los colores son los del escudo (comun/escudo.gdshader).
##
## Lo pone Baltasar: la estela en _preparar_modelo, golpe() en _dar y el vuelo en _soltar_escudo (en todos los equipos).

const BARRE := {"bastonazo": [0.26, 0.46], "bastonazo_vuelta": [0.13, 0.35]}      ## s de cada golpe
const VIDA := 0.24
const ORO := Color(1.0, 0.66, 0.16)
const NUCLEO := Color(1.0, 0.94, 0.70)
const MORADO := Color(0.55, 0.24, 0.85)
# en el bastón (modelo: de pie, el origen en la punta de abajo y la cabeza arriba, a 1,86 m)
const CABEZA := Vector3(0.0, 1.84, 0.0)
const BASE := Vector3(0.0, 0.95, 0.0)
const LADO_ESCUDO := 0.36             ## m del escudito que vuela


static func poner_estela(b: Baltasar) -> Efectos.Estela:
	var e := Efectos.Estela.new(b, b.montaje.baston, CABEZA, BASE, func() -> bool:
		var tramo: Array = BARRE.get(b.accion, [])
		return not tramo.is_empty() and b._t >= tramo[0] and b._t <= tramo[1] and b.modelo.is_visible_in_tree(),
		NUCLEO, MORADO, VIDA, "EstelaBaston")
	b.add_child(e)
	return e


## El bastonazo "cual" (1 a 3) ha llegado: un chispazo en cada uno al que da.
static func golpe(b: Baltasar, cual: int, frente: Vector3, alcanzados: Array) -> void:
	var donde := b.get_parent()
	if donde == null or not b.modelo.is_visible_in_tree():
		return
	for quien in alcanzados:
		if quien is Node3D and is_instance_valid(quien):
			var pos := (quien as Node3D).global_position + Vector3.UP * 1.0 - frente * 0.2
			Efectos.chispazo(donde, pos, frente, ORO if cual == 1 else ORO.lerp(MORADO, 0.35), "ChispazoBaston",
				[1.0, 1.35, 1.8][cual - 1])


## El escudito que va de "desde" hasta "a" (lo mueve Baltasar). Al acabar hay que llamar a llegar().
static func vuelo(donde: Node, desde: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "EscudoVolando"
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	donde.add_child(n)
	n.global_position = desde
	var escudo := MeshInstance3D.new()
	escudo.name = "Escudito"
	var plano := QuadMesh.new()
	plano.size = Vector2.ONE * LADO_ESCUDO
	escudo.mesh = plano
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = textura_escudo()
	escudo.material_override = m
	escudo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(escudo)
	var luz := OmniLight3D.new()
	luz.light_color = ORO
	luz.light_energy = 1.4
	luz.omni_range = 2.4
	luz.shadow_enabled = false
	n.add_child(luz)
	var cola := Efectos.particulas(40, 0.45, ORO, 0.03, 0.07)
	cola.name = "Cola"
	cola.one_shot = false
	cola.explosiveness = 0.0
	cola.spread = 180.0
	cola.initial_velocity_min = 0.1
	cola.initial_velocity_max = 0.5
	cola.gravity = Vector3(0, -0.8, 0)
	cola.color_ramp = _rampa([[0.0, NUCLEO], [0.35, ORO], [1.0, Color(MORADO, 0.0)]])
	n.add_child(cola)
	# late y se balancea un poco mientras vuela
	var t := escudo.create_tween().set_loops()
	t.tween_property(escudo, "scale", Vector3.ONE * 1.12, 0.14)
	t.tween_property(escudo, "scale", Vector3.ONE * 0.94, 0.14)
	return n


## El escudito ha llegado (o se lo pone él): lo quita y deja el destello en "pos".
static func llegar(vuelo_: Node3D, donde: Node, pos: Vector3) -> void:
	if is_instance_valid(vuelo_):
		var cola := vuelo_.get_node_or_null(^"Cola") as CPUParticles3D
		if cola:                       # la cola se queda apagándose donde estaba
			cola.emitting = false
			cola.reparent(donde, true)
			Efectos.irse(cola, 0.5)
		vuelo_.queue_free()
	destello(donde, pos)


## Dos aros que se abren y chispas doradas que suben, en "pos" (el pecho de quien recibe el escudo).
static func destello(donde: Node, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "DestelloEscudo"
	donde.add_child(n)
	n.global_position = pos
	Efectos.aro(n, ORO, 0.5, 3.2, 0.35)
	Efectos.aro(n, MORADO, 0.4, 2.4, 0.45)
	var chispas := Efectos.particulas(26, 0.7, ORO, 0.03, 0.06)
	chispas.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	chispas.emission_sphere_radius = 0.45
	chispas.direction = Vector3.UP
	chispas.spread = 25.0
	chispas.initial_velocity_min = 0.6
	chispas.initial_velocity_max = 1.6
	chispas.gravity = Vector3.ZERO
	chispas.color_ramp = _rampa([[0.0, NUCLEO], [0.5, ORO], [1.0, Color(MORADO, 0.0)]])
	n.add_child(chispas)
	Efectos.irse(n, 0.9)
	return n


static func _rampa(puntos: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(puntos.map(func(p): return p[0]))
	g.colors = PackedColorArray(puntos.map(func(p): return p[1]))
	return g


static var _escudo: Texture2D


## Un escudo de heráldica (128 x 128): borde de oro, fondo morado, una estrella de oro en medio y un halo.
static func textura_escudo() -> Texture2D:
	if _escudo:
		return _escudo
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / n * 2.0 - Vector2.ONE       # -1 a 1, y hacia abajo
			var d := _dentro_escudo(p * 1.25)            # > 0 dentro, en unidades de la textura
			var halo := clampf(1.0 - p.length(), 0.0, 1.0)
			var c := Color(ORO, halo * halo * 0.5)
			if d > 0.0:
				var borde := d < 0.11
				var estrella := _estrella(p * 1.25 - Vector2(0.0, -0.08), 0.42)
				var fondo := MORADO.darkened(0.25).lerp(MORADO, clampf(-p.y, 0.0, 1.0))
				c = ORO.lightened(0.2) if borde else (ORO.lightened(0.35) if estrella else fondo)
				c.a = clampf(d * n * 0.5, 0.0, 1.0)
				c = Color(ORO, halo * halo * 0.5).blend(c)
			img.set_pixel(x, y, c)
	_escudo = ImageTexture.create_from_image(img)
	return _escudo


# el escudo: recto por arriba y en punta por abajo. > 0 dentro
static func _dentro_escudo(p: Vector2) -> float:
	var ancho := 0.72 if p.y < 0.05 else 0.72 * sqrt(maxf(1.0 - pow((p.y - 0.05) / 0.85, 2.0), 0.0))
	return minf(minf(ancho - absf(p.x), p.y + 0.72), 0.9 - p.y)


static func _estrella(p: Vector2, r: float) -> bool:
	var ang := atan2(p.x, -p.y)
	var k := absf(fposmod(ang / TAU * 5.0, 1.0) - 0.5) * 2.0
	return p.length() < r * lerpf(0.42, 1.0, pow(k, 1.6))
