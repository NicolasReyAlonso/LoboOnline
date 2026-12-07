class_name Mareo
extends RefCounted
## La animación de aturdido (bucle) de quien no la trae en su .glb: se hace al cargar a partir de una pose suya (la de
## reposo, o la de llevar un arma). Las rodillas ceden y la cadera, el tronco y la cabeza dan vueltas, cada uno un poco
## después que el anterior, con los pies clavados en el suelo y los brazos colgando, o una mano en la cabeza.
##
## Vale para cualquier esqueleto humanoide de Godot que mire a +Z:
##   lib.add_animation(&"aturdido", Mareo.crear(anim_player.get_animation(&"reposo"), esqueleto, {"encorva": 20.0}))

## Lo que se puede cambiar en cada personaje. Ángulos en grados y distancias en m.
const ESTILO := {
	"periodo": 1.8,            ## s que tarda en dar una vuelta
	"baja": 0.055,             ## lo que ceden las rodillas
	"abre": 0.03,              ## lo que separa cada pie
	"vaiven": 0.035,           ## lo que se va la cadera a los lados (la mitad adelante y atrás)
	"cadera": 5.0,
	"encorva": 12.0,           ## tronco vencido hacia delante, fijo
	"tronco": 9.0,             ## vueltas del tronco
	"cuelga": 10.0,            ## cabeza vencida hacia delante, fija
	"cabeza": 17.0,            ## vueltas de la cabeza
	"brazos": 13.0,            ## lo que se balancean. 0: van pegados al tronco (con un arma en las manos)
	"separa": 6.0,             ## lo que se apartan del cuerpo
	"codos": 8.0,
	"boca": 0.0,
	"orejas": 0.0,             ## gachas, si tiene
	"mano": "",                ## "Left" o "Right": se la lleva a la cabeza
	"donde": Vector3(0.07, 0.10, 0.12),    ## la muñeca, respecto al hueso Head: hacia ese lado, arriba y delante
	"dedos": Vector3(-0.5, 0.75, 0.1),     ## hacia dónde apuntan: hacia fuera por ese lado, arriba y delante
	"palma": Vector3(-0.5, 0.0, -0.8),     ## hacia dónde mira la palma, igual
	"codo": Vector3(0.6, -0.8, 0.5),       ## hacia dónde va el codo, igual
}
const PASOS := 48

var _sk: Skeleton3D
var _e: Dictionary
var _base := {}                # hueso -> Transform3D local en la pose de la que se parte
var _parte := {}               # hueso -> Transform3D global en esa pose
var _l := {}                   # hueso -> Transform3D local de ahora


static func crear(desde: Animation, esqueleto: Skeleton3D, estilo := {}) -> Animation:
	var m := Mareo.new()
	m._sk = esqueleto
	m._e = ESTILO.merged(estilo, true)
	return m._hacer(desde)


func _hacer(desde: Animation) -> Animation:
	for b in _sk.get_bone_count():
		_base[b] = _sk.get_bone_rest(b)
	var ruta := ""
	var con_pista := {}
	for i in desde.get_track_count():
		var p := desde.track_get_path(i)
		var b := _sk.find_bone(p.get_concatenated_subnames())
		if b < 0:
			continue
		ruta = String(p.get_concatenated_names())
		con_pista[b] = true
		var t: Transform3D = _base[b]
		match desde.track_get_type(i):
			Animation.TYPE_ROTATION_3D: t.basis = Basis(desde.rotation_track_interpolate(i, 0.0))
			Animation.TYPE_POSITION_3D: t.origin = desde.position_track_interpolate(i, 0.0)
		_base[b] = t
	_l = _base.duplicate()
	for b in _sk.get_bone_count():
		_parte[b] = _global(b)

	var n := Animation.new()
	n.length = _e.periodo
	n.loop_mode = Animation.LOOP_LINEAR
	n.step = _e.periodo / PASOS
	var giros := {}
	var sitios := {}
	for k in PASOS + 1:
		_l = _base.duplicate()
		_pose(TAU * k / PASOS)
		if k == 0:
			for b in _sk.get_bone_count():
				if con_pista.has(b) or not (_l[b] as Transform3D).is_equal_approx(_base[b]):
					giros[b] = n.add_track(Animation.TYPE_ROTATION_3D)
					n.track_set_path(giros[b], NodePath("%s:%s" % [ruta, _sk.get_bone_name(b)]))
					if con_pista.has(b) or b == _hueso("Hips"):
						sitios[b] = n.add_track(Animation.TYPE_POSITION_3D)
						n.track_set_path(sitios[b], NodePath("%s:%s" % [ruta, _sk.get_bone_name(b)]))
		var t: float = _e.periodo * k / PASOS
		for b in giros:
			n.rotation_track_insert_key(giros[b], t, (_l[b] as Transform3D).basis.get_rotation_quaternion())
		for b in sitios:
			n.position_track_insert_key(sitios[b], t, (_l[b] as Transform3D).origin)
	return n


