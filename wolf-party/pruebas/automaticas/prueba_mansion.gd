# Prueba de la mansión: que a todas las salas se llega andando (sin saltar ni una vez), que los saltos del plano le salen a
# cada personaje, que las camas se pueden usar y fotos. Los saltos y las salas salen de mansion_rutas.json, que escribe
# lobo-characters/mapa/mansion/a_godot.py.
#   godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_mansion.tscn -- [solo=malla,andar,saltos,moviles,agarres,cornisas,reloj,camas,mono,fotos,fotos_cornisas,fotos_agarres] [quien=lobo,elfo] [ruta=texto] [parte=1/4] [carpeta de fotos]
# Entera tarda mucho: con "parte=k/n" cada proceso hace uno de cada n saltos (o un trozo del recorrido) y se lanzan todos a la vez.
extends "res://pruebas/automaticas/prueba_juego.gd"

const RUTAS := "res://pruebas/automaticas/mansion_rutas.json"
const ADELANTO := [0.35, 0.6, 0.15, 0.9]     ## m antes del borde (o de la pared) a los que se pide el salto: con que salga con dos, vale
const ADELANTO_FINO := [0.05, 0.25, 0.45, 0.7, 0.8, 1.0, 1.1, 1.2]     ## los que se prueban además si con esos sale una vez o ninguna
const MARGEN_MIN := 3                        ## de los 12, con los que tiene que salir un salto para no darlo por demasiado justo
const MONO_S := 120.0                        ## s de juego que anda el mono al azar
const ENCERRADO_S := 25.0                    ## s sin salir de un círculo de ENCERRADO_M para darlo por atrapado
const ENCERRADO_M := 1.6
const FASES := 12                            ## en cuántos momentos de la vuelta de una plataforma móvil se prueba cada salto
const FASES_MIN := 3                         ## y en cuántos tiene que salir
const SEGUNDO_SALTO_S := 0.4                 ## s entre los dos saltos de quien tiene doble salto
const SALTO_MAX_S := 5.0
const VUELTA := 4.0                          ## m entre una vuelta de la espiral y la de encima (VUELTA de plano.py)

var p: Personaje
var mando := MandoVirtual.new()
var mapa_nav: RID
var parte := 0                               ## de 0 a partes - 1
var partes := 1
var de_mas := 0                              ## saltos en los que se ha agarrado a la vuelta de encima: vale, llega más arriba
var detalle := false                          ## "detalle": dice por dónde va en cada intento que no sale


