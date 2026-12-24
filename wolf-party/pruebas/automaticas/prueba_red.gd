extends Node
## Prueba de la partida en red: la pone PartidaRed si se arranca con --wp-prueba=GUION (ver red/red.gd). Cuando aparece
## el personaje propio, lo mueve con teclas simuladas según el guion y cada REGISTRO_S escribe una línea por personaje,
## tal como lo ve este equipo:
##   RED <yo> t=<s> <id> <copia|mio> pos=(x,y,z) estado=<estado_anim> vida=<v> extra=<lo que diga info_red()>
## Comparando la del dueño con la de su copia en otro equipo se ve si la red los mantiene iguales. Al acabar, cierra.
##
##   godot --path . -- --wp-crear --nick=Ana --personaje=lobo --wp-empezar=2 --wp-prueba=quieto
##   godot --path . -- --wp-unirse=127.0.0.1 --nick=Bea --personaje=cazador --wp-prueba=andar
##
## Guiones: "quieto" (no se mueve), "andar" (anda, corre, salta, gira y ataca), "atacar" (va hacia el otro y le pega),
## "pegado" (se queda quieto pero mirando a quien tenga más cerca) y "disparar" (se aparta un poco, apunta al otro y
## dispara o lanza cada poco), "coger" (el elfo coge una azada; la bruja monta en una escoba, sube, avanza y se tira) y
## "enamorar" (Cupido: a los 3 y 4 s, como si sus flechas dieran a los otros dos) y "empujar" (va a la caja de regalo
## más cercana, anda hasta ella y le pega dos veces), "romper" (va a la barricada más cercana y le pega), "matar" (se
## pone delante del primero de los otros y le pega hasta que muere), "emboscar" (ataca detrás de la cámara del otro,
## donde no lo ve, y luego delante) y "beber" (Papá Noel o la bruja: a los 2 s va a la poción de vitalidad más cercana,
## la recoge a los 3 y se la bebe a los 5), "municion" (cazador: coge la escopeta, la vacía contra el primero de los otros,
## a los 4 s va a la caja de cartuchos más cercana, la recoge a los 5 y recarga a los 6), "destrozar" (lobo: a los 2 s va a la poción de vitalidad más cercana y le da
## zarpazos), "inspeccionar" (vidente: a los 2 s se pone delante del primero de los otros y a los 3 le da con la carta de
## revelación, a los 5 con la de resbalón y a los 13 con la de teletransporte, que los cambia de sitio) y "escudo" (Baltasar: a los 2 s apunta el escudo a ninguna parte y a los 3 se lo pone él). Con
## --wp-pocion=azul la bruja lanza pociones de vitalidad, y con verde de veneno (guion "disparar"). Las cajas que se hayan movido y las barricadas rotas se escriben también (CAJA ...,
## ROTA ...); de cada personaje, cómo se le ve en este equipo (forma=, MUERTO, DELATADO; ReglasPartida), y los avisos
## de la partida (PARTIDA ...).
## Con --wp-duracion=S dura S segundos (20 por defecto). Al segundo escribe también lo que ha repartido el servidor por
## las casas y dónde (OBJ ...), que tiene que ser igual en todos los equipos. Con --wp-foto=2,5.5 --wp-fotos=CARPETA
## guarda lo que se ve en esos segundos (solo con ventana). Con --wp-herir=N el servidor quita N de vida (antes de
## ReglasPartida.danio) a todos al segundo y medio; con --wp-amanecer=S, a los S segundos pone su reloj justo antes del
## amanecer (Reparto lo reparte todo otra vez) y un segundo después todos vuelven a escribir los OBJ. Para lo que tarda
## en cargar: --wp-espera=S (anfitrión: cuánto espera a que carguen todos), --wp-tarde=S (cliente: tarda S s más) y
## --wp-tarde-anfitrion=S (el anfitrión tarda S s más en empezar a cargar). Con --wp-rondas=N, al acabar la partida
## se vuelve a la sala y se juega otra, N veces (el anfitrión empieza la siguiente a los 2 s).
## Día y noche (ReglasPartida): --wp-dia=S, --wp-noche=S y --wp-hora=H (en el anfitrión: lo que dura cada cosa y a qué
## hora se empieza); cada registro escribe también el reloj (RELOJ ...). Guiones "cama" (a los 1,5 s va a la cama libre
## más cercana y se tumba a los 2,5) y "campana" (elfo: coge una azada como en "coger", a los 3 s sube al campanario de
## la torre del reloj y a los 4 da a la campana con la azada). Con --wp-votar=S el servidor abre una votación a los S s
## (sin campana); con --wp-voto=primero|nadie, en cuanto se abre una, cada uno dice algo en el chat y vota al primero de
## los otros vivos (por id) o a nadie. Lo de las votaciones se escribe (VOTACION, CHAT, VOTOS) y quién gana (FIN).
## En la mansión, además, la hora de las plataformas, con la del ordenador, y las puertas abiertas (MOVILES ..., PUERTAS ...).
## También se escribe cuándo compila pipelines la GPU (COMPILA: los de "dibujando" y "superficies" son los que dan tirones).
## Guion "combo" (Baltasar: a los 2 s se pone delante del primero de los otros y le da un combo de tres; a los 7, otro).
## Con --wp-entrada=K (en el anfitrión; 0 a 3) todos empiezan por esa entrada del pueblo, y no por una al azar. Con
## --wp-hablar=S, a los S s abre el chat y dice algo por el general y otra cosa por el de los lobos, esté vivo o muerto.
## Guion "aletear" (Cupido: a los 2 s se pone delante de la cámara de otro y a los 3 da un doble salto; a los 7, otro planeando).
## Guion "trepar": cerca del primero de los otros, se encarama a un canto (a los 2 y a los 8 s) y se cuelga de otro y sube (a los 5 y 11).
## Con --wp-guion-desde=S el guion no empieza hasta los S s (lo de antes, quieto). Con --wp-fin=S el servidor da
## por ganador al pueblo a los S s (para ver la pantalla del final sin que muera nadie). Los sonidos de la partida que
## le tocan a cada equipo (Sonidos.avisar) se escriben también (SONIDO <yo> <nombre>).
## Morir y volver: --wp-matar=NICK:S[,NICK:S...] (el servidor mata a ese jugador a los S s; NICK:S:OTRO, como si lo matara
## OTRO); --wp-pegar=NICK:S, otro le da un golpe de 1. --wp-reaparecer=S cambia lo que se espera la primera vez, y
## --wp-meta-lobos=N y --wp-meta-pueblo=N, las muertes que hacen falta para ganar. Se escriben MARCADOR (las cuentas que se
## enseñan) y VUELVE (quién reaparece y dónde).
## Objetivos (la estrella y los adornos): guiones "estrella" (a los 1,5 s se pone sobre la estrella y la coge a los 2) y
## "adorno" (desde --wp-adorno-desde, 1,5 por defecto: va al adorno más cercano, lo coge medio segundo después, al segundo y
## medio va al árbol y a los 2 lo cuelga). "premio_estrella", "premio_racimo" y "premio_chocolate" (la mansión): a los 1,5 s va a
## ese premio de los escondites (con el chocolate, antes se hace daño) y desde los 2 pulsa hasta cogerlo. --wp-adornos=N cambia la meta del árbol. Se escribe OBJETIVOS en cada registro.

