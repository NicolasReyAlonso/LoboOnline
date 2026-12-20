# Prueba del elfo en la escena de juego, con ratón, teclado y mando: montaje (físicas, colores, gorro), escala junto a los
# demás, las cuatro marchas, la estamina (gasto, vacía, recuperación, jadeo), el salto y la voltereta (umbral y coste), la
# azada (coger, pegar, aturdir y quitar 15, romperse, reaparecer, soltar), aturdido y derribo. Guarda fotos y secuencias
# (<carpeta>/<seccion>_NNN.png, para GIFs) y dice qué falla.
#   godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_elfo.tscn -- <carpeta de fotos>
extends "res://pruebas/automaticas/prueba_apuntar.gd"

const Montaje = preload("res://personajes/elfo/montaje.gd")
const SITIO := Vector3(-6, 0, -14)

var v: Elfo
var a1: Azada
var sparring: DianaQuePega
var dados := []
var volteretas := 0
var sujetos := {}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://prueba_elfo"
	DirAccess.make_dir_recursive_absolute(out)
	juego = (load("res://pruebas/entorno_lobo/entorno_lobo.tscn") as PackedScene).instantiate()
	add_child(juego)
	await seg(1.0)
	a1 = juego.get_node("Azadas/Azada1")
	sparring = juego.get_node("Dianas/Sparring")
	for i in 5:
		await boton(JOY_BUTTON_DPAD_DOWN)
	v = juego.personaje as Elfo
	if v == null:
		comprobar("en el menú, el elfo", false, juego.personaje)
		print("FALLOS ", fallos)
		get_tree().quit()
		return
	await seg(0.3)
	comprobar("en el menú está en reposo, no en pose T", _brazo_bajado())
	comprobar("de entrada, verde y con gorro", v.skin == &"verde" and v.lleva_gorro() and not _malla("Pelo_Copa").visible, v.skin)
	await foto("menu")
	await boton(JOY_BUTTON_DPAD_RIGHT)
	await seg(0.3)
	comprobar("en el menú, sin gorro: se ve el pelo", v.skin == &"sin_gorro" and not _malla("Gorro").visible and _malla("Pelo_Copa").visible, v.skin)
	await foto("menu_sin_gorro")
	await boton(JOY_BUTTON_DPAD_LEFT)
	await boton(JOY_BUTTON_A)
	await seg(1.0)
	comprobar("jugando con el elfo", v.controlable and v.skin == &"verde")
	v.azadazo_dado.connect(func(_p, a): dados.append(a))
	v.voltereta.connect(func(_p): volteretas += 1)

	await _montaje()
	await _escala()
	await _marchas()
	await _estamina()
	await _saltos()
	await _azada()
	await _golpes()

	print("FALLOS ", fallos)
	get_tree().quit()


func _montaje() -> void:
	var n := {}
	for g in v.montaje.fisicas:
		n[g] = (v.montaje.fisicas[g] as SpringBoneSimulator3D).setting_count
	comprobar("físicas: gorro, faldón, chaleco y bajos", n == {"gorro": 1, "faldon": 12, "chaleco": 8, "bajos": 8}
		and v.montaje.cadenas_sin_huesos.is_empty(), [n, v.montaje.cadenas_sin_huesos])
	comprobar("sin azada de entrada", v.azada == null and not v.montaje.azada.visible and v.municion() == "")
	colocar(SITIO, 0.0)
	for h in ["Gorro_fin", "Faldon_06_fin", "Chaleco_03_fin", "Head", "Hips"]:
		_pintado(h)
	await seg(1.5)
	for h in ["Gorro_fin", "Faldon_06_fin", "Chaleco_03_fin"]:
		var d := _respecto_al_padre(h).distance_to(_respecto_al_padre(h, true))
		comprobar("en reposo %s está en su sitio" % h, d < (0.12 if h == "Gorro_fin" else 0.06), d)
	await foto("reposo_camara")
	for s: StringName in v.ficha.skins:
		v.skin = s
		await seg(0.3)
		await retrato_de("skin_" + s, Vector3(-1.0, 1.0, 2.6))
	v.skin = &"verde"
	await seg(0.2)
	await retrato_de("reposo_frente", Vector3(0.0, 1.0, 2.7))
	await retrato_de("reposo_espalda", Vector3(0.8, 1.0, -2.6))
	await retrato_punto("cara", v.global_position + Vector3(0, 1.27, 0.05), 0.0, v.global_position + Vector3(-0.35, 1.15, 0.85))
	await retrato_punto("cara_lado", v.global_position + Vector3(0, 1.27, 0.0), 0.0, v.global_position + Vector3(0.9, 1.4, -0.3))
	# colores en marcha: otra paleta cualquiera, y un material entero
	var p := PaletaElfo.new()
	p.piel = Color(0.35, 0.55, 0.75)
	p.chaleco = Color(0.8, 0.7, 0.2)
	var oro := StandardMaterial3D.new()
	oro.albedo_color = Color(1.0, 0.75, 0.25)
	oro.metallic = 1.0
	oro.roughness = 0.25
	p.materiales = {&"Pantalon": oro}
	v.paleta = p
	await seg(0.1)
	comprobar("otra paleta en marcha, con un material propio", _malla("Pantalon").get_surface_override_material(0) == oro)
	await retrato_de("otra_paleta", Vector3(-1.0, 1.0, 2.6))
	v.poner_gorro(false)
	comprobar("quitar el gorro sin cambiar de colores", not v.lleva_gorro() and _malla("Pelo_Copa").visible and v.paleta == p)
	v.skin = &"verde"


