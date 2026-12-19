extends Node
## Efectos de sonido (autoload "Sonidos"). Cada efecto es una carpeta de variantes en res://sound/efectos/<origen>/<nombre>/:
## meta/ (hechos con grabaciones del Oculus Audio Pack 01, CC BY 4.0; ver sound/efectos/meta/CREDITOS.md) o sint/
## (sintetizados, nuestros). Si están los de meta/ se usan esos; si no, los sintetizados: quitar los de Meta es borrar esa
## carpeta. Los hace sound/herramientas/hacer_efectos.py, que apunta en sound/efectos/catalogo.json cuántas variantes hay.
##
## Se oyen en 3D (AudioStreamPlayer3D, más flojos cuanto más lejos) en el bus "Efectos". Cada vez sale una variante
## distinta de la anterior, con un poco de tono al azar, para que no suene a máquina. En red no se manda nada: cada equipo
## suena lo que ve pasar (los pasos salen de la animación; saltos, golpes y caídas, de lo que ya llega por la red).

const RAIZ := "res://sound/efectos/"
const ORIGENES: Array[String] = ["meta", "sint"]   ## por orden de preferencia
const MAX_A_LA_VEZ := 48
const BUS := &"Efectos"
const BUS_AMBIENTE := &"Ambiente"         ## el ambiente del mapa (bucle_dia, bucle_noche), para poder bajarlo aparte

## Cuánto llega cada familia (por el principio del nombre): metros a los que suena al volumen de la muestra
## (unit_size) y hasta dónde se oye (max_distance).
const ALCANCE := {"paso": [2.5, 30.0], "aterrizar": [3.0, 40.0], "saltar": [2.0, 25.0], "golpe": [4.0, 50.0],
	"caida_cuerpo": [4.0, 45.0], "agarrar": [2.0, 25.0], "trepar": [2.0, 25.0],
	# tanda 2: lo que hace cada personaje
	"disparo": [10.0, 150.0], "rugido": [6.0, 80.0], "pocion": [4.0, 50.0], "hachazo": [4.0, 45.0],
	"zarpazo": [3.5, 40.0], "bastonazo": [3.5, 40.0], "punetazo": [3.0, 35.0], "parry": [4.0, 45.0],
	"escudo": [3.5, 40.0], "enamorados": [3.0, 35.0], "arco": [3.0, 35.0], "flecha": [2.5, 30.0],
	"carta": [2.0, 25.0], "inspeccion": [1.5, 12.0], "recargar": [2.0, 20.0], "cartucho": [1.5, 15.0],
	"coger": [1.5, 15.0], "beber": [1.5, 15.0], "curar": [2.5, 25.0], "aturdido": [2.0, 25.0],
	# tanda 3: el pueblo
	"puerta": [3.0, 35.0], "campana": [12.0, 160.0], "reja": [4.0, 50.0], "barricada": [4.0, 50.0],
	"hielo": [2.5, 25.0], "recoger": [1.5, 15.0], "hallazgo": [3.0, 35.0], "azada": [3.0, 35.0],
	"reaparecer": [2.0, 20.0], "cama": [1.5, 15.0], "bucle": [2.0, 18.0]}

## El crédito que pide la licencia de los de meta/ (CC BY 4.0). Sale en el menú principal mientras estén (creditos()).
const CREDITO_META := "Efectos de sonido hechos con el «Oculus Audio Pack 01» de Oculus VR, LLC (CC BY 4.0)"

## Lo que ha sonado (para las pruebas): [{nombre, donde, volumen_db, tono, t}]. Solo con registrar = true.
var registrar := false
var registro: Array[Dictionary] = []

var _catalogo := {}
var _variantes := {}            # nombre -> Array[AudioStream] (se cargan la primera vez que suenan)
var _ultima := {}               # nombre -> índice de la última variante
var _sonando := 0


func _ready() -> void:
	for b: StringName in [BUS, BUS_AMBIENTE]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	var f := FileAccess.open(RAIZ + "catalogo.json", FileAccess.READ)
	if f:
		_catalogo = JSON.parse_string(f.get_as_text())


## ¿Hay algún sonido con este nombre?
func hay(nombre: StringName) -> bool:
	return not _cargar(nombre).is_empty()


## Lo que hay que poner en los créditos por los sonidos que lleva el juego ("" si no hace falta nada).
func creditos() -> String:
	for n: String in _catalogo:
		if origen(StringName(n)) == "meta":
			return CREDITO_META
	return ""


