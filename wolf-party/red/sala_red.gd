extends Control
## Wolf Party en red: crear una sala (pública o privada) o entrar en una (de la lista o con su código), en la red local
## o por internet, y la sala de espera: quién está, en qué mapa se juega y qué roles especiales entran (los pone el anfitrión) y cuántos lobos
## habrá. La red la llevan el autoload Red, SalasLan y SalasInternet.

const ANCHO := 900.0

var _aviso: Label
# fuera de una sala
var _form: VBoxContainer
var _nick: LineEdit
var _internet := false                # pestaña: por internet o en la red local
var _pestana_lan: Button
var _pestana_internet: Button
var _titulo_lista: Label
var _ip_caja: VBoxContainer
var _privada: CheckBox
var _crear_btn: Button
var _entrar_btn: Button
var _volver_btn: Button
var _lista_lan: VBoxContainer
var _filas_lan: Array[Button] = []    # los «Entrar» de las salas de la lista, de arriba abajo
var _codigo: LineEdit
var _ip: LineEdit
# dentro
var _sala: VBoxContainer
var _titulo: Label
var _codigo_sala: Label
var _direcciones: Label
var _lista: VBoxContainer
var _roles: VBoxContainer
var _casillas := {}                   # rol -> CheckBox (el anfitrión) o Label (los demás)
var _mapas := {}                      # id del mapa -> su botón (el anfitrión)
var _mapa: Label                      # el elegido (los demás)
var _que_mapa: Label                  # cómo es
var _reparto: Label
var _empezar: Button
var _salir_btn: Button
var _espera: Label
var _bots: HBoxContainer
var _cuantos_bots: Label
var _estaban: Array = []              # los que había en la sala (para el sonido de entrar y salir)


func _ready() -> void:
	theme = TemaLobo.tema()
	Sonidos.musica.poner(&"menu")
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	add_child(TemaLobo.fondo())
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = ANCHO
	centro.add_child(panel)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override(&"separation", 12)
	panel.add_child(caja)
	caja.add_child(TemaLobo.texto("Wolf Party en red", 30, TemaLobo.ACENTO))
	_aviso = TemaLobo.texto("", 15, TemaLobo.PELIGRO)
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(_aviso)
	_hacer_form(caja)
	_hacer_sala(caja)

	Red.conectado.connect(_pintar)
	Red.sala_cambiada.connect(_pintar)
	Red.fallo.connect(_al_fallar)
	Red.lan.cambiadas.connect(_pintar_lan)
	Red.internet.cambiadas.connect(_pintar_lan)
	_estaban = Red.jugadores.keys()       # al volver de una partida, los de siempre no acaban de entrar
	(_pestana_internet if Red.pestana_internet else _pestana_lan).button_pressed = true
	_poner_internet(Red.pestana_internet)
	_aviso.text = Red.ultimo_fallo
	if Red.ultimo_fallo != "":
		Sonidos.menu.error()
	_asegurar_foco.call_deferred()


func _exit_tree() -> void:
	Red.lan.escuchar(false)
	Red.internet.buscar(false)


# --- fuera de una sala: crear o entrar --------------------------------------------------------------------------------

