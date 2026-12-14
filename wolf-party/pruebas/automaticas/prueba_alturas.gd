# Mide hasta qué altura de muro sube cada personaje saltando y agarrándose al canto (con el doble salto, quien lo tenga), en
# un rincón vacío del entorno de pruebas. Sirve para poner los obstáculos del pueblo a la altura que toca: el que solo
# debe pasar el elfo tiene que quedar por encima de lo que suben los demás y por debajo de lo que sube él.
# Prueba cada altura de DESDE a HASTA (de PASO en PASO) con varios momentos del segundo salto y dice la mayor que sube.
#   godot --headless --path . res://pruebas/automaticas/prueba_alturas.tscn -- [personaje,personaje...] [desde=1.5] [hasta=4.5] [paso=0.1]
extends "res://pruebas/automaticas/prueba_juego.gd"

const Z_PARED := -30.0
const X := -30.0
const DESDE_PARED := 1.6
const SEGUNDO_SALTO := [0.35, 0.5, 0.65, 0.8]    ## s tras el primero a los que se pide el segundo (solo con doble salto)

var v: Personaje
var muro: CSGBox3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var quienes := ["lobo", "cazador", "vidente", "papanoel", "baltasar", "cupido", "elfo", "bruja"]
	var desde := 1.5
	var hasta := 4.5
	var paso := 0.1
	for a in args:
		if a.begins_with("desde="):
			desde = float(a.substr(6))
		elif a.begins_with("hasta="):
			hasta = float(a.substr(6))
		elif a.begins_with("paso="):
			paso = float(a.substr(5))
		elif not a.begins_with("-"):
			quienes = a.split(",")
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.0)
	muro = CSGBox3D.new()
	muro.use_collision = true
	juego.add_child(muro)
	var resumen := {}
	for q: String in quienes:
		for f: FichaPersonaje in juego.fichas:
			if f.resource_path.contains("/%s/" % q):
				juego.abrir_menu()
				juego.jugar(f)
		v = juego.personaje
		await seg(0.5)
		var d := v._datos_trepar()
		var doble := v.has_method(&"puede_doble_salto")
		var mayor := 0.0
		var fila := ""
		var h := desde
		while h <= hasta + 0.001:
			var sube := await _sube(h, doble)
			fila += "%.1f%s " % [h, "+" if sube else "-"]
			if sube:
				mayor = h
			h += paso
		resumen[q] = mayor
		print("ALTURAS %-9s salto %.2f  canto_m %s  doble %s  sube hasta %.2f m\n    %s" % [q, v.altura_salto, d.get("canto_m", "-"), doble, mayor, fila])
	print("RESUMEN ", resumen)
	get_tree().quit()


# ¿sube a un muro de "h" m? Corre, salta (y salta otra vez a los s de SEGUNDO_SALTO) y empuja hacia el muro
func _sube(h: float, doble: bool) -> bool:
	muro.size = Vector3(3.0, h, 2.0)
	muro.position = Vector3(X, h / 2.0, Z_PARED - 1.0)
	await seg(0.1)
	for s2 in (SEGUNDO_SALTO if doble else [0.0]):
		for k in [KEY_W, KEY_S, KEY_SPACE, KEY_CTRL]:
			tecla(k, false)
		v.recolocar(Transform3D(Basis.IDENTITY, Vector3(X, 0.0, Z_PARED + DESDE_PARED)))
		v.modelo.rotation.y = PI
		juego.camara.detras(PI)
		await seg(0.4)
		tecla(KEY_W, true)
		await seg(0.25)
		tecla(KEY_SPACE, true)
		await seg(0.1)
		tecla(KEY_SPACE, false)
		if doble:
			await seg(s2 - 0.1)
			tecla(KEY_SPACE, true)
			await seg(0.1)
			tecla(KEY_SPACE, false)
		var arriba := false
		for i in 360:                                  # 6 s: se agarra, se sube solo empujando y se pone de pie
			await get_tree().physics_frame
			if v.fase == Personaje.Fase.SUELO and v.global_position.y > h - 0.1 and v.global_position.z < Z_PARED:
				arriba = true
				break
		tecla(KEY_W, false)
		if arriba:
			return true
	return false
