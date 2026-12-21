# Prueba de los sonidos del cuerpo (Sonidos, SonidoCuerpo, Suelos): andando y corriendo, cada pie que toca el suelo suena
# una vez (los dos pies, al ritmo de la animación), con el pie del personaje y el suelo que pisa (adoquines y nieve del
# terreno del pueblo, hielo y madera); parado no suena; saltar suena al despegar y al caer; un golpe suena más fuerte
# cuanto más quita; derribado, el cuerpo suena al dar contra el suelo; y subido a un tejado por el alero suenan tejas, y
# al volver al suelo los pasos siguen sonando.
#   godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_sonido.tscn -- <carpeta> [personaje,...]
extends Node3D

const CAMINO := Vector3(0, 0, 2.0)          # adoquines (terreno.png: el camino alrededor del centro)
const NIEVE := Vector3(-8.3, 0, 24.0)       # nieve, 5 m a la redonda
const CASA := "res://mapas/pueblo/casas/casa_grande_a.tscn"
const CASA_EN := Vector3(0, 0, -25.0)       # girada: un alero mira a +Z, a ALERO del centro (como en prueba_bordillos)
const ALERO := 3.6 + 0.42

var fallos := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_suelo("Suelo", Vector3(0, -0.5, 0), Vector3(80, 1, 80))                   # se llama como el terreno del pueblo
	var hielo := _suelo("Hielo", Vector3(30, -0.45, 0), Vector3(8, 1, 12))
	hielo.add_to_group(&"hielo")
	_suelo("Madera", Vector3(-30, -0.45, 0), Vector3(8, 1, 12)).set_meta(&"x", 1)
	comprobar("hay sonidos", Sonidos.hay(&"paso_bota_nieve_andar") and Sonidos.hay(&"golpe_fuerte"))
	comprobar("los de Meta, si están, van antes que los sintetizados",
		Sonidos.origen(&"paso_bota_nieve_andar") == ("meta" if ResourceLoader.exists("res://sound/efectos/meta/paso_bota_nieve_andar/01.ogg") else "sint"),
		Sonidos.origen(&"paso_bota_nieve_andar"))
	comprobar("el hielo no tiene versión de Meta: suena la sintetizada", Sonidos.origen(&"paso_bota_hielo_andar") == "sint")
	# un sonido pegado a algo que desaparece a medias no puede seguir contando (a los MAX_A_LA_VEZ se callaría todo)
	var sonaban: int = Sonidos._sonando
	var algo := Node3D.new()
	add_child(algo)
	Sonidos.tocar(&"trepar", Vector3.ZERO, 0.0, 1.0, algo)
	comprobar("un sonido cuenta mientras suena", Sonidos._sonando == sonaban + 1, Sonidos._sonando)
	algo.free()
	comprobar("y deja de contar si desaparece aquello a lo que va pegado", Sonidos._sonando == sonaban, Sonidos._sonando)
	Sonidos.registrar = true
	var nombres: Array = args[1].split(",") if args.size() > 1 else ["lobo", "bruja", "elfo"]
	for n: String in nombres:
		await _probar(n)
	print("FALLOS ", fallos)
	get_tree().quit()


