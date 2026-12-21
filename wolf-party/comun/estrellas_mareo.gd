class_name EstrellasMareo
extends Node3D
## Las estrellas que giran sobre la cabeza de quien está aturdido (por un azadazo, un parry, el rugido, una carta...): CUANTAS
## estrellas doradas en corro, un poco inclinado, que dan una vuelta cada PERIODO segundos y van titilando. Salen y se van
## creciendo y menguando. Siguen al hueso Head (o a lo alto de la cápsula si no hay), y no se ven con el modelo escondido
## (el elfo disfrazado) ni derribado.
##
## La pone Personaje.aturdir() (en todos los equipos: el aturdimiento llega a todos por la red); si ya hay, solo se alarga.

const CUANTAS := 5
const RADIO := 0.24                   ## m
const PERIODO := 1.1                  ## s por vuelta
const ENCIMA := 0.24                  ## m por encima del hueso de la cabeza
const LADO := 0.13                    ## m de cada estrella
const COLOR := Color(1.0, 0.86, 0.30)
const ENTRA := 0.15                   ## s que tarda en salir (y en irse)

var quien: Personaje
var _esqueleto: Skeleton3D
var _cabeza := -1
var _t := 0.0
var _escala := 0.0
var _estrellas: Array[MeshInstance3D] = []

static var _material: StandardMaterial3D


func _init(de: Personaje) -> void:
	name = "EstrellasMareo"
	quien = de
	top_level = true


func _ready() -> void:
	var sks := quien.modelo.find_children("*", "Skeleton3D", true, false) if quien.modelo else []
	if not sks.is_empty():
		_esqueleto = sks[0]
		_cabeza = _esqueleto.find_bone("Head")
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_material.albedo_texture = textura()
		_material.vertex_color_use_as_albedo = true
	var plano := QuadMesh.new()
	plano.size = Vector2.ONE * LADO
	for i in CUANTAS:
		var e := MeshInstance3D.new()
		e.mesh = plano
		e.material_override = _material
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(e)
		_estrellas.append(e)
	_seguir()


## Pone las estrellas a "p" (o alarga las que ya tenga).
static func poner(p: Personaje) -> void:
	if p.has_node(^"EstrellasMareo"):
		return
	p.add_child(EstrellasMareo.new(p))


## ¿Se ven ahora?
func se_ven() -> bool:
	return visible and _escala > 0.05


func _process(delta: float) -> void:
	if not is_instance_valid(quien):
		queue_free()
		return
	var sigue := quien.esta_aturdido() and not quien.esta_derribado() and not quien.muerto
	_escala = move_toward(_escala, 1.0 if sigue else 0.0, delta / ENTRA)
	if not sigue and _escala <= 0.0:
		queue_free()
		return
	_t += delta
	visible = quien.modelo == null or quien.modelo.is_visible_in_tree()
	_seguir()


func _seguir() -> void:
	var centro := quien.global_position + Vector3.UP * 1.7
	if _esqueleto and _cabeza >= 0:
		centro = (_esqueleto.global_transform * _esqueleto.get_bone_global_pose(_cabeza)).origin + Vector3.UP * ENCIMA
	global_position = centro
	var giro := _t / PERIODO * TAU
	for i in _estrellas.size():
		var a := giro + float(i) / _estrellas.size() * TAU
		var e := _estrellas[i]
		# el corro un poco inclinado: sube por un lado y baja por el otro
		e.position = Vector3(cos(a) * RADIO, sin(a) * RADIO * 0.25, sin(a) * RADIO) * _escala
		var brillo := 0.75 + 0.25 * sin(_t * 9.0 + i * 1.7)
		e.scale = Vector3.ONE * _escala * (0.8 + 0.2 * brillo)
		(e as GeometryInstance3D).transparency = 1.0 - brillo


static var _textura: Texture2D


## Una estrella de cinco puntas con un halo suave (64 x 64).
static func textura() -> Texture2D:
	if _textura:
		return _textura
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) / 2.0
	for y in n:
		for x in n:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5) - c) / (n / 2.0)
			var r := p.length()
			var ang := atan2(p.x, -p.y)
			# radio del borde de la estrella en ese ángulo: de 1 (puntas) a 0.45 (entre puntas)
			var k := absf(fposmod(ang / TAU * 5.0, 1.0) - 0.5) * 2.0
			var borde := lerpf(0.42, 0.95, pow(k, 1.6))
			var dentro := clampf((borde - r) * n * 0.5, 0.0, 1.0)
			var halo := clampf(1.0 - r, 0.0, 1.0) * 0.35
			var a := maxf(dentro, halo * halo)
			var col := COLOR.lerp(Color(1, 1, 0.9), clampf(1.0 - r * 1.6, 0.0, 1.0) * dentro)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	_textura = ImageTexture.create_from_image(img)
	return _textura
