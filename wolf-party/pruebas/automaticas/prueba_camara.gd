extends Node
## La cámara y los demás: con otros jugadores pegados detrás no se mete dentro del propio, y con una pared detrás sí se
## acerca. Mira también los que llegan después de empezar (en red, los que tardan en cargar).
##
##   godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_camara.tscn

var _fallos := 0


func _ready() -> void:
	var juego: Node = load("res://pruebas/entorno_lobo/entorno_lobo.tscn").instantiate()
	add_child(juego)
	await seg(0.5)
	var yo := _poner(juego, "cazador", Vector3(0, 0.1, 0))
	var camara: CamaraTerceraPersona = juego.camara
	camara.bloqueada = false
	camara.seguir(yo, 1.75, 5.5)
	camara.detras(yo.modelo.rotation.y)
	await seg(1.0)
	var brazo: SpringArm3D = camara.get_node("Inclinacion/Brazo")
	var libre := brazo.get_hit_length()
	comprobar("sin nadie detrás, a su distancia", libre > 5.0, libre)
	var atras := (camara.vista().global_position - yo.global_position) * Vector3(1, 0, 1)
	atras = atras.normalized()
	for n: String in ["lobo", "elfo"]:
		_poner(juego, n, yo.global_position + atras * (1.0 if n == "lobo" else 2.2))
	await seg(1.0)
	comprobar("con dos pegados detrás, igual", absf(brazo.get_hit_length() - libre) < 0.2, brazo.get_hit_length())
	var pared := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	forma.shape = BoxShape3D.new()
	(forma.shape as BoxShape3D).size = Vector3(8, 8, 0.4)
	pared.add_child(forma)
	juego.add_child(pared)
	pared.global_position = yo.global_position + atras * 3.5
	pared.look_at(yo.global_position)
	await seg(0.6)
	comprobar("con una pared detrás, se acerca", brazo.get_hit_length() < 4.0 and brazo.get_hit_length() > 2.0, brazo.get_hit_length())
	print("FALLOS ", _fallos)
	get_tree().quit(1 if _fallos else 0)


func _poner(juego: Node, carpeta: String, donde: Vector3) -> Personaje:
	var p: Personaje = (load("res://personajes/%s/%s.tscn" % [carpeta, carpeta]) as PackedScene).instantiate()
	p.controlable = false
	juego.add_child(p)
	p.recolocar(Transform3D(Basis.IDENTITY, donde))
	return p


func seg(s: float) -> void:
	await get_tree().create_timer(s).timeout


func comprobar(que: String, bien: bool, dato: Variant = "") -> void:
	if not bien:
		_fallos += 1
	print("PRUEBA %s %s  %s" % ["ok   " if bien else "FALLA", que, dato])
