# Los objetos al azar de la mansión: que cada sitio vale (se ve apoyado en algo, no se mete en nada y se coge desde donde
# se llega andando), que el reparto pone lo que tiene que poner y que los personajes lo recogen. Y con "buscar", los sitios:
#   godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_objetos_mansion.tscn -- [buscar | arreglar | solo=sitios,reparto,recoger]
# "arreglar" cambia de sitio solo los que ya no valen (y quita el que no tenga otro hueco). "buscar" los elige otra vez, mirando los choques y los modelos, y escribe mapas/mansion/sitios.tscn. Hay que hacerlo si se
# mueven muebles (lo dice la prueba: algún sitio deja de valer).
extends "res://pruebas/automaticas/prueba_mansion.gd"

const SITIOS := "res://mapas/mansion/sitios.tscn"
const EN_CADA := 12                  ## sitios por sala, como mucho
const ENCIMA := 7                    ## de ellos, encima de muebles, como mucho
const SEPARADOS := 1.3               ## m entre dos sitios
const REJILLA := 0.3
const ALTO_MAX := 1.35               ## m sobre el suelo a los que aún se coge
const RADIO := 0.24                  ## m libres alrededor
const ENTRE_CAMAS := 2.2              ## m a los que dos camas estorban
const TRAS := [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 0, 1)]

# nombre: [parte de la casa que lo dibuja, x, z, suelo, solo se llega por una cornisa]
var lugares := {
	"Mazmorra": ["03", [-9, 0], [-9, 9], -5.0, false], "GranCocina": ["04", [0, 9], [-9, 9], -5.0, false],
	"PasillosSotano": ["P0", [-12, 12], [-12, 12], -5.0, false], "Atrio": ["A1", [-12, 12], [-12, 12], 0.0, false],
	"Galerias1": ["A2", [-12, 12], [-12, 12], 5.0, false], "Galerias2": ["A3", [-12, 12], [-12, 12], 10.0, false],
	"Galerias3": ["A4", [-12, 12], [-12, 12], 15.0, false],
	"CamerinoSecreto": ["S2", [-18.3, -12.15], [0, 4.65], 0.0, true], "VestidorSecreto": ["S5", [12.15, 18.3], [-4.65, 0], 5.0, true],
	"EsconditeDeInvitados": ["S6", [-18.3, -12.15], [-4.65, 0], 10.0, true], "Mirador": ["V1", [-2, 2], [12, 14.05], 17.05, true]}
