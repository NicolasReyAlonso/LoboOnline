# Prueba de la física del pecho de la bruja (huesos PechoLeft/PechoRight, grupo "pecho" de fisica.json): que se mueva
# al andar, saltar y volar en escoba, que el movimiento sea sutil (no atraviese corsé ni cuerpo) y que en gráficos
# Baja se quede rígido. Guarda fotos si hay ventana.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_pecho.tscn -- <carpeta de fotos>
extends "res://pruebas/automaticas/prueba_juego.gd"

var p: Bruja
var _sk: Skeleton3D
var _hueso := -1
var _reposo := Quaternion.IDENTITY
var _max := 0.0           ## mayor giro del hueso (grados) respecto a su pose de reposo desde que se puso a cero


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_pecho"
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.0)
	await boton(JOY_BUTTON_START)
	await boton(JOY_BUTTON_DPAD_DOWN)
	await boton(JOY_BUTTON_A)
	await seg(0.5)
	p = juego.personaje as Bruja
	comprobar("jugando con la bruja", p != null and p.controlable)
	_sk = p.montaje.esqueleto
	_hueso = _sk.find_bone("PechoLeft_0")
	comprobar("el esqueleto tiene los huesos del pecho", _hueso >= 0 and _sk.find_bone("PechoRight_0") >= 0)
	comprobar("hay una cadena de física del pecho", _cadenas_pecho() == 2, _cadenas_pecho())
	_reposo = _sk.get_bone_rest(_hueso).basis.get_rotation_quaternion()
	_sk.skeleton_updated.connect(_medir)
	_de_frente()

	await seg(1.0)
	_max = 0.0
	await seg(1.5)
	comprobar("quieta: el pecho casi no se mueve", _max < 1.5, _max)
	await foto("pecho_reposo")

	_max = 0.0
	tecla(KEY_S, true)
	await seg(0.35)
	await foto("pecho_andar_a")
	await seg(0.25)
	await foto("pecho_andar_b")
	await seg(1.4)
	tecla(KEY_S, false)
	comprobar("andando: se mueve, pero poco", _max > 0.3 and _max < 18.0, _max)

	_max = 0.0
	await boton(JOY_BUTTON_A)
	await seg(0.25)
	await foto("pecho_salto")
	await seg(1.2)
	comprobar("saltando: se mueve, pero poco", _max > 0.3 and _max < 18.0, _max)

	# volando en escoba
	var escoba := juego.get_node("Escobas/Escoba1") as Escoba
	await junto_a(escoba)
	await pulsar_tecla(KEY_E)
	await seg(2.2)
	comprobar("montada", p.modo == Bruja.Modo.VOLANDO, p.modo)
	_max = 0.0
	tecla(KEY_SPACE, true)
	await seg(0.8)
	tecla(KEY_SPACE, false)
	tecla(KEY_S, true)
	await seg(0.8)
	await foto("pecho_vuelo")
	tecla(KEY_SHIFT, true)
	await seg(1.0)
	await foto("pecho_vuelo_rapido")
	tecla(KEY_SHIFT, false)
	tecla(KEY_S, false)
	comprobar("volando: se mueve, pero poco", _max > 0.3 and _max < 18.0, _max)

	# gráficos Baja: sin física del pecho (se monta de nuevo con otro nivel)
	var nivel_antes: int = Graficos.nivel
	Graficos.nivel = Graficos.Nivel.BAJA
	var inst: Node3D = (load("res://personajes/bruja/bruja.tscn") as PackedScene).instantiate() as Node3D
	add_child(inst)
	await seg(0.5)
	var rigida := 0
	var sim: SpringBoneSimulator3D = inst.find_children("Fisica", "SpringBoneSimulator3D", true, false)[0]
	for i in sim.setting_count:
		if sim.get_root_bone_name(i).begins_with("Pecho"):
			rigida += 1
	comprobar("Baja: el pecho va rígido (sin cadena)", rigida == 0, rigida)
	inst.queue_free()
	Graficos.nivel = nivel_antes as Graficos.Nivel
	print("FALLOS ", fallos)
	get_tree().quit()


func _cadenas_pecho() -> int:
	var sim: SpringBoneSimulator3D = _sk.find_children("Fisica", "SpringBoneSimulator3D", true, false)[0]
	var n := 0
	for i in sim.setting_count:
		if sim.get_root_bone_name(i).begins_with("Pecho"):
			n += 1
	return n


func _medir() -> void:
	var r := _sk.get_bone_pose_rotation(_hueso)
	_max = maxf(_max, rad_to_deg(r.angle_to(_reposo)))


func junto_a(cual: Escoba) -> void:
	var donde := cual.cuerpo.global_position + Vector3(-1.6, 0, -1.3)
	donde.y = cual.global_position.y
	p.recolocar(Transform3D(Basis.IDENTITY, donde))
	await seg(0.8)
	var d := cual.cuerpo.global_position - (p.global_position + Vector3.UP * p.ficha.camara_altura)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	juego.camara._yaw = atan2(-d.x, -d.z)
	juego.camara._pitch = atan2(d.y, Vector2(d.x, d.z).length())
	await seg(0.8)
	_de_frente()


## Cámara de frente y cerca, para ver el pecho en las fotos (y la bruja anda hacia la cámara: tecla S).
func _de_frente() -> void:
	juego.camara._yaw = 0.0 if p.modo != Bruja.Modo.VOLANDO else juego.camara._yaw + PI
	juego.camara._pitch = deg_to_rad(-5.0)
	juego.camara.distancia = 2.4
	juego.camara._distancia_objetivo = 2.4