func _hacer_form(caja: VBoxContainer) -> void:
	_form = VBoxContainer.new()
	_form.add_theme_constant_override(&"separation", 8)
	caja.add_child(_form)
	_nick = _campo(_form, "Tu nombre", Red.nick, "Cómo te verán los demás")
	_nick.max_length = 16
	var pestanas := HBoxContainer.new()
	pestanas.add_theme_constant_override(&"separation", 8)
	_form.add_child(pestanas)
	var grupo := ButtonGroup.new()
	_pestana_lan = TemaLobo.boton("En tu red", 40)
	_pestana_internet = TemaLobo.boton("Por internet", 40)
	for b: Button in [_pestana_lan, _pestana_internet]:
		b.toggle_mode = true
		b.button_group = grupo
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pestanas.add_child(b)
	_pestana_lan.pressed.connect(_poner_internet.bind(false))
	_pestana_internet.pressed.connect(_poner_internet.bind(true))

	var columnas := HBoxContainer.new()
	columnas.add_theme_constant_override(&"separation", 28)
	_form.add_child(columnas)
	# izquierda: crear, y entrar con código
	var izq := VBoxContainer.new()
	izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	izq.add_theme_constant_override(&"separation", 6)
	columnas.add_child(izq)
	izq.add_child(TemaLobo.texto("Crear una partida", 20, TemaLobo.ACENTO))
	_privada = CheckBox.new()
	_privada.text = "Privada: solo se entra con el código"
	_privada.button_pressed = not Red.publica_guardada
	izq.add_child(_privada)
	_crear_btn = TemaLobo.boton("Crear partida", 46)
	_crear_btn.pressed.connect(_crear)
	izq.add_child(_crear_btn)
	izq.add_child(TemaLobo.texto("Entrar con un código", 20, TemaLobo.ACENTO))
	_codigo = _campo(izq, "Código de la partida", "", "Por ejemplo: K7PX2M")
	_codigo.max_length = SalasLan.LARGO + 2
	_codigo.text_submitted.connect(func(_t: String) -> void: _entrar_con_codigo())
	_ip_caja = VBoxContainer.new()
	_ip_caja.add_theme_constant_override(&"separation", 6)
	izq.add_child(_ip_caja)
	_ip = _campo(_ip_caja, "IP del anfitrión (solo si no está en tu red)", "", "Vacío: se busca en tu red")
	_ip.text_submitted.connect(func(_t: String) -> void: _entrar_con_codigo())
	_entrar_btn = TemaLobo.boton("Entrar", 46)
	_entrar_btn.pressed.connect(_entrar_con_codigo)
	izq.add_child(_entrar_btn)
	# derecha: las públicas de la red
	var der := VBoxContainer.new()
	der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	der.add_theme_constant_override(&"separation", 10)
	columnas.add_child(der)
	_titulo_lista = TemaLobo.texto("Partidas en tu red", 20, TemaLobo.ACENTO)
	der.add_child(_titulo_lista)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 200
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true            # con el mando, la lista sigue al foco
	der.add_child(scroll)
	_lista_lan = VBoxContainer.new()
	_lista_lan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista_lan.add_theme_constant_override(&"separation", 8)
	scroll.add_child(_lista_lan)

	_volver_btn = TemaLobo.boton("Volver", 46)
	_volver_btn.pressed.connect(Red.salir)
	_form.add_child(_volver_btn)


func _campo(caja: VBoxContainer, titulo: String, valor: String, pista: String) -> LineEdit:
	caja.add_child(TemaLobo.texto(titulo, 15, TemaLobo.APAGADO))
	var e := LineEdit.new()
	e.text = valor
	e.placeholder_text = pista
	e.custom_minimum_size.y = 40
	caja.add_child(e)
	return e


