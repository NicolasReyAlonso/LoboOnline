# Prueba de la ropa en movimiento de verdad (mando virtual): corre, da la vuelta, se para en seco, gira... y mide cuánto
# se mete cada cadena de ropa (capa, falda) en las cápsulas del cuerpo, descontando lo que ya se mete en reposo.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_ropa_mov.tscn -- <carpeta> [personaje] [eje x] [eje y]
#         [sin] [fotos] [apuntando] [direcciones] [giros] [grupos=faldon,...]
# sin: con RopaColisiones apagado (para comparar); fotos: de lado cada 0,1 s al dar la vuelta (giro_NN.png en <carpeta>);
# apuntando: en vez de lo anterior, anda apuntando hacia delante, atrás y los lados; direcciones: anda en 8 direcciones
# (con apuntando, apuntando) y saca fotos desde 4 lados (dirN_vM.png), con lo más adelantada que va la capa respecto al
# pecho; giros: quieta, con el modelo girado y la capa empujada hacia delante (debe dar lo mismo en todos los giros);
# grupos: los que se miden si el personaje no lleva RopaColisiones.
extends Node3D

var out := "user://prueba_ropa_mov"
var cam: Camera3D
var p: Personaje


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS      # la cámara se mueve también con el juego en pausa (fotos)
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var quien := args[1] if args.size() > 1 else "vidente"
	var eje := Vector2(float(args[2]) if args.size() > 2 else 0.0, float(args[3]) if args.size() > 3 else -1.0)
	DirAccess.make_dir_recursive_absolute(out)
	var suelo := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(200, 1, 200)
	c.shape = caja
	suelo.add_child(c)
	suelo.position.y = -0.5
	add_child(suelo)
	for r in [Vector3(-40, 150, 0), Vector3(-30, -30, 0)]:
		var sol := DirectionalLight3D.new()
		sol.rotation_degrees = r
		add_child(sol)
	p = (load("res://personajes/%s/%s.tscn" % [quien, quien]) as PackedScene).instantiate() as Personaje
	p.process_mode = Node.PROCESS_MODE_PAUSABLE   # él sí se para en la pausa
	add_child(p)
	p.mando = MandoVirtual.new()
	cam = Camera3D.new()
	add_child(cam)
	cam.fov = 40.0
	cam.current = true
	await seg(1.0)
	_preparar_metrica(quien, args)
	if args.has("sin"):
		_rc.active = false
	_base_fase = true
	for i in 30:
		await get_tree().physics_frame
		pass
	_base_fase = false
	var escenas := {
		"dar la vuelta": [Vector2(0, -1), Vector2(0, 1)],
		"parar en seco": [Vector2(0, -1), Vector2.ZERO],
		"girar de lado": [Vector2(0, -1), Vector2(1, 0)],
		"izq a der": [Vector2(-1, 0), Vector2(1, 0)],
		"vuelta y vuelta": [Vector2(0, -1), Vector2(0, 1), Vector2(0, -1)],
	}
	if args.has("giros"):
		await _giros()
		get_tree().quit()
		return
	if args.has("direcciones"):
		await _direcciones(args.has("apuntando"))
		get_tree().quit()
		return
	if args.has("apuntando"):
		# apunta mientras tenga pulsada la acción secundaria (la vidente; "apuntando" se recalcula en cada paso)
		for e in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0)]:
			p.mando.soltar_todo()
			p.mando.pulsar(&"accion_secundaria")
			await seg(1.0)
			p.mando.eje = e
			_peor = 0.0
			_por.clear()
			for i in 90:
				await get_tree().physics_frame
				if i == 80:
					await foto("apunta_%d_%d" % [e.x, e.y])
			var top := _por.keys()
			top.sort_custom(func(a, b): return _por[a] > _por[b])
			print("APUNTANDO ", e, " modelo=%.0f" % rad_to_deg(p.modelo.rotation.y), " peor ", top.slice(0, 5).map(func(x): return "%s %.1f" % [x, _por[x] * 100.0]))
		get_tree().quit()
		return
	for caso in ["lejos", "girado", "lejos y girado"]:
		p.mando.soltar_todo()
		p.global_position = Vector3(50, 0.05, -30) if caso.begins_with("lejos") else Vector3(0, 0.05, 0)
		p.modelo.rotation.y = PI * 0.75 if caso.ends_with("girado") else 0.0
		await seg(1.5)
		_peor = 0.0
		_por.clear()
		for i in 60:
			await get_tree().physics_frame
		pass
		print("QUIETO ", caso, ": peor ", "%.1f cm" % (_peor * 100.0), "  ", _por.keys().filter(func(x): return _por[x] > 0.02).slice(0, 4))
	p.global_position = Vector3(0, 0.05, 0)
	p.modelo.rotation.y = 0.0
	for nombre: String in escenas:
		p.mando.soltar_todo()
		await seg(1.2)
		_peor = 0.0
		_dentro = 0
		_por.clear()
		var k := 0
		for e: Vector2 in escenas[nombre]:
			p.mando.eje = e
			p.mando.pulsar(&"correr", e != Vector2.ZERO)
			var t := 0.0
			var n_foto := 0
			while t < 1.6:
				await get_tree().physics_frame
				t += get_physics_process_delta_time()
				if args.has("fotos") and nombre == "dar la vuelta" and k == 1 and t >= n_foto * 0.1 and n_foto <= 10:
					foto("giro_%02d" % n_foto)          # sin esperar: la escena sigue a su ritmo
					n_foto += 1
			k += 1
		var top := _por.keys()
		top.sort_custom(func(a, b): return _por[a] > _por[b])
		print("   ", top.slice(0, 5).map(func(x): return "%s %.1f (%s)" % [x, _por[x] * 100.0, _donde[x]]))
		print("%-16s peor penetración %.1f cm  fotogramas con >1 cm: %d  (y=%.2f, %.1f m/s, suelo %s)" % [nombre, _peor * 100.0,
			_dentro, p.global_position.y, Vector2(p.velocity.x, p.velocity.z).length(), p.is_on_floor()])
	var med: Medidor = _sk.get_node("Medidor")
	print("COSTE RopaColisiones: %.3f ms por fotograma (media de %d), peor %.3f ms" % [med.usec / 1000.0 / maxf(med.veces, 1), med.veces, med.peor_usec / 1000.0])
	get_tree().quit()