const REGISTRO_S := 0.5
const TIRON_MS := 120                ## un fotograma más largo que esto se escribe (TIRON <yo> t=<s> <ms>)

var _t := 0.0
var _registro := 0.0
var _cuadro := 0                     # Time.get_ticks_msec() del último fotograma
var _compilados := [0, 0, 0]         # los pipelines que ha compilado la GPU (Performance), para ver cuándo compila más
var _guion := ""
var _duracion := 20.0
var _yo: Personaje
var _pulsadas := {}
var _cosa: Node3D                    # la azada o escoba que va a coger (guion "coger"), o la caja (guion "empujar")
var _cajas := {}                     # caja -> dónde estaba al empezar
var _cartas_dadas := {}              # guion "inspeccionar": las cartas que ya ha clavado (una vez cada una)


func _ready() -> void:
	_guion = Red.opciones.get("wp-prueba", "quieto")
	_duracion = float(Red.opciones.get("wp-duracion", "20"))
	for n: StringName in Sonidos._avisado:            # lo que ya ha sonado antes de registrar (quién eres)
		_sonido({"nombre": n})
	Sonidos.registrar = true


func _process(_delta: float) -> void:
	var ahora := Time.get_ticks_msec()
	if _cuadro > 0 and ahora - _cuadro > TIRON_MS and _yo:
		print("TIRON %d t=%.1f %d ms" % [Red.mi_id(), _t, ahora - _cuadro])
	_cuadro = ahora
	var compilados := [Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE,
		Performance.PIPELINE_COMPILATIONS_DRAW].map(func(m: int) -> int: return int(Performance.get_monitor(m)))
	if compilados != _compilados and _yo:
		print("COMPILA %d t=%.1f mallas=+%d superficies=+%d dibujando=+%d" % [Red.mi_id(), _t, compilados[0] - _compilados[0],
			compilados[1] - _compilados[1], compilados[2] - _compilados[2]])
	_compilados = compilados
	for e in Sonidos.registro:
		_sonido(e)
	Sonidos.registro.clear()


func _sonido(e: Dictionary) -> void:
	if String(e.nombre).begins_with("partida_"):
		print("SONIDO %d %s%s" % [Red.mi_id(), e.nombre, "" if Sonidos.hay(e.nombre) else " (NO HAY)"])