func _hueco(alto: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = alto
	return c


func _poner_internet(si: bool) -> void:
	_internet = si
	Red.pestana_internet = si
	_aviso.text = ""
	_ip_caja.visible = not si
	_titulo_lista.text = "Partidas en internet" if si else "Partidas en tu red"
	_pintar()
	_pintar_lan()


func _crear() -> void:
	_aviso.text = ""
	if _internet:
		if Red.crear_por_internet(_nick.text, not _privada.button_pressed):
			_conectando()
	else:
		Red.crear(_nick.text, not _privada.button_pressed)


func _entrar_con_codigo() -> void:
	var no := Red.unirse_por_internet(_codigo.text, _nick.text) if _internet \
		else Red.unirse_con_codigo(_codigo.text, _ip.text, _nick.text)
	if no != "":
		_al_fallar(no)
	else:
		_conectando()


func _entrar_en(s: Dictionary) -> void:
	if _internet:
		var no := Red.unirse_por_internet(s.codigo, _nick.text)
		if no != "":
			_al_fallar(no)
			return
	else:
		Red.unirse(s.ip, _nick.text, "", s.puerto)
	_conectando()


func _conectando() -> void:
	_aviso.text = "Conectando con el servidor de internet… Si estaba dormido, puede tardar hasta un minuto." \
		if _internet else "Conectando…"
	_aviso.add_theme_color_override(&"font_color", TemaLobo.APAGADO)


func _al_fallar(texto: String) -> void:
	_aviso.add_theme_color_override(&"font_color", TemaLobo.PELIGRO)
	_aviso.text = texto
	Sonidos.menu.error()
	_pintar()


func _pintar_lan() -> void:
	if _lista_lan == null:
		return
	# se rehace entera cada vez que cambia algo: el foco, si estaba en una sala, se queda en ella (y no se pierde)
	var foco := get_viewport().gui_get_focus_owner()
	var clave: String = foco.get_meta(&"sala", "") if foco and foco.has_meta(&"sala") else ""
	for n in _lista_lan.get_children():
		_lista_lan.remove_child(n)
		n.queue_free()
	_filas_lan.clear()
	var publicas := Red.internet.salas if _internet else Red.lan.publicas()
	if publicas.is_empty():
		var t := "Buscando partidas públicas en tu red…\nLas privadas no salen: entra con su código."
		if _internet:
			match Red.internet.estado:
				SalasInternet.Estado.DESPERTANDO:
					t = "Despertando el servidor de internet… La primera vez puede tardar hasta un minuto."
				SalasInternet.Estado.SIN_SERVIDOR:
					t = "No se puede hablar con el servidor de internet. Se vuelve a probar solo."
				SalasInternet.Estado.LISTO:
					t = "No hay partidas públicas por internet ahora mismo. ¡Crea una!\nLas privadas no salen: entra con su código."
				_:
					t = "Buscando partidas por internet…"
		var nada := TemaLobo.texto(t, 15, TemaLobo.APAGADO)
		nada.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lista_lan.add_child(nada)
	for s: Dictionary in publicas:
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override(&"separation", 10)
		var datos := VBoxContainer.new()
		datos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		datos.add_child(TemaLobo.texto(s.nombre, 18))
		var estado := "en partida" if s.en_partida else ("llena" if s.jugadores >= s.max else "esperando")
		datos.add_child(TemaLobo.texto("%d / %d jugadores · %s" % [s.jugadores, s.max, estado], 14, TemaLobo.APAGADO))
		fila.add_child(datos)
		var b := TemaLobo.boton("Entrar", 44)
		b.custom_minimum_size.x = 110
		b.disabled = s.en_partida or s.jugadores >= s.max
		b.set_meta(&"sala", str(s.get("codigo", "%s:%s" % [s.get("ip", ""), s.get("puerto", "")])))
		b.pressed.connect(_entrar_en.bind(s))
		fila.add_child(b)
		_lista_lan.add_child(fila)
		if not b.disabled:
			_filas_lan.append(b)
	_enlazar_foco_form()
	if clave != "":
		var a_dar: Control = _crear_btn if _filas_lan.is_empty() else _filas_lan[0]
		for b in _filas_lan:
			if b.get_meta(&"sala") == clave:
				a_dar = b
		a_dar.grab_focus()
	_asegurar_foco()


## El foco del formulario, cableado a mano (los rectángulos no llevan a la lista de la derecha, ni a los botones de al
## lado): arriba y abajo por la columna de la izquierda, y de ella, a la derecha, a las salas de la lista, que se recorren
## de arriba abajo. Se rehace cada vez que cambia la lista o la pestaña.
func _enlazar_foco_form() -> void:
	if _volver_btn == null or not is_inside_tree():
		return
	var izq: Array = [_privada, _crear_btn, _codigo]
	if _ip_caja.visible:
		izq.append(_ip)
	izq.append(_entrar_btn)
	TemaLobo.unir_vertical(_nick, _pestana_lan)
	TemaLobo.unir_vertical(_pestana_lan, _privada)
	for i in izq.size() - 1:
		TemaLobo.unir_vertical(izq[i], izq[i + 1])
	TemaLobo.unir_vertical(_entrar_btn, _volver_btn)
	TemaLobo.vecino(_pestana_lan, SIDE_RIGHT, _pestana_internet)
	TemaLobo.vecino(_pestana_internet, SIDE_LEFT, _pestana_lan)
	TemaLobo.vecino(_pestana_internet, SIDE_TOP, _nick)
	var primera: Button = _filas_lan[0] if not _filas_lan.is_empty() else null
	TemaLobo.vecino(_pestana_internet, SIDE_BOTTOM, primera if primera else _privada)
	for c: Control in izq:
		TemaLobo.vecino(c, SIDE_RIGHT, primera)
	for i in _filas_lan.size():
		var b := _filas_lan[i]
		TemaLobo.vecino(b, SIDE_TOP, _filas_lan[i - 1] if i > 0 else _pestana_internet)
		TemaLobo.vecino(b, SIDE_BOTTOM, _filas_lan[i + 1] if i < _filas_lan.size() - 1 else _volver_btn)
		TemaLobo.vecino(b, SIDE_LEFT, _crear_btn)
		TemaLobo.vecino(b, SIDE_RIGHT, null)


## Si el foco no está en nada que se vea (al abrir, o al pasar de fuera a dentro de una sala y al revés, que lo que lo
## tenía se esconde), lo pone donde toca. Si ya está en algo de la pantalla, lo deja.
func _asegurar_foco() -> void:
	var foco := get_viewport().gui_get_focus_owner()
	if foco != null and is_ancestor_of(foco) and foco.is_visible_in_tree():
		return
	var a: Control
	if _sala.visible:
		a = _empezar if _empezar.visible and not _empezar.disabled else _salir_btn
	else:
		a = _nick if _nick.text.strip_edges() == "" else _codigo
	if a and a.is_inside_tree() and a.is_visible_in_tree():
		a.grab_focus()


## B (o Esc): fuera de una sala vuelve al menú principal, y dentro sale de ella (lo mismo que sus botones).
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"menu_volver"):
		get_viewport().set_input_as_handled()
		Sonidos.menu.volver()
		Red.salir()


