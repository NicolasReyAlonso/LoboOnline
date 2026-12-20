# Prueba de la cuenta de pociones rojas de la bruja: empieza con max_rojas (5), cada tiro gasta una (con espera_tiro, 1,5 s,
# entre uno y otro), sin ninguna no lanza ni lleva botella en la mano, recupera una cada recarga_roja (7 s) sin pasar del
# máximo, el panel (PocionesHud) lo cuenta con su barrita, y al recolocarse vuelve a tenerlas todas. Con ventana guarda fotos.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_rojas.tscn -- <carpeta de fotos>     # vale con --headless
extends Node

const SITIO := Vector3(-6, 0, -14)

var out := ""
var fallos := 0
var juego: Node3D
var b: Bruja
var hud: PocionesHud
var _t := 0.0                         # s de física desde que empieza


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and DisplayServer.get_name() != "headless":
		out = args[0]
		DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await pasos(30)
	for f in FichaPersonaje.todas():
		if f.nombre == "Bruja":
			juego.jugar(f)
	await pasos(20)
	b = juego.personaje as Bruja
	b.recolocar(Transform3D(Basis.IDENTITY, SITIO))
	await pasos(30)
	hud = _buscar_hud(get_tree().root)

	comprobar("empieza con todas (%d de %d)" % [b.rojas, b.max_rojas], b.max_rojas == 5 and b.rojas == 5 and b.rellenando() == 0.0)
	comprobar("espera entre tiros 1,5 s y una roja cada 7 s", b.espera_tiro == 1.5 and b.recarga_roja == 7.0, [b.espera_tiro, b.recarga_roja])
	comprobar("el panel cuenta 5 / 5", hud != null and hud.cuenta("roja") == "5 / 5", hud.cuenta("roja") if hud else null)

	Input.action_press(&"accion_secundaria")         # apunta, como con el clic derecho mantenido
	await pasos(10)
	comprobar("apunta", b.apuntando)
	var t0 := _t
	for k in 5:
		_lanzar()
		await pasos(30)                               # a medio segundo: aún no puede lanzar otra
		var antes := b.rojas
		_lanzar()
		await pasos(1)
		comprobar("tiro %d: gasta una (quedan %d) y no lanza otra antes de 1,5 s" % [k + 1, b.rojas], b.rojas == 4 - k
			and antes == b.rojas and b._recarga > 0.0, [b.rojas, antes, b._recarga])
		if k < 4:
			await pasos(62)                           # pasada la espera
	# cinco tiros en ~6,7 s: aún no ha llegado la primera, que tarda 7 s desde el primer gasto
	comprobar("tras cinco tiros, ninguna (%.1f s)" % (_t - t0), b.rojas == 0, b.rojas)
	# con la espera del último tiro, la primera llegaría antes de poder probar qué pasa sin ninguna: se vuelve a contar
	b._rellena = 0.0
	var t_cero := _t
	await pasos(95)                                   # pasada la espera del último tiro
	comprobar("sin rojas no hay botella en la mano", not b.animador.botellas.roja.nodo.visible)
	_lanzar()
	await pasos(2)
	comprobar("ni lanza", b._tiro_t < 0.0 and b.rojas == 0, [b._tiro_t, b.rojas])
	comprobar("el panel cuenta 0 / 5 y la barrita va", hud != null and hud.cuenta("roja") == "0 / 5" and b.rellenando() > 0.0,
		[hud.cuenta("roja") if hud else null, b.rellenando()])
	comprobar("y lo avisa", b.aviso().begins_with("Sin pociones rojas"), b.aviso())
	await foto("sin_rojas")

	# la siguiente llega a los 7 s de quedarse sin ninguna, y luego una cada 7 s
	var primera := -1.0
	var llegadas: Array[float] = []
	var maximo := 0
	var antes := b.rojas
	while _t - t_cero < 37.0:                       # las cinco (35 s) y un poco más, para ver que no pasa de 5
		await pasos(1)
		maximo = maxi(maximo, b.rojas)
		if b.rojas != antes:
			llegadas.append(_t - t_cero)
			antes = b.rojas
		if primera < 0.0 and b.rojas == 1:
			primera = _t - t_cero
			await pasos(1)
			comprobar("con una ya hay botella en la mano", b.animador.botellas.roja.nodo.visible)
			await foto("una")
	var difs := []
	for i in range(1, llegadas.size()):
		difs.append(snappedf(llegadas[i] - llegadas[i - 1], 0.01))
	comprobar("la primera llega a los 7 s (%.2f s)" % primera, absf(primera - 7.0) < 0.05, primera)
	comprobar("luego una cada 7 s (%s)" % [difs], llegadas.size() == 5 and difs.all(func(d: float) -> bool: return absf(d - 7.0) < 0.05),
		llegadas)
	comprobar("y no pasa de 5", maximo == 5 and b.rojas == 5 and b.rellenando() == 0.0, [maximo, b.rojas])

	Input.action_release(&"accion_secundaria")

	# sin rojas se puede elegir la roja igual: se recupera sola
	b.rojas = 0
	b.venenos = 1
	b._elegir_pocion("verde")
	b.elegir("roja")
	await pasos(2)
	comprobar("sin rojas se puede elegir la roja", b.pocion == "roja", b.pocion)
	b.recolocar(Transform3D(Basis.IDENTITY, SITIO))
	await pasos(2)
	comprobar("al recolocarse vuelve a tenerlas todas", b.rojas == 5 and b.rellenando() == 0.0, b.rojas)
	print("FALLOS ", fallos)
	get_tree().quit()


func _physics_process(delta: float) -> void:
	_t += delta


func _lanzar() -> void:
	b._accion_pulsada(&"accion_principal")


func _buscar_hud(n: Node) -> PocionesHud:
	if n is PocionesHud:
		return n
	for h in n.get_children():
		var r := _buscar_hud(h)
		if r:
			return r
	return null


func foto(nombre: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(nombre + ".png"))


func pasos(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func comprobar(que: String, ok: bool, dato: Variant = null) -> void:
	if not ok:
		fallos += 1
	print("  %s  %s%s" % ["ok   " if ok else "FALLA", que, "" if ok or dato == null else "  (%s)" % [dato]])
