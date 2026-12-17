class_name RopaColisiones
extends SkeletonModifier3D
## Saca la tela del cuerpo después de las físicas de la ropa (SpringBoneSimulator3D). El simulador solo choca por las
## articulaciones: un tramo largo entre dos de ellas (la capa, la falda...) puede atravesar un muslo, el torso o un brazo
## sin que choque nada, sobre todo cuando el aire o la inercia la empujan hacia el cuerpo (al dar la vuelta, al pararse,
## al ir hacia atrás apuntando...). Aquí se miran también puntos de en medio de cada tramo, contra las mismas cápsulas del
## cuerpo, y lo que se ha metido de más (respecto a como está en reposo) se gira hacia fuera, sin cambiar lo que mide
## cada hueso. Solo toca la pose que se ve: el simulador sigue con lo suyo.
##
## Tiene que ir DESPUÉS de los simuladores de la ropa entre los hijos del esqueleto (crear() lo pone al final).
## Cuesta unas décimas de ms por personaje, así que los que están lejos de la cámara o fuera de ella se dejan como estén.

const MUESTRAS: PackedFloat32Array = [0.25, 0.5, 0.75, 1.0]  ## puntos de cada tramo que se miran (fracción del hueso)
const TOLERANCIA := 0.002                                      ## m que se deja meter sin tocar nada (sin temblores)
const BULTO := 1.2                                             ## m: radio del personaje alrededor de su cintura

@export var lejos := 15.0          ## más lejos de la cámara que esto (m) no se mira: no se notaría

# cápsulas del cuerpo: nombre, hueso, extremos en el hueso, radio y, en cada fotograma, extremos en el esqueleto
var _cap_nombre := PackedStringArray()
var _cap_hueso := PackedInt32Array()
var _cap_a := PackedVector3Array()
var _cap_b := PackedVector3Array()
var _cap_r := PackedFloat32Array()
var _ya := PackedVector3Array()                 # en el fotograma: un extremo, de él al otro, 1 / su largo², centro y
var _yab := PackedVector3Array()                # lo que alcanza (radio + medio largo)
var _inv_ab2 := PackedFloat32Array()
var _centro := PackedVector3Array()
var _alcance := PackedFloat32Array()
# cadenas de ropa: {huesos: PackedInt32Array (raíz..fin), padre (el de la raíz), desde (en _pos y _bas), caps:
# PackedInt32Array, base: PackedFloat32Array}; base es lo que ya se mete cada punto de cada tramo en cada cápsula en
# reposo, en [(tramo * MUESTRAS + muestra) * caps + cápsula]
var _cadenas: Array[Dictionary] = []
# la pose global de los huesos de todas las cadenas (y la del padre de cada raíz): se lee una vez por fotograma, antes
# de tocar nada, y se va girando aquí a mano a medida que se aparta cada tramo
var _pos := PackedVector3Array()
var _bas: Array[Basis] = []
var _bas_padre: Array[Basis] = []


## Crea el modificador al final de "sk". "datos" es el fisica.json del personaje (colisiones, grupos y cadenas), "grupos"
## los grupos de ropa que protege (los demás, como el pelo, se dejan) y "a_godot" pasa sus coordenadas a las de Godot.
## Si no hay ninguna cadena de esos grupos no crea nada (null).
static func crear(sk: Skeleton3D, datos: Dictionary, grupos: Array, a_godot: Callable) -> RopaColisiones:
	var m := RopaColisiones.new()
	m.name = "RopaColisiones"
	var indice := {}
	for n: String in datos.colisiones:
		var c: Dictionary = datos.colisiones[n]
		var h := sk.find_bone(c.hueso)
		if h < 0 or not c.has("a"):              # los planos (las piezas colgadas del cazador) no van aquí
			continue
		var inv := sk.get_bone_global_rest(h).affine_inverse()
		indice[n] = m._cap_hueso.size()
		m._cap_nombre.append(n)
		m._cap_hueso.append(h)
		m._cap_a.append(inv * (a_godot.call(c.a) as Vector3))
		m._cap_b.append(inv * (a_godot.call(c.b) as Vector3))
		m._cap_r.append(float(c.radio))
	m._ya.resize(m._cap_hueso.size())
	m._yab.resize(m._cap_hueso.size())
	m._inv_ab2.resize(m._cap_hueso.size())
	m._centro.resize(m._cap_hueso.size())
	m._alcance.resize(m._cap_hueso.size())
	for c: Dictionary in datos.cadenas:
		if not (c.grupo in grupos):
			continue
		var fin := sk.find_bone(c.fin)
		var raiz := sk.find_bone(c.raiz)
		if fin < 0 or raiz < 0:
			continue
		var huesos := PackedInt32Array()
		var i := fin
		while i >= 0:
			huesos.insert(0, i)
			if i == raiz:
				break
			i = sk.get_bone_parent(i)
		if huesos.size() < 2 or huesos[0] != raiz:
			continue
		var caps := PackedInt32Array()
		for n: String in datos.grupos[c.grupo].colisiones:
			if indice.has(n):
				caps.append(indice[n])
		if not caps.is_empty():
			m._cadenas.append({"nombre": c.nombre, "huesos": huesos, "padre": sk.get_bone_parent(raiz), "desde": m._pos.size(), "caps": caps,
				"base": m._reposo(sk, huesos, caps)})
			m._pos.resize(m._pos.size() + huesos.size())
	if m._cadenas.is_empty():
		m.free()
		return null
	m._bas.resize(m._pos.size())
	m._bas_padre.resize(m._cadenas.size())
	sk.add_child(m)
	return m