# --- cuánto entra la tela en el cuerpo: puntos a lo largo de cada hueso de la ropa contra las cápsulas del cuerpo ----
var _vista := Vector3(5.5, 1.4, 0)      # dónde va la cámara respecto al personaje
var _sk: Skeleton3D
var _rc: RopaColisiones
var _nombres: Array = []
var _cadenas: Array = []        # [[huesos], [cápsulas que cuentan]]
var _caps := {}                 # nombre -> {hueso, a, b, r} en el hueso
var _peor := 0.0
var _delante := -INF
var _delante_de := ""
var _dentro := 0
var _base := {}                  # el solape de la tela con el cuerpo en reposo (no cuenta)
var _base_fase := false
var _activa := true
var _por := {}                   # "cadena:cápsula" -> lo peor
var _donde := {}


# las cadenas y cápsulas que protege RopaColisiones (las mismas de su fisica.json), medidas aquí por separado
func _preparar_metrica(quien: String, args: PackedStringArray) -> void:
	_sk = p.montaje.esqueleto
	_rc = _sk.get_node_or_null("RopaColisiones")
	if _rc == null:
		# no lo lleva: uno apagado solo para medir (grupos=faldon,capa), con los fisica*.json de su modelo
		var grupos: Array = []
		for x in args:
			if x.begins_with("grupos="):
				grupos.assign(x.substr(7).split(","))
		var carpeta := "res://personajes/%s/modelo" % quien
		for f in DirAccess.get_files_at(carpeta):
			if f.begins_with("fisica") and f.ends_with(".json") and _rc == null:
				var datos: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(carpeta.path_join(f)))
				_rc = RopaColisiones.crear(_sk, datos, grupos, func(v: Array) -> Vector3: return Vector3(v[0], v[2], -v[1]))
		_rc.active = false
	for ci in _rc._cap_hueso.size():
		_caps[_rc._cap_nombre[ci]] = {"hueso": _rc._cap_hueso[ci], "a": _rc._cap_a[ci], "b": _rc._cap_b[ci], "r": _rc._cap_r[ci]}
	for cad: Dictionary in _rc._cadenas:
		_cadenas.append([Array(cad.huesos), Array(cad.caps).map(func(ci): return _rc._cap_nombre[ci])])
		_nombres.append(cad.nombre)
	# lo que ya se solapa en reposo tampoco cuenta (el modificador lo permite: la tela está diseñada así de cerca)
	for ci in _cadenas.size():
		var hs: Array = _cadenas[ci][0]
		for k in range(1, hs.size()):
			var a := _sk.get_bone_global_rest(hs[k - 1]).origin
			var b := _sk.get_bone_global_rest(hs[k]).origin
			for f in [0.0, 0.25, 0.5, 0.75, 1.0]:
				var q := a.lerp(b, f)
				for n: String in _cadenas[ci][1]:
					var cap: Dictionary = _caps[n]
					var rest := _sk.get_bone_global_rest(cap.hueso)
					_base["%d_%d_%s_%s" % [ci, k, f, n]] = cap.r - _dist_segmento(q, rest * cap.a, rest * cap.b)