func _probar(nombre: String) -> void:
	var p := (load("res://personajes/%s/%s.tscn" % [nombre, nombre]) as PackedScene).instantiate() as Personaje
	add_child(p)
	p.position = CAMINO + Vector3(0, 0.05, 0)
	p.controlable = true
	await seg(0.8)
	var pie := String(p.pie_sonido)
	comprobar("%s: tiene su sonido del cuerpo" % nombre, p.sonido != null)

	# parado
	var r := await _durante(1.0, func() -> void: pass)
	comprobar("%s: parado no suenan pasos" % nombre, _de(r, "paso_").is_empty(), _nombres(r))

	# andando por los adoquines
	r = await _durante(2.5, func() -> void: Input.action_press(&"mover_adelante"))
	Input.action_release(&"mover_adelante")
	var pasos := _de(r, "paso_")
	var huecos := _huecos(pasos)
	print("  %s pasos a: %s" % [nombre, pasos.map(func(e: Dictionary) -> String: return "%.2f" % float(e.t))])
	comprobar("%s: andando, entre 4 y 12 pasos en 2,5 s" % nombre, pasos.size() >= 4 and pasos.size() <= 12, pasos.size())
	comprobar("%s: ningún paso repetido (ni muy juntos ni muy separados)" % nombre,
		not huecos.is_empty() and huecos.min() > 0.15 and huecos.max() < 0.9, huecos)
	comprobar("%s: los pasos son de su pie (%s) y de piedra" % [nombre, pie],
		_todos(pasos, func(e: Dictionary) -> bool: return String(e.nombre).begins_with("paso_%s_piedra_" % pie)), _nombres(pasos))
	comprobar("%s: los dos pies, por turnos" % nombre, _alternan(pasos, p), _lados(pasos, p))
	await seg(0.6)

	# corriendo por la nieve
	p.global_position = NIEVE + Vector3(0, 0.05, 2.0)
	await seg(0.6)
	r = await _durante(1.6, func() -> void:
		Input.action_press(&"mover_adelante")
		Input.action_press(&"correr"))
	Input.action_release(&"mover_adelante")
	Input.action_release(&"correr")
	pasos = _de(r, "paso_")
	comprobar("%s: corriendo por la nieve: pasos de correr en nieve" % nombre, pasos.size() >= 3 and _todos(pasos,
		func(e: Dictionary) -> bool: return String(e.nombre).begins_with("paso_%s_nieve_" % pie)) and
		_de(pasos, "paso_%s_nieve_correr" % pie).size() >= pasos.size() / 2, _nombres(pasos))
	await seg(0.6)

	# hielo y madera
	for s: Array in [["hielo", Vector3(30, 0.1, 4)], ["piedra", Vector3(-30, 0.1, 4)]]:
		p.global_position = s[1]
		await seg(0.5)
		r = await _durante(1.5, func() -> void: Input.action_press(&"mover_adelante"))
		Input.action_release(&"mover_adelante")
		pasos = _de(r, "paso_")
		comprobar("%s: en %s suena %s" % [nombre, s[0], s[0]], pasos.size() >= 2 and _todos(pasos,
			func(e: Dictionary) -> bool: return String(e.nombre).contains("_%s_" % s[0])), _nombres(pasos))
		await seg(0.6)

	# resbalar en el hielo: corre y tuerce de golpe
	p.global_position = Vector3(30, 0.1, 0)
	await seg(0.5)
	Input.action_press(&"mover_adelante")
	Input.action_press(&"correr")
	await seg(0.9)
	r = await _durante(0.9, func() -> void:
		Input.action_release(&"mover_adelante")
		Input.action_press(&"mover_derecha"))
	for t: StringName in [&"mover_derecha", &"correr"]:
		Input.action_release(t)
	comprobar("%s: corre por el hielo, tuerce y resbala" % nombre, not _de(r, "hielo_resbalar").is_empty(), _nombres(r))
	await seg(0.8)

	await _tejado(p, nombre, pie)

	# saltar
	p.global_position = CAMINO + Vector3(0, 0.05, 0)
	await seg(0.6)
	r = await _durante(2.2, func() -> void: Input.action_press(&"saltar"))
	Input.action_release(&"saltar")
	var salto := _de(r, "saltar_")
	var cae := _de(r, "aterrizar_")
	comprobar("%s: saltar suena al despegar y al caer, en ese orden" % nombre, salto.size() >= 1 and cae.size() >= 1
		and float(salto[0].t) < float(cae[0].t), _nombres(r))
	comprobar("%s: el aterrizaje es de su pie" % nombre, cae.size() >= 1 and String(cae[0].nombre).begins_with("aterrizar_%s_" % pie),
		_nombres(cae))

	# golpes
	r = await _durante(0.3, func() -> void: p._aplicar_golpe(p.vida - 8.0, Vector3.ZERO, 0.0, 8.0))
	comprobar("%s: un golpe flojo suena flojo" % nombre, not _de(r, "golpe_debil").is_empty(), _nombres(r))
	await seg(0.6)
	r = await _durante(0.3, func() -> void: p._aplicar_golpe(p.vida - 45.0, Vector3.ZERO, 0.0, 45.0))
	comprobar("%s: uno fuerte, fuerte" % nombre, not _de(r, "golpe_fuerte").is_empty(), _nombres(r))
	await seg(0.6)

	# lo suyo
	await _acciones(p, nombre)

	# derribado: el cuerpo contra el suelo
	r = await _durante(2.0, func() -> void: p._aplicar_golpe(0.0, Vector3(0, 1.5, 5.0) * p.peso, 0.0, p.vida))
	comprobar("%s: derribado no suena aterrizar (suena el cuerpo)" % nombre, _de(r, "aterrizar_").is_empty(), _nombres(r))
	comprobar("%s: derribado, el cuerpo suena al caer" % nombre, not _de(r, "caida_cuerpo_").is_empty(), _nombres(r))
	comprobar("%s: tirado en el suelo no suenan pasos" % nombre, _de(r, "paso_").is_empty(), _nombres(r))
	p.queue_free()
	await seg(0.3)


