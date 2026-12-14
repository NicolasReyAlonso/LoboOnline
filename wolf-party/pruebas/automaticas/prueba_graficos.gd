# Prueba de los ajustes gráficos (autoload Graficos): ALTA deja el pueblo exactamente como está en la escena, y MEDIA y BAJA
# lo aligeran (resolución del 3D, MSAA, sombras, glow, césped y nieve). Carga el pueblo en cada nivel y compara.
#   godot --path . res://pruebas/automaticas/prueba_graficos.tscn
extends Node

var fallos := 0
var _base := {}


func comprobar(nombre: String, ok: bool, dato: Variant = null) -> void:
	print(("ok     " if ok else "FALLA  ") + nombre + ("" if ok else "  " + str(dato)))
	if not ok:
		fallos += 1


func _ready() -> void:
	var raiz := get_tree().root
	var msaa0 := raiz.msaa_3d
	var escena := load("res://mapas/pueblo/pueblo.tscn") as PackedScene
	for modo: StringName in [&"alta", &"media", &"baja", &"alta"]:
		Graficos.elegir(modo, false)
		var p := escena.instantiate()
		add_child(p)
		await get_tree().process_frame
		var d := _medir(p)
		print("--- ", modo, "  ", d)
		match modo:
			&"alta":
				comprobar("ALTA: resolución, MSAA y nivel", raiz.scaling_3d_scale == 1.0 and raiz.msaa_3d == msaa0 and Graficos.nivel == Graficos.Nivel.ALTA, d)
				if _base.is_empty():
					_base = d
				else:
					comprobar("ALTA otra vez: todo como la primera vez (nada se ha quedado cambiado)", d == _base, [d, _base])
				comprobar("ALTA: glow, sombras en 2 cortes y nieve de la escena", d.glow and d.cortes == 1 and d.nieve == 700 and d.sombra_dist == 48.0, d)
			&"media", &"baja":
				var perfil: Dictionary = Graficos.PERFILES[Graficos.nivel]
				comprobar("%s: resolución y MSAA" % modo, is_equal_approx(raiz.scaling_3d_scale, perfil.escala) and raiz.msaa_3d == perfil.msaa, d)
				comprobar("%s: sin glow, sombra ortogonal y más cerca" % modo, not d.glow and d.cortes == 0 and d.sombra_dist <= perfil.sombra_dist, d)
				comprobar("%s: menos nieve y menos césped" % modo, d.nieve < 700 and d.paso > _base.paso and d.ver_hasta < _base.ver_hasta, d)
				comprobar("%s: la luna copia los ajustes del sol" % modo, d.luna_cortes == 0 and d.luna_dist <= perfil.sombra_dist, d)
		p.queue_free()
		await get_tree().process_frame
	# Automático en el escritorio es ALTA; con --wp-movil, MEDIA
	Graficos.elegir(&"auto", false)
	comprobar("Automático: ALTA en el escritorio, MEDIA en un móvil", Graficos.nivel == (Graficos.Nivel.MEDIA if Graficos.es_movil() else Graficos.Nivel.ALTA), Graficos.nivel)
	comprobar("Automático: resolución dinámica solo si aligera", Graficos.dinamica == (Graficos.nivel != Graficos.Nivel.ALTA), Graficos.dinamica)
	Graficos.elegir(&"auto", false)
	print("FALLOS ", fallos)
	get_tree().quit(1 if fallos else 0)


func _medir(p: Node) -> Dictionary:
	var sol := p.get_node("Sol") as DirectionalLight3D
	var luna := p.get_node("Luna") as DirectionalLight3D if p.has_node("Luna") else null
	var cesped := p.get_node("Cesped") as Cesped
	var d := {
		"glow": (p.get_node("WorldEnvironment") as WorldEnvironment).environment.glow_enabled,
		"cortes": sol.directional_shadow_mode,
		"sombra_dist": sol.directional_shadow_max_distance,
		"nieve": (p.get_node("Nevada") as GPUParticles3D).amount,
		"paso": cesped.paso,
		"ver_hasta": cesped.ver_hasta,
	}
	d.luna_cortes = luna.directional_shadow_mode if luna else sol.directional_shadow_mode
	d.luna_dist = luna.directional_shadow_max_distance if luna else sol.directional_shadow_max_distance
	return d
