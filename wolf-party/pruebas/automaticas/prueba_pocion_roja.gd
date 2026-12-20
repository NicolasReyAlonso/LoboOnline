# Prueba de los efectos de la poción roja de la bruja (EfectosPocion): en vuelo lleva brasas; al romperse sale el estallido
# (luz, destello, fuego, cristales, gotas y humo), el anillo se abre por el suelo hasta el radio del estallido, la
# quemadura queda pegada a donde se rompe, y todo se quita solo. Contra el suelo, contra un muro (la quemadura en el muro y
# el anillo en el suelo) y contra un personaje (las dos cosas en el suelo de debajo). Con ventana guarda fotos desde un lado.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_pocion_roja.tscn -- <carpeta de fotos>     # vale con --headless
extends Node

const SITIO := Vector3(-6, 0, -14)

var out := ""
var fallos := 0
var juego: Node3D
var b: Bruja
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
		if f.nombre == "Bruja":
			juego.jugar(f)
	await pasos(20)
	b = juego.personaje as Bruja
	b.controlable = false
	b.recolocar(Transform3D(Basis.IDENTITY, SITIO))
	# un muro delante, a 6 m
	var muro := StaticBody3D.new()
	muro.name = "Muro"
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(6, 3, 0.3)
	forma.shape = caja
	muro.add_child(forma)
	var malla := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = caja.size
	malla.mesh = bm
	muro.add_child(malla)
	juego.add_child(muro)
	muro.global_position = SITIO + Vector3(0, 1.5, 6.15)
	if out != "":
		camara = Camera3D.new()
		juego.add_child(camara)
		camara.global_position = SITIO + Vector3(-5.5, 2.6, 1.0)
		camara.look_at(SITIO + Vector3(0, 0.6, 4.0))
		camara.make_current()
	await pasos(40)

	await _al_suelo()
	await _al_muro()
	await _a_un_personaje()
	print("FALLOS ", fallos)
	get_tree().quit()


# la lanza de "desde" a "hacia" en línea recta (rápida, casi sin caer) y devuelve la poción
func _lanzar(desde: Vector3, hacia: Vector3) -> Node3D:
	var antes := juego.get_children()
	b._soltar_pocion(desde, (hacia - desde).normalized() * 14.0, "roja")
	for n in juego.get_children():
		if not n in antes and n.get(&"tipo") == "roja":
			return n
	return null


# espera a que se rompa; devuelve el estallido
func _romperse(p: Node3D) -> Node3D:
	var brasas := false
	while is_instance_valid(p) and not p.is_queued_for_deletion():
		brasas = brasas or p.has_node(^"Brasas")
		await get_tree().physics_frame
	comprobar("en vuelo lleva brasas", brasas)
	await get_tree().process_frame
	return _nodo("EstallidoPocion")


func _estallido_completo(e: Node3D) -> void:
	comprobar("al romperse sale el estallido", e != null)
	if e == null:
		return
	var faltan := []
	for n in ["Destello", "Fuego", "Cristales", "Gotas", "Humo"]:
		if not e.has_node(n):
			faltan.append(n)
	var luz := false
	for n in e.get_children():
		luz = luz or n is OmniLight3D
	comprobar("con destello, fuego, cristales, gotas, humo y luz", faltan.is_empty() and luz, faltan)


func _pegados(en: Vector3, cara: Vector3, que: String) -> void:
	var onda := _nodo("OndaPocion")
	var q := _nodo("QuemaduraPocion")
	comprobar("%s: sale el anillo y la quemadura" % que, onda != null and q != null)
	if q == null or onda == null:
		return
	var nq := q.global_basis.z.normalized()
	comprobar("%s: la quemadura, pegada y de cara afuera" % que, nq.dot(cara) > 0.95 and (q.global_position - en).dot(cara) > 0.0
		and (q.global_position - en).dot(cara) < 0.06 and Vector2(q.global_position.x - en.x, q.global_position.z - en.z).length() < 0.6,
		[nq, q.global_position, en])
	var no := onda.global_basis.z.normalized()
	comprobar("%s: el anillo, en el suelo" % que, no.dot(Vector3.UP) > 0.95 and absf(onda.global_position.y - SITIO.y) < 0.1,
		[no, onda.global_position])


func _al_suelo() -> void:
	var desde := SITIO + Vector3(0, 1.6, 0.5)
	var hacia := SITIO + Vector3(0, 0, 3.5)
	var e := await _romperse(_lanzar(desde, hacia))
	_estallido_completo(e)
	_pegados(Vector3(0, 0, 0) + SITIO + Vector3(0, 0, 3.0), Vector3.UP, "suelo")
	await foto("suelo_0")
	await pasos(6)
	await foto("suelo_1")
	await pasos(10)
	var onda := _nodo("OndaPocion")
	var radio := 0.0
	if onda:
		radio = onda.scale.x * (onda.mesh as QuadMesh).size.x / 2.0
	comprobar("el anillo llega al radio del estallido (%.2f m de %.2f)" % [radio, b.radio_estallido],
		absf(radio - b.radio_estallido) < 0.25, radio)
	await foto("suelo_2")
	for i in 3:                                     # lo que queda al irse el fuego
		await pasos(10)
		await foto("suelo_fin_%d" % i)
	comprobar("el anillo se va", _nodo("OndaPocion") == null)
	await foto("suelo_quemadura")
	await pasos(120)
	await foto("suelo_quemadura_fria")
	await pasos(120)
	comprobar("y se va todo solo", _nodo("EstallidoPocion") == null and _nodo("QuemaduraPocion") == null
		and _nodo("Brasas") == null)


func _al_muro() -> void:
	var desde := SITIO + Vector3(0.8, 1.4, 0.5)
	var e := await _romperse(_lanzar(desde, SITIO + Vector3(0.8, 1.4, 6.0)))
	_estallido_completo(e)
	var cara := Vector3(0, 0, -1)
	var q := _nodo("QuemaduraPocion")
	var en := Vector3(q.global_position.x, q.global_position.y, SITIO.z + 6.0) if q else Vector3.ZERO
	_pegados(en, cara, "muro")
	await pasos(4)
	await foto("muro_0")
	await pasos(40)
	await foto("muro_quemadura")
	await pasos(260)


func _a_un_personaje() -> void:
	var otro: Personaje = (load("res://personajes/cazador/cazador.tscn") as PackedScene).instantiate()
	otro.controlable = false
	juego.add_child(otro)
	otro.recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3(0, 0, 3.0)))
	await pasos(30)
	var desde := SITIO + Vector3(0, 1.3, 0.5)
	var e := await _romperse(_lanzar(desde, otro.global_position + Vector3(0, 1.2, 0)))
	_estallido_completo(e)
	var q := _nodo("QuemaduraPocion")
	comprobar("contra un personaje, la quemadura va al suelo de debajo", q != null and absf(q.global_position.y - SITIO.y) < 0.1
		and q.global_basis.z.normalized().dot(Vector3.UP) > 0.95, q.global_position if q else null)
	var onda := _nodo("OndaPocion")
	comprobar("y el anillo, también", onda != null and absf(onda.global_position.y - SITIO.y) < 0.1, onda.global_position if onda else null)
	await pasos(4)
	await foto("personaje")
	await pasos(260)
	otro.queue_free()
	await pasos(10)


func _nodo(nombre: String) -> Node3D:
	for n in juego.get_children():
		if n.name.begins_with(nombre) and not n.is_queued_for_deletion():
			return n
	return null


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