# se sube a una casa por el alero, anda por el tejado y vuelve al suelo: los pasos no se pueden quedar mudos (al acabar de
# subir, el modelo va un momento apartado del cuerpo, y por un faldón los pies no están a la altura de siempre)
func _tejado(p: Personaje, nombre: String, pie: String) -> void:
	var casa := (load(CASA) as PackedScene).instantiate() as Node3D
	casa.position = CASA_EN
	casa.rotation.y = -PI / 2.0
	add_child(casa)
	await seg(0.1)
	# el que no llega al alero de un salto (la bruja, Cupido), desde encima de un cajón
	var borde := CASA_EN + Vector3(0, 0, ALERO - 0.03)
	var rayo := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(borde + Vector3.UP * 6.0, borde + Vector3.UP * 0.5))
	var alero: float = rayo.position.y if not rayo.is_empty() else 0.0
	var falta := alero - (p.altura_salto + float(p._datos_trepar().canto_m) + Bordillos.HOLGURA)
	var alto := falta + 0.3 if falta > -0.1 else 0.0
	var cajon: StaticBody3D = null
	if alto > 0.0:
		cajon = _suelo("Cajon", CASA_EN + Vector3(0, alto / 2.0, ALERO + 1.2), Vector3(3, alto, 3))
	p.global_position = CASA_EN + Vector3(0, alto + 0.05, ALERO + 1.6)
	p.modelo.rotation.y = PI
	await seg(0.5)
	Input.action_press(&"mover_adelante")
	await seg(0.25)
	Input.action_press(&"saltar")
	await seg(0.1)
	Input.action_release(&"saltar")
	await _hasta(func() -> bool: return p.en_bordillo(), 2.5)
	var agarrado := p.en_bordillo()
	# sin soltar adelante: se sube solo y sigue andando tejado arriba, como se juega
	await _hasta(func() -> bool: return not p.en_bordillo(), 5.0)
	comprobar("%s: se sube al tejado" % nombre, agarrado and p.fase == Personaje.Fase.SUELO and p.global_position.y > 2.0, p.global_position)
	var r := await _durante(1.3, func() -> void: pass)
	Input.action_release(&"mover_adelante")
	var pasos := _de(r, "paso_")
	comprobar("%s: andando por el tejado suenan tejas" % nombre, pasos.size() >= 2 and _todos(pasos,
		func(e: Dictionary) -> bool: return String(e.nombre).begins_with("paso_%s_tejas_" % pie)), _nombres(pasos))
	p.global_position = CAMINO + Vector3(0, 0.05, 0)
	await seg(0.8)
	r = await _durante(2.5, func() -> void: Input.action_press(&"mover_adelante"))
	Input.action_release(&"mover_adelante")
	pasos = _de(r, "paso_")
	comprobar("%s: de vuelta en el suelo, los pasos siguen sonando" % nombre, pasos.size() >= 4 and pasos.size() <= 12 and _alternan(pasos, p),
		[_nombres(pasos), p.sonido._base])
	casa.queue_free()
	if cajon:
		cajon.queue_free()
	await seg(0.6)
	# y si por lo que sea la altura de apoyo se queda mal, se arregla sola andando
	p.global_position = CAMINO + Vector3(0, 0.05, 0)
	await seg(0.5)
	p.sonido._base.assign([-0.3, -0.3])
	Input.action_press(&"mover_adelante")
	await seg(SonidoCuerpo.MUDO + 0.5)
	r = await _durante(1.5, func() -> void: pass)
	Input.action_release(&"mover_adelante")
	pasos = _de(r, "paso_")
	comprobar("%s: con la altura de apoyo mal, los pasos vuelven solos" % nombre, pasos.size() >= 3 and _alternan(pasos, p), _nombres(pasos))
	await seg(0.6)