func _physics_process(delta: float) -> void:
	var partida := get_parent() as PartidaRed
	if _yo == null:
		_yo = partida.personaje_de(Red.mi_id())
		if _yo == null:
			return
		print("RED %d listo como %s" % [Red.mi_id(), Red.id_de(_yo.ficha)])
		if _yo.has_signal(&"vitalidad_rota"):
			_yo.vitalidad_rota.connect(func(donde: Vector3, curados: Array) -> void:
				print("AZUL %d t=%.1f (%.2f,%.2f,%.2f) pilla a %s" % [Red.mi_id(), _t, donde.x, donde.y, donde.z,
					curados.map(func(n: Node) -> String: return String(n.name))]))
	var antes := _t
	_t += delta
	var votar_en := float(Red.opciones.get("wp-votar", "-1"))
	if votar_en >= 0.0 and multiplayer.is_server() and antes < votar_en and _t >= votar_en:
		partida.reglas.votacion.abrir(1)
	_votar_si_toca(partida, delta)
	var hablar_en := float(Red.opciones.get("wp-hablar", "-1"))
	if hablar_en >= 0.0 and antes < hablar_en and _t >= hablar_en:
		var como := "muerto" if _yo.muerto else "vivo"
		partida.reglas.chat.abrir(true)              # y se queda abierto, para verlo en las fotos
		print("CHAT_ABIERTO %d %s se puede escribir=%s" % [Red.mi_id(), partida.reglas.chat.abierto, partida.reglas.chat._escribir.editable])
		partida.reglas.chat._mandar("Hablo %s a todos" % como)
		partida.reglas.chat.decir(ChatPartida.LOBOS, "Hablo %s a la manada" % como)
	var fin_en := float(Red.opciones.get("wp-fin", "-1"))
	if fin_en >= 0.0 and multiplayer.is_server() and antes < fin_en and _t >= fin_en:
		partida.reglas.ganar(&"pueblo", "Prueba.")
	for orden: String in ["wp-matar", "wp-pegar"]:
		for una in String(Red.opciones.get(orden, "")).split(",", false):
			var partes := una.split(":")
			if partes.size() < 2 or not multiplayer.is_server() or antes >= float(partes[1]) or _t < float(partes[1]):
				continue
			var p := _de_nick(partida, partes[0])
			if p == null:
				continue
			print("RED %d %s a %s" % [Red.mi_id(), orden, una])
			if orden == "wp-pegar":
				var otro := partida.personajes().filter(func(o: Personaje) -> bool: return o != p)
				p.recibir_golpe(1.0, Vector3.ZERO, otro[0] if not otro.is_empty() else null)
			elif partes.size() > 2:
				p.recibir_golpe(999.0, Vector3.ZERO, _de_nick(partida, partes[2]))
			else:
				p.matar()
	if antes < 1.0 and _t >= 1.0:
		_objetos()
		for r in get_tree().get_nodes_in_group(&"repartos"):
			r.cosa_rota.connect(func(n: Node3D) -> void: print("ROTO %d t=%.1f %s" % [Red.mi_id(), _t, n.name]))
	var herir := float(Red.opciones.get("wp-herir", "0"))
	if herir > 0.0 and multiplayer.is_server() and antes < 1.5 and _t >= 1.5:
		for p in partida.personajes():
			p.recibir_golpe(herir, Vector3.ZERO)
	if Red.opciones.has("wp-amanecer"):
		var cuando := float(Red.opciones["wp-amanecer"])
		if multiplayer.is_server() and antes < cuando and _t >= cuando:
			for r in get_tree().get_nodes_in_group(&"repartos"):
				var ciclo: Node = r.get_parent().get_node(^"CicloDia")
				ciclo.hora = ciclo.AMANECE - 0.02
				ciclo.avanza = true
		if antes < cuando + 1.0 and _t >= cuando + 1.0:
			_objetos()
	for f in String(Red.opciones.get("wp-foto", "")).split(",", false):    # --wp-foto=3,5.5 --wp-fotos=carpeta
		if antes < float(f) and _t >= float(f):
			var ruta := String(Red.opciones.get("wp-fotos", "user://")).path_join("red_%s_%s.png" % [Red.nick, f])
			get_viewport().get_texture().get_image().save_png(ruta)
			print("RED %d foto %s" % [Red.mi_id(), ruta])
	if _t >= float(Red.opciones.get("wp-guion-desde", "0")):
		_seguir_guion()
	_registro -= delta
	if _registro <= 0.0:
		_registro = REGISTRO_S
		var ciclo := partida.reglas.ciclo
		if ciclo:
			print("RELOJ %d t=%.1f dia=%d hora=%.2f%s%s" % [Red.mi_id(), _t, ciclo.dia, ciclo.hora,
				" NOCHE" if ReglasPartida.noche else "", " PARADO" if ciclo.parado else ""])
		_de_la_mansion()
		for p in partida.personajes():
			print("RED %d t=%.1f %s %s pos=(%.2f,%.2f,%.2f) estado=%s vida=%d giro=%.2f %s" % [Red.mi_id(), _t, p.name,
				"copia" if p.es_copia() else "mio", p.global_position.x, p.global_position.y, p.global_position.z,
				p.estado_anim + (" DERRIBADO" if p.esta_derribado() else ""), roundi(p.vida), p.modelo.rotation.y, _extra(p)])
		var o := Objetivos.de(self)
		if o:
			print("OBJETIVOS %d t=%.1f estrella=%s portador=%s con_estrella=%s adornos=%d con_adorno=%s" % [Red.mi_id(), _t,
				("(%.2f,%.2f,%.2f)" % [o.estrella.global_position.x, o.estrella.global_position.y, o.estrella.global_position.z])
					if o.estrella.disponible else "no", o.portador.name if o.portador else "nadie",
				o.con_estrella.keys().map(func(p: Node) -> String: return String(p.name)), o.adornos,
				o.con_adorno.keys().map(func(p: Node) -> String: return String(p.name))])
		for n in get_tree().get_nodes_in_group(&"reponibles"):
			if n is Barricada and n.esta_rota():
				print("ROTA %d t=%.1f %s vida=%d" % [Red.mi_id(), _t, n.get_path(), roundi(n.vida)])
		for n: Node3D in get_tree().get_nodes_in_group(&"empujable"):
			if not _cajas.has(n):
				_cajas[n] = n.global_position
			elif n.global_position.distance_to(_cajas[n]) > 0.01:
				print("CAJA %d t=%.1f %s (%.2f,%.2f,%.2f)" % [Red.mi_id(), _t, n.get_path(), n.global_position.x,
					n.global_position.y, n.global_position.z])
	if _t >= _duracion:
		print("RED %d fin" % Red.mi_id())
		get_tree().quit()


func _de_nick(partida: PartidaRed, nick: String) -> Personaje:
	for p in partida.personajes():
		if Red.reparto.get(ReglasPartida.peer_de(p), {}).get("nick", "") == nick:
			return p
	return null


func _objetos() -> void:
	for r in get_tree().get_nodes_in_group(&"repartos"):
		for n: Node3D in r.get_children():
			print("OBJ %d %s %s (%.2f,%.2f,%.2f)" % [Red.mi_id(), n.name, n.get(&"tipo") if n is Hallazgo else "azada",
				n.global_position.x, n.global_position.y, n.global_position.z])


var _votado_t := -1.0                # s desde que se ha abierto la votación (-1: no hay)


# --wp-voto: en cuanto hay votación, al segundo dice algo y vota
func _votar_si_toca(partida: PartidaRed, delta: float) -> void:
	var v := partida.reglas.votacion
	if not v.abierta:
		_votado_t = -1.0
		return
	var antes := _votado_t
	_votado_t = maxf(_votado_t, 0.0) + delta
	var voto: String = Red.opciones.get("wp-voto", "")
	if voto == "" or _yo == null or _yo.muerto or not (antes < 1.0 and _votado_t >= 1.0):
		return
	var otros := partida.personajes().filter(func(o: Personaje) -> bool: return o != _yo and not o.muerto)
	otros.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
	var a_quien := 0 if voto == "nadie" or otros.is_empty() else ReglasPartida.peer_de(otros[0])
	v.decir("Yo voto a %s" % ("nadie" if a_quien == 0 else Red.reparto[a_quien].nick))
	v.votar(a_quien)


