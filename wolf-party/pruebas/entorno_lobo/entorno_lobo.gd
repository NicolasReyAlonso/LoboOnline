extends Node3D
## Entorno de pruebas: suelo de cuadros de 1 m (para ver si los pies patinan), plataformas de 0,6 / 1 / 2 m (la de 2 m
## con rampa, para caer desde alto), cajas que empujar, un HUD con el estado del personaje y el selector de personaje.
## Esc / Start: elegir personaje · T: cámara lenta (x0,25) · R / Back: volver al inicio · F1: ocultar / mostrar el HUD

const CONTROLES := "WASD / stick izq.: moverse (stick a medias: andar) · Ctrl: andar · Shift / pulsar stick: correr · Espacio / A: saltar\nRatón / stick der.: cámara · Rueda / cruceta: zoom · Esc / Start: personaje · T: cámara lenta · R / Back: reiniciar · F1: HUD"

@onready var camara: CamaraTerceraPersona = $Camara
@onready var hud: CanvasLayer = $HUD
@onready var info: Label = $HUD/Info
@onready var ayuda: Label = $HUD/Controles
@onready var selector: SelectorPersonaje = $Selector
@onready var inicio: Marker3D = $Inicio

var fichas: Array[FichaPersonaje]
var personaje: Personaje
var jugando: FichaPersonaje              ## null hasta que se elige el primero
var en_menu := false
var _sitio: Transform3D                  # dónde aparece el que se enseñe en el menú
var _giro := 0.0                         # y hacia dónde mira
var _hud_visible := true


func _ready() -> void:
	_sitio = inicio.global_transform
	fichas = FichaPersonaje.todas()
	selector.preparar(fichas)
	selector.resaltado.connect(_mostrar)
	selector.elegido.connect(jugar)
	abrir_menu()


func abrir_menu() -> void:
	if en_menu:
		return
	en_menu = true
	if personaje:
		_sitio = personaje.global_transform
		_giro = personaje.modelo.rotation.y
		personaje.controlable = false
	camara.bloqueada = true
	hud.visible = false
	selector.abrir(jugando if jugando else fichas[0], jugando != null)


func jugar(ficha: FichaPersonaje) -> void:
	_mostrar(ficha)
	jugando = ficha
	en_menu = false
	selector.cerrar()
	hud.visible = _hud_visible
	ayuda.text = CONTROLES + "\n" + ficha.controles
	camara.bloqueada = false
	camara.detras(personaje.modelo.rotation.y)
	personaje.controlable = true


## Pone en la escena el personaje de esa ficha, en el sitio del anterior.
func _mostrar(ficha: FichaPersonaje) -> void:
	if personaje == null or personaje.ficha != ficha:
		if personaje:
			remove_child(personaje)
			personaje.queue_free()
		personaje = ficha.escena.instantiate() as Personaje
		personaje.name = "Personaje"
		personaje.ficha = ficha
		personaje.camara = camara
		personaje.controlable = false
		personaje.transform = _sitio
		add_child(personaje)
		personaje.modelo.rotation.y = _giro
		personaje.reset_physics_interpolation()
		personaje.sacudida.connect(camara.sacudir)
		camara.seguir(personaje, ficha.camara_altura, ficha.camara_distancia)
	if en_menu:
		camara.de_frente(personaje.modelo.rotation.y)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"menu"):
		if not en_menu:
			abrir_menu()
		elif jugando:
			jugar(jugando)
	elif en_menu:
		if jugando and (event.is_action_pressed(&"menu_volver") or event.is_action_pressed(&"ui_cancel")):
			jugar(jugando)
	elif event.is_action_pressed(&"camara_lenta"):
		Engine.time_scale = 0.25 if is_equal_approx(Engine.time_scale, 1.0) else 1.0
	elif event.is_action_pressed(&"reiniciar"):
		_reiniciar()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		_hud_visible = not _hud_visible
		hud.visible = _hud_visible


func _process(_delta: float) -> void:
	if personaje and personaje.global_position.y < -20.0:
		_reiniciar()
	if hud.visible and personaje:
		info.text = personaje.info() + ("\nCÁMARA LENTA x0,25" if Engine.time_scale < 1.0 else "")


func _reiniciar() -> void:
	personaje.recolocar(inicio.global_transform)
