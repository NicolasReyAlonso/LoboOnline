extends Node3D
## Entorno de pruebas: suelo de cuadros de 1 m (para ver si los pies patinan), plataformas de 0,6 / 1 / 2 m (la de 2 m
## con rampa, para caer desde alto), cajas que empujar, tres dianas a las que pegar (a la derecha del inicio, una lejos
## para el rifle) y otra que pega (Sparring), un HUD con el estado del personaje y el selector de personaje.
## Esc / Start: elegir personaje · T: cámara lenta (x0,25) · Retroceso / Back: volver al inicio · F1: ocultar / mostrar el HUD
##
## En una partida en red (Red.en_partida) no hay selector: los personajes los pone PartidaRed, se juega con el que toca
## (jugar_en_red) y Esc / Start abre un menú para salir de la partida.

const CONTROLES := "WASD / stick izq.: moverse (stick a medias: andar) · Ctrl: andar · Shift / pulsar stick: correr · Espacio / A: saltar\nRatón / stick der.: cámara · Rueda / cruceta arriba-abajo: zoom · Esc / Start: personaje · T: cámara lenta · Retroceso / Back: reiniciar · F1: HUD"
const CONTROLES_RED := "WASD / stick izq.: moverse (stick a medias: andar) · Ctrl: andar · Shift / pulsar stick: correr · Espacio / A: saltar\nRatón / stick der.: cámara · Rueda / cruceta arriba-abajo: zoom · Intro / Select: chat · Esc / Start: menú"

@onready var camara: CamaraTerceraPersona = $Camara
@onready var hud: CanvasLayer = $HUD
@onready var info: Label = $HUD/Info
@onready var ayuda: Label = $HUD/Controles
@onready var selector: SelectorPersonaje = $Selector
@onready var inicio: Marker3D = $Inicio

var fichas: Array[FichaPersonaje]
var personaje: Personaje
var jugando: FichaPersonaje              ## null hasta que se elige el primero
var marcador := Marcador.new()
var en_menu := false
var _sitio: Transform3D                  # dónde aparece el que se enseñe en el menú
var _giro := 0.0                         # y hacia dónde mira
var _hud_visible := true
var _aparcado: Personaje                 # el que se estaba jugando, mientras en el menú se enseña otro
var partida_red: PartidaRed              ## en una partida en red
var _menu_red: CanvasLayer


func _ready() -> void:
	_sitio = inicio.global_transform
	add_child(marcador)
	if get_node(^"/root/Tactil").hay_tactil():   # con los dedos: ni las teclas ni el estado de depuración
		ayuda.visible = false
		info.visible = false
	# la ayuda parte las líneas al ancho de la ventana, y el estado va siempre justo debajo
	ayuda.set_anchors_preset(Control.PRESET_TOP_WIDE)
	ayuda.offset_left = 14.0
	ayuda.offset_right = -14.0
	ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ayuda.resized.connect(_colocar_info)
	if Red.en_partida:
		_empezar_en_red()
		return
	fichas = FichaPersonaje.todas()
	selector.preparar(fichas)
	selector.preparar_mapas(scene_file_path)
	selector.resaltado.connect(_mostrar)
	selector.elegido.connect(jugar)
	selector.salir.connect(_al_menu_principal)
	selector.skin_cambiada.connect(_al_cambiar_skin)
	selector.mapa_elegido.connect(func(escena: String) -> void: Mapas.ir_a(get_tree(), escena))
	abrir_menu()


func _colocar_info() -> void:
	info.position.y = ayuda.position.y + ayuda.get_combined_minimum_size().y + 10.0