func _hasta(que: Callable, s: float) -> void:
	for i in roundi(s * 60.0):
		if que.call():
			return
		await get_tree().physics_frame


# cada acción de cada uno: [qué hace, cómo, lo que tiene que sonar, cuánto esperar]
func _acciones(p: Personaje, nombre: String) -> void:
	var delante := p.global_position + p.modelo.global_basis.z.normalized() * 6.0
	var abajo := (delante - (p.global_position + Vector3.UP * 1.5)).normalized()
	var lista := []
	match nombre:
		"lobo", "lobo_albino":
			lista = [["zarpazo", func() -> void: p._empezar_accion(&"zarpazo_der", true), ["zarpazo"], 1.2],
				["rugido", func() -> void: p._empezar_accion(&"rugir", true), ["rugido", "rugido_onda"], 2.0]]
		"cazador":
			lista = [["escopeta", func() -> void: p._tiro_hecho(&"escopeta", p.global_position + Vector3.UP * 1.5, delante, []),
					["disparo_escopeta"], 0.8],
				["recarga de la escopeta", func() -> void: p.recoger(&"cartuchos"); p._recargar(), ["recargar_abrir", "recargar_cerrar"], 2.5],
				["coger el rifle", func() -> void: p._coger(&"rifle"), ["coger_arma"], 1.5],
				["rifle", func() -> void: p._tiro_hecho(&"rifle", p.global_position + Vector3.UP * 1.5, delante, []),
					["disparo_rifle"], 1.2],
				["recarga del rifle", func() -> void: p.recoger(&"balas"); p._recargar(), ["recargar_abrir", "cartucho"], 2.5]]
		"bruja":
			lista = [["poción roja", func() -> void: p._soltar_pocion(p.global_position + Vector3.UP * 1.6, abajo * 6.0, "roja"),
					["pocion_lanzar", "pocion_roja"], 2.0],
				["poción azul", func() -> void: p._soltar_pocion(p.global_position + Vector3.UP * 1.6, abajo * 6.0, "azul"),
					["pocion_lanzar", "pocion_azul"], 2.0],
				["beber", func() -> void: p._empezar_a_beber(), ["beber", "curar"], 2.5]]
		"cupido":
			lista = [["flecha", func() -> void: p._lanzar_flecha(p.global_position + Vector3.UP * 1.5, abajo * 25.0),
					["arco", "flecha_clavada"], 1.5]]
		"elfo":
			lista = [["azadazo", func() -> void: p._azadazo(true), ["azadazo"], 1.5]]
		"papanoel":
			lista = [["puñetazo", func() -> void: p._pegar(1, true), ["punetazo"], 1.2],
				["el tercero, fuerte", func() -> void: p._pegar(3, true), ["punetazo_fuerte"], 1.5],
				["parry", func() -> void: p._parada(true, NodePath()), ["parry"], 0.8],
				["guardia", func() -> void: p._parada(false, NodePath()), ["parada"], 0.8]]
		"vidente":
			lista = [["carta", func() -> void: p._lanzar(), ["carta_lanzar", "carta_clavada"], 2.5],
				["revelación", func() -> void: p._inspeccionar(NodePath()), ["inspeccion"], 1.0]]
		"baltasar":
			lista = [["bastonazo", func() -> void: p._pegar(true, ""), ["bastonazo"], 1.5],
				["escudo", func() -> void: p._lanzar(NodePath()), ["escudo_lanzar", "escudo_puesto"], 2.5],
				["el escudo para un golpe", func() -> void: if p.escudo: p.escudo._parado(1.0, Vector3.FORWARD),
					["escudo_golpeado"], 0.5],
				["el escudo se rompe", func() -> void: if p.escudo: p.escudo._acabar(true), ["escudo_roto"], 0.8]]
	var muro := _suelo("Muro", delante + Vector3.UP * 2.0, Vector3(5, 4, 5))   # para que se claven flechas y cartas
	if p.get(&"flechas") != null:
		p.flechas = maxi(p.flechas, 3)
	if p.get(&"bebedor") != null:
		p.bebedor.cuantas = maxi(p.bebedor.cuantas, 1)
		lista.append(["beber", func() -> void: p._empezar_a_beber(), ["beber", "curar"], 2.5])
	lista.append(["aturdido", func() -> void: p.aturdir(0.6), ["aturdido"], 1.2])
	if nombre == "bruja":            # el viento mientras vuela, y se calla al bajar
		Sonidos.registro.clear()
		p._cambiar(Bruja.Modo.VOLANDO)            # (sin escoba: se baja en el mismo paso, antes de que vuele)
		comprobar("bruja: volando suena el viento", not _de(Sonidos.registro, "bucle_escoba").is_empty()
			and is_instance_valid(p._viento), _nombres(Sonidos.registro))
		p._cambiar(Bruja.Modo.A_PIE)
		await seg(0.1)
		comprobar("y al bajar se calla", not is_instance_valid(p._viento))
	for a: Array in lista:
		var r := await _durante(a[3], a[1])
		var faltan: Array = (a[2] as Array).filter(func(n: String) -> bool: return _de(r, n).is_empty())
		comprobar("%s: %s suena %s" % [nombre, a[0], a[2]], faltan.is_empty(), _nombres(r))
		p.vida = p.vida_maxima
		await seg(0.3)
	muro.queue_free()