func _medir(t: float) -> void:
	var peor := 0.0
	var mundo := _sk.global_transform
	for ci in _cadenas.size():
		var c: Array = _cadenas[ci]
		var hs: Array = c[0]
		for k in range(1, hs.size()):
			var a: Vector3 = mundo * _sk.get_bone_global_pose(hs[k - 1]).origin
			var b: Vector3 = mundo * _sk.get_bone_global_pose(hs[k]).origin
			for f in [0.0, 0.25, 0.5, 0.75, 1.0]:
				if k == 1 and f < 0.3:
					continue            # la raíz va clavada a la cadera: no la mueve la física
				var q := a.lerp(b, f)
				for n: String in c[1]:
					var cap: Dictionary = _caps[n]
					var pose: Transform3D = mundo * _sk.get_bone_global_pose(cap.hueso)
					var d := _dist_segmento(q, pose * cap.a, pose * cap.b)
					var clave := "%d_%d_%s_%s" % [ci, k, f, n]
					var hondo: float = cap.r - d
					if _base_fase:
						_base[clave] = maxf(_base.get(clave, -1.0), hondo)
					else:
						var ex: float = hondo - maxf(_base.get(clave, 0.0), 0.0)
						peor = maxf(peor, ex)
						var kk: String = "%s:%s" % [_nombres[ci], n]
						if ex > _por.get(kk, 0.0):
							_por[kk] = ex
							_donde[kk] = "k%d/%d f%.2f" % [k, hs.size() - 1, f]
	if peor > _peor:
		_peor = peor
	if peor > 0.01:
		_dentro += 1
	# lo más adelantada que va la capa, en el pecho tal como está en reposo (z: hacia delante)
	var pecho := _sk.find_bone("UpperChest")
	if pecho >= 0:
		var a_reposo := _sk.get_bone_global_rest(pecho) * _sk.get_bone_global_pose(pecho).affine_inverse()
		for ci in _cadenas.size():
			if _nombres[ci].begins_with("Capa"):
				for h: int in _cadenas[ci][0]:
					var z := (a_reposo * _sk.get_bone_global_pose(h).origin).z
					if z > _delante:
						_delante = z
						_delante_de = "%s/%s" % [_nombres[ci], _sk.get_bone_name(h)]


