# Prueba del modo clásico contra un servidor de verdad (el Backend arrancado en local): el cliente de Godot crea una
# sala pública y otro cliente (socket.io-client, como la web) la encuentra en la lista y entra. Al final Godot sale y
# vuelve a entrar desde la pantalla «Buscar partidas», con el mando. Ver `pruebas/automaticas/prueba_clasico.sh`.
#   godot --headless --path . res://pruebas/automaticas/prueba_clasico.tscn -- --servidor=http://localhost:3123 \
#     --perfil=prueba <fichero donde escribir el código de la sala>
extends Node

var fallos := 0
var fichero_codigo := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--"):
			fichero_codigo = arg
	ServidorLobo.sesion = {}
	ServidorLobo.conectar()
	await esperar(func() -> bool: return ServidorLobo.conectado(), 10.0)
	comprobar("conecta con el servidor", ServidorLobo.conectado(), ServidorLobo.cliente.motivo)

	var mal := await ServidorLobo.unirse("ZZZZZ", "Godot")
	comprobar("un código que no existe da error del servidor", not mal.ok and mal.code != "sin_conexion", mal)
	mal = await ServidorLobo.crear_sala("")
	comprobar("valida el nombre (zod)", not mal.ok and mal.code == "invalid_payload", mal)

	var res := await ServidorLobo.crear_sala("Godot", true)
	comprobar("crea la sala", res.ok and str(res.data.code).length() == 5, res)
	await esperar(func() -> bool: return ServidorLobo.en_sala(), 3.0)
	comprobar("recibe room:state", ServidorLobo.en_sala() and ServidorLobo.soy_anfitrion(), ServidorLobo.sala.keys())
	var codigo: String = ServidorLobo.sesion.get("code", "")
	comprobar("la sala es pública", ServidorLobo.sala.get("isPublic") == true)
	res = await ServidorLobo.listar_salas()
	comprobar("sale en la lista de partidas", res.ok and res.data.any(func(s): return s.code == codigo and s.hostName == "Godot"), res)
	res = await ServidorLobo.cambiar_visibilidad(false)
	await esperar(func() -> bool: return ServidorLobo.sala.get("isPublic") == false, 3.0)
	res = await ServidorLobo.listar_salas()
	comprobar("privada: ya no sale", ServidorLobo.sala.get("isPublic") == false and res.ok and res.data.is_empty(), res)
	res = await ServidorLobo.cambiar_visibilidad(true)
	await esperar(func() -> bool: return ServidorLobo.sala.get("isPublic") == true, 3.0)
	if fichero_codigo:
		FileAccess.open(fichero_codigo, FileAccess.WRITE).store_string(codigo)

	await esperar(func() -> bool: return ServidorLobo.sala.get("players", []).size() == 2, 20.0)
	comprobar("ve entrar al jugador de la web", ServidorLobo.sala.get("players", []).size() == 2,
		ServidorLobo.sala.get("players", []).map(func(p): return p.name))
	await esperar(func() -> bool: return _hay_mensaje("hola desde la web"), 5.0)
	comprobar("recibe su mensaje de chat", _hay_mensaje("hola desde la web"))
	res = await ServidorLobo.enviar_chat("general", "hola desde godot")
	comprobar("manda un mensaje de chat", res.ok, res)
	res = await ServidorLobo.cambiar_ajustes({"revealRoleOnDeath": false})
	comprobar("cambia ajustes como anfitrión", res.ok and true, res)
	await esperar(func() -> bool: return ServidorLobo.sala.settings.revealRoleOnDeath == false, 3.0)
	comprobar("los ajustes llegan en room:state", ServidorLobo.sala.settings.revealRoleOnDeath == false)

	# Se corta la conexión: vuelve sola y recupera la sala con room:rejoin.
	ServidorLobo.cliente._cerrar("corte de prueba")
	await esperar(func() -> bool: return not ServidorLobo.conectado(), 2.0)
	await esperar(func() -> bool: return ServidorLobo.conectado(), 10.0)
	await get_tree().create_timer(1.0).timeout
	comprobar("reconecta y sigue en la sala", ServidorLobo.conectado() and ServidorLobo.sesion.get("code") == codigo
		and ServidorLobo.en_sala(), ServidorLobo.sesion)
	res = await ServidorLobo.enviar_chat("general", "he vuelto")
	comprobar("tras reconectar se puede escribir", res.ok, res)

	await get_tree().create_timer(1.0).timeout
	await ServidorLobo.salir_de_sala()
	comprobar("sale de la sala", not ServidorLobo.en_sala() and ServidorLobo.sesion.is_empty())

	# La sala sigue (ahora la lleva el de la web) y sigue siendo pública: se vuelve a entrar desde «Buscar partidas».
	ServidorLobo.nombre = "Godot"
	var buscar: Control = (load("res://clasico/buscar/buscar_partidas.tscn") as PackedScene).instantiate()
	add_child(buscar)
	ServidorLobo.sala_cambiada.disconnect(buscar._al_cambiar_sala)   # que no cambie de escena: se queda la prueba
	await esperar(func() -> bool: return buscar._lista.get_child_count() > 0, 8.0)
	var foco := get_viewport().gui_get_focus_owner()
	comprobar("Buscar partidas: sale la sala de la web, con el foco en ella", buscar._lista.get_child_count() == 1
		and foco == buscar._lista.get_child(0) and (foco as Button).text.begins_with("Sala de Web"),
		[buscar._lista.get_child_count(), foco, (foco as Button).text if foco is Button else ""])
	await boton(JOY_BUTTON_A)
	await esperar(func() -> bool: return ServidorLobo.en_sala(), 5.0)
	comprobar("con A entra en ella", ServidorLobo.en_sala() and ServidorLobo.sesion.get("code") == codigo
		and ServidorLobo.sala.players.size() == 2, ServidorLobo.sesion)
	buscar.queue_free()
	await get_tree().create_timer(1.0).timeout
	await ServidorLobo.salir_de_sala()
	ServidorLobo.desconectar()
	print("FALLOS: %d" % fallos)
	get_tree().quit(1 if fallos else 0)


func boton(i: int) -> void:
	for si in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = i
		e.pressed = si
		Input.parse_input_event(e)
		for f in 6:
			await get_tree().process_frame


func _hay_mensaje(texto: String) -> bool:
	return ServidorLobo.mensajes.any(func(m): return m.text == texto)


func esperar(condicion: Callable, segundos: float) -> void:
	var hasta := Time.get_ticks_msec() + segundos * 1000.0
	while not condicion.call() and Time.get_ticks_msec() < hasta:
		await get_tree().process_frame


func comprobar(que: String, ok: bool, detalle: Variant = "") -> void:
	if ok:
		print("OK   ", que)
	else:
		fallos += 1
		print("MAL  ", que, "  ", detalle)
