class_name EstelaGarras
extends MeshInstance3D
## La estela del zarpazo: una cinta detrás de cada garra de la mano que pega (menos el pulgar), clara por dentro y roja por el
## borde, y un velo suave entre ellas. Sale solo mientras la mano barre (DESDE a HASTA de la animación, que es cuando las
## garras van a unos 14 m/s; medido en zarpazo_der y zarpazo_izq) y se afina hasta desaparecer en VIDA segundos.
##
## Cada fotograma apunta dónde están las puntas y une los puntos con una curva, así que sigue a la animación que haya (quieto o
## corriendo) y con pocos fps no sale a trozos. Va con el cuerpo: los puntos se guardan respecto al lobo, que si no, corriendo,
## se la comería él. Es igual en el albino, para que los lobos no lo distingan por ella.
##
## La pone Lobo, que llama a empezar() en cada zarpazo (también en las copias de la red). Con el modelo escondido (disfrazado
## de elfo) no se ve.

const DESDE := 0.35                   ## s de zarpazo_*: la mano empieza a barrer
const HASTA := 0.54                   ## y acaba
const VIDA := 0.25                    ## s que tarda en irse cada punto
const ANCHO := 0.12                   ## m, en lo más gordo
const DEDOS := {"Index": 0.85, "Middle": 1.0, "Ring": 0.95, "Little": 0.75}     ## lo ancha que es la de cada uno
const PUNTA := Vector3(0.0, 0.107, -0.042)      ## la punta de la garra, desde el hueso <dedo>Distal (malla Lobo_Garras)
const TRAMOS := 4                     ## trozos de curva entre dos fotogramas
const NUCLEO := Color(1.0, 0.97, 0.90)
const BORDE := Color(0.86, 0.07, 0.10)
const VELO := 0.38                    ## opacidad del velo
const ABRE := 1.9                     ## lo que se separan las cintas entre sí al alejarse de la mano (1: nada)
const SALE := 0.22                    ## m que se van hacia fuera, para que el cuerpo las tape menos

