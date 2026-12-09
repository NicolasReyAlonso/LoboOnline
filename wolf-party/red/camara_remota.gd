class_name CamaraRemota
extends Node3D
## La cámara de otro jugador, para la copia de su personaje (Personaje.camara): no se ve, solo está donde está la suya
## (red_camara, red_rumbo, red_fov) para que lo que el personaje hace al apuntar (girar el tronco, mirar arriba, lanzar
## hacia donde mira) salga igual que en su pantalla. Tiene lo que los personajes usan de CamaraTerceraPersona; lo demás
## (acercarse al hombro, alejarse, temblar) no hace nada.

var _vista := Camera3D.new()


func _init() -> void:
	name = "CamaraRemota"
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_vista.name = "Vista"
	_vista.current = false
	add_child(_vista)


func vista() -> Camera3D:
	return _vista


## La pone donde está la del jugador: "rumbo" es el giro del rig (hacia dónde es adelante) y "donde" la cámara en sí.
func poner(rumbo: float, donde: Transform3D, fov: float) -> void:
	global_transform = Transform3D(Basis(Vector3.UP, rumbo), donde.origin)
	_vista.global_transform = donde
	_vista.fov = fov


func apuntar(_si: bool, _fov := -1.0, _sensibilidad := -1.0) -> void:
	pass


func alejar(_metros: float) -> void:
	pass


func sacudir(_intensidad: float, _duracion: float) -> void:
	pass