static func _dist_segmento(q: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
	return q.distance_to(a + ab * t)


# justo antes de RopaColisiones: apunta la hora para medir lo que tarda
class Cronometro extends SkeletonModifier3D:
	var t0 := 0
	func _process_modification() -> void:
		t0 = Time.get_ticks_usec()


# el último modificador: mide la pose ya con todos los demás aplicados (tras dibujar ya no vale: el esqueleto vuelve a
# la pose sin modificadores después de cada actualización)
class Medidor extends SkeletonModifier3D:
	var prueba
	var crono: Cronometro
	var usec := 0
	var peor_usec := 0
	var veces := 0
	func _process_modification() -> void:
		var t := Time.get_ticks_usec() - crono.t0
		if not prueba._base_fase and Engine.get_process_frames() > 90:
			usec += t
			peor_usec = maxi(peor_usec, t)
			veces += 1
			prueba._medir(0.0)
		elif prueba._base_fase:
			prueba._medir(0.0)


func _process(_d: float) -> void:
	if _activa and _sk and not _sk.has_node("Medidor"):
		var crono := Cronometro.new()
		_sk.add_child(crono)
		_sk.move_child(crono, _sk.get_node("RopaColisiones").get_index())
		var m := Medidor.new()
		m.name = "Medidor"
		m.prueba = self
		m.crono = crono
		_sk.add_child(m)
	if cam and p:
		cam.global_position = p.global_position + _vista
		cam.look_at(p.global_position + Vector3(0, 1.0, 0))


func seg(s: float) -> void:
	await get_tree().create_timer(s).timeout


func foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, nombre])


# anda en 8 direcciones (en el mundo; apuntando, mirando siempre hacia -z) y saca fotos desde 4 lados en cada una
func _direcciones(apuntar: bool) -> void:
	for a in 8:
		var e := Vector2(0, -1).rotated(a * PI / 4.0)
		p.mando.soltar_todo()
		if apuntar:
			p.mando.pulsar(&"accion_secundaria")
		p.global_position = Vector3(0, 0.05, 0)
		await seg(1.0)
		p.mando.eje = e
		_peor = 0.0
		_delante = -INF
		_por.clear()
		for i in 75:
			await get_tree().physics_frame
		# en pausa: las 4 vistas del mismo instante, y que no siga andando (y se salga del suelo) si tarda en dibujarse
		get_tree().paused = true
		for v in 4:
			_vista = Vector3(3.6, 1.2, 0).rotated(Vector3.UP, v * PI / 2.0)
			await get_tree().process_frame
			await foto("dir%d_v%d" % [a, v])
		get_tree().paused = false
		var top := _por.keys()
		top.sort_custom(func(x, y): return _por[x] > _por[y])
		if apuntar and not p.get("apuntando"):
			push_error("no está apuntando")
		print("DIR %d %s capa delante=%.3f (%s) peor " % [a, e, _delante, _delante_de], top.slice(0, 4).map(func(x): return "%s %.1f" % [x, _por[x] * 100.0]))
	_vista = Vector3(5.5, 1.4, 0)


# quieto, con el modelo girado y la capa empujada hacia delante del modelo: si las colisiones del simulador siguen al
# modelo, la capa se queda igual de atrás en todos los giros
func _giros() -> void:
	p.set_physics_process(false)          # que no pise la estela
	for g in [0.0, 90.0, 180.0, 270.0, 45.0]:
		p.modelo.rotation.y = deg_to_rad(g)
		for f in p.montaje.fisicas:
			(f.fisica as SpringBoneSimulator3D).reset()
		_delante = -INF
		_por.clear()
		for i in 120:
			# hacia delante del modelo, en el espacio del esqueleto (el del simulador)
			var hacia: Vector3 = _sk.global_basis.get_rotation_quaternion().inverse() * p.modelo.global_basis.z
			for f in p.montaje.fisicas:
				(f.fisica as SpringBoneSimulator3D).external_force = hacia * 0.45
			await get_tree().physics_frame
		var top := _por.keys()
		top.sort_custom(func(x, y): return _por[x] > _por[y])
		print("GIRO %3.0f capa delante=%.3f (%s) peor " % [g, _delante, _delante_de], top.slice(0, 3).map(func(x): return "%s %.1f" % [x, _por[x] * 100.0]))