func _extra(p: Personaje) -> String:
	var t: String = p.call(&"info_red") if p.has_method(&"info_red") else ""
	if p.vinculo:
		t += " enamorado_de=%s ve_vinculo=%s" % [p.vinculo.pareja(p).name, p.vinculo.visible]
	if p.has_node(^"Humo"):
		t += " HUMO"
	if p.escudo:
		t += " escudo=%d" % roundi(p.escudo.queda)
	if p.cama:
		t += " CAMA"
	var reglas := (get_parent() as PartidaRed).reglas
	var forma := reglas.forma_aqui(p)
	t += " forma=%s%s%s" % [ReglasPartida.Forma.keys()[forma], " MUERTO" if p.muerto else "", " DELATADO" if reglas.esta_delatado(p) else ""]
	if p is Lobo:
		t += " pelaje=%s" % p.pelaje
	var disfrazado := p.has_node(^"Disfraz")
	if disfrazado != (forma == ReglasPartida.Forma.ELFO and ReglasPartida.rol_de(p) != "elfo") or p.modelo.visible == disfrazado:
		t += " INCOHERENTE"
	return t


# se agarra al primer canto de ese tipo (Bordillos) de los regalos fijos
func _trepar(tipo: StringName) -> void:
	var antes := _yo.global_position
	var mejor := {}
	for n: Node3D in get_parent().get_parent().find_children("Regalo*", "Node3D", true, false):
		if not mejor.is_empty() or String(n.name).begins_with("RegaloSuelto"):
			continue
		for k in 16 * 12 * 6:                    # todo alrededor, de cerca a lejos y cada vez más alto
			var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * (k % 16) / 16.0)
			_yo.global_position = n.global_position - d * (0.6 + 0.1 * (k / 16 % 12)) + Vector3.UP * (0.05 + 0.2 * (k / 192))
			var c := Bordillos.buscar(_yo, _yo._trepar, d)
			if not c.is_empty() and c.tipo == tipo and Bordillos.cabe(_yo, c.arriba):
				mejor = c
				break
	_yo.global_position = antes
	print("RED %d trepa (%s) a %s" % [Red.mi_id(), tipo, mejor.get("borde", "nada")])
	if not mejor.is_empty() and tipo == &"encaramarse":
		_yo._empezar_subida(mejor, tipo)
	elif not mejor.is_empty():
		_yo._agarrarse(mejor)


func _pulsar(accion: StringName, si: bool) -> void:
	if _pulsadas.get(accion, false) == si:
		return
	_pulsadas[accion] = si
	if si:
		Input.action_press(accion)
	else:
		Input.action_release(accion)
	# lo que los personajes leen como evento (_unhandled_input), también
	var e := InputEventAction.new()
	e.action = accion
	e.pressed = si
	Input.parse_input_event(e)


func _entre(a: float, b: float) -> bool:
	return _t >= a and _t < b


# un dedo en la pantalla (como Android): "fase" 0 tocar, 1 arrastrar hasta "donde", 2 soltar
func _dedo(indice: int, donde: Vector2, fase: int, relativo := Vector2.ZERO) -> void:
	var e: InputEvent
	if fase == 1:
		var d := InputEventScreenDrag.new()
		d.index = indice
		d.position = donde
		d.relative = relativo
		e = d
	else:
		var t := InputEventScreenTouch.new()
		t.index = indice
		t.position = donde
		t.pressed = fase == 0
		e = t
	Input.parse_input_event(e)


var _tactil_antes := Vector3.ZERO
var _tactil_giro := 0.0


