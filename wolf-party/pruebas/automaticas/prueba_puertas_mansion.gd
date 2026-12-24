# Las puertas de la mansión, una por una: que cerradas tapan el hueco, que al girar no se meten en ningún mueble y que se abren, se
# pasa por ellas y se cierran por los dos lados. "parte=k/n" hace una de cada n.
#   godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_puertas_mansion.tscn -- [quien=lobo] [parte=1/3]
extends "res://pruebas/automaticas/prueba_mansion.gd"

const CUANTAS := 31
const LEJOS := 1.5                   ## m a los que se pone delante


func _ready() -> void:
	var quien := "lobo"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("quien="):
			quien = a.substr(6)
		elif a.begins_with("parte="):
			parte = int(a.substr(6).get_slice("/", 0)) - 1
			partes = int(a.substr(6).get_slice("/", 1))
	juego = (load("res://mapas/mansion/mansion.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(0.5)
	for f: FichaPersonaje in juego.fichas:
		if f.resource_path.get_base_dir().get_file() == quien:
			juego.jugar(f)
	p = juego.personaje
	p.mando = mando
	await seg(0.3)
	juego.get_node(^"CicloDia").avanza = false           # que no amanezca: se repartirían otra vez los objetos
	for sitio in juego.reparto._ocupados:                # sin nada suelto al lado, que E lo cogería antes
		juego.reparto._ocupados[sitio][1].queue_free()
	juego.reparto._ocupados.clear()
	await seg(0.1)
	var todas := get_tree().get_nodes_in_group(&"puertas")
	comprobar("hay %d puertas, cerradas" % CUANTAS, todas.size() == CUANTAS and todas.all(func(n: Puerta) -> bool: return not n.abierta), todas.size())
	comprobar("cada una se dibuja con dos partes de la casa", todas.all(func(n: Puerta) -> bool: return _unos(n.get_meta("zonas", 0)) == 2))
	comprobar("nadie aparece pegado a una puerta", _entradas_libres(todas))
	var no_tapan := []
	var chocan := []
	var no_pasan := []
	for i in todas.size():
		if i % partes != parte:
			continue
		var pu := todas[i] as Puerta
		if not _tapa(pu):
			no_tapan.append(pu.name)
		chocan.append_array(_con_que_choca(pu))
		for lado: float in [1.0, -1.0]:
			var fallo := await _pasar(pu, lado)
			if fallo != "":
				no_pasan.append("%s, lado %d: %s" % [pu.name, lado, fallo])
	comprobar("cerradas tapan el hueco", no_tapan.is_empty(), no_tapan)
	comprobar("al girar no se meten en nada", chocan.is_empty(), chocan)
	comprobar("%s las abre, pasa y las cierra por los dos lados" % quien, no_pasan.is_empty(), no_pasan)
	print("FALLOS %d (%d s de juego en %d s)" % [fallos, Engine.get_physics_frames() / 60, Time.get_ticks_msec() / 1000])
	get_tree().quit()


func _unos(n: int) -> int:
	var r := 0
	for k in 63:
		r += n >> k & 1
	return r


func _entradas_libres(todas: Array) -> bool:
	for e: Transform3D in juego.entradas():
		for pu: Puerta in todas:
			if pu.punto_de_uso().distance_to(e.origin + Vector3.UP * 1.3) < 1.0:
				return false
	return true


# rayos por todo el hueco, de lado a lado: ninguno pasa
func _tapa(pu: Puerta) -> bool:
	var e := juego.get_world_3d().direct_space_state
	for x: float in [0.03, 0.4, 0.75, 1.1, 1.45]:
		for y: float in [0.1, 1.3, 2.5]:
			if e.intersect_ray(PhysicsRayQueryParameters3D.create(pu.to_global(Vector3(x, y, 1.0)), pu.to_global(Vector3(x, y, -1.0)), 1)).is_empty():
				return false
	return true


# lo sólido por lo que pasa la hoja mientras gira hacia cada lado
func _con_que_choca(pu: Puerta) -> Array:
	var suyo := (pu.find_children("*", "StaticBody3D", false, false)[0] as StaticBody3D).get_rid()
	var hoja := BoxShape3D.new()
	hoja.size = Vector3(1.15, 2.4, 0.04)
	var r := []
	for lado: float in [1.0, -1.0]:
		for k in range(1, 7):
			var giro := pu.gira * lado * k / 6.0
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = hoja
			q.transform = pu.global_transform * Transform3D(Basis(Vector3.UP, giro), Basis(Vector3.UP, giro) * Vector3(0.88, 1.32, 0.0))
			q.exclude = [suyo, p.get_rid()]
			q.collision_mask = 1
			for c: Dictionary in juego.get_world_3d().direct_space_state.intersect_shape(q, 4):
				var que := "%s hacia %d: %s" % [pu.name, lado, juego.get_path_to(c.collider)]
				if que not in r:
					r.append(que)
	return r


# desde "lado", andando de verdad: va hasta ella, la abre, pasa, se vuelve y la cierra
func _pasar(pu: Puerta, lado: float) -> String:
	pu.reponer()
	var medio := Vector3(Puerta.HOJA.x / 2.0, 0.05, 0.0)
	var aqui := pu.to_global(medio + Vector3(0.0, 0.0, LEJOS * lado))
	var alli := pu.to_global(medio - Vector3(0.0, 0.0, LEJOS * lado))
	p.recolocar(Transform3D(Basis.IDENTITY, aqui))
	await seg(0.5)
	await _ir(alli, 0.8)
	if (pu.to_local(p.global_position).z * lado) < 0.1:
		return "la atraviesa cerrada"
	if Interactuable.apuntado_por(p) != pu:
		return "no la tiene a mano (%s)" % Interactuable.apuntado_por(p)
	await _usar()
	if not pu.abierta:
		return "no se abre"
	await _ir(alli, 3.0)
	if p.global_position.distance_to(alli) > 0.6:
		return "no pasa: se queda en %s" % p.global_position
	await _ir(aqui, 0.25)
	if Interactuable.apuntado_por(p) != pu:
		return "por detrás no la tiene a mano (%s)" % Interactuable.apuntado_por(p)
	await _usar()
	await seg(0.6)
	return "" if not pu.abierta and _tapa(pu) else "no se cierra"


func _usar() -> void:
	p._interactuar()                                     # lo que hace la tecla E (el mando de las pruebas no manda teclas sueltas)
	await seg(0.6)


func _ir(donde: Vector3, s: float) -> void:
	for i in roundi(s * 60.0):
		if Vector2(p.global_position.x - donde.x, p.global_position.z - donde.z).length() < 0.35:
			break
		_hacia(donde)
		await get_tree().physics_frame
	mando.soltar_todo()
	await seg(0.15)
