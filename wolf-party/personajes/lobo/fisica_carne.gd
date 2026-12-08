class_name FisicaCarne
extends SkeletonModifier3D
## Física de las nalgas del Lobo (huesos LeftGlute / RightGlute, lobo_v40). Cada una es una masa con un muelle amortiguado:
## con cada paso baja, rebota y, al parar, se queda temblando dos o tres veces. Traslada la carne (y la gira un poco). La
## prenda que lleva encima se mueve con ella: comparte los mismos huesos.
## Recorrido vertical al andar / trotar / correr: 2 / 3 / 4,5 cm, y 3,5 / 5,5 / 8 con las prendas que dejan las nalgas al aire
## (soltura 1,7: suspensorio, tanga e hilo). Más blanda que esto (3,5 Hz con 0,16)
## entra en resonancia con la carrera (3,3 pasos por segundo), se queda pegada a los topes y se ve a golpes.
## Va como hijo del Skeleton3D, igual que FisicaPaquete.

const HUESOS: Array[StringName] = [&"LeftGlute", &"RightGlute"]
const PASO := 1.0 / 120.0
const ACEL_MAX := 45.0      ## m/s²: lo que pase de aquí (el despegue de un salto) lo acompaña la carne; si no, va de tope a tope en un fotograma

@export_range(0.0, 2.0) var intensidad := 1.9       ## cuánto del movimiento del muelle llega a la carne (0 = quieta)
@export_range(0.0, 2.5) var soltura := 1.0          ## multiplica la intensidad y los topes: la prenda (LoboSkins.SOLTURA)
@export var frecuencia := 4.0                       ## Hz
@export_range(0.0, 1.0) var amortiguacion := 0.21
@export_group("Recorrido máximo (m)")
@export var vertical := 0.048
@export var lateral := 0.023
@export var fondo := 0.027

var desplazamiento: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      ## en los ejes de la cadera (m), para medir

var _p: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _v: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _obj: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _vobj: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _listo := false
var _ids: PackedInt32Array = []
var _cadera := -1
var _largo: PackedFloat32Array = []


## Vuelve al sitio de la animación (al aparecer o teletransportarse).
func reiniciar() -> void:
	_listo = false


func _preparar(sk: Skeleton3D) -> void:
	_cadera = sk.find_bone("Hips")
	for h in HUESOS:
		var i := sk.find_bone(h)
		if i >= 0:
			_ids.append(i)
			_largo.append(0.12)


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or delta <= 0.0:
		return
	if _cadera < 0:
		_preparar(sk)
	if _cadera < 0 or _ids.size() < 2:
		return
	var mundo := sk.get_global_transform_interpolated()      # la que se ve: con la de la física vibra a más de 60 fps
	var esc := mundo.basis.get_scale().x
	var padre := sk.get_bone_global_pose(_cadera)
	var q := (padre.basis * sk.get_bone_global_rest(_cadera).basis.inverse()).orthonormalized()
	var base := (mundo.basis * q).orthonormalized()
	var dt := minf(delta, 0.05)
	var n := ceili(dt / PASO)
	var s := dt / n
	var w := TAU * frecuencia
	for i in 2:
		var anim := padre * sk.get_bone_rest(_ids[i])
		var punta: Vector3 = anim * Vector3(0.0, _largo[i], 0.0)
		var objetivo := mundo * punta
		if not _listo or objetivo.distance_to(_p[i]) > 0.5 * esc:
			_p[i] = objetivo; _obj[i] = objetivo; _v[i] = Vector3.ZERO; _vobj[i] = Vector3.ZERO
		var vobj: Vector3 = (objetivo - _obj[i]) / dt
		var golpe: Vector3 = vobj - _vobj[i]
		var exceso := golpe - golpe.limit_length(ACEL_MAX * esc * dt)
		_v[i] += exceso; _vobj[i] += exceso
		_p[i] += exceso * dt; _obj[i] += exceso * dt
		for k in n:
			var t := float(k + 1) / n
			var acel := w * w * (_obj[i].lerp(objetivo, t) - _p[i]) + 2.0 * amortiguacion * w * (_vobj[i].lerp(vobj, t) - _v[i])
			_v[i] += acel * s
			_p[i] += _v[i] * s
		_obj[i] = objetivo
		_vobj[i] = vobj
		var off: Vector3 = base.inverse() * (_p[i] - objetivo) / esc * intensidad * soltura
		off = Vector3(_suave(off.x, lateral * soltura), _suave(off.y, vertical * soltura), _suave(off.z, fondo * soltura))
		desplazamiento[i] = off
		var off_sk := q * off
		var giro := Quaternion((punta - anim.origin).normalized(), (punta + off_sk * 0.5 - anim.origin).normalized())
		var local := padre.affine_inverse() * Transform3D(Basis(giro) * anim.basis.orthonormalized(), anim.origin + off_sk * 0.75)
		sk.set_bone_pose_position(_ids[i], local.origin)
		sk.set_bone_pose_rotation(_ids[i], local.basis.get_rotation_quaternion())
	_listo = true


static func _suave(x: float, l: float) -> float:
	return l * tanh(x / l) if l > 0.0 else 0.0
