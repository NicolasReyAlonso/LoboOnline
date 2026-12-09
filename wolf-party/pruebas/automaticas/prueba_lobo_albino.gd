# Prueba del Lobo albino (personajes/lobo_albino): personaje aparte en el selector, la misma escena, malla, esqueleto y
# animaciones que el Lobo, con el pelaje albino (LoboPelaje): textura del cuerpo y colores de mechones, ojos, pezuñas y
# garras. Pone los dos lobos lado a lado con cada prenda, comprueba los materiales y saca fotos.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_lobo_albino.tscn -- <carpeta de fotos>
extends Node3D

var out := "user://prueba_lobo_albino"
var fallos := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_escenario()
	var fichas := FichaPersonaje.todas()
	var f_lobo: FichaPersonaje = fichas.filter(func(f: FichaPersonaje) -> bool: return f.nombre == "Lobo")[0]
	var f_alb: Array = fichas.filter(func(f: FichaPersonaje) -> bool: return f.nombre == "Lobo albino")
	comprobar("el Lobo albino está en el selector, aparte del Lobo", f_alb.size() == 1)
	if f_alb.is_empty():
		_fin()
		return
	var f_albino: FichaPersonaje = f_alb[0]
	comprobar("las mismas nueve prendas", f_albino.skins == f_lobo.skins and f_albino.skins.size() == 9, f_albino.skins.keys())
	var normal := _poner(f_lobo, Vector3(-1.4, 0, 0))
	var albino := _poner(f_albino, Vector3(1.4, 0, 0))
	await seg(0.5)
	comprobar("los dos son Lobo (mismo script, zarpazo y rugido)", normal is Lobo and albino is Lobo)
	comprobar("pelaje: normal y albino", (normal as Lobo).pelaje == &"normal" and (albino as Lobo).pelaje == &"albino")
	comprobar("la misma malla del cuerpo", _malla(normal, "Lobo_Cuerpo").mesh == _malla(albino, "Lobo_Cuerpo").mesh)
	comprobar("el mismo esqueleto y animaciones", normal.anim_player.get_animation_list() == albino.anim_player.get_animation_list())
	for id in f_lobo.skins:
		normal.skin = id
		albino.skin = id
		await seg(0.4)
		comprobar("%s: el normal sin cambios" % id, _sin_override(normal), _overrides(normal))
		comprobar("%s: el albino con su textura y colores" % id, _es_albino(albino, id), _overrides(albino))
		comprobar("%s: las mismas superficies ocultas" % id, _ocultas(normal) == _ocultas(albino), [_ocultas(normal), _ocultas(albino)])
		await foto("prenda_%s" % id)
	normal.skin = &"calzon"
	albino.skin = &"calzon"
	(albino as Lobo).pelaje = &"normal"
	await seg(0.2)
	comprobar("pelaje normal en el albino: como el Lobo", _sin_override(albino))
	(albino as Lobo).pelaje = &"albino"
	await seg(0.2)
	var cam := get_viewport().get_camera_3d()
	cam.position = Vector3(1.4, 1.95, 1.1)
	cam.look_at(Vector3(1.4, 1.9, 0))
	await seg(0.1)
	await foto("cara_albino")
	cam.position = Vector3(-1.4, 1.95, 1.1)
	cam.look_at(Vector3(-1.4, 1.9, 0))
	await seg(0.1)
	await foto("cara_normal")
	_fin()


func _fin() -> void:
	print("FALLOS %d" % fallos)
	get_tree().quit(1 if fallos else 0)


func _poner(f: FichaPersonaje, donde: Vector3) -> Personaje:
	var p := f.escena.instantiate() as Personaje
	p.ficha = f
	p.skin = f.skin_por_defecto()
	add_child(p)
	p.global_position = donde
	p.controlable = false
	return p


func _escenario() -> void:
	var suelo := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	forma.shape = WorldBoundaryShape3D.new()
	suelo.add_child(forma)
	var malla := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(20, 20)
	malla.mesh = plano
	suelo.add_child(malla)
	add_child(suelo)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-40, 30, 0)
	sol.shadow_enabled = true
	add_child(sol)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.42, 0.45, 0.5)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.7, 0.72, 0.78)
	we.environment.ambient_light_energy = 0.6
	add_child(we)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.3, 6.2)
	cam.fov = 45
	add_child(cam)
	cam.look_at(Vector3(0, 1.15, 0))


func _malla(p: Node, n: String) -> MeshInstance3D:
	return p.find_child(n, true, false) as MeshInstance3D


func _overrides(p: Node) -> Dictionary:
	var r := {}
	for n in ["Lobo_Cuerpo"] + LoboPelaje.COLORES[&"albino"].keys():
		var m := _malla(p, n)
		var l := []
		for i in m.get_surface_override_material_count():
			var o := m.get_surface_override_material(i)
			l.append("" if o == null else ("oculta" if _oculta(o) else "albino" if _param(o, "color_tex") or _param(o, "color") else "?"))
		r[n] = l
	return r


func _sin_override(p: Node) -> bool:
	var cuerpo := _malla(p, "Lobo_Cuerpo")
	for i in cuerpo.get_surface_override_material_count():
		var o := cuerpo.get_surface_override_material(i)
		if o != null and not _oculta(o):
			return false
	for n in LoboPelaje.COLORES[&"albino"]:
		if _malla(p, n).get_surface_override_material(0) != null:
			return false
	return true


func _es_albino(p: Node, _id: StringName) -> bool:
	var cuerpo := _malla(p, "Lobo_Cuerpo")
	var vistas := 0
	for i in cuerpo.get_surface_override_material_count():
		var o := cuerpo.get_surface_override_material(i)
		if o is ShaderMaterial and (o as ShaderMaterial).shader.code.contains("discard"):
			continue
		var t: Texture2D = _param(o, "color_tex")
		if t == null or t.resource_path != LoboPelaje.TEXTURA[&"albino"]:
			return false
		vistas += 1
	for n in LoboPelaje.COLORES[&"albino"]:
		var o := _malla(p, n).get_surface_override_material(0)
		var c: Variant = _param(o, "color")
		if c == null or not (c as Color).is_equal_approx(LoboPelaje.COLORES[&"albino"][n]):
			return false
	return vistas > 0


## "color" o "color_tex" de un material toon o estándar (null si no hay material).
func _param(o: Material, cual: String) -> Variant:
	if o is ShaderMaterial:
		return (o as ShaderMaterial).get_shader_parameter(cual)
	if o is BaseMaterial3D:
		return (o as BaseMaterial3D).albedo_texture if cual == "color_tex" else (o as BaseMaterial3D).albedo_color
	return null


func _ocultas(p: Node) -> Array:
	var cuerpo := _malla(p, "Lobo_Cuerpo")
	var r := []
	for i in cuerpo.get_surface_override_material_count():
		r.append(_oculta(cuerpo.get_surface_override_material(i)))
	return r


## El material invisible de LoboSkins (piel tapada por la prenda).
func _oculta(o: Material) -> bool:
	return o is ShaderMaterial and (o as ShaderMaterial).shader.code.contains("discard")


func comprobar(que: String, ok: bool, detalle: Variant = "") -> void:
	if ok:
		print("OK   ", que)
	else:
		fallos += 1
		print("MAL  ", que, "  ", detalle)


func seg(s: float) -> void:
	for i in maxi(1, roundi(s * 60.0)):
		await get_tree().physics_frame


func foto(nombre: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(nombre + ".png"))
