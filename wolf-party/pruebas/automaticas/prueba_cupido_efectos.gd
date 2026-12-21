# Prueba de los efectos de Cupido: la cola de chispas de la flecha (sale en vuelo y se apaga al clavarse), el chispazo al
# clavarse, los corazones al enamorar a dos, el corazón partido al deshacerse el vínculo, el aletazo (aire y plumas) y las
# plumas de las alas al planear. Con ventana guarda fotos.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_cupido_efectos.tscn -- [carpeta de fotos]
# Sin ventana (--headless) comprueba lo mismo, pero sin fotos.
extends "res://pruebas/automaticas/prueba_cupido.gd"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and DisplayServer.get_name() != "headless":
		out = args[0]
		DirAccess.make_dir_recursive_absolute(out)
	var suelo := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(60, 1, 60)
	c.shape = caja
	suelo.add_child(c)
	suelo.position.y = -0.5
	add_child(suelo)
	var piso := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(60, 60)
	piso.mesh = plano
	add_child(piso)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sol)
	var entorno := WorldEnvironment.new()
	entorno.environment = Environment.new()
	entorno.environment.background_mode = Environment.BG_COLOR
	entorno.environment.background_color = Color(0.55, 0.65, 0.8)
	entorno.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	entorno.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	add_child(entorno)
	cupido = _poner("cupido", Vector3(0, 0.05, 0)) as Cupido
	for i in 4:
		otros.append(_poner(["lobo", "bruja", "cazador", "elfo"][i], SITIOS[i]))
	await seg(0.6)
	await _flechas()
	await _alas()
	print("FALLOS ", fallos)
	get_tree().quit()


func _flechas() -> void:
	var a := otros[0]
	var b := otros[1]
	cupido.flechas = 10
	var salidas := []
	cupido.flecha_disparada.connect(func(fl: Node3D) -> void: salidas.append(fl))
	var cola := a.global_position + Vector3(0, 1.0, -3.0)
	cupido.en_todos(&"_lanzar_flecha", [cola, Vector3(0, 0, 1) * cupido.rapidez_flecha])
	await get_tree().physics_frame
	await get_tree().physics_frame
	var f: Node3D = salidas[0] if not salidas.is_empty() else null
	var c := f.get_node_or_null(^"Cola") as CPUParticles3D if f else null
	comprobar("la flecha lleva la cola de chispas, encendida", c != null and c.emitting)
	await seg(0.12)
	comprobar("al clavarse: chispazo rosa y la cola se apaga", not _llamados("ChispazoFlecha").is_empty()
		and c != null and is_instance_valid(c) and not c.emitting)
	await seg(0.4)
	await _disparar(b)
	await get_tree().process_frame
	var corazones := _llamados("Enamorados")
	comprobar("al enamorarlos, el corazón en cada uno", a.vinculo != null and corazones.size() == 2, corazones.size())
	await seg(0.12)
	await _foto_de("enamorados", Vector3(-2, 1.2, 8))
	await seg(1.4)
	comprobar("y se va", _llamados("Enamorados").is_empty())
	# otra pareja: el vínculo de antes se rompe
	await _disparar(otros[2])
	await _disparar(otros[3])
	await get_tree().process_frame
	var rotos := _llamados("CorazonRoto")
	comprobar("otra pareja: el corazón de los de antes se parte", a.vinculo == null and rotos.size() == 2, rotos.size())
	await seg(0.25)
	await _foto_de("corazon_roto", Vector3(-2, 1.6, 8), 4.5)
	await seg(1.2)
	comprobar("y se va", _llamados("CorazonRoto").is_empty())
	# en una partida, quien no ve el vínculo no ve los corazones
	var v: Vinculo = otros[2].vinculo
	Red.en_partida = true
	var antes := _llamados("CorazonRoto").size()
	EfectosCupido.romper(v)
	EfectosCupido.enamorar(v)
	comprobar("en una partida, quien no ve el vínculo no ve los corazones",
		_llamados("CorazonRoto").size() == antes and _llamados("Enamorados").is_empty())
	Red.en_partida = false
	await seg(0.5)


func _alas() -> void:
	cupido.recolocar(Transform3D(Basis.IDENTITY, Vector3(0, 2.5, -4)))
	await seg(0.15)
	cupido.estamina = cupido.estamina_maxima
	cupido._doble_salto()
	await get_tree().process_frame
	var al := find_child("Aletazo", true, false)
	comprobar("aletazo: el aire y las plumas", al != null and al.find_child("Plumas", false, false) != null)
	await seg(0.25)
	await _foto_de("aletazo", cupido.global_position + Vector3.UP * 0.6, 4.0)
	await seg(1.8)
	comprobar("y se va", find_child("Aletazo", true, false) == null)
	comprobar("sin planear, las alas no sueltan nada", not cupido.plumas_planeo.sale())
	cupido.recolocar(Transform3D(Basis.IDENTITY, Vector3(0, 6.0, -4)))
	for i in 18:                         # sin nadie que lo mande, Cupido deja de planear: se le vuelve a poner
		cupido.planeando = true
		await get_tree().process_frame
	comprobar("planeando, las alas sueltan plumas y chispas", cupido.plumas_planeo.sale())
	for i in 20:
		cupido.planeando = true
		await get_tree().process_frame
	await _foto_de("planeo", cupido.global_position + Vector3.UP * 0.8, 3.5)
	cupido.planeando = false
	await seg(0.1)
	comprobar("al dejar de planear, ya no", not cupido.plumas_planeo.sale())


# los nodos de efectos que empiezan por "nombre" (Godot renombra a los hermanos que se llaman igual)
func _llamados(nombre: String) -> Array:
	return find_children(nombre + "*", "", true, false) + find_children("@*" + nombre + "*", "", true, false)
