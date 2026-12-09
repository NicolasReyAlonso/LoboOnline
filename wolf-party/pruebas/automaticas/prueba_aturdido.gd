# Aturdir a todos los personajes: cada uno corta lo que estaba haciendo, pone su animación de aturdido con los pies
# clavados en el suelo y se le pasa. También el cazador con cada arma y la bruja en la escoba. Guarda fotos de cada uno de
# frente, de lado y de cerca a lo largo de la vuelta (<carpeta>/<nombre>_<frente|lado|cara>_N.png) y dice qué falla.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_aturdido.tscn -- <carpeta de fotos>
extends "res://pruebas/automaticas/prueba_apuntar.gd"

const SITIO := Vector3(-6, 0, -14)
const FOTOS := 6


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_aturdido"
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.0)
	await boton(JOY_BUTTON_A)
	await pulsar_tecla(KEY_F1)
	for f in FichaPersonaje.todas():
		await _probar(f)
	print("FALLOS ", fallos)
	get_tree().quit()


func _probar(f: FichaPersonaje) -> void:
	var t0 := Time.get_ticks_msec()
	var p := f.escena.instantiate() as Personaje
	p.ficha = f
	p.controlable = false
	juego.add_child(p)
	var carga := Time.get_ticks_msec() - t0
	p.recolocar(Transform3D(Basis.IDENTITY, SITIO))
	await seg(0.6)
	print("  %s: cargado en %d ms" % [f.nombre, carga])
	if p is Cazador:
		for arma: StringName in Cazador.ARMAS:
			(p as Cazador)._coger(arma)
			await seg(1.3)
			await _tambalea(p, "Cazador_" + arma)
			comprobar("cazador, %s: vuelve a llevarla" % arma, (p as Cazador).brazos == (p as Cazador)._reposo_del_arma(), (p as Cazador).brazos)
		(p as Cazador)._coger(&"hacha")
		await seg(1.3)
	else:
		await _tambalea(p, f.nombre)

	# a medio golpe: no llega a darlo
	var golpes := {"Lobo": func() -> void: (p as Lobo)._pedir_accion(&"zarpazo_der"),
		"Lobo albino": func() -> void: (p as Lobo)._pedir_accion(&"zarpazo_der"), "Papá Noel": func() -> void: (p as PapaNoel)._pegar(),
		"Cazador": func() -> void: p._accion_pulsada(&"accion_principal"), "Vidente": func() -> void: (p as Vidente)._lanzar(),
		"Baltasar": func() -> void: (p as Baltasar)._pegar()}
	if golpes.has(f.nombre):
		var saco := (load("res://comun/diana.gd") as GDScript).new() as Diana
		juego.add_child(saco)
		saco.global_position = SITIO + Vector3(0, 0, 1.3)
		golpes[f.nombre].call()
		await seg(0.06)
		p.aturdir(1.0)
		await seg(1.8)
		comprobar("%s: no llega a dar el golpe que tenía a medias" % f.nombre, saco.golpes == 0 and not p.esta_aturdido(), saco.golpes)
		golpes[f.nombre].call()
		await seg(1.2)
		comprobar("%s: y después sí" % f.nombre, saco.golpes == 1, saco.golpes)
		saco.queue_free()
	if p is Bruja:
		await _en_escoba(p)
	p.queue_free()
	await seg(0.2)


func _tambalea(p: Personaje, nombre: String) -> void:
	var sk: Skeleton3D = p.modelo.find_children("*", "Skeleton3D", true, false)[0]
	var periodo: float = p.get_script().get_script_constant_map().get("MAREO", {}).get("periodo", 1.6)    # sin MAREO, la trae el .glb
	p.aturdir(periodo + 3.0)          # de sobra: las fotos también tardan
	await seg(0.45)
	comprobar("%s: pone la de aturdido" % nombre, p.estado_anim == &"aturdido", p.estado_anim)
	var pies := {}
	for h in ["LeftFoot", "RightFoot"]:
		pies[h] = [Vector3.INF, -Vector3.INF]
	var cabeza := [Vector3.INF, -Vector3.INF]
	var c_alto := sk.get_bone_global_pose(sk.find_bone("Head")).origin.y
	var cada := roundi(periodo * 60.0 / FOTOS)
	for i in cada * FOTOS:
		if i % cada == 0:
			await _foto(p, "%s_frente_%d" % [nombre, i / cada], Vector3(0, 0.15, 4.6))
			await _foto(p, "%s_lado_%d" % [nombre, i / cada], Vector3(3.6, 0.3, 2.8))
			await _foto(p, "%s_cara_%d" % [nombre, i / cada], Vector3(0.5, 0.0, 1.5), c_alto)
		for h in pies:
			var s := sk.get_bone_global_pose(sk.find_bone(h)).origin
			pies[h] = [pies[h][0].min(s), pies[h][1].max(s)]
		var c := sk.get_bone_global_pose(sk.find_bone("Head")).origin
		cabeza = [cabeza[0].min(c), cabeza[1].max(c)]
		await get_tree().physics_frame
	for h in pies:
		comprobar("%s: %s no se mueve" % [nombre, h], (pies[h][1] - pies[h][0]).length() < 0.012, pies[h][1] - pies[h][0])
	comprobar("%s: la cabeza da vueltas" % nombre, (cabeza[1] - cabeza[0]).x > 0.06, cabeza[1] - cabeza[0])
	p._parado_t = 0.1
	await seg(0.5)
	comprobar("%s: se le pasa" % nombre, not p.esta_aturdido() and p.estado_anim == &"suelo", p.estado_anim)


func _en_escoba(p: Bruja) -> void:
	var e := (load("res://objetos/escoba/escoba.tscn") as PackedScene).instantiate() as Escoba
	juego.add_child(e)
	e.global_position = SITIO + Vector3(0.8, 0, 0)
	p.camara = juego.camara
	await seg(0.3)
	p.montar(e)
	await seg(1.8)
	comprobar("bruja: montada", p.modo == Bruja.Modo.VOLANDO, p.modo)
	p.global_position.y = 1.0
	p.aturdir(2.5)
	await seg(0.05)
	comprobar("bruja: aturdida en la escoba, se cae", p.modo == Bruja.Modo.A_PIE and p.escoba == null, p.modo)
	await seg(1.4)
	comprobar("y en el suelo sigue aturdida", p.estado_anim == &"aturdido" and p.is_on_floor(), p.estado_anim)
	await _foto(p, "Bruja_caida", Vector3(0, 0.15, 4.6))
	await seg(1.6)
	comprobar("y se le pasa", not p.esta_aturdido() and p.estado_anim == &"suelo", p.estado_anim)
	p.camara = null
	e.queue_free()


func _foto(p: Personaje, nombre: String, desde: Vector3, alto := 1.05) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var otra := Camera3D.new()
	add_child(otra)
	otra.fov = 32.0
	var centro := p.global_position + Vector3.UP * alto
	otra.look_at_from_position(centro + Basis(Vector3.UP, p.modelo.rotation.y) * desde, centro, Vector3.UP)
	var antes := get_viewport().get_camera_3d()
	otra.make_current()
	await get_tree().process_frame
	await foto(nombre)
	antes.make_current()
	otra.queue_free()