func _escala() -> void:
	var altos := {}
	var otros := []
	var x := 1.1
	for f in FichaPersonaje.todas():
		if f.nombre == v.ficha.nombre:
			continue
		var o := f.escena.instantiate() as Personaje
		o.ficha = f
		o.controlable = false
		juego.add_child(o)
		o.recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3(x, 0, 0)))
		o.modelo.rotation.y = 0.0
		altos[f.nombre] = ((o.get_node("Colision") as CollisionShape3D).shape as CapsuleShape3D).height if o.has_node("Colision") else 0.0
		otros.append(o)
		x += 1.2
	await seg(0.8)
	var mi_alto := ((v.get_node("Colision") as CollisionShape3D).shape as CapsuleShape3D).height
	comprobar("el elfo es el más bajito", altos.values().all(func(a): return a > mi_alto), [mi_alto, altos])
	var cabeza := _pintado("Head").origin.y
	comprobar("pisa el suelo con su tamaño (cabeza a 1,1-1,35 m)", cabeza > 1.1 and cabeza < 1.35 and absf(v.global_position.y) < 0.02, [cabeza, v.global_position.y])
	await retrato_punto("escala", SITIO + Vector3(3.2, 0.95, 0), 0.0, SITIO + Vector3(3.2, 1.2, 10.0))
	for o: Node in otros:
		o.queue_free()
	await seg(0.2)


func _marchas() -> void:
	colocar(Vector3(-6, 0, -24), 0.0)
	await seg(0.5)
	eje(JOY_AXIS_LEFT_Y, -0.5)
	await seg(1.5)
	comprobar("stick a medias: anda a 0,96 m/s", absf(v.rapidez - 0.96) < 0.06, v.rapidez)
	await grabar_lado("andar", 1.1)
	eje(JOY_AXIS_LEFT_Y, 0.0)
	await seg(0.6)
	tecla(KEY_W, true)
	await seg(1.2)
	comprobar("W: trota a 2,3 m/s", absf(v.rapidez - 2.3) < 0.06, v.rapidez)
	await grabar_lado("trotar", 0.7)
	tecla(KEY_SHIFT, true)
	await seg(1.0)
	comprobar("Mayús: corre a 4,2 m/s", absf(v.rapidez - 4.2) < 0.08, v.rapidez)
	comprobar("correr no gasta estamina", v.estamina == v.estamina_maxima, v.estamina)
	await grabar_lado("correr", 0.5)
	var antes := _respecto_al_padre("Gorro_fin", true)
	tecla(KEY_SHIFT, false)
	raton(MOUSE_BUTTON_LEFT, true)
	await seg(0.9)
	comprobar("clic izq. sin azada: esprinta a 6,5 m/s", v.esprintando and absf(v.rapidez - 6.5) < 0.1, v.rapidez)
	comprobar("y gasta estamina", v.estamina < 85.0, v.estamina)
	await foto("esprintar_camara")
	await grabar_lado("esprintar", 0.5)
	comprobar("esprintando, el gorro se mueve", _respecto_al_padre("Gorro_fin").distance_to(antes) > 0.02, _respecto_al_padre("Gorro_fin").distance_to(antes))
	raton(MOUSE_BUTTON_LEFT, false)
	await seg(0.8)
	comprobar("al soltar vuelve a trotar", not v.esprintando and absf(v.rapidez - 2.3) < 0.1, v.rapidez)
	tecla(KEY_W, false)
	await seg(0.8)


