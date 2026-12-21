# Prueba de las armas del cazador colgadas a la espalda (Montaje.ESPALDA): con cada arma en la mano, las otras dos se ven a la
# espalda y la suya no; al cambiar, la nueva sigue a la espalda hasta que la saca (COGE_S) y la de antes va a la espalda; en
# un canto, las tres a la espalda. Y que no se metan en el cuerpo ni en la mochila. Con ventana guarda fotos de espaldas y
# de lado con cada arma.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_armas_espalda.tscn -- <carpeta de fotos>    # vale con --headless
extends Node

const SITIO := Vector3(-6, 0, -14)

var out := ""
var fallos := 0
var juego: Node3D
var c: Cazador
var camara: Camera3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and DisplayServer.get_name() != "headless":
		out = args[0]
		DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await pasos(30)
	for f in FichaPersonaje.todas():
		if f.nombre == "Cazador":
			juego.jugar(f)
	await pasos(20)
	c = juego.personaje as Cazador
	c.controlable = false
	c.recolocar(Transform3D(Basis.IDENTITY, SITIO))
	c.modelo.rotation.y = 0.0
	if out != "":
		camara = Camera3D.new()
		camara.fov = 40.0
		juego.add_child(camara)
		camara.make_current()
	await pasos(80)

	comprobar("hay una copia de cada arma para la espalda", c.montaje.espalda.size() == 3, c.montaje.espalda.keys())
	for a: StringName in Cazador.ARMAS:
		c._coger(a)
		await pasos(10)
		comprobar("%s, sacándola: aún a la espalda" % a, _a_la_espalda(a), _vistas())
		await pasos(30)
		var bien := true
		for b: StringName in Cazador.ARMAS:
			bien = bien and _a_la_espalda(b) == (b != a)
		comprobar("con %s en la mano, las otras dos a la espalda" % a, bien, _vistas())
		await pasos(50)
		await _fotos(String(a))
	_dentro()

	# en un canto la guarda: las tres a la espalda
	c._en_canto = true
	c._poner_espalda()
	comprobar("en un canto, las tres a la espalda", Cazador.ARMAS.all(func(b: StringName) -> bool: return _a_la_espalda(b)), _vistas())
	c._en_canto = false
	print("FALLOS ", fallos)
	get_tree().quit()


func _a_la_espalda(a: StringName) -> bool:
	var copia: MeshInstance3D = c.montaje.espalda.get(String(a).capitalize())
	return copia != null and copia.is_visible_in_tree()


func _vistas() -> Array:
	return Cazador.ARMAS.filter(func(b: StringName) -> bool: return _a_la_espalda(b))


# ninguna copia por delante de la espalda: su caja (en el espacio del modelo) queda detrás del pecho
func _dentro() -> void:
	var inv := c.modelo.global_transform.affine_inverse()
	for a in c.montaje.espalda:
		var copia: MeshInstance3D = c.montaje.espalda[a]
		var caja := inv * copia.global_transform * copia.get_aabb()
		comprobar("%s a la espalda, por detrás (z de %.2f a %.2f m)" % [a, caja.position.z, caja.end.z], caja.end.z < -0.12,
			caja)


func _fotos(nombre: String) -> void:
	if out == "":
		return
	var base := c.global_position
	var detras := c.modelo.global_basis.z.normalized() * -1.0
	var lado := c.modelo.global_basis.x.normalized()
	for vista in [["espalda", detras * 3.2 + Vector3.UP * 1.5], ["lado", lado * 3.2 + detras * 0.6 + Vector3.UP * 1.4],
			["tres_cuartos", (detras + lado * -0.8).normalized() * 3.0 + Vector3.UP * 1.7]]:
		camara.global_position = base + vista[1]
		camara.look_at(base + Vector3.UP * 1.15)
		await pasos(2)
		await foto("%s_%s" % [nombre, vista[0]])


func foto(nombre: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(nombre + ".png"))


func pasos(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func comprobar(que: String, ok: bool, dato: Variant = null) -> void:
	if not ok:
		fallos += 1
	print("  %s  %s%s" % ["ok   " if ok else "FALLA", que, "" if ok or dato == null else "  (%s)" % [dato]])
