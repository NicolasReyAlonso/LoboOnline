# Prueba de la estela de las garras (EstelaGarras): sale en los dos zarpazos mientras la mano barre, pasa por la punta de las
# garras, se va sola, no sale al rugir ni con el modelo escondido y se corta si aturden al lobo. Con el Lobo y el albino.
# Con ventana guarda fotos con la cámara del juego.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_zarpazo.tscn -- <carpeta de fotos>     # vale con --headless
extends Node

const SITIO := Vector3(-6, 0, -14)

var out := ""
var fallos := 0
var juego: Node3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and DisplayServer.get_name() != "headless":
		out = args[0]
		DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await pasos(30)
	for f in FichaPersonaje.todas():
		if f.nombre in ["Lobo", "Lobo albino"]:
			juego.jugar(f)
			await pasos(20)
			await _probar(juego.personaje as Lobo, f.nombre)
	print("FALLOS ", fallos)
	get_tree().quit()


func _probar(p: Lobo, nombre: String) -> void:
	p.recolocar(Transform3D(Basis.IDENTITY, SITIO))
	await pasos(40)
	comprobar("%s: sin atacar no hay estela" % nombre, not p.estela.se_ve() and not p.estela.is_processing())
	for a: StringName in [&"zarpazo_der", &"zarpazo_izq"]:
		for quieto: bool in [true, false]:
			var r := await _zarpazo(p, a, quieto, "%s_%s_%s" % [nombre.replace(" ", "_"), a, "quieto" if quieto else "andando"])
			var que := "%s, %s%s" % [nombre, a, "" if quieto else " (de cintura para arriba)"]
			comprobar("%s: sale al barrer y se va (%.2f a %.2f s)" % [que, r.desde, r.hasta], r.desde > 0.33 and r.desde < 0.42
				and r.hasta > 0.6 and r.hasta < 0.85, r)
			comprobar("%s: sale de las garras" % que, r.lejos < 0.02, r.lejos)
			comprobar("%s: barre de lado a lado (%.2f m)" % [que, r.ancho], r.ancho > 0.8, r.ancho)
			await pasos(40)
			comprobar("%s: después no queda nada" % que, not p.estela.is_processing())
	p._empezar_accion(&"rugir", true)
	var ruge := false
	while p.accion != &"":
		ruge = ruge or p.estela.se_ve()
		await get_tree().process_frame
	comprobar("%s: al rugir no sale" % nombre, not ruge)
	await pasos(30)

	p.modelo.visible = false                           # como disfrazado de elfo
	var r := await _zarpazo(p, &"zarpazo_der", true)
	comprobar("%s: con el modelo escondido no sale" % nombre, r.desde < 0.0, r)
	p.modelo.visible = true
	await pasos(40)

	p._empezar_accion(&"zarpazo_der", true)
	while p._accion_t < 0.45:
		await get_tree().physics_frame
	p.aturdir(0.5)
	await pasos(2)
	var antes := p.estela._puntos.size()
	await pasos(5)
	comprobar("%s: aturdido a medias, deja de salir" % nombre, antes > 0 and p.estela._puntos.size() <= antes, [antes, p.estela._puntos.size()])
	await pasos(20)
	comprobar("%s: y se va" % nombre, not p.estela.is_processing())
	await pasos(40)


# da un zarpazo y mira la estela: desde y hasta cuándo se ve, lo que se aleja de la garra el último punto y lo ancha que es
func _zarpazo(p: Lobo, cual: StringName, quieto: bool, nombre_foto := "") -> Dictionary:
	var r := {"desde": -1.0, "hasta": -1.0, "lejos": 0.0, "ancho": 0.0}
	var x := [INF, -INF]
	var dedo := p.estela.esqueleto.find_bone(("Right" if cual == &"zarpazo_der" else "Left") + "IndexDistal")
	var fotos := [0.45, 0.52]
	p._empezar_accion(cual, quieto)
	while p.accion != &"":
		await get_tree().process_frame
		if p.estela.se_ve():
			if r.desde < 0.0:
				r.desde = p._accion_t
			r.hasta = p._accion_t
			var ult: Array = p.estela._puntos.back()
			if ult[0] == 0.0:
				var garra: Vector3 = p.estela.to_local(p.estela.esqueleto.to_global(p.estela.esqueleto.get_bone_global_pose(dedo) * EstelaGarras.PUNTA))
				r.lejos = maxf(r.lejos, garra.distance_to(ult[1][0]))
				x = [minf(x[0], garra.x), maxf(x[1], garra.x)]
		if out != "" and nombre_foto != "" and not fotos.is_empty() and p._accion_t >= fotos[0]:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join("%s_%d.png" % [nombre_foto, roundi(fotos.pop_front() * 100)]))
	r.ancho = maxf(x[1] - x[0], 0.0)
	return r


func pasos(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func comprobar(que: String, ok: bool, dato: Variant = null) -> void:
	if not ok:
		fallos += 1
	print("  %s  %s%s" % ["ok   " if ok else "FALLA", que, "" if ok or dato == null else "  (%s)" % [dato]])
