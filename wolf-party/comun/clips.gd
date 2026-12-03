class_name Clips
extends RefCounted
## Animaciones de hueso hechas en el juego a partir de las que trae un .glb: recortes, poses que respiran y mezclas.


## Valor de cada pista de a en el instante t.
static func pose(a: Animation, t: float) -> Array:
	var p := []
	for i in a.get_track_count():
		match a.track_get_type(i):
			Animation.TYPE_POSITION_3D: p.append(a.position_track_interpolate(i, t))
			Animation.TYPE_ROTATION_3D: p.append(a.rotation_track_interpolate(i, t))
			Animation.TYPE_SCALE_3D: p.append(a.scale_track_interpolate(i, t))
			_: p.append(null)
	return p


static func mezclar(a: Array, b: Array, w: float) -> Array:
	var r := []
	for i in a.size():
		if a[i] is Quaternion:
			r.append((a[i] as Quaternion).slerp(b[i], w))
		elif a[i] is Vector3:
			r.append((a[i] as Vector3).lerp(b[i], w))
		else:
			r.append(a[i])
	return r


## Animación vacía con las mismas pistas de hueso que a. Devuelve [animación, índices de a que tienen pista].
static func vacia_como(a: Animation, duracion: float) -> Array:
	var n := Animation.new()
	n.length = duracion
	n.step = a.step
	var indices := []
	for i in a.get_track_count():
		var tipo := a.track_get_type(i)
		if tipo in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			var j := n.add_track(tipo)
			n.track_set_path(j, a.track_get_path(i))
			n.track_set_interpolation_type(j, a.track_get_interpolation_type(i))
			indices.append(i)
	return [n, indices]


static func poner_pose(n: Animation, indices: Array, t: float, p: Array) -> void:
	for j in indices.size():
		var v = p[indices[j]]
		match n.track_get_type(j):
			Animation.TYPE_POSITION_3D: n.position_track_insert_key(j, t, v)
			Animation.TYPE_ROTATION_3D: n.rotation_track_insert_key(j, t, v)
			Animation.TYPE_SCALE_3D: n.scale_track_insert_key(j, t, v)


## El trozo de a entre "desde" y "hasta".
static func recortar(a: Animation, desde: float, hasta := -1.0) -> Animation:
	var duracion := (hasta if hasta >= 0.0 else a.length) - desde
	var r := vacia_como(a, duracion)
	var pasos := int(round(duracion / a.step))
	for k in pasos + 1:
		var t := minf(k * a.step, duracion)
		poner_pose(r[0], r[1], t, pose(a, desde + t))
	return r[0]


## En bucle, la pose del instante t yendo y viniendo hacia la del instante "hacia" (como respirando). "cuanto" es la
## fracción de ese camino que recorre.
static func respirar(a: Animation, t: float, hacia: float, periodo: float, cuanto := 1.0) -> Animation:
	var quieta := pose(a, t)
	var otra := pose(a, hacia)
	var r := vacia_como(a, periodo)
	var n: Animation = r[0]
	n.loop_mode = Animation.LOOP_LINEAR
	var pasos := 48
	for k in pasos + 1:
		var w := cuanto * (0.5 - 0.5 * cos(TAU * k / pasos))
		poner_pose(n, r[1], periodo * k / pasos, mezclar(quieta, otra, w))
	return n
