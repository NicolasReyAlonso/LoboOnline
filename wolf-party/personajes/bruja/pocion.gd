# Una poción en el aire: parábola hasta el objetivo, dando vueltas; se rompe contra lo primero que toque (cuerpos con
# colisión) o contra el suelo. Los efectos no son cosa suya: conectar "rota".
extends Node3D

signal rota(tipo: String, posicion: Vector3, normal: Vector3)

const GRAVEDAD = 9.8
const RAPIDEZ = 7.0                  # m/s en horizontal, para elegir cuánto tarda
const VIDA = 5.0

var tipo := "roja"
var suelo := 0.0
var excluir: Array[RID] = []         # contra quién no choca (quien la lanza)
var velocidad := Vector3.ZERO
var giro := Vector3.RIGHT
var golpeado: Object                 ## contra qué se ha roto (null si ha sido contra el suelo); se sabe al emitir "rota"
var _t := 0.0


func lanzar_a(objetivo: Vector3) -> void:
	var d := objetivo - global_position
	var tiempo := clampf(Vector2(d.x, d.z).length() / RAPIDEZ, 0.35, 1.3)
	velocidad = d / tiempo + Vector3.UP * GRAVEDAD * tiempo / 2.0
	var lado := Vector3(velocidad.z, 0, -velocidad.x)
	giro = lado.normalized() if lado.length() > 0.01 else Vector3.RIGHT


## Sale con esa velocidad (m/s): parábola.
func lanzar(v: Vector3) -> void:
	velocidad = v
	var lado := Vector3(v.z, 0, -v.x)
	giro = lado.normalized() if lado.length() > 0.01 else Vector3.RIGHT


func _physics_process(delta: float) -> void:
	_t += delta
	var antes := global_position
	velocidad.y -= GRAVEDAD * delta
	var despues := antes + velocidad * delta + Vector3.UP * GRAVEDAD * delta * delta * 0.5     # parábola exacta
	var rayo := PhysicsRayQueryParameters3D.create(antes, despues, 1, excluir)
	var choque := get_world_3d().direct_space_state.intersect_ray(rayo)
	if not choque.is_empty():
		golpeado = choque.collider
		_romper(choque.position, choque.normal)
	elif despues.y <= suelo and velocidad.y < 0.0:
		var k := clampf((antes.y - suelo) / maxf(antes.y - despues.y, 0.0001), 0.0, 1.0)
		_romper(antes.lerp(despues, k), Vector3.UP)
	else:
		global_position = despues
		global_rotate(giro, 11.0 * delta)
		if _t > VIDA:
			queue_free()


func _romper(pos: Vector3, normal: Vector3) -> void:
	set_physics_process(false)
	rota.emit(tipo, pos, normal)
	queue_free()
