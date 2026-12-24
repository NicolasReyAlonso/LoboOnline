extends "res://pruebas/entorno_lobo/entorno_lobo.gd"
## La mansión de Navidad: 21 salas en cinco alturas alrededor de un atrio con el árbol gigante. Se juega dentro; lo de fuera es
## decorado. Cómo se lee la casa: canto de latón, ahí uno se puede subir o agarrar; terciopelo rojo, se mueve (objetos/plataforma);
## friso dorado tallado, cornisa por la que se va colgado; hielo, el tramo de la espiral al que solo llega el elfo desde la galería
## (nadie se agarra a él: grupo "sin_agarre").
## La luz de la casa va horneada (luz.gdshaderinc) y cambia con la hora (ciclo_mansion.gd, nodo CicloDia): las lámparas de "Luces" solo alumbran a los personajes y a lo que no es de la casa.
## La escena la escribe lobo-characters/mapa/mansion/a_godot.py: si se cambia a mano, no volver a generarla.

## Donde se enseña al personaje al elegirlo por primera vez: en medio del vestíbulo. En la entrada (Inicio) la cámara, que
## le mira de frente, queda contra la puerta.
const ESCAPARATE := Vector3(0.0, 0.05, 8.2)
## Los objetos al azar: cuántos (nodo Reparto) y dónde pueden salir (sitios.tscn). Va aparte para que volver a generar
## mansion.tscn no se lo lleve por delante.
const OBJETOS := preload("res://mapas/mansion/objetos.tscn")
## Las puertas de las salas (objetos/puerta). Las escaleras no llevan. La escena la escribe lobo-characters/mapa/mansion/puertas.py.
const PUERTAS := preload("res://mapas/mansion/puertas.tscn")

## La campana de votar: el borde de abajo, sobre la plataforma de lo alto de la torre del reloj, y lo que mide hasta donde cuelga.
const CAMPANA := preload("res://mapas/mansion/modelos/c_campana.glb")
const CAMPANA_BAJO_MARCA := 0.5
const CAMPANA_ALTO := 0.9
const DEBAJO := 0.1                     # del borde al nodo CampanaTorre: así llega la azada desde la plataforma
const Zonas := preload("res://mapas/mansion/zonas.gd")
## El árbol del atrio (plano.py): radio de la copa por abajo, de qué altura a cuál va, y la espiral que lo rodea.
const COPA := 4.4
const COPA_DESDE := 1.2
const COPA_HASTA := 20.5
const ESPIRAL_DESDE := 1.0
const ESPIRAL_VUELTA := 4.0
const PISOS: Array[String] = ["Sótano", "Planta baja", "Primer piso", "Segundo piso", "Ático"]
const PLANO_LADO := 50.0                ## m de lado que salen en cada plano
const Ciclo := preload("res://mapas/mansion/ciclo_mansion.gd")

var reparto: Reparto


func _ready() -> void:
	var ciclo := Ciclo.new()
	ciclo.name = "CicloDia"               # donde lo buscan las reglas de la partida, y con el mismo nombre en todos los equipos
	add_child(ciclo)
	var objetos := OBJETOS.instantiate()
	add_child(objetos)
	reparto = objetos.get_node(^"Reparto")
	_poner_puertas()
	_colgar_campana()
	Ambiente.poner(self, ciclo)          # el viento de fuera y la música de día y de noche
	super()


## Por dónde se aparece en una partida en red (PartidaRed): los nodos de "Entradas", en objetos.tscn; la primera es la puerta de
## la casa. Cada una mira hacia su -Z, y los que aparecen por ella, en filas de tres hacia atrás.
func entradas() -> Array[Transform3D]:
	var r: Array[Transform3D] = []
	for n: Node3D in get_node(^"Objetos/Entradas").get_children():
		r.append(n.global_transform)
	return r


## Dónde aparece la estrella que da una vida de más (Objetivos): en lo alto del observatorio.
func sitio_estrella() -> Vector3:
	return (get_node(^"Marcas/Estrella") as Node3D).global_position