func _seguir_guion() -> void:
	match _guion:
		"tactil":                   # con --wp-tactil: joystick hacia delante, girar arrastrando y el botón Acción
			var tam := get_viewport().get_visible_rect().size
			var joy := Vector2(tam.x * 0.15, tam.y * 0.7)
			var tactil: Node = get_node(^"/root/Tactil")
			if _entre(2.0, 2.02):
				print("TACTIL activo=%s" % tactil.activo)
				_tactil_antes = _yo.global_position
				_dedo(0, joy, 0)
				_dedo(0, joy + Vector2(0, -150), 1, Vector2(0, -150))
			if _entre(3.0, 3.02) and Red.opciones.has("wp-foto"):
				get_viewport().get_texture().get_image().save_png(Red.opciones["wp-foto"])
			if _entre(4.0, 4.02):
				_dedo(0, joy, 2)
				print("TACTIL anda %.1f m" % _tactil_antes.distance_to(_yo.global_position))
				_tactil_giro = _yo.camara.rotation.y
				_dedo(1, Vector2(tam.x * 0.6, tam.y * 0.4), 0)
				_dedo(1, Vector2(tam.x * 0.6 + 200, tam.y * 0.4), 1, Vector2(200, 0))
				_dedo(1, Vector2(tam.x * 0.6 + 200, tam.y * 0.4), 2)
			if _entre(4.5, 4.52):
				print("TACTIL gira %.2f rad" % absf(_yo.camara.rotation.y - _tactil_giro))
				var boton: Vector2 = tactil._botones[0][2]
				print("TACTIL boton %s en %s" % [tactil._botones[0][0], boton])
				_dedo(2, boton, 0)
			if _entre(4.7, 4.72):
				_dedo(2, Vector2.ZERO, 2)
		"andar":
			_pulsar(&"mover_adelante", _entre(1.0, 4.0) or _entre(5.0, 8.0))
			_pulsar(&"correr", _entre(5.0, 8.0))
			_pulsar(&"saltar", _entre(9.0, 9.1))
			_pulsar(&"mover_derecha", _entre(10.5, 12.0))
			_pulsar(&"accion_principal", _entre(13.0, 13.1) or _entre(14.5, 14.6))
			_pulsar(&"accion_secundaria", _entre(16.0, 17.5))
		"atacar":
			var otro := _mas_cerca()
			if otro:
				var hacia := otro.global_position - _yo.global_position
				hacia.y = 0.0
				_yo.camara.call(&"detras", atan2(hacia.x, hacia.z))
				_pulsar(&"mover_adelante", hacia.length() > 1.8 and _t < _duracion - 2.0)
				_pulsar(&"accion_principal", hacia.length() <= 2.2 and fmod(_t, 1.5) < 0.1)
		"pegado":
			var otro := _mas_cerca()
			if otro:
				var hacia := otro.global_position - _yo.global_position
				_yo.camara.call(&"detras", atan2(hacia.x, hacia.z))
		"coger":
			_coger()
		"cama":
			if _entre(1.5, 1.55) and _cosa == null:         # cada jugador, una distinta (por su turno)
				var camas := get_tree().get_nodes_in_group(&"camas")
				camas.sort_custom(func(a: Node, b: Node) -> bool: return String(a.get_path()) < String(b.get_path()))
				var ids := Red.reparto.keys()
				ids.sort()
				if not camas.is_empty():
					_cosa = camas[ids.find(Red.mi_id()) % camas.size()]
				if _cosa:
					print("RED %d va a %s" % [Red.mi_id(), _cosa.get_path()])
					_al_lado_de(_cosa)
			if _cosa is Cama and _entre(1.6, 2.5):
				_apuntar_a((_cosa as Cama).punto_de_uso())
			_pulsar(&"interactuar", _entre(2.5, 2.6))
		"campana":
			if _t < 2.9:
				_coger()
			elif _entre(3.0, 3.05):
				var campana: Node3D = null
				for c: Node3D in get_tree().get_nodes_in_group(&"campanas_torre"):
					if campana == null or c.global_position.distance_to(_yo.global_position) < campana.global_position.distance_to(_yo.global_position):
						campana = c
				if campana:
					var suelo := campana.global_position + Vector3(0.0, -1.3, 0.0)
					var lado := campana.global_basis.z.normalized() * 0.9
					_yo.global_position = suelo + lado
					_yo.velocity = Vector3.ZERO
					var giro := atan2(-lado.x, -lado.z)
					_yo.modelo.rotation.y = giro
					_yo.camara.call(&"detras", giro)
					print("RED %d sube al campanario de %s (azada=%s)" % [Red.mi_id(), campana.get_path(),
						_yo.get(&"azada") != null])
			_pulsar(&"accion_principal", _entre(4.0, 4.1))
		"estrella":
			var o := Objetivos.de(self)
			if o and _entre(1.5, 1.55) and o.estrella.disponible:
				_yo.global_position = o.estrella.global_position + Vector3.UP * 0.05
				_yo.velocity = Vector3.ZERO
				print("RED %d sube a la estrella (%.2f,%.2f,%.2f)" % [Red.mi_id(), _yo.global_position.x, _yo.global_position.y,
					_yo.global_position.z])
			if _entre(1.95, 2.0):
				print("RED %d apunta a %s" % [Red.mi_id(), _yo.apuntado.get_path() if _yo.apuntado else NodePath("nada")])
			_pulsar(&"interactuar", _entre(2.0, 2.1))
		"premio_estrella", "premio_racimo", "premio_chocolate":
			var que := StringName(_guion.trim_prefix("premio_"))
			if _entre(1.0, 1.05) and que == &"chocolate" and _yo.vida > 60.0:
				_yo.golpear(_yo, 50.0, Vector3.ZERO)
			if _entre(1.5, 1.55) and _cosa == null:
				for h: Hallazgo in get_tree().get_nodes_in_group(&"hallazgos"):
					if h.tipo == que:
						_cosa = h
				if _cosa:
					print("RED %d va a %s, %s (vida %d)" % [Red.mi_id(), _cosa.name, _cosa.global_position, roundi(_yo.vida)])
					_al_lado_de(_cosa)
			if is_instance_valid(_cosa) and _entre(1.55, 2.0):
				_apuntar_a(_cosa.global_position)
			# varias veces: el servidor tarda un poco en ver que ha llegado, y mientras tanto le pilla lejos
			_pulsar(&"interactuar", is_instance_valid(_cosa) and _t >= 2.0 and _t < 6.0 and fmod(_t, 0.6) < 0.1)
		"adorno":
			var o := Objetivos.de(self)
			var desde := float(Red.opciones.get("wp-adorno-desde", "1.5"))
			if o and _entre(desde, desde + 0.05) and _cosa == null:
				for h: Hallazgo in get_tree().get_nodes_in_group(&"hallazgos"):
					if h.tipo == &"adorno" and h.global_position.y < 0.6 and (_cosa == null or h.global_position.distance_to(_yo.global_position)
							< _cosa.global_position.distance_to(_yo.global_position)):
						_cosa = h
				if _cosa:
					print("RED %d va a %s" % [Red.mi_id(), _cosa.name])
					_al_lado_de(_cosa)
			if is_instance_valid(_cosa) and _entre(desde + 0.05, desde + 0.5):
				_apuntar_a(_cosa.global_position)
			if o and o.arbol and _entre(desde + 1.5, desde + 1.55):
				_yo.global_position = o.arbol.global_position + Vector3(0.0, 0.1, -maxf(4.3, o.arbol.radio + 1.4))
				_yo.velocity = Vector3.ZERO
				_yo.modelo.rotation.y = 0.0
				_yo.camara.call(&"detras", 0.0)
				print("RED %d va al árbol (lleva adorno=%s)" % [Red.mi_id(), o.con_adorno.has(_yo)])
			if o and o.arbol and _entre(desde + 1.55, desde + 2.0):
				_apuntar_a(o.arbol.global_position + Vector3.UP * 1.2)
			if _entre(desde + 0.45, desde + 0.5) or _entre(desde + 1.95, desde + 2.0):
				print("RED %d apunta a %s (usable=%s)" % [Red.mi_id(), _yo.apuntado.name if _yo.apuntado else "nada",
					_yo.apuntado.usable(_yo) if _yo.apuntado else false])
			_pulsar(&"interactuar", _entre(desde + 0.5, desde + 0.6) or _entre(desde + 2.0, desde + 2.1))
		"destrozar":
			if _entre(2.0, 2.05) and _cosa == null:
				for h: Hallazgo in get_tree().get_nodes_in_group(&"hallazgos"):
					if h.tipo == &"vitalidad" and (_cosa == null or h.global_position.distance_to(_yo.global_position)
							< _cosa.global_position.distance_to(_yo.global_position)):
						_cosa = h
				if _cosa:
					print("RED %d va a %s" % [Red.mi_id(), _cosa.get_path()])
					_al_lado_de(_cosa)
			_pulsar(&"accion_principal", _entre(3.0, 3.1) or _entre(4.5, 4.6))
		"inspeccionar":
			var otros := (get_parent() as PartidaRed).personajes().filter(func(p: Personaje) -> bool: return p != _yo)
			otros.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
			if _entre(2.0, 2.05) and not otros.is_empty():
				var otro: Personaje = otros[0]
				_yo.global_position = otro.global_position + Vector3(0, 0.1, -1.6)
				_yo.velocity = Vector3.ZERO
				_yo.modelo.rotation.y = 0.0
				_yo.camara.call(&"detras", 0.0)
				print("RED %d le da con la carta de revelación a %s" % [Red.mi_id(), otro.name])
			if _entre(3.0, 3.05) and not otros.is_empty() and _yo is Vidente:     # como si le diera la carta (Vidente._al_clavar)
				_yo.call(&"_al_clavar", &"revelar", otros[0].global_position, Vector3.BACK, otros[0], Vector3.FORWARD)
			if _entre(5.0, 5.05) and not otros.is_empty() and _yo is Vidente and not _cartas_dadas.has(&"resbalo"):   # 3 s en el suelo
				_cartas_dadas[&"resbalo"] = true
				print("RED %d le da con la carta de resbalón a %s" % [Red.mi_id(), otros[0].name])
				_yo.call(&"_al_clavar", &"resbalo", otros[0].global_position, Vector3.BACK, otros[0], Vector3.FORWARD)
			if _entre(13.0, 13.05) and not otros.is_empty() and _yo is Vidente and not _cartas_dadas.has(&"teleporte"):
				_cartas_dadas[&"teleporte"] = true                                # teletransporte: se cambian de sitio
				print("RED %d le da con la carta de teletransporte a %s: ella en %s, él en %s" % [Red.mi_id(),
					otros[0].name, _yo.global_position, otros[0].global_position])
				_yo.call(&"_al_clavar", &"teleporte", otros[0].global_position, Vector3.BACK, otros[0], Vector3.FORWARD)
		"escudo":
			if _entre(2.0, 2.05):
				_yo.camara.call(&"detras", PI)
			_pulsar(&"accion_secundaria", _entre(2.0, 3.6))
			_pulsar(&"accion_principal", _entre(3.0, 3.1))
		"beber":
			if _entre(2.0, 2.05) and _cosa == null:
				for h: Hallazgo in get_tree().get_nodes_in_group(&"hallazgos"):
					if h.tipo == &"vitalidad" and (_cosa == null or h.global_position.distance_to(_yo.global_position)
							< _cosa.global_position.distance_to(_yo.global_position)):
						_cosa = h
				if _cosa:
					print("RED %d va a %s" % [Red.mi_id(), _cosa.get_path()])
					_al_lado_de(_cosa)
			if is_instance_valid(_cosa) and _entre(2.1, 3.1):
				_apuntar_a(_cosa.global_position)
			if _entre(3.0, 3.02):
				print("RED %d apunta a %s desde %.2f m" % [Red.mi_id(), _yo.apuntado.get_path() if _yo.apuntado else "nada",
					_yo.global_position.distance_to(_cosa.global_position) if is_instance_valid(_cosa) else -1.0])
			_pulsar(&"interactuar", _entre(3.0, 3.1))
			_pulsar(&"recargar", _entre(5.0, 5.1))
		"municion":
			var otro := _a_quien()
			_pulsar(&"arma_siguiente", _entre(0.5, 0.55))           # del hacha a la escopeta
			if otro and _t < 3.8:
				_apuntar_a(otro.global_position + Vector3.UP)
			_pulsar(&"accion_secundaria", _t > 1.8 and _t < 3.8)
			_pulsar(&"accion_principal", _entre(2.6, 2.65) or _entre(3.4, 3.45))
			if _entre(4.0, 4.05) and _cosa == null:
				for h: Hallazgo in get_tree().get_nodes_in_group(&"hallazgos"):
					if h.tipo == &"cartuchos" and (_cosa == null or h.global_position.distance_to(_yo.global_position)
							< _cosa.global_position.distance_to(_yo.global_position)):
						_cosa = h
				if _cosa:
					print("RED %d va a %s" % [Red.mi_id(), _cosa.get_path()])
					_al_lado_de(_cosa)
			if is_instance_valid(_cosa) and _entre(4.1, 5.1):
				_apuntar_a(_cosa.global_position)
			_pulsar(&"interactuar", _entre(5.0, 5.1))
			_pulsar(&"recargar", _entre(6.0, 6.1))
		"empujar":
			if _entre(1.0, 1.05):
				for n: Node3D in get_tree().get_nodes_in_group(&"empujable"):
					if _cosa == null or n.global_position.distance_to(_yo.global_position) < _cosa.global_position.distance_to(_yo.global_position):
						_cosa = n
				if _cosa:
					print("RED %d va a %s" % [Red.mi_id(), _cosa.get_path()])
					_yo.global_position = _cosa.global_position + Vector3(0, 0, 1.6)
					_yo.modelo.rotation.y = PI
					_yo.camara.call(&"detras", PI)
			_pulsar(&"mover_adelante", _entre(1.5, 3.0))
			_pulsar(&"accion_principal", _entre(3.5, 3.6) or _entre(5.0, 5.1))      # andando no la mueve: a golpes
		"matar":                    # se pone delante del primero de los otros vivos (por id) y le pega hasta que muere
			var otros := (get_parent() as PartidaRed).personajes().filter(func(p: Personaje) -> bool: return p != _yo and not p.muerto)
			otros.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
			if not otros.is_empty() and not otros[0].muerto:
				var otro: Personaje = otros[0]
				if _yo.global_position.distance_to(otro.global_position) > 1.8:
					_yo.global_position = otro.global_position + Vector3(0, 0.1, -1.3)
				var hacia := otro.global_position - _yo.global_position
				_yo.modelo.rotation.y = atan2(hacia.x, hacia.z)
				_yo.camara.call(&"detras", atan2(hacia.x, hacia.z))
				_pulsar(&"accion_principal", _t > 1.5 and fmod(_t, 1.2) < 0.1)
		"vigilar":                  # se pone a 12 m de la escoba más cercana; no la mira hasta los 5 s
			if _entre(1.0, 1.05):
				var cerca: Node3D = null
				for n: Node3D in get_tree().get_nodes_in_group(&"escobas"):
					if cerca == null or n.global_position.distance_to(_yo.global_position) < cerca.global_position.distance_to(_yo.global_position):
						cerca = n
				if cerca:
					_yo.global_position = cerca.global_position + Vector3(0, 0.3, 12.0)
			if _t > 1.0:
				_yo.modelo.rotation.y = PI if _t > 5.0 else 0.0
				_yo.camara.call(&"detras", PI if _t > 5.0 else 0.0)
		"aletear":                  # Cupido: delante de la cámara del primero de los otros, un doble salto (y otro a los 7 s)
			var otro := _a_quien()
			if otro and _entre(2.0, 2.05):
				var ojo := otro.red_camara
				var hacia := -ojo.basis.z
				hacia = Vector3(hacia.x, 0.0, hacia.z).normalized()
				_yo.global_position = otro.global_position + hacia * 4.0 + Vector3.UP * 0.1
				_yo.velocity = Vector3.ZERO
				print("RED %d se pone delante de %s" % [Red.mi_id(), otro.name])
			_pulsar(&"saltar", _entre(3.0, 3.1) or _entre(3.45, 3.55) or _entre(7.0, 7.1) or _entre(7.45, 8.5))
		"trepar":
			for k in 4:
				if _entre(2.0 + k * 3.0, 2.05 + k * 3.0) and _yo.fase != Personaje.Fase.SUBIENDO and not _yo.en_bordillo():
					_trepar(&"colgar" if k % 2 else &"encaramarse")
			_pulsar(&"saltar", _entre(5.8, 5.9) or _entre(11.8, 11.9))
		"combo":
			var otro := _a_quien()
			if otro and (_entre(2.0, 2.05) or _entre(7.0, 7.05)):
				_yo.global_position = otro.global_position + Vector3(0, 0.1, -1.6)
				_yo.velocity = Vector3.ZERO
				_yo.modelo.rotation.y = 0.0
				_yo.camara.call(&"detras", 0.0)
				print("RED %d combo a %s" % [Red.mi_id(), otro.name])
			_pulsar(&"accion_principal", (_entre(2.5, 3.6) or _entre(7.5, 8.6)) and fmod(_t, 0.2) < 0.1)
		"emboscar":                 # detrás de la cámara del otro (no lo ve) y luego delante (sí)
			var otro := _a_quien()
			if otro and (_entre(1.0, 1.05) or _entre(5.0, 5.05)):
				var detras := _t < 4.0
				_yo.global_position = otro.global_position + Vector3(0, 0, 9.0 if detras else -2.5)
				_yo.modelo.rotation.y = 0.0 if detras else 0.0
				_yo.camara.call(&"detras", 0.0)
				print("RED %d se pone %s de %s" % [Red.mi_id(), "detras" if detras else "delante", otro.name])
			_pulsar(&"accion_principal", _entre(2.0, 2.1) or _entre(3.0, 3.1) or _entre(6.5, 6.6))
		"romper":
			if _entre(1.0, 1.05):
				for n: Node3D in get_tree().get_nodes_in_group(&"reponibles"):
					if n is Barricada and (_cosa == null or n.global_position.distance_to(_yo.global_position) < _cosa.global_position.distance_to(_yo.global_position)):
						_cosa = n
				if _cosa:
					print("RED %d va a %s" % [Red.mi_id(), _cosa.get_path()])
					var fuera := _cosa.global_transform * Vector3(0, 0, 1.4)            # por fuera mira a +Z
					var hacia := _cosa.global_position - fuera
					_yo.global_position = fuera
					_yo.modelo.rotation.y = atan2(hacia.x, hacia.z)
					_yo.camara.call(&"detras", atan2(hacia.x, hacia.z))
			_pulsar(&"accion_principal", _t > 2.0 and fmod(_t, 1.3) < 0.1)
		"enamorar":                           # Cupido: como si sus flechas dieran a los otros dos (por la red, como de verdad)
			var otros := (get_parent() as PartidaRed).personajes().filter(func(p: Personaje) -> bool: return p != _yo)
			otros.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
			for k in mini(otros.size(), 2):
				if _entre(3.0 + k, 3.05 + k):
					_yo.en_todos(&"_clavada", [otros[k].get_path(), otros[k].global_position + Vector3.UP])
		"disparar":
			var otro := _a_quien()
			if _entre(0.0, 0.05) and &"flechas" in _yo:
				_yo.set(&"flechas", 20)           # las que empieza llevando Cupido pueden no bastar
			if _entre(0.0, 0.05) and _yo is Bruja and Red.opciones.get("wp-pocion", "") == "azul":
				_yo.set(&"vitalidades", 3)
				_yo.en_todos(&"_elegir_pocion", ["azul"])
			if _entre(0.0, 0.05) and _yo is Bruja and Red.opciones.get("wp-pocion", "") == "verde":
				_yo.set(&"venenos", 3)
				_yo.en_todos(&"_elegir_pocion", ["verde"])
			if otro:
				var hacia := otro.global_position - _yo.global_position
				hacia.y = 0.0
				if _t < 3.0:
					_yo.camara.call(&"detras", atan2(hacia.x, hacia.z))
				else:
					_apuntar_a(otro.global_position + Vector3.UP * (0.0 if _yo is Bruja else 1.0))   # la bruja, a sus pies
				_pulsar(&"mover_derecha", _t < 1.2)                # que no queden todos en fila
				_pulsar(&"mover_atras", hacia.length() < 6.0 and _t < 2.5)
				_pulsar(&"arma_siguiente", _entre(1.0, 1.05) and not _yo is Bruja)  # el cazador, del hacha a la escopeta
				_pulsar(&"accion_secundaria", _t > 3.0)
				_pulsar(&"accion_principal", _t > 4.0 and fmod(_t, 1.2) < 0.1)


