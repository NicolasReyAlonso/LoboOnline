# Prueba de los menús con mando: que desde donde cae el foco al abrir cada pantalla se llega con la cruceta (arriba, abajo,
# izquierda, derecha: lo que haría Godot con ui_*) a todo lo que se puede usar, que el foco no se pierde al redibujarse la
# pantalla ni al pasar de un estado a otro (fuera / dentro de una sala), y que B vuelve atrás. Siempre sin ventana.
#   godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_foco.tscn
extends Node

var fallos := 0
var puerto := 20000 + OS.get_process_id() % 10000


func _ready() -> void:
	Red.opciones["wp-crear"] = ""                  # así no guarda el nombre ni los roles
	Sonidos.fichero = "user://prueba_foco_sonido.cfg"
	var arbol := get_tree()                        # al salir de la sala, Red cambia de escena y esta deja el árbol
	await _menu_principal()
	await _clasico()
	await _opciones()
	await _selector()
	await _sala_red_fuera()
	await _sala_red_dentro()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Sonidos.fichero))
	print("FALLOS ", fallos)
	arbol.quit()


func _menu_principal() -> void:
	var menu := (load("res://menu/menu_principal.tscn") as PackedScene).instantiate()
	add_child(menu)
	await frames(10)
	todo_alcanzable("menú principal", menu)
	menu._elegir_mapa(true)
	await frames(3)
	todo_alcanzable("elegir mapa", menu)
	menu._elegir_mapa(false)
	await frames(3)
	todo_alcanzable("y de vuelta en el menú principal", menu)
	menu.free()


func _clasico() -> void:
	var inicio := (load("res://clasico/inicio/inicio_clasico.tscn") as PackedScene).instantiate()
	add_child(inicio)
	await frames(10)
	todo_alcanzable("clásico: inicio", inicio)
	inicio.free()
	ServidorLobo.desconectar()


func _opciones() -> void:
	var a := Opciones.abrir(self)
	await frames(10)
	todo_alcanzable("opciones: sonido", a)
	a.poner_pestana(&"graficos")
	await frames(3)
	todo_alcanzable("opciones: gráficos", a)
	a.free()


func _selector() -> void:
	var fichas := FichaPersonaje.todas()
	var s := SelectorPersonaje.new()
	add_child(s)
	s.preparar(fichas)
	s.preparar_mapas(Mapas.LISTA[0].escena)
	s.abrir(fichas[0], true)
	await frames(10)
	todo_alcanzable("elegir personaje", s)
	s.free()


# la pantalla de crear o entrar: con una sala en la lista de la red
func _sala_red_fuera() -> void:
	Red.nick = "Ana"
	Red.ultimo_fallo = ""
	Red.pestana_internet = false
	var sala := (load("res://red/sala_red.tscn") as PackedScene).instantiate()
	add_child(sala)
	await frames(10)
	todo_alcanzable("sala en red: crear o entrar", sala)
	_poner_sala_lan("1.2.3.4", "Sala de Bea")
	_poner_sala_lan("1.2.3.5", "Sala de Cai")
	sala._pintar_lan()
	await frames(5)
	var entrar := _botones(sala, "Entrar").filter(func(b: Button) -> bool: return b.get_parent() is HBoxContainer and b.size.x == 110.0)
	comprobar("salen las dos salas de la red", entrar.size() == 2, entrar.size())
	todo_alcanzable("sala en red: con salas en la lista", sala)
	if entrar.size() == 2:
		(entrar[1] as Button).grab_focus()
		await frames(3)
		_poner_sala_lan("1.2.3.4", "Sala de Bea con otro")          # la lista cambia: se redibuja
		sala._pintar_lan()
		await frames(3)
		var foco := sala.get_viewport().gui_get_focus_owner()
		comprobar("al redibujarse la lista, el foco se queda en la misma sala", foco is Button and foco.is_visible_in_tree()
			and foco.get_parent().get_child(0).get_child(0).text == "Sala de Cai", foco)
		var barra := _barra_de(foco)
		comprobar("y la lista se desplaza con el foco (follow_focus)", barra != null and barra.follow_focus, barra)
	Red.lan.salas.clear()
	sala.free()