# --- huesos --------------------------------------------------------------------------------------------------------

func _hueso(nombre: String) -> int:
	return _sk.find_bone(nombre)


func _global(b: int) -> Transform3D:
	var t: Transform3D = _l[b]
	var p := _sk.get_bone_parent(b)
	while p >= 0:
		t = (_l[p] as Transform3D) * t
		p = _sk.get_bone_parent(p)
	return t


func _poner_giro(b: int, global: Basis) -> void:
	var p := _sk.get_bone_parent(b)
	var padre := _global(p).basis.orthonormalized() if p >= 0 else Basis.IDENTITY
	_l[b] = Transform3D((padre.inverse() * global).orthonormalized(), (_l[b] as Transform3D).origin)


# gira un hueso (y lo que cuelga de él) alrededor de los ejes del personaje: x + = hacia delante, z + = hacia su derecha
func _girar(nombre: String, x: float, z: float, y := 0.0) -> void:
	var b := _hueso(nombre)
	if b >= 0:
		_poner_giro(b, _giro(x, z, y) * _global(b).basis.orthonormalized())


static func _giro(x: float, z: float, y := 0.0) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(y)) * Basis(Vector3.BACK, deg_to_rad(z)) * Basis(Vector3.RIGHT, deg_to_rad(x))


static func _marco(a: Vector3, normal: Vector3) -> Basis:
	var y := a.normalized()
	var x := normal.cross(y).normalized()
	return Basis(x, y, x.cross(y))


# dobla dos huesos para que la punta llegue a "meta", con la articulación hacia "polo". Los giros parten de la pose "de"
func _doblar(b1: int, b2: int, b3: int, meta: Vector3, polo: Vector3, de: Dictionary, polo_de: Vector3) -> void:
	var h: Vector3 = _global(b1).origin
	var h0: Vector3 = de[b1].origin
	var k0: Vector3 = de[b2].origin
	var a0: Vector3 = de[b3].origin
	var l1 := h0.distance_to(k0)
	var l2 := k0.distance_to(a0)
	var d := meta - h
	var largo := clampf(d.length(), absf(l1 - l2) + 0.001, (l1 + l2) * 0.999)
	var eje := d.normalized()
	var lado := (polo - eje * polo.dot(eje)).normalized()
	var c := (l1 * l1 + largo * largo - l2 * l2) / (2.0 * l1 * largo)
	var k := h + eje * l1 * c + lado * l1 * sqrt(maxf(1.0 - c * c, 0.0))
	var a := h + eje * largo
	var n := eje.cross(lado)
	var n0 := (a0 - h0).cross(polo_de)
	_poner_giro(b1, _marco(k - h, n) * _marco(k0 - h0, n0).inverse() * (de[b1].basis as Basis).orthonormalized())
	_poner_giro(b2, _marco(a - k, n) * _marco(a0 - k0, n0).inverse() * (de[b2].basis as Basis).orthonormalized())


# --- la pose en el momento "a" de la vuelta (0 a TAU) ----------------------------------------------------------------