# lo que suena mientras se hace "que" y se esperan "s" segundos
func _durante(s: float, que: Callable) -> Array[Dictionary]:
	Sonidos.registro.clear()
	que.call()
	await seg(s)
	return Sonidos.registro.duplicate()


func _huecos(r: Array) -> Array:
	var h := []
	for i in range(1, r.size()):
		h.append(snappedf(float(r[i].t) - float(r[i - 1].t), 0.01))
	return h


func _de(r: Array, prefijo: String) -> Array[Dictionary]:
	var o: Array[Dictionary] = []
	for e: Dictionary in r:
		if String(e.nombre).begins_with(prefijo):
			o.append(e)
	return o


func _todos(r: Array, f: Callable) -> bool:
	for e in r:
		if not f.call(e):
			return false
	return true


func _nombres(r: Array) -> Array:
	return r.map(func(e: Dictionary) -> String: return String(e.nombre))


# qué pie ha sonado: el lado del personaje en que está el sonido (x local del modelo)
func _lados(r: Array, p: Personaje) -> Array:
	return r.map(func(e: Dictionary) -> String:
		return "I" if (p.modelo.global_transform.affine_inverse() * (e.donde as Vector3)).x > 0.0 else "D")


func _alternan(r: Array, p: Personaje) -> bool:
	var l := _lados(r, p)
	var cambios := 0
	for i in range(1, l.size()):
		if l[i] != l[i - 1]:
			cambios += 1
	return l.size() >= 3 and cambios >= l.size() - 2


func _suelo(nombre: String, pos: Vector3, tam: Vector3) -> StaticBody3D:
	var s := StaticBody3D.new()
	s.name = nombre
	var c := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = tam
	c.shape = caja
	s.add_child(c)
	s.position = pos
	add_child(s)
	return s


func comprobar(que: String, bien: bool, dato: Variant = null) -> void:
	if not bien:
		fallos += 1
	print("PRUEBA %s %s  %s" % ["ok   " if bien else "FALLA", que, dato if dato != null else ""])


func seg(s: float) -> void:
	await get_tree().create_timer(s).timeout