func abrir_menu() -> void:
	if en_menu:
		return
	en_menu = true
	if personaje:
		personaje.salir_de_la_cama()
		_sitio = personaje.global_transform
		var rayo := PhysicsRayQueryParameters3D.create(_sitio.origin + Vector3.UP * 0.3, _sitio.origin + Vector3.DOWN * 100.0,
			1, [personaje.get_rid()])
		var suelo := get_world_3d().direct_space_state.intersect_ray(rayo)
		if not suelo.is_empty():
			_sitio.origin.y = suelo.position.y   # volando, los demás se enseñan en el suelo
		_giro = personaje.modelo.rotation.y
		personaje.controlable = false
		selector.poner_skin(personaje.ficha, personaje.skin)   # por si se ha cambiado jugando
	camara.bloqueada = true
	hud.visible = false
	selector.abrir(jugando if jugando else fichas[0], jugando != null)


func jugar(ficha: FichaPersonaje) -> void:
	_mostrar(ficha)
	if _aparcado and _aparcado != personaje:
		remove_child(_aparcado)          # se ha elegido a otro: el anterior se va (y suelta lo que llevara)
		_aparcado.queue_free()
	_aparcado = null
	jugando = ficha
	en_menu = false
	selector.cerrar()
	hud.visible = _hud_visible
	ayuda.text = CONTROLES + "\n" + ficha.controles
	_colocar_info.call_deferred()
	camara.bloqueada = false
	camara.detras(personaje.modelo.rotation.y)
	camara.alejar(1.3 if personaje.vehiculo_restante() >= 0.0 else 0.0)
	personaje.controlable = true
	Input.action_release(&"descender")       # la B que cierra el menú no baja la escoba


## Pone en la escena el personaje de esa ficha, en el sitio del anterior.
func _mostrar(ficha: FichaPersonaje) -> void:
	if personaje == null or personaje.ficha != ficha:
		if personaje:
			if jugando and personaje.ficha == jugando and _aparcado == null:
				_aparcar(personaje, true)   # tal cual está (puede ir volando), por si no se cambia
			else:
				remove_child(personaje)
				personaje.queue_free()
		if _aparcado and _aparcado.ficha == ficha:
			personaje = _aparcado
			_aparcado = null
			_aparcar(personaje, false)
		else:
			personaje = ficha.escena.instantiate() as Personaje
			personaje.ficha = ficha
			personaje.camara = camara
			personaje.controlable = false
			personaje.skin = selector.skin_de(ficha)
			personaje.transform = _sitio
			add_child(personaje)
			personaje.modelo.rotation.y = _giro
			personaje.reset_physics_interpolation()
			personaje.sacudida.connect(camara.sacudir)
		camara.seguir(personaje, ficha.camara_altura, ficha.camara_distancia)
	if personaje.skin != selector.skin_de(ficha):
		personaje.skin = selector.skin_de(ficha)
	if en_menu:
		camara.de_frente(personaje.modelo.rotation.y)


func _al_cambiar_skin(ficha: FichaPersonaje, skin: StringName) -> void:
	if personaje and personaje.ficha == ficha:
		personaje.skin = skin


func _aparcar(quien: Personaje, si: bool) -> void:
	if si:
		_aparcado = quien
	quien.visible = not si
	quien.process_mode = Node.PROCESS_MODE_DISABLED if si else Node.PROCESS_MODE_INHERIT


func _unhandled_input(event: InputEvent) -> void:
	if partida_red:
		_entrada_en_red(event)
		return
	if event.is_action_pressed(&"menu"):
		if not en_menu:
			Sonidos.menu.abrir()
			abrir_menu()
		elif jugando:
			Sonidos.menu.volver()
			jugar(jugando)
	elif en_menu:
		if jugando and (event.is_action_pressed(&"menu_volver") or event.is_action_pressed(&"ui_cancel")):
			Sonidos.menu.volver()
			jugar(jugando)
	elif event.is_action_pressed(&"camara_lenta"):
		Engine.time_scale = 0.25 if is_equal_approx(Engine.time_scale, 1.0) else 1.0
	elif event.is_action_pressed(&"reiniciar"):
		_reiniciar()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		_hud_visible = not _hud_visible
		hud.visible = _hud_visible