func _pose(a: float) -> void:
	var cadera := _hueso("Hips")
	var t: Transform3D = _parte[cadera]
	t.origin += Vector3(_e.vaiven * sin(a), -_e.baja + 0.2 * _e.baja * sin(2.0 * a), 0.5 * _e.vaiven * cos(a))
	t.basis = _giro(_e.cadera * cos(a), -_e.cadera * sin(a), _e.cadera * sin(a + 1.0)) * t.basis.orthonormalized()
	var p := _sk.get_bone_parent(cadera)
	_l[cadera] = _global(p).affine_inverse() * t if p >= 0 else t

	for nombre in ["Spine", "Chest", "UpperChest"]:
		_girar(nombre, (_e.encorva + _e.tronco * cos(a - 0.6)) / 3.0, -_e.tronco * sin(a - 0.6) / 3.0)
	_girar("Neck", 0.4 * _e.cuelga + 0.3 * _e.cabeza * cos(a - 1.1), -0.3 * _e.cabeza * sin(a - 1.1))
	_girar("Head", 0.6 * _e.cuelga + 0.7 * _e.cabeza * cos(a - 1.4), -0.7 * _e.cabeza * sin(a - 1.4), 0.3 * _e.cabeza * sin(a - 2.0))
	if _e.boca > 0.0:
		_girar("Jaw", _e.boca * (1.0 + 0.25 * sin(a - 1.8)), 0.0)

	for s: float in [1.0, -1.0]:                              # +X es la izquierda del personaje
		var l := "Left" if s > 0.0 else "Right"
		_pierna(l, s)
		_brazo(l, s, a)
		if _e.orejas != 0.0:
			_girar(l + "Ear", 0.0, -s * _e.orejas + 5.0 * sin(a - 2.2))


func _pierna(l: String, s: float) -> void:
	var pie := _hueso(l + "Foot")
	var abierto := Basis(Vector3.UP, s * _e.abre * 2.0)
	var polo: Vector3 = _parte[pie].basis.y                   # las rodillas, hacia donde apuntan los pies
	polo = Vector3(polo.x, 0.0, polo.z).normalized() if Vector2(polo.x, polo.z).length() > 0.1 else Vector3.BACK
	_doblar(_hueso(l + "UpperLeg"), _hueso(l + "LowerLeg"), pie, _parte[pie].origin + Vector3(s * _e.abre, 0.0, 0.0),
		abierto * polo, _parte, polo)
	_poner_giro(pie, abierto * (_parte[pie].basis as Basis).orthonormalized())


func _brazo(l: String, s: float, a: float) -> void:
	if _e.mano == l:
		_mano_a_la_cabeza(l, s)
		return
	if _e.brazos == 0.0:
		return
	# cuelgan: se quitan de encima casi toda la inclinación del tronco y van por detrás del vaivén
	var pecho := _giro(_e.encorva + _e.cadera * cos(a) + _e.tronco * cos(a - 0.6), -_e.cadera * sin(a) - _e.tronco * sin(a - 0.6))
	var b := _hueso(l + "UpperArm")
	var suelto := Basis.IDENTITY.slerp(pecho.inverse(), 0.85)
	var balanceo := _giro(-_e.brazos * cos(a - 1.5 - 0.4 * s) - 4.0, s * _e.separa + 0.7 * _e.brazos * sin(a - 1.5))
	_poner_giro(b, balanceo * suelto * _global(b).basis.orthonormalized())
	_girar(l + "LowerArm", -_e.codos * (1.0 + 0.6 * sin(a - 2.0 - s)), 0.0)


func _mano_a_la_cabeza(l: String, s: float) -> void:
	var lado := func(v: Vector3) -> Vector3: return Vector3(v.x * s, v.y, v.z)
	var h := _hueso("Head")
	var giro: Basis = _global(h).basis.orthonormalized() * _sk.get_bone_global_rest(h).basis.orthonormalized().inverse()
	var reposo := {}
	var huesos := [_hueso(l + "UpperArm"), _hueso(l + "LowerArm"), _hueso(l + "Hand")]
	for b in huesos:
		reposo[b] = _sk.get_bone_global_rest(b)               # en T: el codo apunta hacia atrás
	_doblar(huesos[0], huesos[1], huesos[2], _global(h).origin + giro * lado.call(_e.donde), lado.call(_e.codo), reposo, Vector3.FORWARD)
	# en T los dedos apuntan al lado y la palma mira al suelo
	var dedos: Vector3 = giro * lado.call(_e.dedos).normalized()
	var palma: Vector3 = giro * lado.call(_e.palma)
	_poner_giro(huesos[2], _marco(dedos, palma) * _marco(Vector3(s, 0.0, 0.0), Vector3.DOWN).inverse() * (reposo[huesos[2]].basis as Basis).orthonormalized())
