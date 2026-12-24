extends Node3D
## El reloj de las plataformas que se mueven (plataforma_movil.gd), que son sus hijas: en cada paso las pone donde toca.
## En red manda la hora el servidor, cada TIEMPO_CADA s, y los demás se acercan a ella poco a poco, sin que nada dé saltos. Si va muy
## mal, de golpe; pero no con alguien de este equipo subido o colgado, que saldría lanzado: entonces, cuando se baje.

const Plataforma := preload("res://objetos/plataforma/plataforma_movil.gd")
const TIEMPO_CADA := 1.0             ## s entre envíos de la hora
const DE_GOLPE := 0.5                ## s de diferencia a partir de los que se pone en hora de golpe (quien acaba de entrar)
const AJUSTE := 0.1                  ## lo que se adelanta o atrasa el reloj, como mucho, mientras se pone en hora (0,1 = 10 %)
const SUBIDO := 0.7                  ## m, en llano, a los que se le cuenta como subido o colgado
const PISANDO := 0.12                ## m por debajo de la cara de arriba con los que aún se cuenta que uno está encima
const APARTA := 3.0                  ## m/s con los que saca a quien pilla debajo

var t := 0.0                         ## la hora (s)
var _falta := 0.0                    ## s que le faltan para ir como el servidor
var _enviar_t := 0.0
var _piezas: Array[Plataforma] = []
var _pillados := {}                  ## [plataforma, personaje] -> hacia dónde lo está sacando de debajo; mientras, no chocan


func _ready() -> void:
	process_physics_priority = -10   # antes que los personajes
	for n in get_children():
		if n is Plataforma:
			_piezas.append(n)
	_poner()


func _physics_process(delta: float) -> void:
	var ajuste := clampf(_falta, -AJUSTE * delta, AJUSTE * delta)
	_falta -= ajuste
	t += delta + ajuste
	if Red.activa() and multiplayer.is_server():
		_enviar_t -= delta
		if _enviar_t <= 0.0:
			_enviar_t = TIEMPO_CADA
			_hora_red.rpc(t)
	_poner()
	_no_aplastar(delta)


func _poner() -> void:
	for n in _piezas:
		n.poner_en(t)


# en los demás equipos: la hora del servidor
@rpc("authority", "call_remote", "unreliable_ordered")
func _hora_red(suya: float) -> void:
	_falta = suya - t
	if absf(_falta) > DE_GOLPE and not _alguien_subido():
		t = suya
		_falta = 0.0


# ¿alguien de este equipo está encima de una, saltando sobre ella o colgado de su canto?
func _alguien_subido() -> bool:
	for p: Node in get_tree().get_nodes_in_group(&"personajes"):
		var quien := p as Personaje
		if quien == null or quien.es_copia():
			continue
		var pies := quien.global_position.y
		for n in _piezas:
			if n.a_su_borde(quien.global_position) < SUBIDO and pies < n.altura() + 1.5 and pies > n.bajo() - (2.6 if quien.en_bordillo() else PISANDO):
				return true
	return false


# Se choca con ellas por todos lados, pero a quien está de pie en el suelo y le baja una encima no hay física que lo salve: se la
# deja pasar y, mientras, lo saca de debajo hacia el lado libre más cercano.
func _no_aplastar(delta: float) -> void:
	for p: Node in get_tree().get_nodes_in_group(&"personajes"):
		var quien := p as Personaje
		if quien == null or quien.es_copia() or quien.collision_layer == 0:
			continue
		var capsula := quien._forma().shape as CapsuleShape3D
		var pies := quien.global_position.y
		for n in _piezas:
			var clave := [n, quien]
			var falta := n.a_su_borde(quien.global_position)
			var a_su_altura := n.altura() > pies + PISANDO and n.bajo() < pies + capsula.height + 0.02
			if _pillados.has(clave):
				if not a_su_altura or falta > capsula.radius + 0.02 or quien.en_bordillo():
					quien.remove_collision_exception_with(n)
					_pillados.erase(clave)
				else:
					quien.move_and_collide(_pillados[clave] * APARTA * delta)
			elif falta < 0.0 and a_su_altura and n.collision_layer != 0 and quien.is_on_floor() and not quien.en_bordillo():
				quien.add_collision_exception_with(n)
				_pillados[clave] = _por_donde_sale(n, quien, capsula.radius)


func _por_donde_sale(n: Plataforma, quien: Personaje, radio: float) -> Vector3:
	for s: Array in n.salidas(quien.global_position):
		if not quien.test_move(quien.global_transform.translated(Vector3.UP * 0.05), s[0] * (float(s[1]) + radio)):
			return s[0]
	return Vector3.ZERO                                  # encerrado: que le pase por encima