func _ready() -> void:
	var solo := PackedStringArray(["malla", "andar", "saltos", "camas"])
	var quienes := PackedStringArray()
	var filtro := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("solo="):
			solo = a.substr(5).split(",")
		elif a.begins_with("quien="):
			quienes = a.substr(6).split(",")
		elif a.begins_with("ruta="):
			filtro = a.substr(5)
		elif a == "detalle":
			detalle = true
		elif a.begins_with("parte="):
			parte = int(a.substr(6).get_slice("/", 0)) - 1
			partes = int(a.substr(6).get_slice("/", 1))
		elif not a.begins_with("-"):
			out = a
	var rutas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RUTAS))
	juego = (load("res://mapas/mansion/mansion.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(0.5)
	_abrir_puertas()
	if "fotos" in solo:
		DirAccess.make_dir_recursive_absolute(out)
		await _fotos()
	if "fotos_cornisas" in solo or "fotos_agarres" in solo:                       # con el primero de "quien", o el primero de todos
		DirAccess.make_dir_recursive_absolute(out)
		for f: FichaPersonaje in juego.fichas:
			if p == null and (quienes.is_empty() or f.resource_path.get_base_dir().get_file() == quienes[0]):
				juego.jugar(f)
				p = juego.personaje
		await seg(1.0)
		if "fotos_cornisas" in solo:
			await _fotos_cornisas()
		else:
			await _fotos_agarres()
	if "malla" in solo or "andar" in solo or "camas" in solo:
		await _hacer_malla()
		for s: Dictionary in rutas.salas:
			comprobar("se llega sin saltar a " + s.nombre, _llega(juego.inicio.global_position, _v(s.sitio)))
	if "reloj" in solo:
		await _reloj_en_red()
	for f: FichaPersonaje in juego.fichas:
		var quien := f.resource_path.get_base_dir().get_file()
		if not quienes.is_empty() and quien not in quienes:
			continue
		if "andar" not in solo and "saltos" not in solo and "camas" not in solo and "mono" not in solo and "moviles" not in solo and "cornisas" not in solo and "agarres" not in solo:
			break
		juego.abrir_menu()
		juego.jugar(f)
		_abrir_puertas()
		p = juego.personaje
		mando = MandoVirtual.new()
		p.mando = mando
		await seg(0.3)
		if "andar" in solo:
			await _andar_todo(quien, rutas.salas)
		if "saltos" in solo:
			await _saltar_todo(quien, rutas.saltos, filtro)
		if "cornisas" in solo:
			await _cornisas(quien, rutas.cornisas, filtro)
		if "moviles" in solo:
			await _llevado_por_todas(quien)
			if parte == 0:
				await _hora_de_golpe(quien)
				await _no_aplastan(quien)
			await _saltar_moviles(quien, rutas.saltos, filtro)
		if "agarres" in solo:
			await _agarrarse_a_moviles(quien)
			if parte == 0:
				await _en_las_vigas(quien)
			await _choca_con_moviles(quien)
		if "camas" in solo:
			await _acostarse_en_todas(quien)
		if "mono" in solo:
			await _mono(quien, rutas.salas)
	print("FALLOS %d (%d s de juego en %d s)" % [fallos, Engine.get_physics_frames() / 60, Time.get_ticks_msec() / 1000])
	get_tree().quit()


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


# --- andando -----------------------------------------------------------------------------------------------------------

# aquí se mira la casa, con todas las puertas abiertas; abrirlas y pasar por ellas lo mira prueba_puertas_mansion
func _abrir_puertas() -> void:
	get_tree().call_group(&"puertas", &"abrir")


# la malla de navegación de quien menos cabe (el lobo) y que no sube ni un escalón: por donde pase, pasan todos
func _hacer_malla() -> void:
	_abrir_puertas()
	var malla := NavigationMesh.new()
	malla.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	malla.cell_size = 0.125
	malla.cell_height = 0.1
	malla.agent_radius = 0.5
	malla.agent_height = 2.1
	malla.agent_max_climb = 0.1
	malla.agent_max_slope = 40.0
	var fuente := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(malla, fuente, juego)
	NavigationServer3D.bake_from_source_geometry_data(malla, fuente)
	mapa_nav = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(mapa_nav, malla.cell_size)
	NavigationServer3D.map_set_cell_height(mapa_nav, malla.cell_height)
	NavigationServer3D.map_set_active(mapa_nav, true)
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(region, mapa_nav)
	NavigationServer3D.region_set_navigation_mesh(region, malla)
	# el servidor la prepara en otro hilo: con la máquina cargada tarda más que los fotogramas de medio segundo, y no habría ningún camino
	var limite := Time.get_ticks_msec() + 15000
	while not NavigationServer3D.map_get_closest_point_owner(mapa_nav, juego.inicio.global_position).is_valid() and Time.get_ticks_msec() < limite:
		await get_tree().physics_frame
	await seg(0.5)
	print("MALLA %d polígonos" % malla.get_polygon_count())


func _camino(desde: Vector3, hasta: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(mapa_nav, desde, hasta, true)


func _llega(desde: Vector3, hasta: Vector3) -> bool:
	var r := _camino(desde, hasta)
	return not r.is_empty() and r[r.size() - 1].distance_to(hasta) < 0.8


# de sala en sala, por orden, con el personaje de verdad y sin saltar
func _andar_todo(quien: String, todas: Array) -> void:
	var primera := todas.size() * parte / partes
	var salas := todas.slice(primera, todas.size() * (parte + 1) / partes)
	p.recolocar(juego.inicio.global_transform if primera == 0 else Transform3D(Basis.IDENTITY, _v(todas[primera - 1].sitio)))
	await seg(0.3)
	var mal := PackedStringArray()
	for s: Dictionary in salas:
		var hasta := _v(s.sitio)
		var camino := _camino(p.global_position, hasta)
		var i := 1
		var largo := 0.0
		for k in range(1, camino.size()):
			largo += camino[k].distance_to(camino[k - 1])
		var quedan := roundi((largo + 10.0) * 60.0)               # pasos: a menos de 1 m/s de media es que se ha atascado
		while i < camino.size() and quedan > 0:
			quedan -= 1
			var falta := camino[i] - p.global_position
			if Vector2(falta.x, falta.z).length() < 0.35 and absf(falta.y) < 1.0:
				i += 1
				continue
			_hacia(camino[i])
			if falta.length() < 1.3:                              # en las esquinas, despacio: si no, se pasa y da vueltas
				mando.eje *= Personaje.STICK_ANDAR_PLENO
			await get_tree().physics_frame
		mando.soltar_todo()
		if p.global_position.distance_to(hasta) > 1.2:
			mal.append("%s (se queda en %s)" % [s.nombre, p.global_position])
			p.recolocar(Transform3D(Basis.IDENTITY, hasta + Vector3.UP * 0.05))
		await seg(0.2)
	comprobar("%s recorre andando las %d salas" % [quien, salas.size()], mal.is_empty(), mal)


# empuja el stick hacia "donde" (en llano)
func _hacia(donde: Vector3) -> void:
	var d := donde - p.global_position
	d.y = 0.0
	d = d.normalized().rotated(Vector3.UP, -p.camara.global_rotation.y)
	mando.eje = Vector2(d.x, d.z)


# --- saltando ----------------------------------------------------------------------------------------------------------

func _saltar_todo(quien: String, saltos: Array, filtro: String) -> void:
	var hechos := 0
	var de_elfo := 0
	var justos := PackedStringArray()
	for i in saltos.size():
		if i % partes != parte:
			continue
		var s: Dictionary = saltos[i]
		if filtro != "" and not String(s.ruta).contains(filtro) or s.desde is String or s.hasta is String:
			continue
		var desde := _v(s.desde)
		var hasta := _v(s.hasta)
		var salen := 0
		for a: float in ADELANTO:
			if salen < 2 and await _salta(desde, hasta, a, false):
				salen += 1
		if salen == 0 and p.has_method(&"puede_doble_salto"):
			for a: float in ADELANTO:
				if salen < 2 and await _salta(desde, hasta, a, true):
					salen += 1
		var nombre := "%s: %s, de %s a %s" % [quien, s.ruta, desde, hasta]
		if s.quien == "elfo":
			de_elfo += 1
			if quien == "cupido":                     # con el aletazo y planeando puede llegar o no: solo se dice
				print("SOLO_ELFO %s %s" % ["pasa    " if salen > 0 else "no pasa ", nombre])
			else:
				comprobar(nombre + (" (sí)" if quien == "elfo" else " (no: es del elfo)"), (salen > 0) == (quien == "elfo"))
			continue
		hechos += 1
		if salen < 2:
			for a: float in ADELANTO_FINO:
				if await _salta(desde, hasta, a, false):
					salen += 1
			if salen < MARGEN_MIN:
				comprobar("%s (sale en %d de %d)" % [nombre, salen, ADELANTO.size() + ADELANTO_FINO.size()], false)
			else:
				justos.append("%s de %s: %d de %d" % [s.ruta, desde, salen, ADELANTO.size() + ADELANTO_FINO.size()])
	print("SALTOS %s: %d probados, %d veces una vuelta de más, %d justos %s" % [quien, hechos, de_mas, justos.size(), justos])


# corre de "desde" hacia "hasta" y salta a "adelanto" m del borde o de la pared; ¿acaba de pie allí?
func _salta(desde: Vector3, hasta: Vector3, adelanto: float, doble: bool, a_movil: PhysicsBody3D = null, desde_quieto := true) -> bool:
	mando.soltar_todo()
	if "estamina" in p:
		p.set(&"estamina", p.get(&"estamina_maxima"))
	p.vida = p.vida_maxima
	p.recolocar(Transform3D(Basis.IDENTITY, desde + Vector3.UP * 0.05))
	var frente := Vector3(hasta.x - desde.x, 0.0, hasta.z - desde.z).normalized()
	p.modelo.rotation.y = atan2(frente.x, frente.z)
	await seg(0.25)
	if not p.is_on_floor() or p.global_position.distance_to(desde) > (0.5 if desde_quieto else 1.5):
		return false
	var saltado := -1.0
	var t := 0.0
	var paso := PackedStringArray()
	mando.pulsar(&"correr")
	var midiendo := a_movil != null or not desde_quieto          # a una móvil se llega de un salto, sin contar con agarrarse: hay que medir la carrera
	while t < SALTO_MAX_S:
		if a_movil:
			hasta = _encima_de(a_movil)
		var falta := Vector2(hasta.x - p.global_position.x, hasta.z - p.global_position.z).length()
		if midiendo:
			_medir(hasta, a_movil, saltado >= 0.0)
		elif falta > 0.25:
			_hacia(hasta)
		else:
			mando.eje = Vector2.ZERO
		if saltado < 0.0 and p.is_on_floor() and _toca_saltar(frente, adelanto):
			mando.pulsar(&"saltar")
			saltado = t
		elif saltado >= 0.0 and mando.pulsada(&"saltar"):
			mando.pulsar(&"saltar", false)
		if doble and saltado >= 0.0 and t - saltado > SEGUNDO_SALTO_S:
			mando.pulsar(&"saltar")
			doble = false
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if detalle and roundi(t * 60.0) % 6 == 0:
			paso.append("%.2f,%.2f,%.2f%s" % [p.global_position.x, p.global_position.y, p.global_position.z, "" if saltado < 0.0 else "*"])
		if p.is_on_floor() and saltado >= 0.0 and t - saltado > 0.3 and p.fase == Personaje.Fase.SUELO:
			if falta < 0.9 and absf(p.global_position.y - hasta.y) < 0.4:
				mando.soltar_todo()
				return true
			if falta < 1.2 and absf(p.global_position.y - hasta.y - VUELTA) < 0.4:
				de_mas += 1
				mando.soltar_todo()
				return true
			if p.global_position.y < minf(desde.y, hasta.y) - 0.6 or p.global_position.distance_to(hasta) > 6.0:
				break
	mando.soltar_todo()
	if detalle:
		print("DETALLE adelanto %.2f: %s" % [adelanto, " ".join(paso)])
	return false


# lo que hace quien sabe saltar: lleva la velocidad con la que caerá en el blanco (donde vaya a estar entonces) y la corrige en el aire
func _medir(hasta: Vector3, a_movil: AnimatableBody3D, ha_saltado: bool) -> void:
	var g := p.gravedad
	var vuela := 0.0
	if not ha_saltado or p.fase == Personaje.Fase.PREPARA_SALTO:
		var v0 := sqrt(2.0 * g * p.altura_salto)
		vuela = 0.15 + (v0 + sqrt(maxf(v0 * v0 - 2.0 * g * (hasta.y - p.global_position.y), 0.0))) / g
	elif not p.is_on_floor():
		vuela = (p.velocity.y + sqrt(maxf(p.velocity.y * p.velocity.y + 2.0 * g * (p.global_position.y - hasta.y), 0.0))) / g
	if a_movil:
		var alli: Transform3D = a_movil.call(&"sitio_en", float(juego.get_node("Moviles").get(&"t")) + vuela)
		hasta.x = alli.origin.x
		hasta.z = alli.origin.z
	var d := Vector3(hasta.x - p.global_position.x, 0.0, hasta.z - p.global_position.z)
	var v := d / maxf(vuela, 0.3)
	if not ha_saltado:
		v = v.normalized() * maxf(v.length(), 1.5)
	var corre: float = p.marchas.velocidad(&"correr")
	v = (v / corre).limit_length(1.0).rotated(Vector3.UP, -p.camara.global_rotation.y)
	mando.eje = Vector2(v.x, v.z)


# ¿se acaba el suelo, o hay una pared, a "adelanto" m por delante?
func _toca_saltar(frente: Vector3, adelanto: float) -> bool:
	var radio := (p._forma().shape as CapsuleShape3D).radius
	var espacio := p.get_world_3d().direct_space_state
	var pies := p.global_position + Vector3.UP * 0.3
	var pared := PhysicsRayQueryParameters3D.create(pies, pies + frente * (radio + adelanto), 1, [p.get_rid()])
	if not espacio.intersect_ray(pared).is_empty():
		return true
	var alli := pies + frente * adelanto
	var suelo := PhysicsRayQueryParameters3D.create(alli, alli + Vector3.DOWN * 0.8, 1, [p.get_rid()])
	return espacio.intersect_ray(suelo).is_empty()


# --- cornisas ----------------------------------------------------------------------------------------------------------

# empuja el stick en la dirección "dir" del mundo
func _empuja(dir: Vector3) -> void:
	var d := dir.normalized().rotated(Vector3.UP, -p.camara.global_rotation.y)
	mando.eje = Vector2(d.x, d.z)


func _pulsa_saltar() -> void:
	mando.pulsar(&"saltar")
	await seg(0.1)
	mando.pulsar(&"saltar", false)


func _colocar(donde: Vector3, mira: Vector3) -> void:
	mando.soltar_todo()
	if "estamina" in p:
		p.set(&"estamina", p.get(&"estamina_maxima"))
	p.vida = p.vida_maxima
	p.recolocar(Transform3D(Basis.IDENTITY, donde + Vector3.UP * 0.05))
	p.modelo.rotation.y = atan2(mira.x, mira.z)
	await seg(0.4)


# salta contra la pared, se cuelga, no puede subir ahí, va de lado hasta donde hay sitio, sube, anda por dentro y baja vivo; y
# desde debajo, saltando sin más, no se llega
func _cornisas(quien: String, lista: Array, filtro: String) -> void:
	for i in lista.size():
		var s: Dictionary = lista[i]
		if i % partes != parte or filtro != "" and not String(s.nombre).contains(filtro):
			continue
		var cara := _v(s.cara)
		var fin := _v(s.fin)
		var nombre := "%s, %s: " % [quien, s.nombre]
		var t := 0.0
		var radio := (p._forma().shape as CapsuleShape3D).radius
		for lejos: float in [1.6 - radio, 0.3, 0.02]:             # a la carrera, a dos palmos de la pared y pegado a ella
			await _colocar(_v(s.salto) - cara * (radio + lejos), cara)
			_empuja(cara)
			t = 0.0
			while lejos > 0.5 and t < 3.0 and (_v(s.salto) - p.global_position).dot(cara) > radio + 0.35:
				await get_tree().physics_frame
				t += 1.0 / 60.0
			await _pulsa_saltar()
			t = 0.0
			while t < 2.0 and p.fase != Personaje.Fase.COLGADO:
				await get_tree().physics_frame
				t += 1.0 / 60.0
				if detalle and roundi(t * 60.0) % 3 == 0:
					print("DETALLE %.2f s: %s fase %d vel %s" % [t, p.global_position, p.fase, p.velocity])
			mando.soltar_todo()
			await seg(0.8)
			comprobar(nombre + "se cuelga saltando a %.2f m de la pared" % lejos, p.fase == Personaje.Fase.COLGADO, p.global_position)
		if p.fase != Personaje.Fase.COLGADO:
			continue
		await _pulsa_saltar()
		_empuja(cara)
		await seg(0.6)
		comprobar(nombre + "ahí no se puede subir, y el aviso dice que vaya de lado", p.fase == Personaje.Fase.COLGADO and p.aviso().contains("de lado"), [p.global_position, p.aviso()])
		t = 0.0
		var lado := fin - p.global_position
		lado = (lado - cara * lado.dot(cara)) * Vector3(1, 0, 1)
		var largo := lado.length()
		lado = lado.normalized()
		_empuja(lado)
		while t < 25.0 and p.fase == Personaje.Fase.COLGADO and (fin - p.global_position).dot(lado) > 0.05:
			await get_tree().physics_frame
			t += 1.0 / 60.0
		mando.soltar_todo()
		await seg(0.2)
		comprobar(nombre + "va de lado hasta el final", p.fase == Personaje.Fase.COLGADO and absf((fin - p.global_position).dot(lado)) < 0.15, [p.global_position, fin])
		comprobar(nombre + "allí el aviso ya dice que suba", p.aviso().contains("subir"), p.aviso())
		print("CORNISA %s%.1f m en %.1f s" % [nombre, largo, t])
		_empuja(cara)
		await seg(0.5)
		mando.soltar_todo()
		await seg(2.5)
		comprobar(nombre + "sube", p.fase == Personaje.Fase.SUELO and p.is_on_floor() and absf(p.global_position.y - fin.y) < 0.15, p.global_position)
		var dentro := _v(s.dentro)
		t = 0.0
		while t < 5.0 and Vector2(dentro.x - p.global_position.x, dentro.z - p.global_position.z).length() > 0.5:
			_hacia(dentro)
			await get_tree().physics_frame
			t += 1.0 / 60.0
		mando.soltar_todo()
		comprobar(nombre + "anda por dentro", t < 5.0, [p.global_position, dentro])
		# y baja: vuelve al hueco y se deja caer
		var abajo := _v(s.baja) - _v(s.arriba)
		await _colocar(_v(s.arriba), abajo)
		t = 0.0
		while t < 3.0 and (p.is_on_floor() or p.global_position.y > fin.y - 1.0):
			_empuja(abajo)
			await get_tree().physics_frame
			t += 1.0 / 60.0
		mando.soltar_todo()
		await seg(2.5)
		comprobar(nombre + "baja sin hacerse mucho daño", p.is_on_floor() and p.vida > 0.9 * p.vida_maxima, [p.global_position, p.vida / p.vida_maxima])
		# desde debajo no se llega, ni con doble salto
		for d: Array in s.debajo:
			for espera: float in [0.0, 0.2, 0.3, 0.4]:
				await _colocar(_v(d), cara)
				_empuja(cara)
				await _pulsa_saltar()
				if espera > 0.0:
					await seg(espera)
					mando.pulsar(&"saltar")                    # Cupido, además, planea si lo mantiene
				await seg(2.5)
				mando.soltar_todo()
				comprobar(nombre + "desde %s no se llega sin la cornisa (segundo salto a los %.1f s)" % [_v(d), espera], p.global_position.y < fin.y - 1.0, p.global_position)


# --- plataformas que se mueven --------------------------------------------------------------------------------------------

func _pieza(nombre: String) -> AnimatableBody3D:
	return juego.get_node("Moviles/" + nombre) as AnimatableBody3D


func _encima_de(n: AnimatableBody3D) -> Vector3:
	return n.global_position + Vector3.UP * float(n.get(&"cara"))


# subido a una, llega del servidor una hora muy distinta (un parón de la red): ni sale lanzado ni se queda en el aire, y al bajarse se pone en hora
func _hora_de_golpe(quien: String) -> void:
	var reloj: Node = juego.get_node("Moviles")
	var mal := PackedStringArray()
	for nombre: String in ["Oeste2", "PuenteO1", "Noria1"]:
		var n := _pieza(nombre)
		for falta: float in [2.0, -1.2]:
			mando.soltar_todo()
			reloj.set(&"t", -float(n.get(&"fase")) * float(n.get(&"periodo")))
			await seg(0.05)
			p.recolocar(Transform3D(Basis.IDENTITY, _encima_de(n) + Vector3.UP * 0.03))
			await seg(0.4)
			var suya := float(reloj.get(&"t")) + falta
			var veloz := 0.0
			var lejos := 0.0
			for i in 120:
				if i % 60 == 0:
					reloj.call(&"_hora_red", suya)
				var antes := p.global_position
				await get_tree().physics_frame
				suya += 1.0 / 60.0
				veloz = maxf(veloz, p.global_position.distance_to(antes) * 60.0)
				lejos = maxf(lejos, p.global_position.distance_to(_encima_de(n)))
			if veloz > 6.0 or lejos > 0.6:
				mal.append("%s (%.1f s): a %.1f m/s, queda a %.2f m" % [nombre, falta, veloz, lejos])
			p.recolocar(juego.inicio.global_transform)
			await seg(0.1)
			reloj.call(&"_hora_red", suya + 0.1)
			if absf(float(reloj.get(&"t")) - suya) > 0.15:
				mal.append("%s (%.1f s): al bajarse no se pone en hora" % [nombre, falta])
	comprobar("%s, encima de una, no sale lanzado si la hora cambia de golpe" % quien, mal.is_empty(), mal)


# quieto encima de cada una durante una vuelta entera: lo tiene que llevar (de las que se esconden, tiene que caerse)
func _llevado_por_todas(quien: String) -> void:
	var mal := PackedStringArray()
	var i := -1
	for n: Node in juego.get_node("Moviles").get_children():
		if (n as AnimatableBody3D).collision_layer == 0:
			continue
		i += 1
		if i % partes != parte:
			continue
		var se_esconde: bool = n.get(&"movimiento") == 4
		var periodo: float = n.get(&"periodo")
		mando.soltar_todo()
		juego.get_node("Moviles").set(&"t", -float(n.get(&"fase")) * periodo)          # al principio de su vuelta
		await seg(0.05)
		p.vida = p.vida_maxima
		p.recolocar(Transform3D(Basis.IDENTITY, _encima_de(n) + Vector3.UP * 0.03))
		var peor := 0.0
		var se_cayo := false
		var t := 0.0
		while t < periodo and not se_cayo:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			var d := p.global_position - _encima_de(n)
			peor = maxf(peor, Vector2(d.x, d.z).length())
			se_cayo = absf(d.y) > 0.4
		if se_cayo != se_esconde or (not se_esconde and peor > 0.3):
			mal.append("%s: %s, se corre %.2f m" % [n.name, "se cae" if se_cayo else "no se cae", peor])
	comprobar("%s va encima de las plataformas que se mueven" % quien, mal.is_empty(), mal)


# cada salto que sale de una o llega a una, en FASES momentos de la vuelta: tiene que haber un buen rato en el que salga
func _saltar_moviles(quien: String, saltos: Array, filtro: String) -> void:
	var cuales := saltos.filter(func(s: Dictionary) -> bool:
		return (s.desde is String or s.hasta is String) and (filtro == "" or String(s.ruta).contains(filtro)))
	var justos := PackedStringArray()
	var todos := PackedStringArray()
	for i in cuales.size():
		if i % partes != parte:
			continue
		var s: Dictionary = cuales[i]
		var de: AnimatableBody3D = _pieza(s.desde) if s.desde is String else null
		var a: AnimatableBody3D = _pieza(s.hasta) if s.hasta is String else null
		var periodo: float = (de if de else a).get(&"periodo")
		var salen := 0
		var probados := 0
		var bastan := 2 if "Noria" in str(s.desde) + str(s.hasta) else FASES_MIN      # son cuatro asientos y se prueba con uno
		for k in FASES:
			probados += 1
			juego.get_node("Moviles").set(&"t", periodo * k * 5.0 / FASES)         # de 5 en 5: si sale pronto, no hacen falta todos
			await seg(0.05)
			var hasta := _encima_de(a) if a else _v(s.hasta)
			var desde := _v(s.desde) if de == null else _encima_de(de)
			if de:
				desde -= Vector3(hasta.x - desde.x, 0.0, hasta.z - desde.z).normalized() * 0.35
			if await _salta(desde, hasta, ADELANTO[k % 2], false, a, de == null):
				salen += 1
			if salen > bastan:
				break
		var nombre := "%s: %s, de %s a %s" % [quien, s.ruta, s.desde, s.hasta]
		if salen < bastan:
			comprobar("%s (sale en %d de %d momentos)" % [nombre, salen, FASES], false)
		elif salen == bastan:
			justos.append("%s de %s: %d de %d" % [s.ruta, s.desde, salen, FASES])
		todos.append("%s>%s %d/%d" % [s.desde if s.desde is String else "fijo", s.hasta if s.hasta is String else "fijo", salen, probados])
	print("SALTOS MOVILES %s: %d justos %s | %s" % [quien, justos.size(), justos, " ".join(todos)])


# parado donde pasa alguna por encima o por el lado, durante una vuelta larga: lo puede apartar, pero no hundirlo ni herirlo
func _no_aplastan(quien: String) -> void:
	var mal := PackedStringArray()
	for sitio: Vector3 in [Vector3(-17.7, 15.0, 1.7), Vector3(-16.2, 15.0, 1.7), Vector3(-19.2, 15.0, 1.7), Vector3(-21.4, 16.2, 1.7),
			Vector3(-13.4, 19.8, 1.7), Vector3(-17.5, 21.0, 6.6), Vector3(-10.0, 10.0, 0.0), Vector3(0.0, 5.0, -10.0),
			Vector3(-8.45, 14.1, 0.0), Vector3(8.45, 14.1, 0.0), Vector3(0.0, 10.0, -7.0), Vector3(-9.2, 10.0, 0.3), Vector3(0.3, 5.0, -9.2)]:
		mando.soltar_todo()
		p.vida = p.vida_maxima
		p.recolocar(Transform3D(Basis.IDENTITY, sitio + Vector3.UP * 0.05))
		await seg(12.0)
		for i in 360:                                    # si justo le está pasando un asiento por encima, a que acabe: apresado es que no acabe
			if Bordillos.cabe(p, p.global_position) and p.is_on_floor():
				break
			await get_tree().physics_frame
		var piso := floorf(sitio.y / 5.0) * 5.0
		if p.vida < p.vida_maxima or p.global_position.y < piso - 0.1 or not p.is_on_floor() or not Bordillos.cabe(p, p.global_position):
			mal.append("de %s a %s, vida %d" % [sitio, p.global_position, p.vida])
	comprobar("%s: ninguna plataforma lo aplasta" % quien, mal.is_empty(), mal)


func _solidas() -> Array:
	return juego.get_node("Moviles").get_children().filter(func(n: Node) -> bool: return (n as CollisionObject3D).collision_layer != 0)


# pone el reloj a la fracción "parte_de_vuelta" de la vuelta de "n", y al personaje donde dice "donde" (con ella ya en su sitio)
func _con_la_vuelta_en(n: AnimatableBody3D, parte_de_vuelta: float, donde: Callable, mira: Vector3) -> void:
	mando.soltar_todo()
	p.recolocar(Transform3D(Basis.IDENTITY, Vector3(0.0, 10.02, -10.4)))      # fuera de ellas: si no, el salto del reloj lo lanza
	await get_tree().physics_frame
	await get_tree().physics_frame
	juego.get_node("Moviles").set(&"t", (parte_de_vuelta - float(n.get(&"fase"))) * float(n.get(&"periodo")))
	await get_tree().physics_frame
	await get_tree().physics_frame
	p.vida = p.vida_maxima
	p.recolocar(Transform3D(Basis.IDENTITY, donde.call()))
	p.modelo.rotation.y = atan2(mira.x, mira.z)


# a cada una se agarra cayendo por delante de su canto, va clavado a ella mientras cuelga, y sube
func _agarrarse_a_moviles(quien: String) -> void:
	var canto: float = p._datos_trepar().canto_m
	var radio := (p._forma().shape as CapsuleShape3D).radius
	var mal := PackedStringArray()
	var bien := PackedStringArray()
	var solidas := _solidas()
	for i in solidas.size():
		if i % partes != parte:
			continue
		var n: AnimatableBody3D = solidas[i]
		if String(n.name) in ["PuenteO1", "PuenteE1"]:       # debajo está la viga del columpio: no se cuelga nadie (_en_las_vigas)
			continue
		var se_esconde: bool = n.get(&"movimiento") == 4
		var agarres := 0
		var subidas := 0
		var intentos := 0
		var se_corre := 0.0
		for k in 4:
			for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
				if subidas >= 2:
					continue
				intentos += 1
				var dir := n.global_basis * d
				var planta: Vector2 = n.get(&"_planta")
				var lejos := (planta.x if d.x != 0.0 else planta.y) + radio + 0.05
				await _con_la_vuelta_en(n, k * (0.1 if se_esconde else 0.25), func() -> Vector3:
					return _encima_de(n) + dir * lejos + Vector3.DOWN * canto * 0.8, -dir)
				var t := 0.0
				while t < 0.4 and p.fase != Personaje.Fase.COLGADO:
					await get_tree().physics_frame
					t += 1.0 / 60.0
				if p.fase != Personaje.Fase.COLGADO or p._canto.get("movil") != n:
					continue
				agarres += 1
				await get_tree().physics_frame
				var en_ella := n.to_local(p.global_position)
				for f in 30:
					await get_tree().physics_frame
					if p.fase == Personaje.Fase.COLGADO:
						se_corre = maxf(se_corre, n.to_local(p.global_position).distance_to(en_ella))
				t = 0.0
				while t < 1.0 and p.fase == Personaje.Fase.COLGADO:
					_empuja(-(p._canto.normal as Vector3))
					await get_tree().physics_frame
					t += 1.0 / 60.0
				mando.soltar_todo()
				t = 0.0
				while t < 2.5 and p.fase != Personaje.Fase.SUELO:
					await get_tree().physics_frame
					t += 1.0 / 60.0
				await seg(0.2)
				if p.is_on_floor() and absf(p.global_position.y - float(n.call(&"altura"))) < 0.15 and float(n.call(&"a_su_borde", p.global_position)) < 0.1:
					subidas += 1
		var resumen := "%s: %d agarres y %d subidas en %d intentos, se corre %.3f m" % [n.name, agarres, subidas, intentos, se_corre]
		(bien if subidas > 0 and se_corre < 0.01 else mal).append(resumen)
	comprobar("%s se agarra a las que se mueven, va con ellas y sube" % quien, mal.is_empty(), mal)
	print("AGARRES %s: %s" % [quien, " | ".join(bien)])


# las vigas de los columpios se pisan: a la del norte se entra andando desde la galería, y de las otras dos, si se cae en ellas
# desde un puente del ático, se sale saltando al ático o a la tabla del puente
func _en_las_vigas(quien: String) -> void:
	await _colocar(Vector3(0.0, 10.0, -10.4), Vector3.BACK)
	var t := 0.0
	while t < 4.0 and p.global_position.z < -6.4:
		_hacia(Vector3(0.0, 10.0, -6.0))
		await get_tree().physics_frame
		t += 1.0 / 60.0
	mando.soltar_todo()
	await seg(0.5)
	comprobar("%s anda por la viga del norte" % quien, p.is_on_floor() and absf(p.global_position.y - 10.0) < 0.05 and p.global_position.z > -6.6, p.global_position)
	for lado: float in [-1.0, 1.0]:
		var tabla := _pieza("PuenteO1" if lado < 0.0 else "PuenteE1")
		var al_atico := 0
		var a_la_tabla := 0
		for k in 8:
			for hacia: float in [lado, -lado]:
				juego.get_node("Moviles").set(&"t", k * 0.5)
				await _colocar(Vector3(lado * 8.45, 14.1, 0.0), Vector3(hacia, 0.0, 0.0))
				_empuja(Vector3(hacia, 0.0, 0.0))
				await _pulsa_saltar()
				t = 0.0
				while t < 3.0 and not (t > 0.8 and p.fase == Personaje.Fase.SUELO and p.is_on_floor()):
					await get_tree().physics_frame
					t += 1.0 / 60.0
					if p.global_position.y > 14.9 and hacia != lado and float(tabla.call(&"a_su_borde", p.global_position)) < -0.3:
						mando.eje = Vector2.ZERO
				mando.soltar_todo()
				if hacia == lado and absf(p.global_position.y - 15.0) < 0.1:
					al_atico += 1
				elif hacia != lado and p.is_on_floor() and absf(p.global_position.y - float(tabla.call(&"altura"))) < 0.15:
					a_la_tabla += 1
		comprobar("%s sale de la viga de %s: al ático, %d de 8; a la tabla, %d de 8" % [quien, "Oeste2" if lado < 0.0 else "Este2", al_atico, a_la_tabla], al_atico >= 6 and a_la_tabla >= 2)


# saltando debajo se da con la cabeza, de lado no entra, y no cabe por donde hay cuerda
func _choca_con_moviles(quien: String) -> void:
	var capsula := p._forma().shape as CapsuleShape3D
	var mal := PackedStringArray()
	var probadas := 0
	var solidas := _solidas()
	for i in solidas.size():
		if i % partes != parte:
			continue
		var n: AnimatableBody3D = solidas[i]
		for k in 4:
			var vuelta := k * (0.1 if n.get(&"movimiento") == 4 else 0.25)
			await _con_la_vuelta_en(n, vuelta, func() -> Vector3: return _encima_de(n) + Vector3.DOWN * (float(n.get(&"cara")) * 2.0 + capsula.height + 0.25), Vector3.BACK)
			if Bordillos.cabe(p, p.global_position):
				probadas += 1
				p.velocity = Vector3.UP * 6.0
				p.fase = Personaje.Fase.AIRE
				for f in 24:
					await get_tree().physics_frame
					if float(n.call(&"a_su_borde", p.global_position)) < -0.05 and p.global_position.y + capsula.height > float(n.call(&"bajo")) + 0.15:
						mal.append("%s desde abajo, vuelta %.2f, a %.2f m" % [n.name, vuelta, p.global_position.y + capsula.height - float(n.call(&"bajo"))])
						break
			for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
				var dir := n.global_basis * d
				var planta: Vector2 = n.get(&"_planta")
				var lejos := (planta.x if d.x != 0.0 else planta.y) + capsula.radius + 0.2
				await _con_la_vuelta_en(n, vuelta, func() -> Vector3: return _encima_de(n) + dir * lejos + Vector3.DOWN * capsula.height * 0.4, dir)
				if not Bordillos.cabe(p, p.global_position):
					continue
				probadas += 1
				p.velocity = -dir * 4.0
				p.fase = Personaje.Fase.AIRE
				for f in 10:
					await get_tree().physics_frame
					var a_su_altura := p.global_position.y < float(n.call(&"altura")) - 0.3 and p.global_position.y + capsula.height * 0.8 > float(n.call(&"altura"))
					if a_su_altura and float(n.call(&"a_su_borde", p.global_position)) < capsula.radius - 0.15:
						mal.append("%s de lado %s, vuelta %.2f, a %.2f m" % [n.name, d, vuelta, n.call(&"a_su_borde", p.global_position)])
						break
		for c: Node in n.get_children():
			if not c.is_in_group(&"cuerdas"):
				continue
			await _con_la_vuelta_en(n, 0.0, func() -> Vector3: return _encima_de(n) + Vector3.UP * 0.03, Vector3.BACK)
			await seg(0.2)
			probadas += 1
			var cerca := 9.0
			for f in 40:
				_empuja(((c as Node3D).global_position - p.global_position) * Vector3(1, 0, 1))
				await get_tree().physics_frame
				if p.is_on_floor():
					var q := (c as Node3D).to_local(p.global_position + Vector3.UP * capsula.height * 0.5)
					cerca = minf(cerca, Vector2(q.x, q.z).length())
			if cerca < capsula.radius - 0.05:
				mal.append("%s, atraviesa una cuerda: a %.2f m" % [n.name, cerca])
	comprobar("%s choca con las que se mueven (%d veces)" % [quien, probadas], mal.is_empty() and probadas > 0, mal)
	# colgado del columpio por el lado de la galería y sin subir, al volver a ella se da con el suelo y se suelta
	if parte == 0:
		var canto: float = p._datos_trepar().canto_m
		var columpio := _pieza("Oeste2")
		var suelto := false
		await _con_la_vuelta_en(columpio, 0.75, func() -> Vector3: return _encima_de(columpio) + Vector3(-0.75 - capsula.radius, -canto * 0.8, 0.0), Vector3.RIGHT)
		await seg(0.3)
		var colgado := p.fase == Personaje.Fase.COLGADO
		for f in 300:
			await get_tree().physics_frame
			suelto = suelto or p.fase != Personaje.Fase.COLGADO
		comprobar("%s, colgado del columpio, se suelta al darse con la galería" % quien, colgado and suelto, [colgado, suelto])


# el reloj de las plataformas se pone como el del servidor sin que ninguna dé un salto; si va muy mal, de golpe
func _reloj_en_red() -> void:
	var reloj: Node = juego.get_node("Moviles")
	var columpio := _pieza("Oeste2")
	for falta: float in [0.3, -0.3]:
		var suya: float = float(reloj.get(&"t")) + falta
		reloj.call(&"_hora_red", suya)
		var antes := columpio.global_position
		var brinco := 0.0
		for i in 240:
			await get_tree().physics_frame
			suya += 1.0 / 60.0
			brinco = maxf(brinco, columpio.global_position.distance_to(antes))
			antes = columpio.global_position
		comprobar("el reloj se corrige (%.1f s)" % falta, absf(float(reloj.get(&"t")) - suya) < 0.03, float(reloj.get(&"t")) - suya)
		comprobar("sin brincos (%.1f s)" % falta, brinco < 0.05, brinco)
	reloj.call(&"_hora_red", 500.0)
	comprobar("si va muy mal, de golpe", is_equal_approx(float(reloj.get(&"t")), 500.0))


# --- camas -------------------------------------------------------------------------------------------------------------

# a cada cama se llega andando, se usa desde el suelo de al lado y al moverse se vuelve a él
func _acostarse_en_todas(quien: String) -> void:
	var mal := PackedStringArray()
	var camas := get_tree().get_nodes_in_group(&"camas")
	for c: Cama in camas:
		var nombre := "%s/%s" % [c.get_parent().name, c.name]
		var al_lado := Vector3.INF
		for d: Vector3 in [Vector3(1.45, 0, 0), Vector3(-1.45, 0, 0), Vector3(1.45, 0, 0.8), Vector3(-1.45, 0, 0.8), Vector3(0, 0, 1.7)]:
			var pie := NavigationServer3D.map_get_closest_point(mapa_nav, c.to_global(d))
			if absf(pie.y - c.global_position.y) < 0.3 and pie.distance_to(c.punto_de_uso()) < c.cerca and _llega(juego.inicio.global_position, pie):
				al_lado = pie
				break
		if al_lado == Vector3.INF:
			mal.append("%s: no hay sitio de pie al lado" % nombre)
			continue
		p.recolocar(Transform3D(Basis.IDENTITY, al_lado + Vector3.UP * 0.05))
		await seg(0.4)
		var antes := p.global_position
		if not c.usable(p):
			mal.append("%s: no se puede usar desde %s" % [nombre, antes])
			continue
		c.usar(p)
		await seg(1.5)
		if not c.ocupada():
			mal.append("%s: no se tumba" % nombre)
		mando.eje = Vector2(0.0, -1.0)
		await seg(0.2)
		mando.soltar_todo()
		await seg(1.5)
		if p.cama != null or not p.is_on_floor() or p.global_position.distance_to(antes) > 1.0:
			mal.append("%s: al levantarse queda en %s (estaba en %s)" % [nombre, p.global_position, antes])
	comprobar("%s llega, se tumba y se levanta en las %d camas" % [quien, camas.size()], mal.is_empty(), mal)


# --- el mono -----------------------------------------------------------------------------------------------------------

# corre y salta al azar por todas partes: nadie tiene que poder salir del edificio ni quedarse encerrado
func _mono(quien: String, salas: Array) -> void:
	var azar := RandomNumberGenerator.new()
	azar.seed = hash("%s %d" % [quien, parte])
	var fuera := PackedStringArray()
	var preso := PackedStringArray()
	var muertes := 0
	var centro := Vector3.INF
	var desde_t := 0.0
	var t := 0.0
	var cambia := 0.0
	var a_otra := 0.0
	while t < MONO_S:
		if t >= a_otra:                                   # cada 40 s, a otra sala: así pasa por todas
			a_otra = t + 40.0
			p.recolocar(Transform3D(Basis.IDENTITY, _v(salas[azar.randi() % salas.size()].sitio) + Vector3.UP * 0.05))
			centro = Vector3.INF
		if t >= cambia:
			cambia = t + azar.randf_range(0.4, 2.2)
			mando.eje = Vector2.from_angle(azar.randf() * TAU)
			mando.pulsar(&"correr", azar.randf() < 0.7)
			mando.pulsar(&"saltar", azar.randf() < 0.6)
		elif mando.pulsada(&"saltar") and azar.randf() < 0.1:
			mando.pulsar(&"saltar", false)
		await get_tree().physics_frame
		t += 1.0 / 60.0
		var o := p.global_position
		if p.muerto or p.esta_derribado():
			muertes += 1
			p.revivir(o, p.vida_maxima)
			a_otra = t
			continue
		p.vida = p.vida_maxima
		if absf(o.x) > 23.0 or o.z < -18.0 or o.z > 18.0 or o.y < -5.3 or o.y > 26.0 or (absf(o.x) > 12.0 and absf(o.z) > 12.0):
			fuera.append("%.1f,%.1f,%.1f" % [o.x, o.y, o.z])
			a_otra = t
			continue
		if centro == Vector3.INF or o.distance_to(centro) > ENCERRADO_M:
			centro = o
			desde_t = t
		elif t - desde_t > ENCERRADO_S:
			preso.append("%.1f,%.1f,%.1f" % [o.x, o.y, o.z])
			a_otra = t
	mando.soltar_todo()
	print("MONO %s: %d s, %d muertes por caída" % [quien, int(MONO_S), muertes])
	comprobar("%s, corriendo al azar, no sale del edificio" % quien, fuera.is_empty(), fuera)
	comprobar("%s, corriendo al azar, no se queda encerrado" % quien, preso.is_empty(), preso)


# --- fotos -------------------------------------------------------------------------------------------------------------

func _fotos() -> void:
	await foto("menu")
	juego.jugar(juego.fichas[0])
	await seg(1.0)
	await foto("entrada")
	juego.hud.visible = false
	p = juego.personaje
	# con la cámara del juego: nombre, dónde está y hacia dónde mira
	for v: Array in [["juego_espiral", Vector3(-4.1, 6.2, 0.0), Vector3(0, 7, -4)], ["juego_galeria", Vector3(9.8, 10.05, 6.0), Vector3(0, 10, 0)],
			["juego_escalera", Vector3(-7.9, 2.6, 5.0), Vector3(-7.9, 5, 0)], ["juego_sala", Vector3(-15.0, 0.05, -6.0), Vector3(-21, 0, -9)],
			["juego_torre", Vector3(-15.0, 15.05, 8.0), Vector3(-19, 17, 2)], ["juego_sotano", Vector3(6.5, -4.95, 0.0), Vector3(0, -5, 0)]]:
		p.recolocar(Transform3D(Basis.IDENTITY, v[1]))
		var mira: Vector3 = v[2] - v[1]
		p.modelo.rotation.y = atan2(mira.x, mira.z)
		p.camara.set(&"_yaw", atan2(-mira.x, -mira.z))
		await seg(0.6)
		await foto(v[0])
	for v: Array in [["juego_columpio", "Oeste2", Vector3.ZERO], ["juego_puente", "PuenteE1", Vector3(0, 14, 0)], ["juego_noria", "Noria1", Vector3(-13, 19, 4)],
			["juego_tabla", "Tabla12", Vector3(0.5, 13, -4)], ["juego_pendulo", "Pendulo", Vector3(-18, 21, 8)]]:
		var n := _pieza(v[1])
		juego.get_node("Moviles").set(&"t", (0.1 - float(n.get(&"fase"))) * float(n.get(&"periodo")))
		await seg(0.05)
		p.recolocar(Transform3D(Basis.IDENTITY, _encima_de(n) + Vector3.UP * 0.03))
		var hacia: Vector3 = v[2] - p.global_position
		p.modelo.rotation.y = atan2(hacia.x, hacia.z)
		p.camara.set(&"_yaw", atan2(-hacia.x, -hacia.z))
		await seg(0.6)
		await foto(v[0])
	await _fotos_cornisas()
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 34.0
	cam.far = 120.0
	# el corte, como la lámina: la cámara al sur y todo lo que queda por delante del plano de corte, fuera
	for corte: Array in [["corte_delante", 6.0], ["corte_arbol", 0.0], ["corte_detras", -6.0], ["corte_escaleras", -13.5]]:
		cam.position = Vector3(0.0, 9.5, 60.0)
		cam.near = 60.0 - float(corte[1])
		await seg(0.1)
		await foto(corte[0])
	cam.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	cam.size = 40.0
	for i in 5:                                    # cada piso desde arriba, cortado a 2,8 m del suelo
		cam.position = Vector3(0.0, 60.0, -3.0)
		cam.near = 60.0 - (-5.0 + 5.0 * i + 2.8)
		await seg(0.1)
		await foto("planta_%d" % i)
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.near = 0.05
	cam.fov = 75.0
	for v: Array in [["atrio_abajo", Vector3(0, 2.5, 11.4), Vector3(0, 7, 0)], ["atrio_galeria2", Vector3(10.6, 12.2, 10.6), Vector3(-2, 8, -2)],
			["atrio_atico", Vector3(-10.5, 17.2, 9.5), Vector3(0, 13, 0)], ["biblioteca", Vector3(-12.8, 2.2, -1.0), Vector3(-20, 1.0, -9)],
			["torre", Vector3(-12.6, 18.4, 11.2), Vector3(-18, 18, 2)], ["observatorio", Vector3(12.8, 17.0, 1.0), Vector3(18, 16.5, 9)],
			["mazmorra", Vector3(-8.2, -2.4, 8.2), Vector3(-3, -4.5, -4)], ["ninos", Vector3(-12.8, 12.6, 1.0), Vector3(-20, 11, 9)]]:
		cam.position = v[1]
		cam.look_at(v[2])
		await seg(0.1)
		await foto(v[0])
	cam.queue_free()


# colgados de las que se mueven y subiendo a ellas, con la cámara del juego detrás
func _fotos_agarres() -> void:
	p.mando = mando
	var canto: float = p._datos_trepar().canto_m
	var radio := (p._forma().shape as CapsuleShape3D).radius
	for v: Array in [["Oeste2", 0.25, Vector3.BACK], ["Noria1", 0.0, Vector3.BACK], ["Pendulo", 0.25, Vector3.LEFT], ["Tabla11", 0.0, Vector3.BACK]]:
		var n := _pieza(v[0])
		var dir := n.global_basis * (v[2] as Vector3)
		var planta: Vector2 = n.get(&"_planta")
		var lejos := (planta.x if (v[2] as Vector3).x != 0.0 else planta.y) + radio + 0.05
		await _con_la_vuelta_en(n, v[1], func() -> Vector3: return _encima_de(n) + dir * lejos + Vector3.DOWN * canto * 0.8, -dir)
		p.camara.set(&"_yaw", atan2(dir.x, dir.z) + 0.5)
		await seg(1.0)
		comprobar("para la foto, colgado de " + String(v[0]), p.fase == Personaje.Fase.COLGADO, p.global_position)
		await foto("agarre_%s_1" % String(v[0]).to_lower())
		await seg(0.1)
		_empuja(-dir)
		await seg(1.0)
		await foto("agarre_%s_2" % String(v[0]).to_lower())
		mando.soltar_todo()
		await seg(1.5)
		await foto("agarre_%s_3" % String(v[0]).to_lower())
	p.mando = null


# colgados de las cornisas, con la cámara del juego detrás
func _fotos_cornisas() -> void:
	p.mando = mando
	for s: Dictionary in (JSON.parse_string(FileAccess.get_file_as_string(RUTAS)) as Dictionary).cornisas:
		var cara := _v(s.cara)
		var corto := String(s.nombre).get_slice(" ", 0).to_lower()
		await _colocar(_v(s.salto) - cara * 0.8, cara)
		p.camara.set(&"_yaw", atan2(-cara.x, -cara.z))
		await seg(0.4)
		await foto("cornisa_%s_0" % corto)
		await seg(0.1)                                 # pulsar justo al acabar de dibujar se pierde
		_empuja(cara)
		await _pulsa_saltar()
		await seg(1.2)
		comprobar("para la foto, colgado en " + s.nombre, p.fase == Personaje.Fase.COLGADO, p.global_position)
		var lado := _v(s.fin) - p.global_position
		lado = (lado - cara * lado.dot(cara)) * Vector3(1, 0, 1)
		_empuja(lado)
		await seg(2.0)
		await foto("cornisa_%s_1" % corto)
		var t := 0.0
		while t < 12.0 and p.fase == Personaje.Fase.COLGADO and (_v(s.fin) - p.global_position).dot(lado.normalized()) > 0.05:
			await get_tree().physics_frame
			t += 1.0 / 60.0
		await foto("cornisa_%s_2" % corto)
		_empuja(cara)
		await seg(2.5)
		mando.soltar_todo()
		await foto("cornisa_%s_3" % corto)
	p.mando = null
