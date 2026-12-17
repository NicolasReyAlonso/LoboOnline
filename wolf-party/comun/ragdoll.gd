class_name Ragdoll
extends RefCounted
## El cuerpo de un personaje muerto: se le quitan las animaciones y se le ponen huesos físicos (PhysicalBone3D) en el
## esqueleto, con cápsulas y articulaciones, y cae y se queda como le toque. Solo se ve: choca con el mapa (capa 1) y
## con nadie más, y cada equipo lo simula por su cuenta.
##
## Vale para cualquier esqueleto con los nombres humanoides (Hips, Spine, LeftUpperLeg...). Lo demás (faldas, capas,
## pelo...) cuelga de estos huesos y se va con ellos.

## Alto de la cabeza del elfo, con el que están medidas las cápsulas: en los demás se escalan según su altura.
const ALTO_REF := 1.24

## Una cápsula por hueso: "hasta" es el hueso hacia donde se estira (sin él, una esfera), "r" el radio (m), "masa" (kg)
## y la articulación con su padre: "cono" (swing y twist, en grados), "bisagra" (de "min" a "max", en grados) o nada.
const HUESOS: Array[Dictionary] = [
	{"hueso": "Hips", "hasta": "", "r": 0.14, "masa": 12.0},
	{"hueso": "Spine", "hasta": "Chest", "r": 0.13, "masa": 6.0, "cono": [20.0, 15.0]},
	{"hueso": "Chest", "hasta": "UpperChest", "r": 0.14, "masa": 8.0, "cono": [20.0, 15.0]},
	{"hueso": "UpperChest", "hasta": "Neck", "r": 0.15, "masa": 8.0, "cono": [20.0, 15.0]},
	{"hueso": "Neck", "hasta": "Head", "r": 0.06, "masa": 1.5, "cono": [35.0, 30.0]},
	{"hueso": "Head", "hasta": "", "arriba": 0.11, "r": 0.11, "masa": 4.0, "cono": [35.0, 30.0]},
	{"hueso": "LeftUpperArm", "hasta": "LeftLowerArm", "r": 0.05, "masa": 2.0, "cono": [80.0, 40.0]},
	{"hueso": "LeftLowerArm", "hasta": "LeftHand", "r": 0.045, "masa": 1.5, "cono": [60.0, 25.0]},
	{"hueso": "LeftHand", "hasta": "LeftMiddleProximal", "r": 0.04, "masa": 0.6, "cono": [40.0, 20.0]},
	{"hueso": "RightUpperArm", "hasta": "RightLowerArm", "r": 0.05, "masa": 2.0, "cono": [80.0, 40.0]},
	{"hueso": "RightLowerArm", "hasta": "RightHand", "r": 0.045, "masa": 1.5, "cono": [60.0, 25.0]},
	{"hueso": "RightHand", "hasta": "RightMiddleProximal", "r": 0.04, "masa": 0.6, "cono": [40.0, 20.0]},
	{"hueso": "LeftUpperLeg", "hasta": "LeftLowerLeg", "r": 0.08, "masa": 6.0, "cono": [70.0, 25.0]},
	{"hueso": "LeftLowerLeg", "hasta": "LeftFoot", "r": 0.06, "masa": 3.0, "bisagra": [-120.0, 0.0]},
	{"hueso": "LeftFoot", "hasta": "LeftToes", "r": 0.05, "masa": 1.0, "cono": [30.0, 15.0]},
	{"hueso": "RightUpperLeg", "hasta": "RightLowerLeg", "r": 0.08, "masa": 6.0, "cono": [70.0, 25.0]},
	{"hueso": "RightLowerLeg", "hasta": "RightFoot", "r": 0.06, "masa": 3.0, "bisagra": [-120.0, 0.0]},
	{"hueso": "RightFoot", "hasta": "RightToes", "r": 0.05, "masa": 1.0, "cono": [30.0, 15.0]},
]


## Deja a "p" hecho un ragdoll: el primer esqueleto de su modelo y todo lo que lo anima. Lo que lo mira (Mirada) se apaga,
## que movería la cabeza; las físicas de faldas, pelo y demás siguen.
static func activar_personaje(p: Personaje) -> PhysicalBoneSimulator3D:
	var sks := p.modelo.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return null
	var sk := sks[0] as Skeleton3D
	var arboles: Array[Node] = []
	arboles.append_array(p.modelo.find_children("*", "AnimationTree", true, false))
	arboles.append_array(p.modelo.find_children("*", "AnimationPlayer", true, false))
	for m in sk.get_children():
		if m is SkeletonModifier3D and m.get_script() and (m.get_script() as Script).resource_path.get_file() == "mirada.gd":
			(m as SkeletonModifier3D).active = false
		elif m is RopaColisiones:              # va antes del ragdoll: apartaría la tela del cuerpo de antes de caer
			(m as SkeletonModifier3D).active = false
	return activar(sk, arboles, Vector3(p.velocity.x, 0.0, p.velocity.z))


