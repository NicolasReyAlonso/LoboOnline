class_name Derribo
extends RefCounted
## Levantarse del ragdoll del derribo (Personaje: _tumbarse y _levantarse). Se mira cómo ha quedado la cadera del ragdoll
## y se elige la animación de levantarse cuya primera pose se le parece más (boca arriba, de lado o boca abajo); el
## personaje se pone donde ha quedado, girado para que su cadera coincida con la del ragdoll, y la pose del ragdoll se
## funde con la de la animación (PoseCongelada). Sin ninguna, se funde con la pose de pie, más despacio.

## Las animaciones de levantarse, por cómo ha quedado tumbado. "levantarse" (la de antes, que empieza donde acaba "caerse")
## solo cuenta si no trae ninguna de estas.
const LEVANTARSE: Array[StringName] = [&"levantarse_boca_arriba", &"levantarse_lado_izq", &"levantarse_lado_der",
	&"levantarse_boca_abajo"]
const FUNDIDO_S := 0.35                  ## de la pose del ragdoll a la de la animación
const FUNDIDO_SIN_ANIM_S := 0.8          ## sin animación de levantarse: de la pose del ragdoll a la de pie

static var _caderas := {}                # Animation -> Transform3D de la cadera al empezar, en el espacio del esqueleto


## Las que trae "rp", de entre LEVANTARSE (o la de antes, si no trae ninguna).
static func candidatas(rp: AnimationPlayer) -> Array[StringName]:
	var r: Array[StringName] = []
	if rp == null:
		return r
	for a in LEVANTARSE:
		if rp.has_animation(a):
			r.append(a)
	if r.is_empty() and rp.has_animation(&"levantarse"):
		r.append(&"levantarse")
	return r


## Dónde está cada hueso de "sk" en el mundo, ahora. Los del ragdoll, de sus huesos físicos (la pose del esqueleto no
## se pone al día sin pantalla); los demás, colgando de su padre como estén.
static func capturar(sk: Skeleton3D) -> Array[Transform3D]:
	var fisicos := huesos_fisicos(sk)
	var r: Array[Transform3D] = []
	r.resize(sk.get_bone_count())
	var hecho := []
	hecho.resize(sk.get_bone_count())
	for i in sk.get_bone_count():
		_capturar(sk, i, fisicos, r, hecho)
	return r


static func _capturar(sk: Skeleton3D, i: int, fisicos: Dictionary, r: Array[Transform3D], hecho: Array) -> Transform3D:
	if hecho[i]:
		return r[i]
	var p := sk.get_bone_parent(i)
	if fisicos.has(i):
		r[i] = fisicos[i]
	elif p < 0:
		r[i] = sk.global_transform * sk.get_bone_pose(i)
	else:
		r[i] = _capturar(sk, p, fisicos, r, hecho) * sk.get_bone_pose(i)
	hecho[i] = true
	return r[i]


## Los huesos del ragdoll de "sk" (el PhysicalBoneSimulator3D "Ragdoll"), en el mundo: índice -> Transform3D.
static func huesos_fisicos(sk: Skeleton3D) -> Dictionary:
	var r := {}
	var sim := sk.get_node_or_null(^"Ragdoll")
	if sim == null:
		return r
	for f in sim.get_children():
		if f is PhysicalBone3D:
			var pb := f as PhysicalBone3D
			r[sk.find_bone(pb.bone_name)] = pb.global_transform * pb.body_offset.affine_inverse()
	return r


## Con el ragdoll de "sk" ("mundo", de capturar), la animación que mejor le va de "anims" y dónde poner el modelo:
## {"anim", "giro" (rotation.y del modelo), "origen" (dónde va el modelo, en el mundo), "cadera" (la del ragdoll), "error"
## (grados que le faltan a la mejor para coincidir)}.
static func elegir(sk: Skeleton3D, modelo: Node3D, mundo: Array[Transform3D], rp: AnimationPlayer, anims: Array[StringName]) -> Dictionary:
	var h := sk.find_bone("Hips")
	var cadera := mundo[h]
	var cb := cadera.basis.orthonormalized()
	var escala := modelo.global_basis.get_scale()
	var en_modelo := modelo.global_transform.affine_inverse() * sk.global_transform      # el esqueleto, en el modelo
	var mejor := {}
	for nombre in anims:
		var a := rp.get_animation(nombre)
		var h0: Transform3D = en_modelo * _cadera_al_empezar(sk, a, h)
		var m := cb * h0.basis.orthonormalized().inverse()               # lo que gira la de la animación hasta la del ragdoll
		var giro := atan2(m.z.x - m.x.z, m.x.x + m.z.z)
		var error := rad_to_deg((Basis(Vector3.UP, giro).inverse() * m).get_rotation_quaternion().get_angle())
		if mejor.is_empty() or error < mejor.error:
			mejor = {"anim": nombre, "giro": giro, "error": error,
				"origen": cadera.origin - Basis(Vector3.UP, giro) * (h0.origin * escala)}
	if mejor.is_empty():                 # sin animación: de pie donde está la cadera, mirando hacia donde tiene la cabeza
		var cabeza := mundo[maxi(sk.find_bone("Head"), h)].origin - cadera.origin
		var giro := atan2(cabeza.x, cabeza.z) if Vector2(cabeza.x, cabeza.z).length() > 0.05 else modelo.global_rotation.y
		mejor = {"anim": &"", "giro": giro, "error": 0.0, "origen": cadera.origin}
	mejor.cadera = cadera.origin
	return mejor


## La pose de "mundo" (de capturar) como poses locales de "sk", ya colocado donde se levanta. Los huesos sin padre (Root)
## no se tocan: siguen al cuerpo; los demás se quedan en el mundo donde los dejó el ragdoll.
static func locales(sk: Skeleton3D, mundo: Array[Transform3D]) -> Dictionary:
	var r := {}
	for i in sk.get_bone_count():
		var p := sk.get_bone_parent(i)
		if p < 0:
			continue
		var padre := mundo[p]
		if sk.get_bone_parent(p) < 0:
			padre = sk.global_transform * sk.get_bone_global_pose(p)
		r[i] = padre.affine_inverse() * mundo[i]
	return r


# la cadera en el primer fotograma de "a", en el espacio del esqueleto (los padres, con sus pistas o en reposo)
static func _cadera_al_empezar(sk: Skeleton3D, a: Animation, h: int) -> Transform3D:
	if _caderas.has(a):
		return _caderas[a]
	var t := Transform3D.IDENTITY
	var i := h
	while i >= 0:
		t = _local_al_empezar(sk, a, i) * t
		i = sk.get_bone_parent(i)
	_caderas[a] = t
	return t


static func _local_al_empezar(sk: Skeleton3D, a: Animation, i: int) -> Transform3D:
	var r := sk.get_bone_rest(i)
	var giro := r.basis.get_rotation_quaternion()
	var pos := r.origin
	var nombre := sk.get_bone_name(i)
	for k in a.get_track_count():
		if String(a.track_get_path(k).get_concatenated_subnames()) != nombre:
			continue
		match a.track_get_type(k):
			Animation.TYPE_ROTATION_3D: giro = a.rotation_track_interpolate(k, 0.0)
			Animation.TYPE_POSITION_3D: pos = a.position_track_interpolate(k, 0.0)
	return Transform3D(Basis(giro).scaled(r.basis.get_scale()), pos)