func _process(_delta: float) -> void:
	if personaje and (not is_instance_valid(personaje) or not personaje.is_inside_tree()):
		personaje = null              # en red, al cerrarse la partida se va antes que la escena
	if personaje and personaje.global_position.y < -20.0:
		_reiniciar()
	marcador.mostrar(null if en_menu else personaje)
	if hud.visible and personaje:
		info.text = personaje.info() + ("\nCÁMARA LENTA x0,25" if Engine.time_scale < 1.0 else "")


func _al_menu_principal() -> void:
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://menu/menu_principal.tscn")


func _reiniciar() -> void:
	if partida_red:                      # en red solo se vuelve uno mismo al inicio (si se ha caído del mapa)
		personaje.global_transform = inicio.global_transform
		personaje.velocity = Vector3.ZERO
		personaje.reset_physics_interpolation()
		return
	personaje.recolocar(inicio.global_transform)
	get_tree().call_group(&"escobas", &"devolver")
	get_tree().call_group(&"azadas", &"devolver")


# --- en red ------------------------------------------------------------------------------------------------------

func _empezar_en_red() -> void:
	selector.visible = false
	hud.visible = false
	camara.bloqueada = true
	var dianas := get_node_or_null(^"Dianas")
	if dianas:                           # son de practicar: en la partida no están (fuera ya, que no las cuente nadie)
		remove_child(dianas)
		dianas.queue_free()
	partida_red = PartidaRed.new()
	partida_red.entorno = self
	add_child(partida_red)


## PartidaRed: ya está aquí el personaje de este jugador.
func jugar_en_red(p: Personaje) -> void:
	personaje = p
	jugando = p.ficha
	p.camara = camara
	p.sacudida.connect(camara.sacudir)
	camara.seguir(p, p.ficha.camara_altura, p.ficha.camara_distancia)
	camara.bloqueada = false
	camara.detras(p.modelo.rotation.y)
	p.controlable = true
	hud.visible = false                  # en partida, sin estadísticas ni ayuda de depuración (solo en el mapa de pruebas)
	ayuda.text = CONTROLES_RED + "\n" + p.ficha.controles


func _entrada_en_red(event: InputEvent) -> void:
	if event.is_action_pressed(&"menu") or (_menu_red and (event.is_action_pressed(&"menu_volver") or event.is_action_pressed(&"ui_cancel"))):
		if _menu_red:
			Sonidos.menu.volver()
		else:
			Sonidos.menu.abrir()
		_abrir_menu_red(_menu_red == null)


# el menú de la partida en red: seguir, las opciones o salir (la partida no se para)
func _abrir_menu_red(si: bool) -> void:
	if personaje:
		personaje.controlable = not si
	camara.bloqueada = si or personaje == null
	if not si:
		_menu_red.queue_free()
		_menu_red = null
		return
	_menu_red = CanvasLayer.new()
	_menu_red.layer = 3
	add_child(_menu_red)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.theme = TemaLobo.tema()
	_menu_red.add_child(centro)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 360
	panel.add_theme_stylebox_override(&"panel", ReglasPartida.fondo_panel())
	centro.add_child(panel)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override(&"separation", 12)
	panel.add_child(caja)
	caja.add_child(TemaLobo.texto("Partida en red", 26, TemaLobo.ACENTO))
	var seguir := TemaLobo.boton("Seguir jugando")
	seguir.pressed.connect(_abrir_menu_red.bind(false))
	caja.add_child(seguir)
	var opciones := TemaLobo.boton("Opciones")
	opciones.pressed.connect(func() -> void: Opciones.abrir(_menu_red))
	caja.add_child(opciones)
	var fuera := TemaLobo.boton("Salir de la partida")
	fuera.pressed.connect(Red.salir)
	caja.add_child(fuera)
	seguir.grab_focus.call_deferred()
