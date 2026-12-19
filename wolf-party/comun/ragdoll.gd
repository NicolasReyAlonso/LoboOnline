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
	var apagados: Array[SkeletonModifier3D] = []
	for m in sk.get_children():
		if m is PoseCongelada:
			m.queue_free()
		elif not (m is SkeletonModifier3D and (m as SkeletonModifier3D).active):
			continue
		elif m.get_script() and (m.get_script() as Script).resource_path.get_file() == "mirada.gd":
			apagados.append(m)
		elif m is RopaColisiones:              # va antes del ragdoll: apartaría la tela del cuerpo de antes de caer
			apagados.append(m)
	for m in apagados:
		m.active = false
	var sim := activar(sk, arboles, Vector3(p.velocity.x, 0.0, p.velocity.z), p.ragdoll_ajustes)
	sim.set_meta(&"apagados", apagados)
	for f in sim.get_children():               # derribado, su cápsula se queda donde estaba: que no lo aparte
		if f is PhysicalBone3D:
			(f as PhysicalBone3D).add_collision_exception_with(p)
	return sim


## Deshace activar_personaje (al levantarse del derribo): quita los huesos físicos y vuelve a encender lo que animaba.
## Las poses vuelven a ser las de la animación: quien llama guarda antes las del ragdoll (Derribo.capturar).
static func desactivar(sim: PhysicalBoneSimulator3D) -> void:
	sim.physical_bones_stop_simulation()
	for a: Node in sim.get_meta(&"arboles", []):
		if is_instance_valid(a):
			(a as AnimationTree).active = true
	for m: Node in sim.get_meta(&"apagados", []):
		if is_instance_valid(m):
			(m as SkeletonModifier3D).active = true
	sim.get_parent().remove_child(sim)
	sim.queue_free()


## Deja a "esqueleto" hecho un ragdoll. "arboles": lo que anima (AnimationTree, AnimationPlayer...), que se para.
## "impulso": la velocidad que llevaba, para que siga cayendo hacia donde iba. "ajustes": lo que cambia en este personaje
## de la tabla HUESOS, por hueso ({"Spine": {"cono": [10.0, 8.0], "r": 0.12}}); la clave "amortiguacion" es lo que frena el
## giro de todos los huesos (por defecto 2). "objetos": lo que lleva en la mano y se ve pegado a un hueso ([{"hueso":
## "RightHand", "malla": "Cazador_Hacha"}]): si el hueso no lo lleva en cuenta, el arma queda tiesa en el aire con la mano
## en el suelo; así se le pone una caja del tamaño de la malla (solo si se ve) y la mano se apoya en ella. Si el objeto
## no es una malla del esqueleto sino un nodo colgado del hueso (un BoneAttachment3D, como el bastón de Baltasar), en vez de
## "malla" va "nodo" con su nombre y se mide con todas las mallas que tenga dentro.
static func activar(esqueleto: Skeleton3D, arboles: Array[Node], impulso := Vector3.ZERO, ajustes := {}) -> PhysicalBoneSimulator3D:
	var parados: Array[Node] = []
	for a in arboles:
		if a is AnimationTree:
			if (a as AnimationTree).active:
				parados.append(a)
			(a as AnimationTree).active = false
		elif a is AnimationPlayer:
			(a as AnimationPlayer).stop()
	var k := maxf(esqueleto.get_bone_global_rest(maxi(esqueleto.find_bone("Head"), 0)).origin.y / ALTO_REF, 0.3)
	var sim := PhysicalBoneSimulator3D.new()
	sim.name = "Ragdoll"
	sim.set_meta(&"arboles", parados)
	esqueleto.add_child(sim)
	var cuerpos := {}
	for h in HUESOS:
		var i := esqueleto.find_bone(h.hueso)
		if i < 0:
			continue
		var fisico := _hueso_fisico(esqueleto, i, h.merged(ajustes.get(h.hueso, {}), true), k)
		fisico.angular_damp = ajustes.get("amortiguacion", 2.0)
		for o: Dictionary in ajustes.get("objetos", []):
			if o.hueso == h.hueso:
				if o.has("nodo"):
					_cajas_del_nodo(esqueleto, i, fisico, o.nodo)
				else:
					_caja_del_objeto(esqueleto, i, fisico, o.malla)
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


## Una caja del tamaño de la malla "malla" (la del objeto, pegada a un hueso) en el hueso físico "f", si la malla se ve.
static func _caja_del_objeto(sk: Skeleton3D, i: int, f: PhysicalBone3D, malla: String) -> void:
	var raiz: Node = sk.get_parent() if sk.get_parent() else sk
	for mi: MeshInstance3D in raiz.find_children(malla, "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree():
			continue
		var caja := mi.get_aabb()          # en el espacio del esqueleto, como está de reposo
		var forma := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = caja.size
		forma.shape = b
		forma.transform = sk.get_bone_global_rest(i).affine_inverse() * Transform3D(Basis.IDENTITY, caja.get_center())
		f.add_child(forma)


## Una caja por cada malla visible dentro del nodo "nodo" (colgado de un hueso), con la forma que tiene ahora, en el hueso "i".
static func _cajas_del_nodo(sk: Skeleton3D, i: int, f: PhysicalBone3D, nodo: String) -> void:
	var raiz: Node = sk.get_parent() if sk.get_parent() else sk
	var cuelga := raiz.find_child(nodo, true, false)
	if cuelga == null:
		return
	var al_hueso := sk.get_bone_global_pose(i).affine_inverse() * sk.global_transform.affine_inverse()
	for mi: MeshInstance3D in cuelga.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree():
			continue
		var caja := mi.get_aabb()
		var mundo := mi.global_transform
		var forma := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = caja.size * mundo.basis.get_scale()
		forma.shape = b
		forma.transform = al_hueso * Transform3D(mundo.basis.orthonormalized(), mundo * caja.get_center())
		f.add_child(forma)


static func _eje_x_hacia(d: Vector3) -> Basis:
	if d.length() < 0.001:
		return Basis.IDENTITY
	return Basis(Quaternion(Vector3.RIGHT, d.normalized()))


static func _eje_z_hacia(d: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.BACK, d.normalized()))