var mallas: Array = []                       # [caja, TriangleMesh, a_local] de todo lo que se ve
var estorbos: Array[Vector3] = []            # camas y escobas: si no, E no se sabe qué coge
var pasos: Array[Vector3] = []               # y puertas, en medio del hueco y en el suelo


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var solo := PackedStringArray(["sitios", "reparto", "recoger"])
	for a in args:
		if a.begins_with("solo="):
			solo = a.substr(5).split(",")
	for s in [["01", "Bodega", -1, -1, -5], ["02", "CuartoDeCalderas", -1, 1, -5], ["05", "Comedor", 1, 1, -5], ["06", "Armeria", 1, -1, -5],
			["07", "GranBiblioteca", -1, -1, 0], ["08", "SalaDeMusica", -1, 1, 0], ["09", "SalonDeEstar", 1, 1, 0], ["10", "Invernadero", 1, -1, 0],
			["21", "DormitorioAzul", -1, -1, 5], ["12", "SalaDeJuegos", -1, 1, 5], ["13", "GaleriaDeArte", 1, 1, 5], ["14", "DormitorioPrincipal", 1, -1, 5],
			["15", "CuartoDeInvitados", -1, -1, 10], ["16", "CuartoDeNinos", -1, 1, 10], ["17", "Estudio", 1, 1, 10], ["18", "TallerDeInvenciones", 1, -1, 10],
			["19", "TorreDelReloj", -1, 1, 15], ["20", "Observatorio", 1, 1, 15]]:
		lugares[s[1]] = [s[0], [12.2, 22.9] if s[2] > 0 else [-22.9, -12.2], [0.2, 11.8] if s[3] > 0 else [-11.8, -0.2], float(s[4]), false]
	juego = (load("res://mapas/mansion/mansion.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(0.5)
	if "buscar" in args or "arreglar" in args or "sitios" in solo:
		await _hacer_malla()
		_leer_mallas()
	if "buscar" in args:
		await _buscar()
	elif "arreglar" in args:
		await _arreglar()
	else:
		if "sitios" in solo:
			_sitios()
		if "reparto" in solo:
			await _reparto()
		if "recoger" in solo:
			await _recoger()
	print("FALLOS %d (%d s)" % [fallos, Time.get_ticks_msec() / 1000])
	get_tree().quit()


# --- los sitios ----------------------------------------------------------------------------------------------------------

func _leer_mallas() -> void:
	for m: MeshInstance3D in juego.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or juego.reparto.is_ancestor_of(m) or juego.personaje.is_ancestor_of(m):
			continue
		var t := m.mesh.generate_triangle_mesh()
		if t:
			mallas.append([m.global_transform * m.get_aabb(), t, m.global_transform.affine_inverse()])
	for c: Interactuable in get_tree().get_nodes_in_group(&"usables_de_cerca"):
		if c is Puerta:
			pasos.append(c.to_global(Vector3(Puerta.HOJA.x / 2.0, 0.0, 0.0)))
		elif not c is Hallazgo and not c is Azada:
			estorbos.append(c.global_position)
	for e: Node3D in juego.get_node("Escobas").get_children():
		estorbos.append(e.global_position)
	print("MALLAS %d" % mallas.size())


# lo primero que se ve de "a" a "b", o INF
func _visto(a: Vector3, b: Vector3) -> Vector3:
	var mejor := Vector3.INF
	for m: Array in mallas:
		if (m[0] as AABB).grow(0.01).intersects_segment(a, b):
			var r: Dictionary = (m[1] as TriangleMesh).intersect_segment(m[2] * a, m[2] * b)
			if not r.is_empty():
				var p1: Vector3 = (m[2] as Transform3D).affine_inverse() * (r.position as Vector3)
				if mejor == Vector3.INF or a.distance_squared_to(p1) < a.distance_squared_to(mejor):
					mejor = p1
	return mejor


func _rayo(a: Vector3, b: Vector3) -> Dictionary:
	return juego.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))


# desde dónde se coge lo que haya en "donde" (los pies de quien lo coge), llegando andando a la vez que a "desde"; INF si no se puede
func _pie_para(donde: Vector3, desde: Vector3) -> Vector3:
	var uso := donde + Vector3.UP * 0.2
	for lejos: float in [0.0, 0.7, 1.0, 1.3, 1.6]:
		for k in (8 if lejos > 0.0 else 1):
			var q := NavigationServer3D.map_get_closest_point(mapa_nav, Vector3(donde.x, donde.y - 0.9 if lejos > 0.0 else donde.y, donde.z)
				+ Vector3(cos(k * TAU / 8), 0, sin(k * TAU / 8)) * lejos)
			var plano := Vector2(q.x - donde.x, q.z - donde.z).length()
			if plano > 1.7 or donde.y - q.y > ALTO_MAX or q.y > donde.y + 0.35 or (lejos == 0.0 and plano > 0.6):
				continue
			var piso := _rayo(q + Vector3.UP * 0.4, q + Vector3.DOWN * 0.5)      # la malla va unos cm por encima del suelo
			if piso.is_empty():
				continue
			var pecho: Vector3 = piso.position + Vector3.UP * 1.1
			var choque := _rayo(pecho, uso)
			if not choque.is_empty() and (choque.position as Vector3).distance_to(uso) > 0.12:
				continue
			var ojos := q + Vector3.UP * 1.5
			if _visto(ojos, uso + (ojos - uso).normalized() * 0.1) == Vector3.INF and _llega_justo(desde, q):
				return q
	return Vector3.INF


