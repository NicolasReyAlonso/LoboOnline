# Prueba de los efectos de las cartas de la vidente (EfectosCarta): la estela sale en vuelo detrás de la carta y se va al
# clavarse, las chispitas paran, al clavarse sale el chispazo con el círculo de runas pegado a la superficie (en
# un personaje, sin runas y más grande) y se quita solo, y al desvanecerse sale el humo. Con ventana guarda fotos desde un lado.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_cartas.tscn -- <carpeta de fotos>     # vale con --headless
extends Node

const SITIO := Vector3(-6, 0, -14)

var out := ""
var fallos := 0
var juego: Node3D
var v: Vidente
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
		if f.nombre == "Vidente":
			juego.jugar(f)
	await pasos(20)
	v = juego.personaje as Vidente
	v.controlable = false
	v.recolocar(Transform3D(Basis.IDENTITY, SITIO))
	# un muro delante, a 6 m
	var muro := StaticBody3D.new()
	muro.name = "Muro"
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(4, 3, 0.3)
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
		camara.global_position = SITIO + Vector3(-4.2, 1.7, 2.2)
		camara.look_at(SITIO + Vector3(0, 1.2, 4.4))
		camara.make_current()
	await pasos(40)

	await _al_muro()
	await _a_un_personaje()
	await _desvanecer()
	print("FALLOS ", fallos)
	get_tree().quit()


func _lanzar(hacia: Vector3) -> Node3D:
	var desde := v.global_position + Vector3(0.25, 1.35, 0.3)
	var lanzadas: Array = []
	var f := func(c: Node3D) -> void: lanzadas.append(c)
	v.carta_lanzada.connect(f)
	v._soltar_carta(desde, (hacia - desde).normalized())
	v.carta_lanzada.disconnect(f)
	return lanzadas[0] if lanzadas.size() > 0 else null


func _al_muro() -> void:
	var c := _lanzar(SITIO + Vector3(0, 1.4, 6))
	comprobar("la carta lleva estela y chispitas", c != null and c.has_node(^"Estela") and c.has_node(^"Chispas"))
	var estela = c.get_node(^"Estela")
	var chispas: CPUParticles3D = c.get_node(^"Chispas")
	var en_vuelo := false
	var pegada := INF
	var largo := 0.0
	var foto_vuelo := false
	while not c.esta_clavada:
		await get_tree().physics_frame
		await get_tree().process_frame               # la estela aún no ha apuntado este fotograma: va uno por detrás
		if c.esta_clavada:
			break
		if estela.se_ve():
			en_vuelo = true
			pegada = minf(pegada, (estela._puntos.back()[1] as Vector3).distance_to(c.get_global_transform_interpolated().origin))
			largo = maxf(largo, (estela._puntos.back()[1] as Vector3).distance_to(estela._puntos[0][1]))
			if not foto_vuelo and c.global_position.z > SITIO.z + 2.5:
				foto_vuelo = true
				await foto("vuelo")
	comprobar("en vuelo se ve la estela, pegada a la carta", en_vuelo and pegada < c.rapidez / 60.0 + 0.1, pegada)
	comprobar("y es de un par de metros (%.2f m)" % largo, largo > 1.0 and largo < 4.0, largo)
	await get_tree().process_frame
	var imp := _impacto()
	comprobar("al clavarse sale el chispazo con las runas", imp != null and imp.has_node(^"Runas"))
	comprobar("las chispitas dejan de salir", not chispas.emitting)
	if imp:
		var runas: Node3D = imp.get_node(^"Runas")
		var n := runas.global_basis.z.normalized()
		comprobar("las runas, pegadas al muro y de cara afuera", n.dot(Vector3(0, 0, -1)) > 0.95
			and absf(runas.global_position.z - (SITIO.z + 6.0)) < 0.05, [n, runas.global_position])
	await pasos(5)
	await foto("clavada_1")
	await pasos(10)
	await foto("clavada_2")
	await pasos(10)
	comprobar("la estela se va", not estela.se_ve())
	await pasos(70)
	comprobar("y el chispazo se quita solo", _impacto() == null)


func _a_un_personaje() -> void:
	var otro: Personaje = (load("res://personajes/cazador/cazador.tscn") as PackedScene).instantiate()
	otro.controlable = false
	juego.add_child(otro)
	otro.recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3(0, 0, 3.0)))
	await pasos(30)
	var c := _lanzar(otro.global_position + Vector3(0, 1.2, 0))
	while is_instance_valid(c) and not c.esta_clavada:
		await get_tree().physics_frame
	await get_tree().process_frame
	var imp := _impacto()
	var chispas := 0
	if imp:
		for n in imp.get_children():
			if n is CPUParticles3D:
				chispas += (n as CPUParticles3D).amount
	comprobar("en un personaje, sin runas y con más chispas (%d)" % chispas, imp != null and not imp.has_node(^"Runas") and chispas > 40, chispas)
	await pasos(6)
	await foto("en_personaje")
	await pasos(80)
	otro.queue_free()
	await pasos(10)


func _desvanecer() -> void:
	var c := _lanzar(SITIO + Vector3(0.6, 1.0, 6))
	while not c.esta_clavada:
		await get_tree().physics_frame
	c._t = c.CLAVADA_S - 0.05
	var humo := false
	while is_instance_valid(c):
		await get_tree().physics_frame
		humo = humo or v.get_parent().has_node(^"HumoCarta")
	comprobar("al desvanecerse sale el humo", humo)
	await pasos(6)
	await foto("humo")
	await pasos(70)
	comprobar("y se va solo", not v.get_parent().has_node(^"HumoCarta"))


func _impacto() -> Node3D:
	for n in v.get_parent().get_children():
		if n.name.begins_with("ImpactoCarta") and not n.is_queued_for_deletion():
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
