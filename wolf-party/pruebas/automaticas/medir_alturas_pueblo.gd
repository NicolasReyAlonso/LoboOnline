# Mide las alturas del pueblo con rayos hacia abajo en una rejilla: dónde están las superficies más altas y la mayor caída
# entre una superficie y lo que hay debajo (cuánto se puede caer de verdad). Para decidir CAIDA_SEGURA / CAIDA_MORTAL.
#   godot --headless --path . res://pruebas/automaticas/medir_alturas_pueblo.tscn
extends Node3D

const PASO := 0.75


func _ready() -> void:
	var pueblo := (load("res://mapas/pueblo/pueblo.tscn") as PackedScene).instantiate()
	add_child(pueblo)
	for i in 5:
		await get_tree().physics_frame
	var espacio := get_world_3d().direct_space_state
	var alt := {}
	var minx := 1e9
	var maxx := -1e9
	var minz := 1e9
	var maxz := -1e9
	for m: Node in pueblo.find_children("*", "CollisionObject3D", true, false):
		for cs: CollisionShape3D in m.find_children("*", "CollisionShape3D", true, false):
			var p := cs.global_position
			minx = minf(minx, p.x)
			maxx = maxf(maxx, p.x)
			minz = minf(minz, p.z)
			maxz = maxf(maxz, p.z)
	print("EXTENSION x %.0f..%.0f  z %.0f..%.0f" % [minx, maxx, minz, maxz])
	var x := minx
	while x <= maxx:
		var z := minz
		while z <= maxz:
			# todas las superficies de esa columna, de arriba abajo
			var y := 60.0
			var ys := []
			for k in 12:
				var r := PhysicsRayQueryParameters3D.create(Vector3(x, y, z), Vector3(x, -5.0, z))
				var h := espacio.intersect_ray(r)
				if h.is_empty():
					break
				var n: Vector3 = h.normal
				if n.y > 0.7:
					ys.append(snappedf(h.position.y, 0.05))
				y = h.position.y - 0.05
			alt[Vector2(x, z)] = ys
			z += PASO
		x += PASO
	var cols := 0
	var mayor := 0.0
	var donde := Vector3.ZERO
	var picos := []
	var hist := {}
	for k: Vector2 in alt:
		var ys: Array = alt[k]
		if ys.is_empty():
			continue
		cols += 1
		var top: float = ys[0]
		var suelo: float = ys[-1]
		picos.append([top, k])
		var b := int(floor(top / 2.0)) * 2
		hist[b] = hist.get(b, 0) + 1
		if top - suelo > mayor:
			mayor = top - suelo
			donde = Vector3(k.x, top, k.y)
	picos.sort_custom(func(a, b): return a[0] > b[0])
	print("COLUMNAS ", cols)
	print("MAYOR DESNIVEL (arriba - suelo de esa columna) %.2f en %s" % [mayor, donde])
	print("HISTOGRAMA superficie más alta por columna (m: columnas)")
	var ks := hist.keys()
	ks.sort()
	for b in ks:
		print("  %2d-%2d m: %d" % [b, b + 2, hist[b]])
	print("PICOS")
	for i in 12:
		print("  y=%.2f en (%.1f, %.1f)" % [picos[i][0], picos[i][1].x, picos[i][1].y])
	get_tree().quit()