# --- dentro de una sala ---------------------------------------------------------------------------------------------

func _hacer_sala(caja: VBoxContainer) -> void:
	_sala = VBoxContainer.new()
	_sala.add_theme_constant_override(&"separation", 10)
	caja.add_child(_sala)
	var cabeza := HBoxContainer.new()
	_sala.add_child(cabeza)
	_titulo = TemaLobo.texto("", 22)
	_titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabeza.add_child(_titulo)
	_codigo_sala = TemaLobo.texto("", 22, TemaLobo.ACENTO)
	_codigo_sala.autowrap_mode = TextServer.AUTOWRAP_OFF
	cabeza.add_child(_codigo_sala)
	_direcciones = TemaLobo.texto("", 15, TemaLobo.APAGADO)
	_direcciones.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sala.add_child(_direcciones)
	_hacer_mapas()

	var columnas := HBoxContainer.new()
	columnas.add_theme_constant_override(&"separation", 28)
	_sala.add_child(columnas)
	var izq := VBoxContainer.new()
	izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	izq.add_theme_constant_override(&"separation", 6)
	columnas.add_child(izq)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 210)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	izq.add_child(scroll)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override(&"separation", 4)
	scroll.add_child(_lista)
	_bots = HBoxContainer.new()          # solo el anfitrión
	_bots.add_theme_constant_override(&"separation", 8)
	izq.add_child(_bots)
	var menos := TemaLobo.boton("−", 38)
	menos.custom_minimum_size.x = 48
	menos.pressed.connect(Red.quitar_bot)
	_bots.add_child(menos)
	_cuantos_bots = TemaLobo.texto("", 16)
	_cuantos_bots.autowrap_mode = TextServer.AUTOWRAP_OFF
	_bots.add_child(_cuantos_bots)
	var mas := TemaLobo.boton("+", 38)
	mas.custom_minimum_size.x = 48
	mas.pressed.connect(Red.poner_bot)
	_bots.add_child(mas)
	_roles = VBoxContainer.new()
	_roles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roles.add_theme_constant_override(&"separation", 2)
	columnas.add_child(_roles)
	_roles.add_child(TemaLobo.texto("Roles especiales", 18))
	var rejilla := GridContainer.new()   # en dos columnas: con el mapa encima, en una no caben a 720
	rejilla.columns = 2
	rejilla.add_theme_constant_override(&"h_separation", 12)
	rejilla.add_theme_constant_override(&"v_separation", 2)
	_roles.add_child(rejilla)
	for rol in Red.ESPECIALES:
		var f := Red.ficha(rol)
		var nombre := (f.nombre if f else rol) + ("  (del pueblo)" if rol == "lobo_albino" else "")
		if Red.soy_servidor():
			var c := CheckBox.new()
			c.text = nombre
			c.toggled.connect(func(si: bool) -> void: Red.poner_rol(rol, si))
			rejilla.add_child(c)
			_casillas[rol] = c
		else:
			var l := TemaLobo.texto(nombre, 17)
			l.custom_minimum_size.x = 180
			rejilla.add_child(l)
			_casillas[rol] = l
	_reparto = TemaLobo.texto("", 15, TemaLobo.APAGADO)
	_reparto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reparto.custom_minimum_size.x = 380
	_roles.add_child(_reparto)

	_espera = TemaLobo.texto("", 16, TemaLobo.APAGADO)
	_sala.add_child(_espera)
	var botones := HBoxContainer.new()
	botones.add_theme_constant_override(&"separation", 12)
	_sala.add_child(botones)
	_salir_btn = TemaLobo.boton("Salir de la sala", 48)
	_salir_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_salir_btn.pressed.connect(Red.salir)
	botones.add_child(_salir_btn)
	_empezar = TemaLobo.boton("Empezar partida", 48)
	_empezar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_empezar.pressed.connect(Red.empezar)
	botones.add_child(_empezar)