## Deja a "esqueleto" hecho un ragdoll. "arboles": lo que anima (AnimationTree, AnimationPlayer...), que se para.
## "impulso": la velocidad que llevaba, para que siga cayendo hacia donde iba.
static func activar(esqueleto: Skeleton3D, arboles: Array[Node], impulso := Vector3.ZERO) -> PhysicalBoneSimulator3D:
	for a in arboles:
		if a is AnimationTree:
			(a as AnimationTree).active = false
		elif a is AnimationPlayer:
			(a as AnimationPlayer).stop()
	var k := maxf(esqueleto.get_bone_global_rest(maxi(esqueleto.find_bone("Head"), 0)).origin.y / ALTO_REF, 0.3)
	var sim := PhysicalBoneSimulator3D.new()
	sim.name = "Ragdoll"
	esqueleto.add_child(sim)
	var cuerpos := {}
	for h in HUESOS:
		var i := esqueleto.find_bone(h.hueso)
		if i < 0:
			continue
		var fisico := _hueso_fisico(esqueleto, i, h, k)
		sim.add_child(fisico)
		cuerpos[h.hueso] = fisico
	sim.physical_bones_start_simulation()
	if impulso != Vector3.ZERO:
		for n: String in cuerpos:
			var f := cuerpos[n] as PhysicalBone3D
			f.apply_central_impulse(impulso * f.mass * 0.5)
	return sim


static func _hueso_fisico(sk: Skeleton3D, i: int, h: Dictionary, k: float) -> PhysicalBone3D:
	var f := PhysicalBone3D.new()
	f.name = "Fisico_" + String(h.hueso)
	f.bone_name = h.hueso
	f.mass = h.masa * k * k
	f.linear_damp = 0.15
	f.angular_damp = 2.0
	f.friction = 0.9
	f.collision_layer = 0                      # nadie choca con él
	f.collision_mask = 1                       # él, con el mapa
	var forma := CollisionShape3D.new()
	var al_hijo := Vector3.ZERO                # hacia dónde se estira, en el hueso
	var j := sk.find_bone(h.hasta) if h.hasta != "" else -1
	if j >= 0:
		var pose := sk.get_bone_global_rest(i)
		al_hijo = pose.basis.inverse() * (sk.get_bone_global_rest(j).origin - pose.origin)
	var r: float = h.r * k
	if al_hijo.length() > 0.02:
		var c := CapsuleShape3D.new()
		c.radius = r
		c.height = maxf(al_hijo.length() + r * 2.0, r * 2.0 + 0.01)
		forma.shape = c
		forma.transform = Transform3D(Basis(Quaternion(Vector3.UP, al_hijo.normalized())), al_hijo / 2.0)
	else:
		var s := SphereShape3D.new()
		s.radius = r
		forma.shape = s
		if h.has("arriba"):            # una esfera encima del hueso (la cabeza)
			forma.position = sk.get_bone_global_rest(i).basis.inverse() * Vector3.UP * float(h.arriba) * k
	f.add_child(forma)
	if h.has("cono"):
		f.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
		f.set("joint_constraints/swing_span", h.cono[0])
		f.set("joint_constraints/twist_span", h.cono[1])
		f.joint_offset = Transform3D(_eje_x_hacia(al_hijo), Vector3.ZERO)
	elif h.has("bisagra"):
		f.joint_type = PhysicalBone3D.JOINT_TYPE_HINGE
		f.set("joint_constraints/angular_limit_enabled", true)
		f.set("joint_constraints/angular_limit_lower", deg_to_rad(h.bisagra[0]))
		f.set("joint_constraints/angular_limit_upper", deg_to_rad(h.bisagra[1]))
		# gira alrededor de su Z: que sea el eje de izquierda a derecha del cuerpo
		var lateral := sk.get_bone_global_rest(i).basis.inverse() * Vector3.RIGHT
		f.joint_offset = Transform3D(_eje_z_hacia(lateral), Vector3.ZERO)
	return f


static func _eje_x_hacia(d: Vector3) -> Basis:
	if d.length() < 0.001:
		return Basis.IDENTITY
	return Basis(Quaternion(Vector3.RIGHT, d.normalized()))


static func _eje_z_hacia(d: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.BACK, d.normalized()))
