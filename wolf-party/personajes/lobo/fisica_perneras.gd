class_name FisicaPerneras
extends SkeletonModifier3D
## Física de las perneras anchas del Lobo (bóxer ancho, lobo_v40): cuatro tiras de tela por pierna (huesos HemFront,
## HemOuter, HemBack y HemInner de cada lado, hijos del muslo). Cada una lleva una masa en el bajo: se retrasa con la
## inercia, cuelga por su peso cuando el muslo sube y el aire la echa atrás al correr. El recorrido se limita respecto al
## muslo (hacia fuera, hacia la pierna y de lado), así que la tela no se mete en la pierna. Las demás prendas no usan estos
## huesos: con ellas conviene dejarlo con active = false.

const TIRAS: Array[StringName] = [&"HemFront", &"HemOuter", &"HemBack", &"HemInner"]
const PASO := 1.0 / 120.0

@export var frecuencia := 3.0                       ## Hz: lo que tira la tela de vuelta a su sitio
@export_range(0.0, 1.0) var amortiguacion := 0.32
@export_range(0.0, 2.0) var gravedad := 1.0         ## cuánto cuelga al cambiar la inclinación del muslo
@export var aire := 0.9                             ## arrastre del aire (1/s)
@export_range(0.0, 1.0) var aleteo := 0.35          ## cuánto varía ese arrastre (la tela ondea al correr)
@export_group("Recorrido del bajo (m): delante, fuera, detrás, dentro")
@export var hacia_fuera: PackedFloat32Array = [0.050, 0.045, 0.055, 0.012]
@export var hacia_pierna: PackedFloat32Array = [0.014, 0.014, 0.014, 0.010]
@export var de_lado: PackedFloat32Array = [0.025, 0.028, 0.025, 0.015]

var desplazamiento: PackedVector3Array = []         ## por tira: (hacia fuera, de lado, 0) en m, para medir

var _tiras: Array[Dictionary] = []
var _t := 0.0


func reiniciar() -> void:
	for d in _tiras:
		d.listo = false


func _preparar(sk: Skeleton3D) -> void:
	for lado in ["Left", "Right"]:
		var muslo := sk.find_bone(lado + "UpperLeg")
		var rodilla := sk.find_bone(lado + "LowerLeg")
		for n in TIRAS.size():
			var h := sk.find_bone(lado + TIRAS[n])
			if h < 0 or muslo < 0 or rodilla < 0:
				continue
			var r := sk.get_bone_global_rest(h)
			var largo := 0.166 if n < 3 else 0.080
			var punta := r * Vector3(0.0, largo, 0.0)
			var a := sk.get_bone_global_rest(muslo).origin
			var eje := (sk.get_bone_global_rest(rodilla).origin - a).normalized()
			var radial := punta - a
			radial = (radial - eje * radial.dot(eje)).normalized()
			_tiras.append({"h": h, "muslo": muslo, "n": n, "largo": largo, "radial": radial, "tang": eje.cross(radial),
				"inv": sk.get_bone_global_rest(muslo).basis.inverse(), "p": Vector3.ZERO, "v": Vector3.ZERO,
				"obj": Vector3.ZERO, "vobj": Vector3.ZERO, "listo": false})
	desplazamiento.resize(_tiras.size())


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or delta <= 0.0:
		return
	if _tiras.is_empty():
		_preparar(sk)
	var mundo := sk.get_global_transform_interpolated()      # la que se ve: con la de la física vibra a más de 60 fps
	var esc := mundo.basis.get_scale().x
	var giro_mundo := mundo.basis.orthonormalized()
	var dt := minf(delta, 0.05)
	var pasos := ceili(dt / PASO)
	var s := dt / pasos
	var w := TAU * frecuencia
	_t += dt
	for j in _tiras.size():
		var d := _tiras[j]
		var n: int = d.n
		var padre := sk.get_bone_global_pose(d.muslo)
		var q: Basis = (padre.basis * d.inv).orthonormalized()               # giro del muslo desde el reposo
		var anim := padre * sk.get_bone_rest(d.h)
		var punta: Vector3 = anim * Vector3(0.0, d.largo, 0.0)
		var objetivo := mundo * punta
		if not d.listo or objetivo.distance_to(d.p) > 0.6 * esc:
			d.p = objetivo; d.obj = objetivo; d.v = Vector3.ZERO; d.vobj = Vector3.ZERO; d.listo = true
		var vobj: Vector3 = (objetivo - d.obj) / dt
		var gmundo := giro_mundo * q
		# en reposo el peso ya está en la forma de la prenda: solo cuenta lo que cambia al girar el muslo
		var peso: Vector3 = 9.81 * esc * gravedad * (Vector3.DOWN - gmundo * Vector3.DOWN)
		var k_aire := aire * (1.0 + aleteo * sin(TAU * 6.3 * _t + 1.7 * j))
		var p: Vector3 = d.p
		var v: Vector3 = d.v
		for k in pasos:
			var t := float(k + 1) / pasos
			var o: Vector3 = d.obj.lerp(objetivo, t)
			var vo: Vector3 = d.vobj.lerp(vobj, t)
			v += (w * w * (o - p) + 2.0 * amortiguacion * w * (vo - v) + peso - k_aire * v) * s
			p += v * s
		d.obj = objetivo
		d.vobj = vobj
		var off: Vector3 = gmundo.inverse() * (p - objetivo) / esc
		var r: float = off.dot(d.radial)
		var l: float = off.dot(d.tang)
		# el estado no se aleja sin fin: al tocar la pierna o llegar al tope pierde la velocidad que traía
		var r2 := clampf(r, -1.5 * hacia_pierna[n], 1.6 * hacia_fuera[n])
		var l2 := clampf(l, -1.6 * de_lado[n], 1.6 * de_lado[n])
		if r2 != r or l2 != l:
			var eje_r: Vector3 = gmundo * d.radial
			var eje_l: Vector3 = gmundo * d.tang
			p += (eje_r * (r2 - r) + eje_l * (l2 - l)) * esc
			var rel := v - vobj
			if (r - r2) * rel.dot(eje_r) > 0.0: v -= eje_r * rel.dot(eje_r)
			if (l - l2) * rel.dot(eje_l) > 0.0: v -= eje_l * rel.dot(eje_l)
		d.p = p
		d.v = v
		r = _suave(r2, hacia_fuera[n], hacia_pierna[n])
		l = _suave(l2, de_lado[n], de_lado[n])
		desplazamiento[j] = Vector3(r, l, 0.0)
		var hacia: Vector3 = punta + q * (d.radial * r + d.tang * l) - anim.origin
		var giro := Quaternion((punta - anim.origin).normalized(), hacia.normalized())
		var local := padre.basis.orthonormalized().inverse() * Basis(giro) * anim.basis.orthonormalized()
		sk.set_bone_pose_rotation(d.h, local.get_rotation_quaternion())


## Lineal cerca de cero y asintótica a +mas / -menos.
static func _suave(x: float, mas: float, menos: float) -> float:
	var l := mas if x > 0.0 else menos
	return l * tanh(x / l) if l > 0.0 else 0.0
