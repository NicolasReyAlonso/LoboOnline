# Prueba del rugido del lobo: al llegar a su punto más fuerte aturde 3 s a todo el que lo oye cerca (a 6 m o menos, sea
# cual sea la distancia), no al que queda fuera, ni al propio lobo, y a los 3 s se le pasa.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_rugido.tscn     # vale con --headless
extends Node

const SITIO := Vector3(-6, 0, -14)

var fallos := 0
var juego: Node3D
var v: Lobo
var cerca: Personaje
var lejos: Personaje


func _ready() -> void:
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await pasos(30)
	for f in FichaPersonaje.todas():
		if f.nombre == "Lobo":
			juego.jugar(f)
	await pasos(20)
	v = juego.personaje as Lobo
	v.recolocar(Transform3D(Basis.IDENTITY, SITIO))
	cerca = _poner(SITIO + Vector3(-2.0, 0, 4.0))          # a 4,5 m
	lejos = _poner(SITIO + Vector3(-7.0, 0, 4.0))          # a 8 m: fuera
	await pasos(30)

	var sono := [false]                                    # (una lambda captura por valor: así sí cambia fuera)
	v.rugido.connect(func(_p: Vector3) -> void: sono[0] = true)
	v._pedir_accion(&"rugir")
	var n := 0
	while not sono[0] and n < 240:
		await pasos(1)
		n += 1
	comprobar("el lobo ruge", sono[0])
	await pasos(2)
	comprobar("el que está cerca queda aturdido", cerca.esta_aturdido(), cerca._parado_t)
	comprobar("el que está lejos, no", not lejos.esta_aturdido(), lejos._parado_t)
	comprobar("el lobo tampoco", not v.esta_aturdido(), v._parado_t)
	await seg(2.7)
	comprobar("a los 2,7 s sigue aturdido", cerca.esta_aturdido(), cerca._parado_t)
	await seg(0.6)
	comprobar("a los 3,3 s ya no", not cerca.esta_aturdido(), cerca._parado_t)
	print("FALLOS ", fallos)
	get_tree().quit()


func _poner(donde: Vector3) -> Personaje:
	var p := (load("res://personajes/cazador/cazador.tscn") as PackedScene).instantiate() as Personaje
	p.controlable = false
	juego.add_child(p)
	p.recolocar(Transform3D(Basis(Vector3.UP, PI), donde))
	return p


func seg(s: float) -> void:
	await pasos(roundi(s * 60.0))


func pasos(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func comprobar(que: String, ok: bool, dato: Variant = null) -> void:
	if not ok:
		fallos += 1
	print("PRUEBA %s %s%s" % ["ok   " if ok else "FALLA", que, "" if ok or dato == null else "  (%s)" % [dato]])
