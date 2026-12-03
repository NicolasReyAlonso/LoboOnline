extends Node3D
## Entorno de prueba del Lobo: suelo de cuadros de 1 m (para ver si las pezuñas patinan), plataformas de 0,6 / 1 / 2 m
## (la de 2 m con rampa, para caer desde alto), cajas para los zarpazos y el rugido, y un HUD con el estado de la
## máquina de animaciones.
## T: cámara lenta (x0,25) · R: volver al inicio · F1: ocultar / mostrar el HUD

@onready var lobo: Lobo = $Lobo
@onready var camara: CamaraTerceraPersona = $Camara
@onready var hud: CanvasLayer = $HUD
@onready var info: Label = $HUD/Info

var _inicio: Transform3D


func _ready() -> void:
	_inicio = lobo.global_transform
	lobo.rugido.connect(func(_p: Vector3) -> void: camara.sacudir(0.06, 1.0))
	lobo.golpe.connect(func(_p: Vector3) -> void: camara.sacudir(0.025, 0.25))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"camara_lenta"):
		Engine.time_scale = 0.25 if is_equal_approx(Engine.time_scale, 1.0) else 1.0
	elif event.is_action_pressed(&"reiniciar"):
		_reiniciar()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		hud.visible = not hud.visible


func _process(_delta: float) -> void:
	if lobo.global_position.y < -20.0:
		_reiniciar()
	if hud.visible:
		info.text = lobo.info() + ("\nCÁMARA LENTA x0,25" if Engine.time_scale < 1.0 else "")


func _reiniciar() -> void:
	lobo.global_transform = _inicio
	lobo.velocity = Vector3.ZERO
	lobo.reset_physics_interpolation()
