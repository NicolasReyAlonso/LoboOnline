# Recorre siempre la misma partitura de teclas con el lobo y guarda lo que hace en cada fotograma: sirve para comparar
# su comportamiento antes y después de tocar el código.
#   godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/regresion_lobo.tscn -- <salida.json>
extends Node3D

# [segundos, acciones mantenidas, acción que se pulsa al empezar]
const PARTITURA = [[1.0, [], ""], [2.5, ["mover_adelante"], ""], [2.0, ["mover_adelante", "correr"], ""],
	[2.0, ["mover_adelante", "caminar"], ""], [1.0, [], ""], [2.5, [], "saltar"], [1.5, ["mover_adelante", "correr"], ""],
	[2.0, ["mover_adelante", "correr"], "saltar"], [1.0, [], ""], [2.0, [], "accion_principal"], [2.0, [], "accion_secundaria"],
	[2.0, ["mover_izquierda"], "accion_principal"], [2.0, ["mover_atras"], "accion_secundaria"], [1.0, [], ""]]

var lobo: CharacterBody3D
var filas := []


func _ready() -> void:
	var suelo := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(400, 1, 400)
	forma.shape = caja
	suelo.add_child(forma)
	suelo.position.y = -0.5
	add_child(suelo)
	lobo = (load("res://personajes/lobo/lobo.tscn") as PackedScene).instantiate()
	add_child(lobo)
	for paso in PARTITURA:
		for a in paso[1]:
			Input.action_press(a)
		if paso[2] != "":
			_pulsar(paso[2], true)
		for i in roundi(paso[0] * 60.0):
			await get_tree().physics_frame
			if i == 6 and paso[2] != "":
				_pulsar(paso[2], false)
			filas.append(_fila())
		for a in paso[1]:
			Input.action_release(a)
	var args := OS.get_cmdline_user_args()
	var f := FileAccess.open(args[0] if args.size() > 0 else "user://regresion.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(filas))
	f.close()
	print("REGRESION ", filas.size(), " fotogramas, posición final ", lobo.global_position)
	get_tree().quit()


func _pulsar(a: String, si: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = si
	Input.parse_input_event(e)


func _fila() -> Array:
	var sk: Skeleton3D = lobo.find_children("*", "Skeleton3D", true, false)[0]
	var cadera := sk.get_bone_global_pose(sk.find_bone("Hips")).origin
	var mano := sk.get_bone_global_pose(sk.find_bone("RightHand")).origin
	var p := lobo.global_position
	return [p.x, p.y, p.z, lobo.velocity.y, String(lobo.estado_anim), String(lobo.accion), lobo.mezcla_marchas,
		(lobo.get_node("Modelo") as Node3D).rotation.y, cadera.x, cadera.y, cadera.z, mano.x, mano.y, mano.z]
