# Prueba de las flechas de Cupido: lo que quitan (también en partida, con el daño rebajado, y con un escudo), el vínculo de
# los enamorados (no se pasa con el tiempo, solo lo quita otro o la muerte de uno en la partida) y el haz de las casas.
#   godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_cupido.tscn -- [carpeta de fotos, con ventana]
extends Node3D

const SITIOS := [Vector3(-4, 0.05, 8), Vector3(0, 0.05, 8), Vector3(4, 0.05, 8), Vector3(8, 0.05, 8)]

var out := ""
var fallos := 0
var cupido: Cupido
var otros: Array[Personaje] = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and DisplayServer.get_name() != "headless":
		out = args[0]
		DirAccess.make_dir_recursive_absolute(out)
	var suelo := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(60, 1, 60)
	c.shape = caja
	suelo.add_child(c)
	suelo.position.y = -0.5
	add_child(suelo)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sol)
	cupido = _poner("cupido", Vector3(0, 0.05, 0)) as Cupido
	for i in 4:
		otros.append(_poner(["lobo", "bruja", "cazador", "elfo"][i], SITIOS[i]))
	await seg(0.6)
	var a := otros[0]
	var b := otros[1]
	var d := otros[2]
	var e := otros[3]

	await _haz()

	cupido.flechas = 10
	await _disparar(a)
	comprobar("una flecha quita 12", _vidas() == [88, 100, 100, 100], _vidas())
	comprobar("y con una sola no hay vínculo", a.vinculo == null and cupido.primera == a)
	await _disparar(b)
	comprobar("la segunda quita 12 solo a quien le da", _vidas() == [88, 88, 100, 100], _vidas())
	comprobar("y los enamora", a.vinculo != null and a.vinculo == b.vinculo and a.vinculo == cupido.enlace)
	await _foto_de("enamorados", Vector3(-2, 1.2, 8))
	a.recibir_golpe(10.0, Vector3.ZERO, d)
	comprobar("comparten el daño", _vidas() == [78, 78, 100, 100], _vidas())
	await seg(30.0)
	comprobar("a los 30 s siguen enamorados", a.vinculo != null and a.vinculo == b.vinculo and a.vinculo.visible)
	a.recibir_golpe(8.0, Vector3.ZERO, d)
	comprobar("y lo siguen compartiendo", _vidas() == [70, 70, 100, 100], _vidas())

	await _disparar(d)
	comprobar("con la primera flecha de otra pareja, la de antes sigue", a.vinculo != null and _vidas() == [70, 70, 88, 100], _vidas())
	await seg(cupido.espera_segunda + 0.3)
	comprobar("si la segunda no llega, también", a.vinculo != null and cupido.primera == null)
	await _disparar(d)
	await _disparar(e)
	comprobar("otra pareja: la de antes se acaba", a.vinculo == null and b.vinculo == null)
	comprobar("y la nueva queda", d.vinculo != null and d.vinculo == e.vinculo and _vidas() == [70, 70, 76, 88], _vidas())
	await get_tree().process_frame
	comprobar("solo hay un vínculo", find_children("*", "Vinculo", true, false).size() == 1)
	await _disparar(d)
	comprobar("una flecha a un enamorado les quita 12 a los dos", _vidas() == [70, 70, 64, 76], _vidas())

	# con un escudo: se la come entera
	cupido.primera = null
	Escudo.poner(a, 60.0, 6.0)
	await _disparar(a)
	comprobar("el escudo para la flecha", _vidas()[0] == 70 and is_equal_approx(a.escudo.queda, 48.0), [_vidas(), a.escudo.queda])
	a.escudo.quitar()

	# como en una partida: el daño va rebajado y se muere de verdad
	ReglasPartida.danio = ReglasPartida.DANIO
	ReglasPartida.a_muerte = true
	cupido.primera = null
	await _disparar(a)
	comprobar("en partida también quita 12", _vidas() == [58, 70, 64, 76], _vidas())
	await _disparar(d)
	comprobar("y cambia la pareja", a.vinculo != null and a.vinculo == d.vinculo and e.vinculo == null and _vidas() == [58, 70, 52, 64], _vidas())
	d.vida = 5.0
	await _disparar(a)
	await seg(0.1)
	comprobar("al morir uno, el otro pierde lo suyo", d.muerto and not a.muerto and _vidas() == [46, 70, 0, 64], _vidas())
	comprobar("y el vínculo se quita", a.vinculo == null and d.vinculo == null)
	cupido.primera = null
	b.vida = 5.0
	await _disparar(b)
	await seg(0.1)
	comprobar("a quien mata la primera flecha no lo deja esperando", b.muerto and cupido.primera == null and b.asesino == cupido)
	ReglasPartida.danio = 1.0
	ReglasPartida.a_muerte = false
	print("FALLOS ", fallos)
	get_tree().quit()


func _haz() -> void:
	var h := Hallazgo.new()
	h.tipo = &"flechas"
	h.position = Vector3(1.2, 0.0, 0.0)
	add_child(h)
	await seg(0.2)
	await _foto_de("haz", Vector3(1.2, 0.2, 0.0), 1.6)
	comprobar("el haz enseña cinco flechas", h._cuerpo.get_child_count() == 5, h._cuerpo.get_child_count())
	comprobar("empieza con siete", cupido.flechas == 7, cupido.flechas)
	h.usar(cupido)
	comprobar("y da cinco", cupido.flechas == 12, cupido.flechas)
	comprobar("con doce aún caben más", cupido.puede_recoger(&"flechas"))
	var se_ven := func() -> int: return cupido.montaje.carcaj.filter(func(m: Node3D) -> bool: return m.visible).size()
	comprobar("con doce, en el carcaj se ven tres de las cinco", se_ven.call() == 3, se_ven.call())
	cupido.flechas = 18
	cupido.recoger(&"flechas")
	comprobar("y lleno, las cinco", se_ven.call() == 5, se_ven.call())
	comprobar("el carcaj no pasa de veinte", cupido.flechas == 20 and not cupido.puede_recoger(&"flechas"), cupido.flechas)


# una flecha de verdad, que vuela hasta "quien"
func _disparar(quien: Personaje) -> void:
	cupido.flechas = 10
	var cola := quien.global_position + Vector3(0, 1.0, -3.0)
	cupido.en_todos(&"_lanzar_flecha", [cola, Vector3(0, 0, 1) * cupido.rapidez_flecha])
	await seg(0.3)


func _vidas() -> Array:
	return otros.map(func(p: Personaje) -> int: return roundi(p.vida))


func _poner(n: String, donde: Vector3) -> Personaje:
	var p := (load("res://personajes/%s/%s.tscn" % [n, n]) as PackedScene).instantiate() as Personaje
	p.position = donde
	p.controlable = false
	add_child(p)
	return p


func _foto_de(nombre: String, a_donde: Vector3, lejos := 6.5) -> void:
	if out == "":
		return
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 45.0
	cam.look_at_from_position(a_donde + Vector3(0, lejos * 0.35, lejos), a_donde)
	cam.make_current()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(nombre + ".png"))
	cam.queue_free()


func seg(s: float) -> void:
	for i in ceili(s * 60.0):
		await get_tree().physics_frame


func comprobar(que: String, ok: bool, dato: Variant = null) -> void:
	if not ok:
		fallos += 1
	print("  %s  %s%s" % ["ok   " if ok else "FALLA", que, "" if ok or dato == null else "  (%s)" % [dato]])