func _llega_justo(desde: Vector3, hasta: Vector3) -> bool:
	var r := _camino(desde, hasta)
	return not r.is_empty() and r[r.size() - 1].distance_to(hasta) < 0.3


## Lo que le pasa a un sitio ("" = vale).
func _defecto(donde: Vector3, desde: Vector3) -> String:
	var camas := 0
	for e in estorbos:
		if e.distance_to(donde) < 1.5:
			return "junto a una cama"
		camas += int(e.distance_to(donde) < ENTRE_CAMAS)
	for e in pasos:
		if e.distance_to(donde) < 1.5:
			return "junto a una puerta"
	if camas > 1:                                       # se mire a donde se mire, la mira cae en una
		return "entre dos camas"
	var bajo := _rayo(donde + Vector3.UP * 0.3, donde + Vector3.DOWN * 0.15)
	if bajo.is_empty() or (bajo.normal as Vector3).y < 0.95 or bajo.collider is AnimatableBody3D:
		return "sin apoyo"
	var esfera := PhysicsShapeQueryParameters3D.new()
	var forma := SphereShape3D.new()
	forma.radius = 0.16
	esfera.shape = forma
	esfera.transform.origin = donde + Vector3.UP * 0.25
	esfera.collision_mask = 1
	if not juego.get_world_3d().direct_space_state.intersect_shape(esfera, 1).is_empty():
		return "dentro de algo"
	for d: Vector3 in [Vector3.ZERO] + TRAS:
		var v := _visto(donde + d * 0.1 + Vector3.UP * 0.3, donde + d * 0.1 + Vector3.DOWN * 0.15)
		if v == Vector3.INF or absf(v.y - donde.y) > 0.05:
			return "no se ve apoyado"
	for alto: float in [0.12, 0.3]:
		for k in 8:
			var a := donde + Vector3.UP * alto
			if _visto(a, a + Vector3(cos(k * TAU / 8), 0, sin(k * TAU / 8)) * RADIO) != Vector3.INF:
				return "se mete en lo que se ve"
	if _visto(donde + Vector3.UP * 0.1, donde + Vector3.UP * 0.75) != Vector3.INF:
		return "algo encima"
	return "" if _pie_para(donde, desde) != Vector3.INF else "no se llega"


# desde dónde se tiene que llegar andando: la entrada o, en los secretos, el sitio de su premio
func _desde(lugar: String) -> Vector3:
	return juego.get_node("Marcas/Premio" + lugar).global_position if lugares[lugar][4] else juego.inicio.global_position


# dónde hay algo llano en lo que apoyar un objeto, por todo el lugar
func _huecos(lugar: String, azar: RandomNumberGenerator) -> Array[Vector3]:
	var l: Array = lugares[lugar]
	var suelo: float = l[3]
	var hay: Array[Vector3] = []
	for i in int((l[1][1] - l[1][0]) / REJILLA):
		for j in int((l[2][1] - l[2][0]) / REJILLA):
			var x: float = l[1][0] + (i + azar.randf_range(0.25, 0.75)) * REJILLA
			var z: float = l[2][0] + (j + azar.randf_range(0.25, 0.75)) * REJILLA
			if l[0] == "P0" and absf(x) < 9.2 and absf(z) < 9.2:
				continue                            # eso es la mazmorra y la cocina
			var r := _rayo(Vector3(x, suelo + ALTO_MAX + 0.1, z), Vector3(x, suelo - 0.1, z))
			if not r.is_empty() and (r.normal as Vector3).y > 0.95:
				hay.append(r.position)
	return hay