# lo que se mete cada punto de la cadena en cada cápsula en reposo (no se le quita: la tela ya viene así de cerca)
func _reposo(sk: Skeleton3D, huesos: PackedInt32Array, caps: PackedInt32Array) -> PackedFloat32Array:
	var base := PackedFloat32Array()
	for k in huesos.size() - 1:
		var o := sk.get_bone_global_rest(huesos[k]).origin
		var c := sk.get_bone_global_rest(huesos[k + 1]).origin
		for f in MUESTRAS:
			var q := o.lerp(c, f)
			for ci in caps:
				var rest := sk.get_bone_global_rest(_cap_hueso[ci])
				var a := rest * _cap_a[ci]
				var b := rest * _cap_b[ci]
				base.append(maxf(_cap_r[ci] - q.distance_to(_cerca(q, a, b)), 0.0))
	return base


static func _cerca(q: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var ab := b - a
	return a + ab * clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _cadenas.is_empty() or not _se_ve(sk):
		return
	for ci in _cap_hueso.size():
		var pose := sk.get_bone_global_pose(_cap_hueso[ci])
		var a := pose * _cap_a[ci]
		var ab := pose * _cap_b[ci] - a
		_ya[ci] = a
		_yab[ci] = ab
		_inv_ab2[ci] = 1.0 / maxf(ab.length_squared(), 0.000001)
		_centro[ci] = a + ab * 0.5
		_alcance[ci] = _cap_r[ci] + ab.length() * 0.5
	for n in _cadenas.size():
		var cad := _cadenas[n]
		var hs: PackedInt32Array = cad.huesos
		var d: int = cad.desde
		for k in hs.size():
			var t := sk.get_bone_global_pose(hs[k])
			_pos[d + k] = t.origin
			_bas[d + k] = t.basis
		_bas_padre[n] = sk.get_bone_global_pose(cad.padre).basis if cad.padre >= 0 else Basis.IDENTITY
	for n in _cadenas.size():
		_cadena(sk, n)


# si el personaje está cerca de la cámara y dentro de lo que ve (sin cámara, en un servidor, nunca)
func _se_ve(sk: Skeleton3D) -> bool:
	var cam := sk.get_viewport().get_camera_3d()
	if cam == null:
		return false
	var centro := sk.global_position + Vector3(0.0, 1.0, 0.0)
	if centro.distance_squared_to(cam.global_position) > lejos * lejos:
		return false
	for plano: Plane in cam.get_frustum():
		if plano.distance_to(centro) > BULTO:
			return false
	return true


func _cadena(sk: Skeleton3D, n: int) -> void:
	var cad := _cadenas[n]
	var hs: PackedInt32Array = cad.huesos
	var caps: PackedInt32Array = cad.caps
	var base: PackedFloat32Array = cad.base
	var d: int = cad.desde
	var nc := caps.size()
	# criba: solo las cápsulas cuya esfera llega a la de la cadena
	var lo := _pos[d]
	var hi := lo
	for k in range(1, hs.size()):
		lo = lo.min(_pos[d + k])
		hi = hi.max(_pos[d + k])
	var centro := (lo + hi) * 0.5
	var radio := (hi - lo).length() * 0.5
	var cerca := PackedInt32Array()
	for j in nc:
		var ci := caps[j]
		var alcance := _alcance[ci] + radio
		if centro.distance_squared_to(_centro[ci]) < alcance * alcance:
			cerca.append(j)
	if cerca.is_empty():
		return
	for k in hs.size() - 1:
		# gira el hueso del tramo k para que ningún punto del tramo se meta en el cuerpo más que en reposo
		var o := _pos[d + k]
		var c := _pos[d + k + 1]
		var largo := o.distance_to(c)
		if largo < 0.001:
			continue
		var medio := (o + c) * 0.5
		var nuevo := c
		var tocado := false
		for pasada in 2:                          # la segunda, por si al salir de una cápsula ha entrado en otra
			var movido := false
			for j in cerca:
				var ci := caps[j]
				var alcance := _alcance[ci] + largo * 0.5
				if medio.distance_squared_to(_centro[ci]) > alcance * alcance:
					continue
				var a := _ya[ci]
				var ab := _yab[ci]
				var r := _cap_r[ci]
				for s in MUESTRAS.size():
					var f := MUESTRAS[s]
					var q := o.lerp(nuevo, f)
					var pro := a + ab * clampf((q - a).dot(ab) * _inv_ab2[ci], 0.0, 1.0)
					var dist := q.distance_to(pro)
					var falta := r - dist - base[(k * MUESTRAS.size() + s) * nc + j]
					if falta <= TOLERANCIA:
						continue
					var fuera := (q - pro) / dist if dist > 0.0001 else (q - _centro[ci]).normalized()
					nuevo = o + (nuevo + fuera * (falta / f) - o).normalized() * largo
					movido = true
			if not movido:
				break
			tocado = true
		if not tocado:
			continue
		# el giro, alrededor de la articulación, se lleva el resto de la cadena
		var giro := Basis(Quaternion((c - o) / largo, (nuevo - o).normalized()))
		for m in range(k + 1, hs.size()):
			_pos[d + m] = o + giro * (_pos[d + m] - o)
		for m in range(k, hs.size()):
			_bas[d + m] = giro * _bas[d + m]
		var padre := _bas[d + k - 1] if k > 0 else _bas_padre[n]
		sk.set_bone_pose_rotation(hs[k], (padre.inverse() * _bas[d + k]).get_rotation_quaternion())