# gira la cámara para que el centro de la pantalla caiga en "punto" (desde donde está ahora la cámara: como al girarla
# se mueve un poco, se afina en los pasos siguientes)
func _apuntar_a(punto: Vector3) -> void:
	var vista: Camera3D = _yo.camara.call(&"vista")
	var d := (punto - vista.global_position).normalized()
	_yo.camara.set(&"_yaw", atan2(d.x, d.z) + PI)          # como CamaraTerceraPersona.detras()
	_yo.camara.set(&"_pitch", asin(d.y))


func _coger() -> void:
	var grupo := &"escobas" if _yo is Bruja else &"azadas"
	if _entre(1.0, 1.05):                    # se pone delante de la libre más cercana, mirándola
		var mejor: Node3D = null
		for n: Node3D in get_tree().get_nodes_in_group(grupo):
			if n.get(&"estado") == 0 and (mejor == null or n.global_position.distance_to(_yo.global_position) < mejor.global_position.distance_to(_yo.global_position)):
				mejor = n
		_cosa = mejor
		if mejor:
			print("RED %d va a %s" % [Red.mi_id(), mejor.get_path()])
			var hacia := Vector3(0, 0, 1)
			_yo.global_position = mejor.global_position - hacia * 1.0
			_yo.modelo.rotation.y = 0.0
			_yo.camara.call(&"detras", 0.0)
	if _cosa and _entre(1.1, 2.1):
		_apuntar_a(_cosa.global_position + Vector3.UP * (0.8 if _yo is Bruja else 0.5))
	if _yo is Bruja:                          # sube, avanza y se tira de la escoba
		_pulsar(&"saltar", _entre(5.0, 6.5))
		_pulsar(&"mover_adelante", _entre(6.5, 8.0))
		_pulsar(&"interactuar", _entre(2.0, 2.1) or _entre(9.0, 9.1))
	else:                                     # un azadazo al aire, y la suelta
		_pulsar(&"accion_principal", _entre(4.0, 4.1))
		_pulsar(&"interactuar", _entre(2.0, 2.1) or _entre(7.0, 7.1))