func _estamina() -> void:
	colocar(Vector3(-6, 0, -24), 0.0)
	v.estamina = 100.0
	await seg(0.6)
	# con el mando: RT
	eje(JOY_AXIS_LEFT_Y, -1.0)
	await seg(0.3)
	eje(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	var t := 0.0
	while not v.sin_aliento and t < 8.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if v.global_position.z > 10.0:
			v.global_position.z -= 30.0
	comprobar("RT: la barra entera dura unos 4,5 s", absf(t - 100.0 / v.gasto_esprintar) < 0.4, t)
	await seg(1.0)
	comprobar("vacía: deja de esprintar aunque se mantenga", not v.esprintando and v.sin_aliento and v.rapidez < 2.5, [v.rapidez, v.estamina])
	eje(JOY_AXIS_LEFT_Y, 0.0)
	eje(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await seg(1.0)
	comprobar("parado y sin aliento, jadea", (v.marchas as Elfo.MarchasElfo).jadeo > 0.9, (v.marchas as Elfo.MarchasElfo).jadeo)
	await foto("agotado_camara")
	await retrato_de("agotado", Vector3(-1.6, 0.9, 1.9))
	await seg(1.5)
	comprobar("al recuperar un poco puede volver a esprintar", not v.sin_aliento and v.estamina > 20.0, v.estamina)
	await seg(5.0)
	comprobar("se recupera entera y deja de jadear", v.estamina == 100.0 and (v.marchas as Elfo.MarchasElfo).jadeo == 0.0, v.estamina)


func _saltos() -> void:
	colocar(SITIO, 0.0)
	await seg(0.5)
	var alto := [0.0]
	await pulsar_tecla(KEY_SPACE)
	await grabar_lado("salto", 1.2, null, alto)
	comprobar("Espacio: salta 1,1 m, sin gastar", absf(alto[0] - 1.1) < 0.12 and v.estamina == 100.0, [alto[0], v.estamina])
	comprobar("y aterriza", v.is_on_floor() and v.fase == Personaje.Fase.SUELO, v.fase)
	await seg(0.4)
	tecla(KEY_W, true)
	await seg(0.7)
	await pulsar_tecla(KEY_SPACE)
	await seg(0.2)
	await pulsar_tecla(KEY_SPACE)
	comprobar("otra vez en el aire: voltereta, un 25 % menos", volteretas == 1 and v.estado_anim == &"saltar_doble" and absf(v.estamina - 75.0) < 0.5, [volteretas, v.estado_anim, v.estamina])
	alto[0] = 0.0
	await grabar_lado("voltereta", 0.35, null, alto)
	await pulsar_tecla(KEY_SPACE)
	comprobar("solo una por salto", volteretas == 1 and v.estamina > 70.0, [volteretas, v.estamina])
	await grabar_lado("voltereta_b", 0.9, null, alto)
	comprobar("sube más que con uno", alto[0] > 1.6, alto[0])
	comprobar("y aterriza trotando", v.is_on_floor() and v.estado_anim == &"suelo", v.estado_anim)
	tecla(KEY_W, false)
	await seg(0.6)
	colocar(SITIO, 0.0)
	v.estamina = 24.0
	v._desde_gasto = -10.0
	await pulsar_tecla(KEY_SPACE)
	await seg(0.2)
	await pulsar_tecla(KEY_SPACE)
	comprobar("con menos del 25 % no hay voltereta", volteretas == 1 and v.estado_anim != &"saltar_doble" and v.estamina == 24.0, [volteretas, v.estado_anim])
	await seg(1.2)
	v.estamina = 25.0
	v._desde_gasto = -10.0
	await pulsar_tecla(KEY_SPACE)
	await seg(0.2)
	await pulsar_tecla(KEY_SPACE)
	comprobar("con el 25 % justo, sí, y se queda a cero", volteretas == 2 and v.estamina < 0.1 and v.sin_aliento, [volteretas, v.estamina])
	await seg(1.5)


func _azada() -> void:
	var sitio := a1.global_position
	colocar(sitio + Vector3(0, 0, -1.3), 0.0)
	await seg(0.6)
	var d := a1.global_position + Vector3.UP * 0.6 - (v.global_position + Vector3.UP * v.ficha.camara_altura)
	mirar(atan2(d.x, d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await seg(0.8)
	comprobar("apuntada: avisa", v.apuntado == a1 and v.aviso().begins_with("E / X: coger la azada (3"), v.aviso())
	await foto("azada_aviso")
	await retrato_punto("azada_clavada", a1.global_position + Vector3.UP * 0.5, 0.0, a1.global_position + Vector3(1.6, 0.9, 1.6))
	tecla(KEY_E, true)
	await grabar_lado("coger", 1.0)
	tecla(KEY_E, false)
	comprobar("E: la lleva al hombro", v.azada == a1 and v.montaje.azada.visible and not a1.cuerpo.visible and v.municion() == "Azada: 3 golpes", v.municion())
	comprobar("y ya no se puede coger del mapa", a1.estado == Azada.Estado.OCUPADA and not a1.disponible)
	await foto("azada_camara")
	await retrato_de("azada_hombro", Vector3(-1.3, 1.0, 2.4))
	await retrato_de("azada_hombro_der", Vector3(-2.3, 1.2, -0.6))

	# al aire no gasta
	colocar_sin_soltar(SITIO, 0.0)
	await seg(0.5)
	raton(MOUSE_BUTTON_LEFT, true)
	await grabar_lado("azadazo", 1.1)
	raton(MOUSE_BUTTON_LEFT, false)
	comprobar("clic izq. con azada: azadazo. Al aire no la gasta", dados.size() == 1 and dados[0].is_empty() and a1.quedan == 3, [dados, a1.quedan])

	# esprintar con el secundario
	tecla(KEY_W, true)
	raton(MOUSE_BUTTON_RIGHT, true)
	await seg(1.0)
	comprobar("con azada, clic der.: esprinta", v.esprintando and v.rapidez > 6.3, v.rapidez)
	await grabar_lado("esprintar_azada", 0.5)
	raton(MOUSE_BUTTON_LEFT, true)
	await seg(0.1)
	raton(MOUSE_BUTTON_LEFT, false)
	comprobar("y pega sin pararse", v.accion == "azadazo" and v.rapidez > 5.5, [v.accion, v.rapidez])
	await grabar_lado("azadazo_marcha", 0.6)
	raton(MOUSE_BUTTON_RIGHT, false)
	await pulsar_tecla(KEY_SPACE)
	await seg(0.2)
	await pulsar_tecla(KEY_SPACE)
	await grabar_lado("voltereta_azada", 0.7)
	tecla(KEY_W, false)
	await seg(1.0)

	# al lobo: aturdido y le quita 15
	var lobo: Lobo = (load("res://personajes/lobo/lobo.tscn") as PackedScene).instantiate()
	lobo.controlable = false
	juego.add_child(lobo)
	colocar_sin_soltar(SITIO, 0.0)
	lobo.recolocar(Transform3D(Basis.IDENTITY, SITIO + Vector3(0, 0, 1.5)))
	lobo.modelo.rotation.y = PI
	await seg(0.6)
	dados.clear()
	raton(MOUSE_BUTTON_LEFT, true)
	await grabar_lado("azadazo_lobo", 0.6, lobo)
	raton(MOUSE_BUTTON_LEFT, false)
	comprobar("al lobo: aturdido y le quita 15", dados == [[lobo]] and lobo.esta_aturdido() and is_equal_approx(lobo.vida, lobo.vida_maxima - v.danio_azada), [dados, lobo.vida])
	comprobar("gasta un golpe", a1.quedan == 2 and v.municion() == "Azada: 2 golpes", v.municion())
	await seg(0.8)
	comprobar("a 1,1 s sigue aturdido", lobo.esta_aturdido())
	await seg(0.6)
	comprobar("pasado su tiempo, ya no", not lobo.esta_aturdido())
	lobo.queue_free()

	# soltarla y volver a cogerla: conserva los golpes
	await seg(0.4)
	await pulsar_tecla(KEY_E)
	await seg(0.2)
	comprobar("E con ella en la mano: la suelta delante, con 2 golpes", v.azada == null and a1.estado == Azada.Estado.LIBRE and a1.quedan == 2
		and a1.global_position.distance_to(v.global_position) < 0.8 and absf(a1.global_position.y) < 0.02, a1.global_position)
	await retrato_de("azada_soltada", Vector3(-1.8, 1.0, 2.0))
	raton(MOUSE_BUTTON_LEFT, true)
	await seg(0.3)
	raton(MOUSE_BUTTON_LEFT, false)
	comprobar("sin azada no pega", v.accion == "" and dados.size() == 1)
	v.coger(a1)
	await seg(1.0)
	comprobar("la vuelve a coger", v.azada == a1 and a1.quedan == 2)

	# dos más al sparring, con mando, y se rompe
	sparring.danio = 0.0
	a1.reaparece_en = 1.5
	for i in 2:
		colocar_sin_soltar(sparring.global_position + Vector3(0, 0, -1.4), 0.0)
		await seg(0.3)
		var antes := sparring.vida
		eje(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		await seg(0.06)
		eje(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		await seg(0.4)
		comprobar("RT: sparring aturdido y con 15 menos (%d)" % (i + 1), sparring.esta_aturdido() and is_equal_approx(sparring.vida, antes - v.danio_azada), [antes, sparring.vida, dados.size()])
		await seg(0.7)
	comprobar("al tercer golpe se rompe", v.azada == null and not v.montaje.azada.visible and a1.estado == Azada.Estado.ROTA and v.municion() == "", a1.estado)
	await seg(1.6)
	comprobar("y reaparece entera en su sitio", a1.estado == Azada.Estado.LIBRE and a1.quedan == 3 and a1.global_position.distance_to(sitio) < 0.01, [a1.estado, a1.global_position])
	sparring.danio = 20.0

	# reiniciar con ella en la mano
	colocar(sitio + Vector3(0, 0, -1.0), 0.0)
	await seg(0.4)
	v.coger(a1)
	await seg(1.0)
	await pulsar_tecla(KEY_BACKSPACE)
	await seg(0.5)
	comprobar("Retroceso: él al inicio y la azada en su sitio", v.azada == null and v.global_position.length() < 0.2
		and a1.estado == Azada.Estado.LIBRE and a1.global_position.distance_to(sitio) < 0.01, [v.global_position, a1.global_position])


func _golpes() -> void:
	colocar(SITIO, 0.0)
	await seg(0.6)
	v.aturdir(1.5)
	await seg(0.4)
	comprobar("aturdido: su animación, y no se mueve", v.estado_anim == &"aturdido" and v.esta_aturdido())
	await grabar_lado("aturdido", 0.6)
	await seg(0.8)
	comprobar("y se le pasa", v.estado_anim == &"suelo")
	colocar(a1.global_position + Vector3(0, 0, -1.0), 0.0)
	await seg(0.4)
	v.coger(a1)
	await seg(1.0)
	v.recibir_golpe(120.0, Vector3(0, 0, -4))
	comprobar("a 0: derribado", v.esta_derribado() and v.vida == 0.0)
	await grabar_lado("derribo", 3.1)
	comprobar("suelta la azada al caer", v.azada == null and a1.estado == Azada.Estado.LIBRE, a1.estado)
	comprobar("se levanta con la vida llena", not v.esta_derribado() and v.vida == 100.0)
	await grabar_lado("levantarse", 1.6)
	comprobar("y vuelve a estar en pie", v._levantandose < 0.0 and not v._bloqueado())

	# elegir a otro con la azada en la mano
	v.coger(a1)
	await seg(1.0)
	comprobar("otra vez con azada", v.azada == a1)
	await boton(JOY_BUTTON_START)
	await boton(JOY_BUTTON_DPAD_UP)
	await boton(JOY_BUTTON_A)
	await seg(0.6)
	comprobar("al elegir a otro, la azada queda en el mapa", juego.personaje is PapaNoel and a1.estado == Azada.Estado.LIBRE and a1.cuerpo.visible, a1.estado)
	comprobar("que no puede usarla", not a1.usable(juego.personaje) and a1.texto_de_uso(juego.personaje) == "Azada (solo la usa el elfo)")


# --- ayudas ---------------------------------------------------------------------------------------------------------

func colocar(donde: Vector3, giro: float) -> void:
	v.recolocar(Transform3D(Basis.IDENTITY, donde))
	v.modelo.rotation.y = giro
	mirar(giro, -0.12)


# sin recolocar(), que devuelve la azada a su sitio
func colocar_sin_soltar(donde: Vector3, giro: float) -> void:
	v.global_position = donde
	v.velocity = Vector3.ZERO
	v.estamina = 100.0
	v.modelo.rotation.y = giro
	v.reset_physics_interpolation()
	mirar(giro, -0.12)


func _malla(nombre: String) -> MeshInstance3D:
	return v.modelo.find_child("Elfo_" + nombre, true, false)


# el hueso como se ve, con la física (get_bone_global_pose da la pose de la animación, sin ella)
func _pintado(nombre: String) -> Transform3D:
	if not sujetos.has(nombre):
		var s := BoneAttachment3D.new()
		s.bone_name = nombre
		v.montaje.esqueleto.add_child(s)
		sujetos[nombre] = s
	return (sujetos[nombre] as BoneAttachment3D).global_transform


# el hueso visto desde donde nace su cadena, como se ve o (quieto) como lo trae el modelo
func _respecto_al_padre(nombre: String, quieto := false) -> Vector3:
	var sk: Skeleton3D = v.montaje.esqueleto
	var b := sk.find_bone(nombre)
	var padre := b
	while sk.get_bone_name(padre).begins_with(nombre.get_slice("_", 0)):
		padre = sk.get_bone_parent(padre)
	if quieto:
		return (sk.get_bone_global_rest(padre).affine_inverse() * sk.get_bone_global_rest(b)).origin
	return (_pintado(sk.get_bone_name(padre)).affine_inverse() * _pintado(nombre)).origin


# el brazo izquierdo, lejos de su reposo (en pose T, horizontal): está animado
func _brazo_bajado() -> bool:
	var sk: Skeleton3D = v.montaje.esqueleto
	var b := sk.find_bone("LeftUpperArm")
	return sk.get_bone_pose_rotation(b).angle_to(sk.get_bone_rest(b).basis.get_rotation_quaternion()) > 0.6


## Espera "s" segundos guardando una foto cada 4 cuadros (15 por segundo) desde una cámara que lo sigue de lado (o que
## encuadra también a "otro"). En alto[0] deja lo más que ha subido.
func grabar_lado(seccion: String, s: float, otro: Node3D = null, alto := [0.0]) -> void:
	var otra := Camera3D.new()
	add_child(otra)
	otra.fov = 40.0
	var antes := get_viewport().get_camera_3d()
	otra.make_current()
	var n := 0
	var giro := v.modelo.rotation.y
	for i in maxi(1, roundi(s * 60.0)):
		var centro := v.global_position + Vector3.UP * 0.8
		if otro:
			centro = centro.lerp(otro.global_position + Vector3.UP * 0.9, 0.5)
		otra.look_at_from_position(centro + Basis(Vector3.UP, giro) * Vector3(-3.6, 0.35, 1.2 if otro == null else 0.2), centro, Vector3.UP)
		if i % 4 == 0:
			await foto("%s_%03d" % [seccion, n])
			n += 1
		await get_tree().physics_frame
		alto[0] = maxf(alto[0], v.global_position.y)
	antes.make_current()
	otra.queue_free()


## Foto desde otra cámara, colocada respecto al modelo (+Z delante).
func retrato_de(nombre: String, desde: Vector3) -> void:
	await retrato_punto(nombre, v.global_position + Vector3.UP * 0.78, 0.0,
		v.global_position + Basis(Vector3.UP, v.modelo.rotation.y) * desde)


## Foto de cerca de un punto (desde delante, a "lejos" m) o desde "camara".
func retrato_punto(nombre: String, punto: Vector3, lejos := 1.6, camara := Vector3.INF) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var otra := Camera3D.new()
	add_child(otra)
	otra.fov = 38.0
	if camara == Vector3.INF:
		camara = punto + Basis(Vector3.UP, v.modelo.rotation.y) * Vector3(-0.5, 0.15, 1.0).normalized() * lejos
	otra.look_at_from_position(camara, punto, Vector3.UP)
	var antes := get_viewport().get_camera_3d()
	otra.make_current()
	await get_tree().process_frame
	await foto(nombre)
	antes.make_current()
	otra.queue_free()
