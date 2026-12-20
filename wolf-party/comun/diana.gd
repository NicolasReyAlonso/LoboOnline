class_name Diana
extends CharacterBody3D
## Muñeco de prácticas: recibe golpes como un personaje (vida, empujón), enseña encima su barra con "vida / máxima" y,
## a 0, cae de espaldas y se levanta entero a los "derribado_s" segundos. Se monta solo (colisión y malla) en _ready.

@export var vida_maxima := 100.0
@export var peso := 1.0
@export var derribado_s := 3.0
@export var color := Color(0.62, 0.50, 0.30)

var vida := 100.0
var escudo: Escudo                   ## como Personaje.escudo
var vinculo: Vinculo                 ## como Personaje.vinculo
var veneno: Veneno                   ## como Personaje.veneno
var golpes := 0                      ## los que ha recibido (para las pruebas)
var _cuerpo: Node3D
var _lleno: MeshInstance3D
var _texto: Label3D
var _derribado_t := -1.0

const ALTO := 1.8
const ANCHO_BARRA := 0.9


func _ready() -> void:
	add_to_group(&"golpeables")
	vida = vida_maxima
	var forma := CapsuleShape3D.new()
	forma.radius = 0.35
	forma.height = ALTO
	var col := CollisionShape3D.new()
	col.shape = forma
	col.position.y = ALTO / 2.0
	add_child(col)
	_cuerpo = Node3D.new()
	add_child(_cuerpo)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	var tronco := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = 0.33
	c.height = 1.45
	c.material = mat
	tronco.mesh = c
	tronco.position.y = 0.725
	_cuerpo.add_child(tronco)
	var cabeza := MeshInstance3D.new()
	var e := SphereMesh.new()
	e.radius = 0.2
	e.height = 0.4
	e.material = mat
	cabeza.mesh = e
	cabeza.position.y = 1.6
	_cuerpo.add_child(cabeza)
	_barra()


func _barra() -> void:
	var fondo := MeshInstance3D.new()
	fondo.mesh = _quad(Color(0, 0, 0, 0.6), ANCHO_BARRA + 0.04, 0.12, 0.0)
	fondo.position.y = ALTO + 0.35
	add_child(fondo)
	_lleno = MeshInstance3D.new()
	_lleno.mesh = _quad(Color(0.8, 0.12, 0.1), ANCHO_BARRA, 0.08, 0.0)
	_lleno.position = Vector3(0, ALTO + 0.35, 0)
	add_child(_lleno)
	_texto = Label3D.new()
	_texto.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_texto.no_depth_test = true
	_texto.font_size = 40
	_texto.outline_size = 10
	_texto.pixel_size = 0.004
	_texto.position.y = ALTO + 0.55
	add_child(_texto)
	_actualizar()


# rectángulo de cara a la cámara, corrido "desde" (m) a la derecha
func _quad(c: Color, ancho: float, alto: float, desde: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(ancho, alto)
	q.center_offset = Vector3(desde, 0, 0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.no_depth_test = true
	m.albedo_color = c
	q.material = m
	return q


func _actualizar() -> void:
	# de cara a la cámara solo vale la escala del nodo: el desplazamiento va en la malla, para que el borde izquierdo
	# se quede en su sitio (f * (o - W/2) = -W/2)
	var f := maxf(clampf(vida / vida_maxima, 0.0, 1.0), 0.001)
	_lleno.scale.x = f
	(_lleno.mesh as QuadMesh).center_offset.x = ANCHO_BARRA / 2.0 - ANCHO_BARRA / (2.0 * f)
	_texto.text = "%d / %d" % [ceili(vida), ceili(vida_maxima)]


## Como Personaje.recibir_golpe.
func recibir_golpe(danio: float, empuje: Vector3, _autor: Node = null, aturde := 0.0) -> void:
	if escudo:
		danio = escudo.absorber(danio, empuje)
		empuje *= Escudo.EMPUJE
		aturde = 0.0
	if aturde > 0.0 and has_method(&"aturdir"):
		call(&"aturdir", aturde)
	golpes += 1
	velocity += empuje / peso
	if _derribado_t >= 0.0:
		return
	if vinculo:
		vinculo.compartir(self, danio, _autor)
	vida = maxf(vida - danio, 0.0)
	_actualizar()
	if vida <= 0.0:
		_caer()


func _caer() -> void:
	if veneno:
		veneno.quitar()
	_actualizar()
	_derribado_t = 0.0
	create_tween().tween_property(_cuerpo, "rotation:x", -PI / 2.0, 0.4).set_ease(Tween.EASE_OUT)


## Como Personaje.recibir_efecto, pero solo el veneno: ni se resbala ni se teletransporta.
func recibir_efecto(que: StringName, args: Array, autor: Node = null) -> void:
	if que == &"envenenar" and escudo == null and _derribado_t < 0.0:
		Veneno.poner(self, args[0], args[1], autor)
	elif que == &"quitar_veneno" and veneno:
		veneno.quitar()


## Como Personaje.perder_por_veneno.
func perder_por_veneno(danio: float, autor: Node = null, repartir := true) -> void:
	if _derribado_t >= 0.0:
		return
	if vinculo and repartir:
		var otro := vinculo.pareja(self)
		if is_instance_valid(otro) and otro.has_method(&"perder_por_veneno"):
			otro.call(&"perder_por_veneno", danio, autor, false)
	if danio < vida:
		vida -= danio
		_actualizar()
	else:
		vida = 0.0
		_caer()


## Como Personaje.curar.
func curar(cuanto: float) -> void:
	if _derribado_t < 0.0:
		vida = minf(vida + cuanto, vida_maxima)
		_actualizar()


func esta_derribado() -> bool:
	return _derribado_t >= 0.0


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	var hv := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, (9.0 if is_on_floor() else 1.0) * delta)
	velocity = Vector3(hv.x, velocity.y, hv.z)
	move_and_slide()
	if _derribado_t >= 0.0:
		_derribado_t += delta
		if _derribado_t >= derribado_s:
			_derribado_t = -1.0
			vida = vida_maxima
			_actualizar()
			create_tween().tween_property(_cuerpo, "rotation:x", 0.0, 0.6)
