class_name SonidosMenu
extends Node
## Los sonidos de los menús (los lleva Sonidos: Sonidos.menu). Se engancha solo a cada botón, casilla, campo y barra que
## entra en el árbol (como Graficos), así que un menú nuevo suena sin hacer nada. Suena lo que hace el jugador: si es el
## juego quien mueve el foco o marca una casilla (al abrir un menú, al repintar una lista), no.
##   - moverse con las teclas, el mando o el ratón, y mover una barra: menu_mover
##   - pulsar (o Intro en un campo): menu_aceptar, o menu_volver si el botón es de irse (VUELVEN); una casilla, menu_marcar / menu_desmarcar
## Un botón con el meta "son" suena a eso ("" = nada). Lo que no es pulsar un botón (salir con Esc, un error, alguien que
## entra en la sala) lo pide cada menú: Sonidos.menu.volver(), error(), sala(antes, ahora). De lo que se pide en el mismo
## fotograma suena uno, el que más importa (ORDEN): al pulsar «Entrar» sin código, el error y no los dos.

const VUELVEN: Array[String] = ["Volver", "Salir", "Salir de la sala", "Salir de la partida", "Menú principal", "Seguir jugando", "✕"]
const MUEVEN: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev"]
## De menos a más importante.
const ORDEN: Array[StringName] = [&"menu_mover", &"menu_aceptar", &"menu_marcar", &"menu_desmarcar", &"menu_volver", &"menu_sale",
	&"menu_entra", &"menu_error"]
const REPITE_S := 0.04              ## s entre dos iguales (al arrastrar una barra)

var _pedido := &""                  # el que va a sonar al acabar el fotograma
var _movido := -1                   # el fotograma en que el jugador ha movido algo (teclas, mando o ratón)
var _clic := -1                     # y en el que ha pulsado el ratón


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_nodo)


func volver() -> void:
	tocar(&"menu_volver")
func abrir() -> void:
	tocar(&"menu_aceptar")
func error() -> void:
	tocar(&"menu_error")


## Los que estaban en una sala y los que están ahora (sus ids): suena si ha entrado o se ha ido alguien.
func sala(antes: Array, ahora: Array) -> void:
	if ahora.any(func(id: Variant) -> bool: return not id in antes):
		tocar(&"menu_entra")
	elif antes.any(func(id: Variant) -> bool: return not id in ahora):
		tocar(&"menu_sale")


func tocar(nombre: StringName) -> void:
	if _pedido == &"":
		_sonar.call_deferred()
	if ORDEN.find(nombre) > ORDEN.find(_pedido):
		_pedido = nombre


func _sonar() -> void:
	Sonidos.avisar(_pedido, 0.0, REPITE_S)
	_pedido = &""


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or MUEVEN.any(func(a: StringName) -> bool: return event.is_action_pressed(a, true)):
		_movido = Engine.get_process_frames()
	elif event is InputEventMouseButton:
		_clic = Engine.get_process_frames()


func _nodo(n: Node) -> void:
	if not (n is BaseButton or n is LineEdit or n is Slider) or n.has_meta(&"_suena"):
		return
	n.set_meta(&"_suena", true)
	(n as Control).focus_entered.connect(_al_mover)
	if n is BaseButton:
		(n as BaseButton).pressed.connect(_al_pulsar.bind(n))
	elif n is LineEdit:
		(n as LineEdit).text_submitted.connect(func(_t: String) -> void: abrir())
	elif n is Slider:
		(n as Slider).value_changed.connect(func(_v: float) -> void: _al_mover(true))


# se mira al acabar el evento: con el ratón, el botón coge el foco antes de que llegue a _input
func _al_mover(con_clic := false) -> void:
	_si_ha_movido.call_deferred(con_clic, Engine.get_process_frames())


func _si_ha_movido(con_clic: bool, f: int) -> void:
	if _movido == f or (con_clic and _clic == f):
		tocar(&"menu_mover")


func _al_pulsar(b: BaseButton) -> void:
	var son := &"menu_aceptar"
	if b.has_meta(&"son"):
		son = b.get_meta(&"son")
	elif b is CheckBox:
		son = &"menu_marcar" if b.button_pressed else &"menu_desmarcar"
	elif b is Button and (b as Button).text in VUELVEN:
		son = &"menu_volver"
	if son != &"":
		tocar(son)