# dentro de una sala (la crea esta prueba): el foco pasa solo y B la deja
func _sala_red_dentro() -> void:
	Red.nick = "Ana"
	var sala := (load("res://red/sala_red.tscn") as PackedScene).instantiate()
	add_child(sala)
	await frames(10)
	var antes := sala.get_viewport().gui_get_focus_owner()
	comprobar("fuera de la sala el foco está en un campo o botón de la pantalla", antes != null and antes.is_visible_in_tree(), antes)
	comprobar("se abre la partida", Red.crear("Ana", false, puerto))
	await frames(10)
	var foco := sala.get_viewport().gui_get_focus_owner()
	comprobar("al entrar en la sala el foco pasa a un botón de dentro", foco is Button and foco.is_visible_in_tree()
		and sala._sala.is_ancestor_of(foco), foco)
	todo_alcanzable("sala en red: dentro (anfitrión)", sala)
	# B: sale de la sala (Red.salir cierra la partida en el acto y cambia de escena al acabar el cuadro)
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_B
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	comprobar("B: sale de la sala", not Red.activa() and Red.jugadores.is_empty(), [Red.activa(), Red.jugadores])


func _poner_sala_lan(ip: String, nombre: String) -> void:
	Red.lan.salas["%s:7777" % ip] = {"ip": ip, "puerto": 7777, "nombre": nombre, "jugadores": 2, "max": 12, "publica": true,
		"huella": ip, "en_partida": false, "visto": Time.get_ticks_msec() / 1000.0 + 600.0}


func _barra_de(c: Node) -> ScrollContainer:
	while c != null and not c is ScrollContainer:
		c = c.get_parent()
	return c as ScrollContainer


func _botones(en: Node, texto: String) -> Array:
	return en.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and b.text == texto)


# --- el recorrido con la cruceta -------------------------------------------------------------------------------------

## ¿Se puede coger el foco en "c"? (visible, que lo admita y que no esté desactivado ni sea de solo leer)
func con_foco(c: Node) -> bool:
	if not c is Control:
		return false
	var k := c as Control
	if k.focus_mode == Control.FOCUS_NONE or not k.is_visible_in_tree():
		return false
	if k is BaseButton and (k as BaseButton).disabled:
		return false
	if k is LineEdit and not (k as LineEdit).editable:
		return false
	return true


## Todo lo que se alcanza desde "inicio" yendo arriba / abajo / izquierda / derecha. Una barra no deja la fila con
## izquierda / derecha (cambia el valor), y un campo de texto sí con el mando.
func alcanzables(inicio: Control) -> Array:
	var vistos: Array = [inicio]
	var cola: Array = [inicio]
	while not cola.is_empty():
		var c: Control = cola.pop_front()
		for lado: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			if c is Range and (lado == SIDE_LEFT or lado == SIDE_RIGHT):
				continue
			var otro := c.find_valid_focus_neighbor(lado) as Control
			if otro and not vistos.has(otro):
				vistos.append(otro)
				cola.append(otro)
	return vistos


func todo_alcanzable(que: String, raiz: Node) -> void:
	var foco := raiz.get_viewport().gui_get_focus_owner()
	if foco == null or not raiz.is_ancestor_of(foco):
		comprobar("%s: se abre con el foco puesto" % que, false, foco)
		return
	var llegan := alcanzables(foco)
	var faltan: Array = []
	for c in raiz.find_children("*", "Control", true, false):
		if con_foco(c) and not llegan.has(c):
			faltan.append(_nombre(c))
	comprobar("%s: con la cruceta se llega a todo (%d)" % [que, llegan.size()], faltan.is_empty(),
		{"faltan": faltan, "llegan": llegan.map(_nombre), "desde": _nombre(foco)})


## Para depurar: dónde está cada cosa y a dónde lleva cada dirección.
func volcar(raiz: Node) -> void:
	for c in raiz.find_children("*", "Control", true, false):
		if con_foco(c):
			var k := c as Control
			var v := []
			for lado: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				var o := k.find_valid_focus_neighbor(lado) as Control
				v.append(_nombre(o) if o else "-")
			print("VUELCO %s  %s  <%s ^%s >%s v%s" % [_nombre(k), k.get_global_rect(), v[0], v[1], v[2], v[3]])


func _nombre(c: Control) -> String:
	if c is Button:
		return "«%s»" % (c as Button).text
	if c is LineEdit:
		return "campo «%s»" % (c as LineEdit).placeholder_text
	return "%s (%s)" % [c.name, c.get_class()]


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func comprobar(que: String, bien: bool, dato: Variant = null) -> void:
	if not bien:
		fallos += 1
	print("PRUEBA %s %s  %s" % ["ok   " if bien else "FALLA", que, dato if dato != null and not bien else ""])