const SOMBREADOR := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 nucleo : source_color;
uniform vec3 borde : source_color;
// UV.y: de lado a lado de la cinta (0 a 1); UV2.x: 1 en el velo. COLOR.a: opacidad
void fragment() {
	float d = abs(UV.y * 2.0 - 1.0);
	float suave = fwidth(d) + 0.02;
	float dentro = 1.0 - smoothstep(0.42 - suave, 0.42 + suave, d);
	ALBEDO = mix(borde, nucleo, dentro * (1.0 - UV2.x));
	ALPHA = COLOR.a * mix(1.0 - smoothstep(1.0 - suave * 1.5, 1.0, d), 1.0, UV2.x);
}
"""

static var _material: ShaderMaterial

var lobo: Lobo
var esqueleto: Skeleton3D
var _malla := ImmediateMesh.new()
var _huesos := {&"zarpazo_der": [], &"zarpazo_izq": []}      # los de las puntas, por acción
var _accion: StringName = &""
var _puntos: Array = []               # [edad, [punta de cada dedo]], del más viejo al más nuevo


func _init(de: Lobo, sk: Skeleton3D) -> void:
	name = "EstelaGarras"
	lobo = de
	esqueleto = sk
	for a: StringName in _huesos:
		for d: String in DEDOS:
			_huesos[a].append(sk.find_bone(("Right" if a == &"zarpazo_der" else "Left") + d + "Distal"))


func _ready() -> void:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = Shader.new()
		_material.shader.code = SOMBREADOR
		_material.set_shader_parameter(&"nucleo", NUCLEO)
		_material.set_shader_parameter(&"borde", BORDE)
	mesh = _malla
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 5, 6))
	_quitar()


## Empieza un zarpazo: la estela sale cuando la mano barre.
func empezar(accion: StringName) -> void:
	if _huesos.has(accion):
		_accion = accion
		_puntos.clear()
		_malla.clear_surfaces()
		set_process(true)


## ¿Se está viendo ahora?
func se_ve() -> bool:
	return is_visible_in_tree() and _malla.get_surface_count() > 0


func _quitar() -> void:
	_accion = &""
	_puntos.clear()
	_malla.clear_surfaces()
	set_process(false)


func _process(delta: float) -> void:
	if not lobo.modelo.is_visible_in_tree():
		_quitar()
		return
	for p: Array in _puntos:
		p[0] += delta
	while not _puntos.is_empty() and _puntos[0][0] >= VIDA:
		_puntos.pop_front()
	if _accion != &"":
		if lobo.accion != _accion or lobo._accion_t > HASTA:        # ha acabado de barrer, o se lo han cortado
			_accion = &""
		elif lobo._accion_t >= DESDE:
			_puntos.append([0.0, _puntas()])
	elif _puntos.is_empty():
		_quitar()
		return
	_dibujar()


func _puntas() -> Array[Vector3]:
	var a_mi := get_global_transform_interpolated().affine_inverse() * esqueleto.get_global_transform_interpolated()
	var r: Array[Vector3] = []
	for h: int in _huesos[_accion]:
		r.append(a_mi * (esqueleto.get_bone_global_pose(h) * PUNTA))
	return r


func _dibujar() -> void:
	_malla.clear_surfaces()
	if _puntos.size() < 2:
		return
	var camara := get_viewport().get_camera_3d()
	var ojo := to_local(camara.global_position) if camara else Vector3(0, 1.5, 6)
	var n := (_puntos.size() - 1) * TRAMOS + 1
	var curvas: Array[PackedVector3Array] = []
	for d in DEDOS.size():
		var c := PackedVector3Array()
		c.resize(n)
		for i in n:
			c[i] = _curva(d, i)
		curvas.append(c)
	for i in n:                               # se abren hacia la cola: donde está la mano, salen de las garras
		var cuanto := smoothstep(0.0, 0.45, 1.0 - i / float(n - 1))
		var centro := Vector3.ZERO
		for c in curvas:
			centro += c[i] / curvas.size()
		var fuera := Vector3(centro.x, 0.0, centro.z).normalized() * SALE * cuanto
		for d in curvas.size():
			curvas[d][i] = centro + (curvas[d][i] - centro) * lerpf(1.0, ABRE, cuanto) + fuera
	var gordo := PackedFloat32Array()         # 0 a 1 a lo largo: fina en la garra, gorda en medio y la cola afilada
	gordo.resize(n)
	for i in n:
		var delante := 1.0 - i / float(n - 1)                       # 0 en la garra, 1 en la cola
		var j := mini(i / TRAMOS, _puntos.size() - 2)
		var edad := lerpf(_puntos[j][0], _puntos[j + 1][0], i / float(TRAMOS) - j) / VIDA
		gordo[i] = smoothstep(0.0, 0.22, delante + 0.03) * smoothstep(0.0, 0.4, 1.0 - delante) * clampf(1.0 - edad * edad, 0.0, 1.0)
	_malla.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for d in DEDOS.size() - 1:
		for i in n - 1:
			_trozo(curvas[d][i], curvas[d + 1][i], curvas[d][i + 1], curvas[d + 1][i + 1], VELO * gordo[i], VELO * gordo[i + 1], 1.0)
	for d in DEDOS.size():
		var ancho: float = ANCHO / 2.0 * DEDOS.values()[d]
		var c := curvas[d]
		var lado := PackedVector3Array()
		lado.resize(n)
		for i in n:
			var va := c[mini(i + 1, n - 1)] - c[maxi(i - 1, 0)]
			var l := va.cross(ojo - c[i])                           # de cara a la cámara
			lado[i] = (l.normalized() if l.length_squared() > 1e-10 else Vector3.UP) * ancho * gordo[i]
		for i in n - 1:
			_trozo(c[i] - lado[i], c[i] + lado[i], c[i + 1] - lado[i + 1], c[i + 1] + lado[i + 1], 1.0, 1.0, 0.0)
	_malla.surface_end()


# el punto "i" de la curva (Catmull-Rom) que pasa por donde ha estado la punta del dedo "d"
func _curva(d: int, i: int) -> Vector3:
	var ult := _puntos.size() - 1
	var j := mini(i / TRAMOS, ult - 1)
	return (_puntos[j][1][d] as Vector3).cubic_interpolate(_puntos[j + 1][1][d], _puntos[maxi(j - 1, 0)][1][d],
		_puntos[mini(j + 2, ult)][1][d], i / float(TRAMOS) - j)


func _trozo(a: Vector3, b: Vector3, c: Vector3, d: Vector3, op_ab: float, op_cd: float, velo: float) -> void:
	for v: Array in [[a, 0.0, op_ab], [b, 1.0, op_ab], [c, 0.0, op_cd], [c, 0.0, op_cd], [b, 1.0, op_ab], [d, 1.0, op_cd]]:
		_malla.surface_set_color(Color(1, 1, 1, v[2]))
		_malla.surface_set_uv(Vector2(0.0, v[1]))
		_malla.surface_set_uv2(Vector2(velo, 0.0))
		_malla.surface_add_vertex(v[0])
