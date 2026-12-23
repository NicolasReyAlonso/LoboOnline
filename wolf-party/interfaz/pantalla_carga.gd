class_name PantallaCarga
extends CanvasLayer
## Pantalla de carga antes de jugar: carga el mapa en otro hilo con una barra y consejos del juego, y luego cambia a él.
## En una partida en red se queda encima hasta que aparece el personaje propio (listo()), que es cuando han cargado todos.
##   PantallaCarga.ir_a(get_tree(), "res://mapas/pueblo/pueblo.tscn", true)
## Va en la raíz del árbol, no en la escena, para seguir viéndose mientras se cambia de una a otra.

const CONSEJOS: Array[String] = [
	"De noche, quien no esté tumbado en una cama muere. Busca una antes de que anochezca.",
	"Todos te ven como un elfo hasta que alguien te ve usar algo de tu rol.",
	"La vidente y Papá Noel pasan la noche fuera de la cama si llevan una vela (se gasta).",
	"Baltasar salva de la noche al último al que le ha puesto el escudo.",
	"Si los lobos matan a alguien de noche, enseguida se hace de día.",
	"Un elfo con azada puede tocar la campana de la torre del reloj: todos votan a quién echar del pueblo.",
	"El lobo albino es del pueblo, aunque los lobos lo vean como a uno de ellos.",
	"Lo que hay repartido por ahí cambia de sitio cada día.",
	"En la mansión, los tres cuartos secretos y el mirador esconden cada día una estrella, un racimo de adornos y chocolate caliente.",
	"El chocolate caliente cura del todo a cualquiera, también a los lobos.",
	"Los lobos rompen de un zarpazo pociones, velas, cartas, flechas y azadas.",
	"El veneno de la bruja dura 15 segundos y puede matar: una poción de vitalidad lo quita.",
	"La carta de revelación le enseña a la vidente lo que es de verdad aquel a quien da.",
	"Cada noche le llegan a la vidente dos cartas nuevas; por el mapa hay más.",
]
const CONSEJO_S := 6.0                ## s que se ve cada consejo
const ESPERA_MAX := 75.0              ## s como mucho esperando a los demás (por si algo falla)
const FUNDIDO_S := 0.45

static var actual: PantallaCarga

var ruta := ""
var esperar := false                  ## en red: hasta listo()

var _estado: Label
var _barra: ProgressBar
var _consejo: Label
var _todo: Control
var _cargado := false
var _consejo_t := 0.0
var _espera_t := 0.0
var _puntos_t := 0.0
var _saliendo := false


## Carga "ruta" con la pantalla de carga delante y pasa a ella. Con "hasta_que_aparezca", la pantalla sigue hasta listo().
static func ir_a(arbol: SceneTree, escena: String, hasta_que_aparezca := false) -> void:
	quitar_ya()
	var p := PantallaCarga.new()
	p.ruta = escena
	p.esperar = hasta_que_aparezca
	arbol.root.add_child(p)
	actual = p


## Ya está aquí el personaje propio: se va, fundiéndose.
static func listo() -> void:
	if is_instance_valid(actual):
		actual._salir()


## Se quita sin más (si se vuelve a la sala por un error).
static func quitar_ya() -> void:
	if is_instance_valid(actual):
		actual.queue_free()
	actual = null


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_todo = Control.new()
	_todo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_todo.theme = TemaLobo.tema()
	_todo.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_todo)
	_todo.add_child(TemaLobo.fondo())
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_todo.add_child(centro)
	var caja := VBoxContainer.new()
	caja.custom_minimum_size.x = 560
	caja.add_theme_constant_override(&"separation", 16)
	centro.add_child(caja)
	var titulo := TemaLobo.texto("Wolf Party", 64, TemaLobo.ACENTO)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(titulo)
	_estado = TemaLobo.texto(Mapas.cargando(ruta), 20, TemaLobo.TEXTO)
	_estado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(_estado)
	_barra = ProgressBar.new()
	_barra.custom_minimum_size.y = 14
	_barra.show_percentage = false
	_barra.add_theme_stylebox_override(&"background", _caja(Color(1, 1, 1, 0.08)))
	_barra.add_theme_stylebox_override(&"fill", _caja(TemaLobo.ACENTO))
	caja.add_child(_barra)
	_consejo = TemaLobo.texto("", 17, TemaLobo.APAGADO)
	_consejo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_consejo.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_consejo.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_consejo.offset_top = -110
	_consejo.offset_bottom = -48
	_consejo.offset_left = 80
	_consejo.offset_right = -80
	_todo.add_child(_consejo)
	_consejo.text = CONSEJOS.pick_random()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var err := ResourceLoader.load_threaded_request(ruta, "PackedScene")
	if err != OK:
		push_warning("PantallaCarga: no se puede cargar %s (%s): se carga sin más" % [ruta, error_string(err)])
		_cargado = true
		get_tree().change_scene_to_file.call_deferred(ruta)
		_despues_de_cambiar()


func _process(delta: float) -> void:
	_consejo_t += delta
	if _consejo_t >= CONSEJO_S:
		_consejo_t = 0.0
		var otro := _consejo.text
		while otro == _consejo.text and CONSEJOS.size() > 1:
			otro = CONSEJOS.pick_random()
		_consejo.text = otro
	_puntos_t += delta
	var puntos := ".".repeat(int(_puntos_t * 2.0) % 4)
	if not _cargado:
		var progreso := []
		var estado := ResourceLoader.load_threaded_get_status(ruta, progreso)
		_barra.value = (progreso[0] if not progreso.is_empty() else 0.0) * (80.0 if esperar else 100.0)
		_estado.text = Mapas.cargando(ruta) + puntos
		if estado == ResourceLoader.THREAD_LOAD_LOADED:
			_cargado = true
			get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(ruta) as PackedScene)
			_despues_de_cambiar()
		elif estado == ResourceLoader.THREAD_LOAD_FAILED or estado == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_cargado = true
			get_tree().change_scene_to_file(ruta)
			_despues_de_cambiar()
	elif esperar and not _saliendo:
		_espera_t += delta
		_estado.text = "Esperando a los demás jugadores" + puntos
		_barra.value = move_toward(_barra.value, 98.0, delta * 3.0)
		if _espera_t > ESPERA_MAX:
			_salir()


# ya está la escena nueva: sin esperar a nadie, se va en cuanto se haya pintado un par de veces
func _despues_de_cambiar() -> void:
	if esperar:
		return
	_barra.value = 100.0
	await get_tree().process_frame
	await get_tree().process_frame
	_salir()


func _salir() -> void:
	if _saliendo:
		return
	_saliendo = true
	_barra.value = 100.0
	_todo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_property(_todo, ^"modulate:a", 0.0, FUNDIDO_S)
	await t.finished
	if actual == self:
		actual = null
	queue_free()


func _caja(color: Color) -> StyleBoxFlat:
	var c := StyleBoxFlat.new()
	c.bg_color = color
	c.set_corner_radius_all(7)
	return c