# en qué mapa se juega: el anfitrión, un botón por cada uno; los demás leen cuál es
func _hacer_mapas() -> void:
	_mapas.clear()
	_mapa = null
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override(&"separation", 10)
	_sala.add_child(fila)
	var titulo := TemaLobo.texto("Mapa", 18)
	titulo.autowrap_mode = TextServer.AUTOWRAP_OFF
	fila.add_child(titulo)
	if Red.soy_servidor():
		var grupo := ButtonGroup.new()
		for m in Mapas.LISTA:
			var b := TemaLobo.boton(m.nombre, 40)
			b.toggle_mode = true
			b.button_group = grupo
			b.custom_minimum_size.x = 150
			b.pressed.connect(Red.poner_mapa.bind(m.id))
			fila.add_child(b)
			_mapas[m.id] = b
	else:
		_mapa = TemaLobo.texto("", 18, TemaLobo.ACENTO)
		_mapa.autowrap_mode = TextServer.AUTOWRAP_OFF
		fila.add_child(_mapa)
	_que_mapa = TemaLobo.texto("", 15, TemaLobo.APAGADO)
	_que_mapa.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_que_mapa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_que_mapa.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(_que_mapa)


func _pintar() -> void:
	var dentro := Red.activa() and not Red.jugadores.is_empty()
	_form.visible = not dentro
	_sala.visible = dentro
	Red.lan.escuchar(not dentro and not _internet)
	Red.internet.buscar(not dentro and _internet)
	if not dentro:
		_estaban = []
		_asegurar_foco()
		return
	Sonidos.menu.sala(_estaban, Red.jugadores.keys())
	_estaban = Red.jugadores.keys()
	if _aviso.text.begins_with("Conectando"):
		_aviso.text = ""
	# los roles se hicieron al cargar la escena: si ahora soy otro (anfitrión o no), se rehacen
	var es_casilla: bool = not _casillas.is_empty() and _casillas.values()[0] is CheckBox
	if es_casilla != Red.soy_servidor():
		var caja := _sala.get_parent() as VBoxContainer
		caja.remove_child(_sala)             # fuera ya, no en el cuadro que viene: si no, se lleva el foco al irse
		_sala.queue_free()
		_casillas.clear()
		_hacer_sala(caja)
	var anfitrion := Red.soy_servidor()
	var publica: bool = Red.sala.get("publica", true)
	var de: String = Red.jugadores.get(1, {}).get("nick", "?")
	_titulo.text = "Sala de %s · %s" % [de, "pública" if publica else "privada"]
	_codigo_sala.text = "Código: %s" % Red.sala.get("codigo", "")
	if Red.por_internet:
		_direcciones.text = "Por internet: se entra con el código desde cualquier sitio" \
			+ (" (y sale en la lista)." if publica else ".")
	elif anfitrion:
		_direcciones.text = ("En tu red te ven en la lista. " if publica else "En tu red entran con el código. ") \
			+ "Desde fuera: IP %s, puerto %d, y el código." % [", ".join(_ips()), Red.puerto_abierto]
	else:
		_direcciones.text = "Pasa el código a quien quieras que entre."

	for n in _lista.get_children():
		n.queue_free()
	var ids := Red.ordenados(Red.jugadores.keys())
	_lista.add_child(TemaLobo.texto("Jugadores (%d / %d)" % [ids.size(), Red.MAX_JUGADORES], 18))
	for i in ids.size():
		var id: int = ids[i]
		var j: Dictionary = Red.jugadores[id]
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override(&"separation", 10)
		var punto := ColorRect.new()
		punto.custom_minimum_size = Vector2(12, 12)
		punto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		punto.color = Red.COLORES[i % Red.COLORES.size()]
		fila.add_child(punto)
		var linea: String = j.nick
		if id == Red.mi_id():
			linea += "  (tú)"
		if id == 1:
			linea += "  · anfitrión"
		var nombre := TemaLobo.texto(linea, 18, TemaLobo.ACENTO if id == Red.mi_id() else TemaLobo.TEXTO)
		nombre.autowrap_mode = TextServer.AUTOWRAP_OFF
		fila.add_child(nombre)
		_lista.add_child(fila)

	var mapa := Mapas.de(Red.sala.get("mapa", ""))
	_que_mapa.text = mapa.descripcion
	if _mapa:
		_mapa.text = mapa.nombre
	for m: String in _mapas:
		(_mapas[m] as Button).set_pressed_no_signal(m == mapa.id)

	var roles: Array = Red.sala.get("roles", [])
	for rol: String in _casillas:
		var c: Control = _casillas[rol]
		if c is CheckBox:
			c.set_pressed_no_signal(rol in roles)
		else:
			var l := c as Label
			l.text = ("✓  " if rol in roles else "✗  ") + l.text.trim_prefix("✓  ").trim_prefix("✗  ")
			l.add_theme_color_override(&"font_color", TemaLobo.TEXTO if rol in roles else TemaLobo.APAGADO)
	_reparto.text = _texto_reparto(maxi(ids.size(), Red.MIN_JUGADORES), roles)

	var no := Red.por_que_no_empezar()
	_empezar.visible = anfitrion
	_bots.visible = anfitrion
	var n := Red.cuantos_bots()
	_cuantos_bots.text = "Sin bots" if n == 0 else ("1 bot" if n == 1 else "%d bots" % n)
	_empezar.disabled = no != ""
	_espera.text = no if anfitrion else "Esperando a que el anfitrión empiece la partida…"
	_espera.visible = _espera.text != ""
	_asegurar_foco()


## "Con 5 jugadores: 1 lobo y 4 del pueblo (vidente, ...)."
func _texto_reparto(n: int, roles: Array) -> String:
	var lobos := Red.lobos_para(n)
	var pueblo := n - lobos
	var t := "Con %d jugadores: %d %s y %d del pueblo" % [n, lobos, "lobo" if lobos == 1 else "lobos", pueblo]
	if roles.size() > pueblo:
		t += ": %d de los %d roles especiales, al azar." % [pueblo, roles.size()]
	elif roles.size() == pueblo:
		t += ", todos con rol especial."
	else:
		var elfos := pueblo - roles.size()
		t += " (%d %s)." % [elfos, "elfo" if elfos == 1 else "elfos"]
	return t + " Nadie sabe lo que es cada uno."


func _ips() -> Array:
	var r := []
	for ip in IP.get_local_addresses():
		if ip.count(".") == 3 and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			r.append(ip)
	return r if not r.is_empty() else ["127.0.0.1"]
