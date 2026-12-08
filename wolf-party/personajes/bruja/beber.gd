extends Mareo
## La animación de beberse una poción, que el .glb no trae: la mano derecha sube con la botella hasta la boca, la empina
## mientras la cabeza se echa atrás, y vuelve. Se hace al cargar sobre la pose de reposo, con los brazos resueltos por Mareo;
## los dedos salen de una pose en la que ya tiene una botella agarrada.

const DURA := 1.5
const LLEGA := 0.40                  ## s: la botella en los labios
const DEJA := 1.10                   ## s: la aparta
const BOCA := Vector3(0.0, -0.04, 0.115)      ## respecto al hueso Head
const CUELLO := 0.105                ## m del agarre a la boca de la botella

var _agarre := {}                    # hueso de los dedos -> giro
var _punto := Vector3.ZERO           # agarre y eje de la botella en la pose de reposo del esqueleto
var _eje := Vector3.BACK


## "agarrando": un clip en cuyo instante "t" la mano derecha coge la botella. "punto" y "eje": dónde va la botella con el
## esqueleto en T.
static func hacer(desde: Animation, agarrando: Animation, t: float, esqueleto: Skeleton3D, punto: Vector3, eje: Vector3) -> Animation:
	var m := new()
	m._sk = esqueleto
	m._e = ESTILO.merged({"periodo": DURA}, true)
	m._punto = punto
	m._eje = eje.normalized()
	for i in agarrando.get_track_count():
		var b := esqueleto.find_bone(agarrando.track_get_path(i).get_concatenated_subnames())
		if b >= 0 and agarrando.track_get_type(i) == Animation.TYPE_ROTATION_3D and _cuelga_de(esqueleto, b, "RightHand"):
			m._agarre[b] = agarrando.rotation_track_interpolate(i, t)
	var n: Animation = m._hacer(desde)
	n.loop_mode = Animation.LOOP_NONE
	return n


static func _cuelga_de(sk: Skeleton3D, b: int, nombre: String) -> bool:
	b = sk.get_bone_parent(b)
	while b >= 0:
		if sk.get_bone_name(b) == nombre:
			return true
		b = sk.get_bone_parent(b)
	return false


func _pose(a: float) -> void:
	var t := a / TAU * DURA
	var sube := smoothstep(0.0, LLEGA, t) * (1.0 - smoothstep(DEJA, DURA, t))
	var empina := smoothstep(LLEGA - 0.08, LLEGA + 0.22, t) * (1.0 - smoothstep(DEJA - 0.12, DEJA + 0.12, t))
	_girar("Neck", -7.0 * empina, 0.0)
	_girar("Head", -15.0 * empina + 4.0 * sube * (1.0 - empina), 0.0)
	var huesos := [_hueso("RightUpperArm"), _hueso("RightLowerArm"), _hueso("RightHand")]
	var reposo := {}
	for b in huesos:
		reposo[b] = _sk.get_bone_global_rest(b)
	var antes := {}
	for b in huesos:
		antes[b] = (_l[b] as Transform3D).basis.get_rotation_quaternion()
	var h := _hueso("Head")
	var giro: Basis = _global(h).basis.orthonormalized() * _sk.get_bone_global_rest(h).basis.orthonormalized().inverse()
	var boca: Vector3 = _global(h).origin + giro * BOCA
	# la botella apunta a la boca desde delante: derecha al llegar y empinada al beber
	var alto := lerpf(0.75, -0.12, empina)
	var hacia := (giro * Vector3(0.10, alto, -sqrt(maxf(1.0 - alto * alto, 0.0)))).normalized()
	var mano := _marco(hacia, giro * Vector3(0.85, 0.15, 0.15)) * _marco(_eje, Vector3.LEFT).inverse()
	var muneca: Vector3 = boca - hacia * CUELLO - mano * (_punto - reposo[huesos[2]].origin)
	_doblar(huesos[0], huesos[1], huesos[2], muneca, Vector3(-0.75, -0.75, 0.25), reposo, Vector3.FORWARD)
	_poner_giro(huesos[2], mano * (reposo[huesos[2]].basis as Basis).orthonormalized())
	for b in huesos:
		var q := (_l[b] as Transform3D).basis.get_rotation_quaternion()
		_l[b] = Transform3D(Basis((antes[b] as Quaternion).slerp(q, sube)), (_l[b] as Transform3D).origin)
	for b in _agarre:
		var q := (_l[b] as Transform3D).basis.get_rotation_quaternion()
		_l[b] = Transform3D(Basis(q.slerp(_agarre[b], smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(DURA - 0.2, DURA, t)))), (_l[b] as Transform3D).origin)
