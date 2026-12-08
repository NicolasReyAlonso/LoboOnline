class_name FisicaPaquete
extends SkeletonModifier3D
## Física del paquete del Lobo (huesos Package1 -> Package2, lobo_v39). Cada hueso lleva una masa en su punta unida con
## un muelle amortiguado al sitio donde la pondría la animación: se retrasa con la inercia, cae con peso y rebota en
## cada pisada y al aterrizar. La masa de abajo cuelga de la de arriba (se mueve más y más tarde), se estira y se
## aplasta, y los muslos la apartan. Se añade como hijo del Skeleton3D:  esqueleto.add_child(FisicaPaquete.new())

@export_group("Muelle (arriba, abajo)")
@export var frecuencia := Vector2(3.4, 2.7)      ## Hz: más baja = más pesado
@export var amortiguacion := Vector2(0.27, 0.19) ## 0 = rebota sin parar, 1 = no rebota
@export var peso := 0.85                          ## cuánto tira la inercia (1 = física; menos = más calmado)
@export_group("Recorrido máximo (m)")
@export var lateral := Vector2(0.022, 0.044)
@export var abajo := Vector2(0.018, 0.034)
@export var arriba := Vector2(0.018, 0.034)
@export var fuera := Vector2(0.020, 0.038)       ## separándose del cuerpo
@export var dentro := Vector2(0.006, 0.012)      ## hacia el cuerpo: casi nada
@export_group("Muslos")
@export var radio_muslo := 0.115
@export var radio_masa := 0.045
@export_group("Forma")
@export_range(0.0, 1.0) var traslacion := 0.55   ## parte del desplazamiento que mueve la raíz del hueso (el resto lo gira)
@export var estiramiento := 0.5                  ## aplastar y estirar la masa de abajo

const HUESOS := ["Package1", "Package2"]
const LARGO := [0.0820, 0.0743]                  # m (pipeline/rig_juego.py)
const PASO := 1.0 / 240.0

var desplazamiento := [Vector3.ZERO, Vector3.ZERO]  ## actual de cada masa, en ejes de la cadera (para depurar)
var _p := [Vector3.ZERO, Vector3.ZERO]
var _v := [Vector3.ZERO, Vector3.ZERO]
var _obj := [Vector3.ZERO, Vector3.ZERO]
var _vobj := [Vector3.ZERO, Vector3.ZERO]
var _listo := [false, false]


## Olvida la inercia (al teletransportar el personaje).
func reiniciar() -> void:
	_listo = [false, false]


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or delta <= 0.0:
		return
	var cadera := sk.find_bone("Hips")
	if cadera < 0 or sk.find_bone(HUESOS[0]) < 0:
		return
	var mundo := sk.get_global_transform_interpolated()      # la que se ve: con la de la física vibra a más de 60 fps
	var esc := mundo.basis.get_scale().x
	# ejes de la cadera: X = izquierda del personaje, Y = arriba, Z = delante (en reposo coinciden con el modelo)
	var q := (sk.get_bone_global_pose(cadera).basis * sk.get_bone_global_rest(cadera).basis.inverse()).orthonormalized()
	var muslos := []
	for lado in ["Left", "Right"]:
		var a := sk.find_bone(lado + "UpperLeg")
		var b := sk.find_bone(lado + "LowerLeg")
		muslos.append([mundo * sk.get_bone_global_pose(a).origin, mundo * sk.get_bone_global_pose(b).origin])
	for i in 2:
		var h := sk.find_bone(HUESOS[i])
		var padre := sk.get_bone_global_pose(sk.get_bone_parent(h))
		var anim := padre * sk.get_bone_rest(h)
		var punta: Vector3 = anim * Vector3(0, LARGO[i], 0)
		var objetivo := mundo * punta
		if not _listo[i] or objetivo.distance_to(_p[i]) > 0.5 * esc:
			_p[i] = objetivo; _obj[i] = objetivo; _v[i] = Vector3.ZERO; _vobj[i] = Vector3.ZERO; _listo[i] = true
		var dt := minf(delta, 0.05)
		var vobj: Vector3 = (objetivo - _obj[i]) / dt
		var n := ceili(dt / PASO)
		var s := dt / n
		var w: float = TAU * frecuencia[i]
		var d: float = amortiguacion[i]
		var a_obj: Vector3 = (vobj - _vobj[i]) / dt       # aceleración del cuerpo: "peso" la exagera
		for k in n:
			var t := float(k + 1) / n
			var o: Vector3 = _obj[i].lerp(objetivo, t)
			var vo: Vector3 = _vobj[i].lerp(vobj, t)
			var acel: Vector3 = w * w * (o - _p[i]) + 2.0 * d * w * (vo - _v[i]) - a_obj * (peso - 1.0)
			_v[i] += acel * s
			_p[i] += _v[i] * s
		_obj[i] = objetivo
		_vobj[i] = vobj
		for m in muslos:
			var cerca := Geometry3D.get_closest_point_to_segment(_p[i], m[0], m[1])
			var fuera_de: Vector3 = _p[i] - cerca
			var minimo := (radio_muslo + radio_masa) * esc
			var dist := fuera_de.length()
			if dist < minimo and dist > 1e-5:
				var nrm := fuera_de / dist
				_p[i] += nrm * (minimo - dist)
				var vn: float = (_v[i] - vobj).dot(nrm)
				if vn < 0.0:
					_v[i] -= nrm * vn
		# recorrido: límites suaves por eje, en los ejes de la cadera
		var base := mundo.basis * q
		var off: Vector3 = base.orthonormalized().inverse() * (_p[i] - objetivo) / esc
		var lim := Vector3(
			_suave(off.x, lateral[i], lateral[i]),
			_suave(off.y, arriba[i], abajo[i]),
			_suave(off.z, fuera[i], dentro[i]))
		# el estado tampoco se aleja sin fin más allá del límite
		var tope := Vector3(clampf(off.x, -2.0 * lateral[i], 2.0 * lateral[i]), clampf(off.y, -2.0 * abajo[i], 2.0 * arriba[i]),
			clampf(off.z, -2.0 * dentro[i], 2.0 * fuera[i]))
		if not tope.is_equal_approx(off):
			_p[i] = objetivo + base.orthonormalized() * tope * esc
		desplazamiento[i] = lim
		var off_sk: Vector3 = q * lim
		var cabeza: Vector3 = anim.origin + off_sk * traslacion
		var dir_anim: Vector3 = (punta - anim.origin).normalized()
		var hacia: Vector3 = punta + off_sk - cabeza
		var giro := Quaternion(dir_anim, hacia.normalized())
		var global := Transform3D(Basis(giro) * anim.basis.orthonormalized(), cabeza)
		var local := padre.affine_inverse() * global
		sk.set_bone_pose_position(h, local.origin)
		sk.set_bone_pose_rotation(h, local.basis.get_rotation_quaternion())
		if i == 1:
			var e := clampf(1.0 + (hacia.length() / LARGO[i] - 1.0) * 0.6 * estiramiento, 0.90, 1.10)
			sk.set_bone_pose_scale(h, Vector3(1.0 / sqrt(e), e, 1.0 / sqrt(e)))


## Lineal cerca de cero y asintótica a +mas / -menos.
static func _suave(x: float, mas: float, menos: float) -> float:
	var l := mas if x > 0.0 else menos
	return l * tanh(x / l) if l > 0.0 else 0.0
