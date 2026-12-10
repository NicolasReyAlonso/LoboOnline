class_name MandoVirtual
extends RefCounted
## Un mando que no es el teclado: lo que un personaje lee en vez de Input cuando lo tiene puesto (Personaje.mando).
## Lo usan los bots (red/bot.gd): mueven el stick ("eje", como Input.get_vector de mover_*: y negativa = adelante,
## relativo a la cámara del personaje) y pulsan teclas con pulsar(). Lo que se pulsa en un paso de física cuenta como
## "recién pulsado" solo en ese paso (como Input.is_action_just_pressed).

var eje := Vector2.ZERO
var _pulsadas := {}                   # acción -> true
var _recien := {}                     # acción -> paso de física en que se pulsó


func pulsar(accion: StringName, si := true) -> void:
	if si and not _pulsadas.has(accion):
		_recien[accion] = Engine.get_physics_frames()
	if si:
		_pulsadas[accion] = true
	else:
		_pulsadas.erase(accion)


func soltar_todo() -> void:
	eje = Vector2.ZERO
	_pulsadas.clear()


func pulsada(accion: StringName) -> bool:
	return _pulsadas.has(accion)


func recien_pulsada(accion: StringName) -> bool:
	return _recien.get(accion, -1) == Engine.get_physics_frames()


func fuerza(accion: StringName) -> float:
	return 1.0 if _pulsadas.has(accion) else 0.0
