class_name Escudo
extends Node3D
## Escudo que rodea a alguien: se queda con el daño de los golpes hasta que se gasta ("aguanta") o pasa su tiempo. Con él
## puesto tampoco lo aturden, y los empujones llegan a la cuarta parte. Lo pone Baltasar (Escudo.poner), y lo lleva
## cualquiera que tenga una variable "escudo" y la consulte en recibir_golpe (Personaje y Diana).

signal golpeado(danio: float)         ## ha parado un golpe
signal acabado(roto: bool)            ## roto a golpes, o se le ha pasado el tiempo. Para colgar efectos y sonidos

const EMPUJE := 0.25                  ## fracción del empujón que pasa
const AVISA_S := 1.5                  ## parpadea cuando le queda menos

var quien: Node3D
var autor: Node3D                     ## quien lo ha puesto
var aguanta := 60.0
var queda := 60.0                     ## lo que aún puede parar
var dura_s := 6.0
var tiempo := 0.0                     ## s que lleva puesto
var _malla := MeshInstance3D.new()
var _material := ShaderMaterial.new()
var _fuera := false


## ¿Se le puede poner a este nodo?
static func vale_para(n: Node) -> bool:
	return n is Node3D and &"escudo" in n and not (n.has_method(&"esta_derribado") and n.esta_derribado())


## Se lo pone a "a" (si ya llevaba uno, lo cambia por el nuevo).
static func poner(a: Node3D, cuanto: float, segundos: float, de: Node3D = null) -> Escudo:
	if a.escudo:
		a.escudo.quitar()
	var e := Escudo.new()
	e.name = "Escudo"
	e.quien = a
	e.autor = de
	e.aguanta = cuanto
	e.queda = cuanto
	e.dura_s = segundos
	a.escudo = e
	a.add_child(e)
	Sonidos.tocar(&"escudo_puesto", a.global_position + Vector3.UP, -3.0, 1.0, a)
	return e


func _ready() -> void:
	var alto := 1.8
	var radio := 0.35
	for c: CollisionShape3D in quien.find_children("*", "CollisionShape3D", false, false):
		if c.shape is CapsuleShape3D:
			alto = c.shape.height
			radio = c.shape.radius
	var capsula := CapsuleMesh.new()
	capsula.height = alto + 0.40
	capsula.radius = maxf(radio * 1.9, 0.68)
	capsula.radial_segments = 48
	capsula.rings = 16
	_material.shader = preload("res://comun/escudo.gdshader")
	_material.set_shader_parameter(&"alto", capsula.height / 2.0)
	_material.set_shader_parameter(&"radio", capsula.radius)
	_material.set_shader_parameter(&"aparece", 0.0)
	_material.set_shader_parameter(&"golpe", 0.0)
	_material.set_shader_parameter(&"roto", 0.0)         # hay que ponerlo para poder animarlo
	capsula.material = _material
	_malla.mesh = capsula
	_malla.position.y = alto / 2.0 + 0.03
	_malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_malla)
	create_tween().tween_property(_material, "shader_parameter/aparece", 1.0, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


## Para un golpe: devuelve el daño que pasa. En red solo lo para el del servidor; los de las copias, reflejar().
func absorber(danio: float, empuje: Vector3) -> float:
	var para := minf(danio, queda)
	queda -= para
	_parado(para, empuje)
	return danio - para


## En red, en las copias: el escudo del servidor ha parado un golpe y le queda "cuanto".
func reflejar(cuanto: float, empuje: Vector3) -> void:
	if _fuera:
		return
	var para := maxf(queda - cuanto, 0.0)
	queda = cuanto
	_parado(para, empuje)


func _parado(para: float, empuje: Vector3) -> void:
	var de := global_basis.inverse() * -empuje
	_material.set_shader_parameter(&"golpe_dir", de.normalized() if de.length() > 0.1 else Vector3.BACK)
	_material.set_shader_parameter(&"golpe", 1.0)
	create_tween().tween_property(_material, "shader_parameter/golpe", 0.0, 0.45)
	_material.set_shader_parameter(&"queda", queda / aguanta)
	golpeado.emit(para)
	if queda > 0.0:
		Sonidos.tocar(&"escudo_golpeado", global_position + Vector3.UP, -2.0)
	if queda <= 0.0:
		_acabar(true)


## Lo quita sin más (al volver al inicio, o al poner otro).
func quitar() -> void:
	_soltar()
	queue_free()


func _soltar() -> void:
	_fuera = true
	if is_instance_valid(quien) and quien.escudo == self:
		quien.escudo = null


func _acabar(se_rompe: bool) -> void:
	if _fuera:
		return
	_soltar()
	_malla.visible = true
	acabado.emit(se_rompe)
	Sonidos.tocar(&"escudo_roto" if se_rompe else &"escudo_fin", global_position + Vector3.UP, -2.0 if se_rompe else -5.0)
	var t := create_tween()
	if se_rompe:
		t.tween_property(_material, "shader_parameter/roto", 1.0, 0.45).set_ease(Tween.EASE_OUT)
	else:
		t.tween_property(_material, "shader_parameter/aparece", 0.0, 0.4)
	t.tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	if _fuera:
		return
	tiempo += delta
	var falta := dura_s - tiempo
	_malla.visible = falta > AVISA_S or fmod(falta, 0.3) < 0.2
	if falta <= 0.0:
		_acabar(false)