# los que ya no valen, a otro sitio de la misma sala y de la misma clase, lo más lejos que se pueda de los demás
func _arreglar() -> void:
	var raiz := (load(SITIOS) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	var azar := RandomNumberGenerator.new()
	azar.seed = 2
	for lugar: String in lugares:
		var desde := _desde(lugar)
		var valen: Array[Vector3] = []
		var malos := []
		for s: Marker3D in raiz.get_node(lugar).get_children():
			if _defecto(s.position, desde) == "":
				valen.append(s.position)
			else:
				malos.append(s)
		if malos.is_empty():
			continue
		var hay := _huecos(lugar, azar)
		for s: Marker3D in malos:
			var mesa: bool = s.get_meta(&"clase") == &"mesa"
			var quedan := hay.filter(func(v: Vector3) -> bool: return (v.y > float(lugares[lugar][3]) + 0.2) == mesa)
			var lejos := func(v: Vector3) -> float: return valen.reduce(func(m: float, q: Vector3) -> float: return minf(m, q.distance_to(v)), 100.0)
			quedan.sort_custom(func(a: Vector3, b: Vector3) -> bool: return lejos.call(a) > lejos.call(b))
			var puesto := Vector3.INF
			for v: Vector3 in quedan:
				var donde := v.snappedf(0.01)
				if lejos.call(donde) < SEPARADOS:
					break
				if _defecto(donde, desde) == "":
					puesto = donde
					break
			print("ARREGLO %s/%s %s -> %s" % [lugar, s.name, s.position, puesto if puesto != Vector3.INF else "fuera"])
			if puesto == Vector3.INF:
				s.free()
			else:
				s.position = puesto
				valen.append(puesto)
		await get_tree().process_frame
	var escena := PackedScene.new()
	escena.pack(raiz)
	print("GUARDADO %d" % ResourceSaver.save(escena, SITIOS))


func _buscar() -> void:
	var raiz := Node3D.new()
	raiz.name = "Sitios"
	var azar := RandomNumberGenerator.new()
	azar.seed = 1
	for lugar: String in lugares:
		var l: Array = lugares[lugar]
		var suelo: float = l[3]
		var desde := _desde(lugar)
		var hay := _huecos(lugar, azar)
		var en := Node3D.new()
		en.name = lugar
		en.set_meta(&"zona", l[0])
		if l[4]:
			en.set_meta(&"dificil", true)
		raiz.add_child(en)
		en.owner = raiz
		var puestos: Array[Vector3] = []
		var encima := 0
		for clase: StringName in [&"mesa", &"suelo"]:       # primero los muebles, luego el suelo: cada vez el más lejos de los demás
			var quedan := hay.filter(func(v: Vector3) -> bool: return (v.y > suelo + 0.2) == (clase == &"mesa"))
			var tope := ENCIMA if clase == &"mesa" else EN_CADA
			while puestos.size() < tope and not quedan.is_empty():
				var mejor := 0
				var mas := -1.0
				for k in quedan.size():
					var d := 100.0 + azar.randf()
					for q in puestos:
						d = minf(d, q.distance_to(quedan[k]))
					if d > mas:
						mas = d
						mejor = k
				var donde: Vector3 = (quedan[mejor] as Vector3).snappedf(0.01)      # como se va a guardar
				quedan[mejor] = quedan[-1]
				quedan.pop_back()
				if mas < SEPARADOS:
					break
				if _defecto(donde, desde) != "":
					continue
				puestos.append(donde)
				encima += int(clase == &"mesa")
				var s := Marker3D.new()
				s.name = "%s%d" % ["Mesa" if clase == &"mesa" else "Suelo", puestos.size()]
				s.add_to_group(&"sitios_objeto", true)
				s.set_meta(&"clase", clase)
				s.position = donde
				en.add_child(s)
				s.owner = raiz
		print("SITIOS %s: %d encima de muebles y %d en el suelo" % [lugar, encima, puestos.size() - encima])
		await get_tree().process_frame
	var escena := PackedScene.new()
	escena.pack(raiz)
	print("GUARDADO %d" % ResourceSaver.save(escena, SITIOS))


func _sitios() -> void:
	var total := 0
	for lugar: String in lugares:
		var en := juego.get_node_or_null("Objetos/Sitios/" + lugar)
		var mal := PackedStringArray()
		var suelos := 0
		for s: Marker3D in en.get_children() if en else []:
			var d := _defecto(s.global_position, _desde(lugar))
			if d != "":
				mal.append("%s %s: %s" % [s.name, s.global_position, d])
			suelos += int(s.get_meta(&"clase") == &"suelo")
			total += 1
		comprobar("%s: los sitios valen" % lugar, en != null and mal.is_empty() and en.get_child_count() >= 3 and suelos > 0, mal)
	print("TOTAL %d sitios en %d lugares" % [total, lugares.size()])


# --- el reparto ----------------------------------------------------------------------------------------------------------

func _cuantos() -> Dictionary:
	var r: Reparto = juego.reparto
	return {&"carta": r.cartas, &"vela": r.velas, &"vitalidad": r.pociones, &"flechas": r.flechas, &"veneno": r.venenos,
		&"cartuchos": r.cartuchos, &"balas": r.balas, &"azada": r.azadas,
		&"chocolate": r.premios.size()}             # sin partida, todos los premios son chocolate (ver prueba_premios)


func _reparto() -> void:
	var r: Reparto = juego.reparto
	var mal := []
	var vacios := 0
	var usados := {}
	for k in 40:
		r.repartir()
		await get_tree().physics_frame
		var n := {}
		var tiene := {}
		for s: Marker3D in r._ocupados:
			var que: StringName = r._ocupados[s][0]
			var sala := s.get_parent()
			n[que] = int(n.get(que, 0)) + 1
			usados[s] = true
			if tiene.has([sala, que]):
				mal.append("dos %s en %s" % [que, sala.name])
			tiene[[sala, que]] = true
			tiene[sala] = int(tiene.get(sala, 0)) + 1
			if que in [&"carta", &"vela"] and sala.has_meta(&"dificil"):
				mal.append("%s en %s, que es difícil" % [que, sala.name])
			if que == &"azada" and s.get_meta(&"clase") != &"suelo":
				mal.append("azada encima de un mueble")
			if (r._ocupados[s][1] as Node3D).global_position.distance_to(s.global_position) > 0.3:
				mal.append("%s fuera de su sitio" % que)
		if n != _cuantos():
			mal.append(n)
		vacios += lugares.keys().filter(func(l: String) -> bool: return int(tiene.get(juego.get_node("Objetos/Sitios/" + l), 0)) < 3).size()
	comprobar("40 repartos: lo justo de cada cosa, sin dos iguales en una sala y en su sitio", mal.is_empty(), mal.slice(0, 4))
	comprobar("en ningún sitio hay menos de tres cosas", vacios == 0, vacios)
	comprobar("cada vez en otros sitios", usados.size() > 150, usados.size())
	var pueblo := (load("res://mapas/pueblo/reparto.gd") as GDScript).new() as Reparto
	comprobar("de todo hay al menos el triple que en el pueblo", r.pociones >= 3 * pueblo.pociones and r.venenos >= 3 * pueblo.venenos and r.azadas >= 3 * pueblo.azadas
		and r.cartas >= 3 * pueblo.cartas and r.velas >= 3 * pueblo.velas and r.flechas >= 3 * pueblo.flechas and r.cartuchos >= 3 * pueblo.cartuchos and r.balas >= 3 * pueblo.balas)
	pueblo.free()
	# solo se dibuja lo de la parte de la casa que se ve
	var camara := Camera3D.new()
	add_child(camara)
	camara.current = true
	camara.global_position = Vector3(-17.0, 2.0, -6.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var de_zona := func(z: String) -> Array:
		var i: int = juego.get_node("Arte/z_" + z).get_index()
		return get_tree().get_nodes_in_group(&"hallazgos").filter(func(h: Hallazgo) -> bool: return h.get_meta("zona", -1) == i)
	comprobar("desde la biblioteca se ven los suyos y no los del observatorio", de_zona.call("07").all(func(h: Hallazgo) -> bool: return h.visible)
		and not de_zona.call("20").is_empty() and de_zona.call("20").all(func(h: Hallazgo) -> bool: return not h.visible))
	r.repartir()
	comprobar("y si se reparte sin moverse, también", not de_zona.call("20").is_empty() and de_zona.call("20").all(func(h: Hallazgo) -> bool: return not h.visible)
		and de_zona.call("07").all(func(h: Hallazgo) -> bool: return h.visible))
	camara.queue_free()


# --- recogerlo -----------------------------------------------------------------------------------------------------------

func _de(t: StringName) -> Array:
	return get_tree().get_nodes_in_group(&"hallazgos").filter(func(h: Hallazgo) -> bool: return h.tipo == t and not h.is_queued_for_deletion())


# cada uno recoge de verdad, con E, lo suyo
func _recoger() -> void:
	if not mapa_nav.is_valid():
		await _hacer_malla()
	if mallas.is_empty():
		_leer_mallas()
	for par: Array in [["cazador", &"balas"], ["cazador", &"cartuchos"], ["cupido", &"flechas"], ["bruja", &"vitalidad"], ["bruja", &"veneno"],
			["vidente", &"carta"], ["vidente", &"vela"], ["papanoel", &"vitalidad"]]:
		for f: FichaPersonaje in juego.fichas:
			if f.resource_path.get_base_dir().get_file() == par[0]:
				juego.abrir_menu()
				juego.jugar(f)
		p = juego.personaje
		await seg(0.2)
		juego._reiniciar()
		await seg(0.4)
		if par[0] == "cupido":
			p.set(&"flechas", 0)
		var antes := _de(par[1]).size()
		comprobar("al reiniciar está todo (%s)" % par[1], antes == _cuantos()[par[1]], antes)
		var cogidos := 0
		var intentos := 0
		for h: Hallazgo in _de(par[1]):
			if intentos == 3 or not h.usable(p):
				break
			var pie := _pie_para(h.global_position, juego.inicio.global_position)
			if pie == Vector3.INF:                      # en un cuarto secreto
				continue
			intentos += 1
			p.recolocar(Transform3D(Basis.IDENTITY, pie + Vector3.UP * 0.05))
			var d := h.global_position - pie
			p.modelo.rotation.y = atan2(d.x, d.z)
			juego.camara.detras(atan2(d.x, d.z))
			await seg(0.4)
			d = h.global_position - p.global_position
			p.modelo.rotation.y = atan2(d.x, d.z)
			await get_tree().physics_frame
			for k in 3:                                 # la mira puede haber caído en una cama, que va antes: se mira a otro lado
				if p.apuntado == h:
					break
				p.modelo.rotation.y += PI / 2.0
				juego.camara.detras(p.modelo.rotation.y)
				await seg(0.2)
			var apunta := str(p.apuntado)
			var esta := p.global_position
			tecla(KEY_E, true)
			await seg(0.1)
			tecla(KEY_E, false)
			await seg(0.5)
			if not is_instance_valid(h) or h.is_queued_for_deletion():
				cogidos += 1
			else:
				print("  se queda sin coger %s en %s desde %s: estaba en %s y apuntaba a %s (tapado=%s)" % [par[1], h.global_position, pie, esta, apunta,
					Interactuable._tapado(p, h, esta + Vector3.UP * 1.1)])
		comprobar("%s recoge %s" % par, cogidos == intentos and cogidos > 0 and _de(par[1]).size() == antes - cogidos, [cogidos, intentos])
