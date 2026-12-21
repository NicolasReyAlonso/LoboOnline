# Prueba del daño por caída (Personaje._vigilar_caida / recibir_caida): cada personaje se deja caer desde varias alturas y se
# mira cuánta vida pierde: nada hasta CAIDA_SEGURA, la mitad a mitad de camino y muerte a CAIDA_MORTAL.
#   godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_caida.tscn -- [personaje,...]
extends Node3D

var fallos := 0


func _ready() -> void:
	var suelo := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(40, 1, 40)
	c.shape = caja
	suelo.add_child(c)
	suelo.position = Vector3(0, -0.5, 0)
	add_child(suelo)
	var nombres: Array = ["hombre_lobo", "lobo", "lobo_albino", "bruja", "cazador", "vidente", "papanoel", "baltasar", "cupido", "elfo"]
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		nombres = Array(args[0].split(","))
	var medio := (Personaje.CAIDA_SEGURA + Personaje.CAIDA_MORTAL) / 2.0
	for n: String in nombres:
		var v := await _caer(n, 1.5)                                   # un salto o un escalón: nada
		comprobar("%s: caer %.1f m no hace daño" % [n, 1.5], v == 100.0, v)
		v = await _caer(n, Personaje.CAIDA_SEGURA - 0.5)
		comprobar("%s: caer %.1f m (justo por debajo) tampoco" % [n, Personaje.CAIDA_SEGURA - 0.5], v == 100.0, v)
		v = await _caer(n, medio)
		comprobar("%s: caer %.1f m quita la mitad (%.0f)" % [n, medio, v], absf(v - 50.0) < 6.0, v)
		var p := await _caer_p(n, Personaje.CAIDA_MORTAL + 3.0)
		comprobar("%s: caer %.0f m mata (vida %.0f, derribado: %s)" % [n, Personaje.CAIDA_MORTAL + 3.0, p.vida, p.esta_derribado()],
			p.vida <= 0.0 and p.esta_derribado(), p.vida)
		p.queue_free()
		await get_tree().process_frame
	print("FALLOS ", fallos)
	get_tree().quit()


func _caer_p(n: String, altura: float) -> Personaje:
	var p := (load("res://personajes/%s/%s.tscn" % [n, n]) as PackedScene).instantiate() as Personaje
	add_child(p)
	p.position = Vector3(0, 0.05, 0)
	await seg(0.6)                                                   # se asienta en el suelo
	p.global_position = Vector3(0, 0.05 + altura, 0)
	p.velocity = Vector3.ZERO
	await seg(sqrt(2.0 * altura / p.gravedad) + 1.2)                 # cae y aterriza
	return p


func _caer(n: String, altura: float) -> float:
	var p := await _caer_p(n, altura)
	var v := p.vida
	p.queue_free()
	await get_tree().process_frame
	return v


func comprobar(que: String, ok: bool, dato: Variant = null) -> void:
	if not ok:
		fallos += 1
	print("PRUEBA ", "ok   " if ok else "FALLA", " ", que, "  ", dato if dato != null else "")


func seg(s: float) -> void:
	await get_tree().create_timer(s).timeout