## El árbol en el que se cuelgan los adornos (Objetivos), con sitio para "cuantos": repartidos de abajo arriba por los huecos
## que deja la espiral, para que se vean y no la atraviesen.
func arbol_adornos(cuantos: int) -> Dictionary:
	var sitios := PackedVector3Array()
	for i in cuantos:
		var y := lerpf(2.0, 13.0, (i + 0.5) / cuantos)
		# en la espiral, el ángulo 0 es el sur (+Z) y sube hacia el oeste: a esta altura, la tabla está en este
		var tabla := (y - ESPIRAL_DESDE) / ESPIRAL_VUELTA * TAU
		var ang := tabla + PI + (i % 3 - 1) * 0.7             # al otro lado: a media vuelta de altura de las tablas de arriba y de abajo
		var r := COPA * (1.0 - (y - COPA_DESDE) / (COPA_HASTA - COPA_DESDE)) + 0.2
		sitios.append(Vector3(-sin(ang) * r, y, cos(ang) * r))
	return {"nodo": get_node(^"Arbol"), "radio": COPA, "cerca": 6.0, "sitios": sitios,
		"sin_tapar": [get_node(^"Arbol"), get_node(^"Espiral")]}


## La malla por la que andan los bots (NavBots): solo la casa y su entrada, y fina, para que suba por las rampas a todos los pisos.
func malla_bots(malla: NavigationMesh) -> void:
	malla.cell_size = 0.125
	malla.cell_height = 0.1
	malla.agent_radius = 0.5
	malla.agent_height = 1.9
	malla.agent_max_climb = 0.2
	malla.filter_baking_aabb = AABB(Vector3(-26.0, -5.6, -22.0), Vector3(52.0, 27.0, 46.0))


## Los planos de cada piso para el minimapa (Minimapa). Los hace pruebas/automaticas/planos_mansion.tscn: hay que repetirlos si
## cambia la casa.
func pisos_minimapa() -> Dictionary:
	var pisos := []
	for i in PISOS.size():
		pisos.append({"desde": -5.0 + i * 5.0 - 1.0, "nombre": PISOS[i], "plano": load("res://mapas/mansion/minimapa/piso_%d.webp" % i)})
	return {"area": PLANO_LADO, "centro": Vector2.ZERO, "pisos": pisos}


func _poner_puertas() -> void:
	var puertas := PUERTAS.instantiate()
	add_child(puertas)
	for n: Puerta in puertas.get_children():
		(get_node(^"Arte") as Zonas).apuntar_a_varias(n, n.get_meta(&"zonas"))
		for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _colgar_campana() -> void:
	var campana := CampanaTorre.new()
	campana.name = "Campana"
	campana.position = (get_node(^"Marcas/Campana") as Node3D).position + Vector3.DOWN * (CAMPANA_BAJO_MARCA + DEBAJO)
	add_child(campana)
	campana.collision_layer = 0           # no estorba: a su plataforma se llega saltando desde el péndulo, y los lobos se darían con ella (los golpes le llegan igual)
	campana.cuerpo = Node3D.new()
	campana.cuerpo.name = "Pivote"
	campana.cuerpo.position.y = CAMPANA_ALTO + DEBAJO
	campana.add_child(campana.cuerpo)
	var modelo := CAMPANA.instantiate() as Node3D
	modelo.position.y = -CAMPANA_ALTO
	campana.cuerpo.add_child(modelo)
	(get_node(^"Arte") as Zonas).apuntar(modelo, "19")


func abrir_menu() -> void:
	if jugando == null:
		_sitio.origin = ESCAPARATE
	super()


## La primera vez se entra por la puerta mirando al árbol (en el menú se le ve de frente, con el árbol detrás).
func jugar(ficha: FichaPersonaje) -> void:
	if jugando == null:
		_mostrar(ficha)
		personaje.recolocar(inicio.global_transform)
		personaje.modelo.rotation.y = PI
		camara.seguir(personaje, ficha.camara_altura, ficha.camara_distancia)
	super(ficha)


func _reiniciar() -> void:
	super()
	if partida_red:
		return
	get_tree().call_group(&"puertas", &"reponer")
	personaje.modelo.rotation.y = PI
	camara.detras(PI)
	reparto.repartir()