# lo pone en el suelo a un metro de "cosa", donde quepa, mirándola
func _al_lado_de(cosa: Node3D) -> void:
	var espacio := _yo.get_world_3d().direct_space_state
	var capsula := CapsuleShape3D.new()
	capsula.radius = 0.4
	capsula.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsula
	q.collision_mask = 1
	q.exclude = [_yo.get_rid()]
	for k in 16:
		var lado := Vector3(sin(TAU * k / 16.0), 0.0, cos(TAU * k / 16.0)) * (1.0 + 0.3 * (k % 2))
		var arriba := cosa.global_position + lado + Vector3.UP * 1.0
		var rayo := espacio.intersect_ray(PhysicsRayQueryParameters3D.create(arriba, arriba + Vector3.DOWN * 3.0, 1, [_yo.get_rid()]))
		if rayo.is_empty() or absf(rayo.position.y - cosa.global_position.y) > 1.6:
			continue
		q.transform = Transform3D(Basis.IDENTITY, rayo.position + Vector3.UP * 0.95)
		if not espacio.intersect_shape(q, 1).is_empty():
			continue
		var pecho: Vector3 = rayo.position + Vector3.UP * 1.1        # que no quede al otro lado de una pared
		if cosa is Hallazgo and not espacio.intersect_ray(PhysicsRayQueryParameters3D.create(pecho, cosa.punto_de_uso(), 1, [_yo.get_rid()])).is_empty():
			continue
		_yo.global_position = rayo.position + Vector3.UP * 0.05
		_yo.velocity = Vector3.ZERO
		var giro := atan2(-lado.x, -lado.z)
		_yo.modelo.rotation.y = giro
		_yo.camara.call(&"detras", giro)
		return