## De qué carpeta salen los que suenan con este nombre ("meta", "sint" o "").
func origen(nombre: StringName) -> String:
	var c: Dictionary = _catalogo.get(String(nombre), {})
	for o in ORIGENES:
		if c.has(o) and ResourceLoader.exists(_ruta(o, nombre, 1)):
			return o
	return ""


## Suena "nombre" en "donde" (mundo). volumen_db y tono ajustan la muestra (el peso del personaje, la fuerza del golpe).
## Si se da "sigue", el sonido va pegado a ese nodo mientras suena.
func tocar(nombre: StringName, donde: Vector3, volumen_db := 0.0, tono := 1.0, sigue: Node3D = null) -> void:
	if registrar:
		registro.append({"nombre": nombre, "donde": donde, "volumen_db": volumen_db, "tono": tono,
			"t": float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second})   # tiempo de juego
	var vs := _cargar(nombre)
	if vs.is_empty() or _sonando >= MAX_A_LA_VEZ or not is_inside_tree():
		return
	var i := randi() % vs.size()
	if vs.size() > 1 and i == _ultima.get(nombre, -1):
		i = (i + 1) % vs.size()
	_ultima[nombre] = i
	var p := AudioStreamPlayer3D.new()
	p.stream = vs[i]
	p.bus = BUS
	p.volume_db = volumen_db
	p.pitch_scale = tono * randf_range(0.96, 1.04)
	var a: Array = ALCANCE.get(String(nombre).get_slice("_", 0), [3.0, 35.0])
	if String(nombre).begins_with("caida_cuerpo"):
		a = ALCANCE.caida_cuerpo
	p.unit_size = a[0]
	p.max_distance = a[1]
	p.attenuation_filter_cutoff_hz = 6000.0       # de lejos, más apagado
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	var padre: Node = sigue if sigue and sigue.is_inside_tree() else get_tree().current_scene
	if padre == null:
		padre = get_tree().root
	padre.add_child(p)
	p.global_position = donde
	_sonando += 1
	p.finished.connect(p.queue_free)
	p.tree_exited.connect(_acabado)          # también si se va antes de acabar (con el nodo al que sigue, o la escena)
	p.play()


## Un sonido que se repite sin parar (los "bucle_*") hasta que se quite el que devuelve (queue_free). Con "sigue" suena
## en 3D pegado a ese nodo (el reloj de la torre, el viento de la escoba); sin él, igual en todas partes, en el bus
## "Ambiente" (el ambiente del mapa). null si no hay ese sonido. Empieza por un punto al azar, para que dos iguales no
## suenen a la vez.
func bucle(nombre: StringName, sigue: Node3D = null, volumen_db := 0.0, donde := Vector3.ZERO) -> Node:
	if registrar:
		registro.append({"nombre": nombre, "donde": donde, "volumen_db": volumen_db, "tono": 1.0,
			"t": float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second})
	var vs := _cargar(nombre)
	if vs.is_empty():
		return null
	var s := vs[0] as AudioStream
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	var p: Node
	if sigue:
		var p3 := AudioStreamPlayer3D.new()
		var a: Array = ALCANCE.get(String(nombre).get_slice("_", 0), [3.0, 35.0])
		p3.unit_size = a[0]
		p3.max_distance = a[1]
		p3.attenuation_filter_cutoff_hz = 6000.0
		p3.bus = BUS
		p3.stream = s
		p3.volume_db = volumen_db
		sigue.add_child(p3)
		p3.position = donde
		p = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.bus = BUS_AMBIENTE
		p2.stream = s
		p2.volume_db = volumen_db
		add_child(p2)
		p = p2
	p.play(randf() * s.get_length())
	return p


func _acabado() -> void:
	_sonando -= 1


func _ruta(o: String, nombre: StringName, i: int) -> String:
	return "%s%s/%s/%02d.ogg" % [RAIZ, o, nombre, i]


func _cargar(nombre: StringName) -> Array:
	if _variantes.has(nombre):
		return _variantes[nombre]
	var vs: Array = []
	var o := origen(nombre)
	if o != "":
		for i in int(_catalogo[String(nombre)][o]):
			var s := load(_ruta(o, nombre, i + 1)) as AudioStream
			if s:
				vs.append(s)
	_variantes[nombre] = vs
	return vs