# a quién dispara: con más de uno, cada 2,4 s a otro (Cupido enamora con dos flechas a dos distintos)
func _a_quien() -> Personaje:
	var otros := (get_parent() as PartidaRed).personajes().filter(func(p: Personaje) -> bool: return p != _yo)
	if otros.is_empty():
		return null
	otros.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
	return otros[int(_t / 2.4) % otros.size()]


func _mas_cerca() -> Personaje:
	var mejor: Personaje = null
	for p in (get_parent() as PartidaRed).personajes():
		if p != _yo and (mejor == null or p.global_position.distance_to(_yo.global_position) < mejor.global_position.distance_to(_yo.global_position)):
			mejor = p
	return mejor


# la hora de las plataformas que se mueven, junto a la del ordenador (con varios equipos en uno se ve lo que se separan), y qué puertas hay abiertas
func _de_la_mansion() -> void:
	var mapa := get_parent().get_parent()
	if not mapa.has_node(^"Moviles"):
		return
	print("MOVILES %d ahora=%.3f hora=%.3f" % [Red.mi_id(), Time.get_unix_time_from_system(), mapa.get_node(^"Moviles").t])
	print("PUERTAS %d t=%.1f %s" % [Red.mi_id(), _t, " ".join(get_tree().get_nodes_in_group(&"puertas").filter(
		func(n: Puerta) -> bool: return n.abierta).map(func(n: Puerta) -> String: return n.name))])
