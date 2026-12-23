class_name Hallazgo
extends Interactuable
## Un objeto de los que aparecen al azar por las casas y se recogen con E / X: la poción de vitalidad (para quien tenga la
## habilidad &"pociones" o &"beber": la bruja, Papá Noel y Baltasar), la de veneno (&"pociones": la bruja), la carta suelta (&"cartas": la vidente; una al azar del Mazo), la vela
## (&"cartas" o &"vela": la vidente y Papá Noel), el haz de flechas (&"flechas": Cupido) y los paquetes de munición
## (&"armas": el cazador; una caja de cartuchos para la escopeta o de balas para el rifle) y, en partida, los adornos del
## árbol de la plaza (&"adorno": cualquiera menos los lobos, de uno en uno; ver Objetivos). Los lobos no recogen nada de eso,
## pero lo rompen de un zarpazo (recibir_golpe). Quien lo recoge decide si le cabe
## (Personaje.puede_recoger / recoger). Dónde aparecen lo decide el mapa (mapas/pueblo/reparto.gd).
##
## Los premios de los escondites (Reparto.premios) los coge cualquiera y no delatan: la taza de chocolate caliente
## (&"chocolate": cura del todo y quita el veneno, también a los lobos; se bebe al cogerla y con toda la vida no se puede), el
## racimo (&"racimo": tres adornos que se llevan de una vez; los lobos no) y otra estrella (&"estrella": una vida de más, como la
## del mirador; no se rompe). Los dos últimos, solo en partida.

signal recogido(cual: Hallazgo, quien: Personaje)

const TIPOS := {
	&"vitalidad": {"nombre": "poción de vitalidad", "habilidad": [&"pociones", &"beber"], "de": "la bruja, Papá Noel y Baltasar",
		"solo": "solo la recogen", "color": Color(0.25, 0.55, 1.0),
		"modelo": "res://personajes/bruja/modelo/pocion_azul.glb", "alto": 0.05, "escala": 1.6},
	&"veneno": {"nombre": "poción de veneno", "habilidad": &"pociones", "de": "la bruja", "color": Color(0.36, 0.85, 0.20),
		"modelo": "res://personajes/bruja/modelo/pocion_verde.glb", "alto": 0.05, "escala": 1.6, "lleno": "No caben más pociones de veneno"},
	&"carta": {"nombre": "carta", "habilidad": &"cartas", "de": "la vidente", "color": Color(0.70, 0.40, 1.0),
		"modelo": "res://personajes/vidente/modelo/carta.glb", "alto": 0.12, "escala": 2.2, "lleno": "Ya llevas 10 cartas"},
	&"vela": {"nombre": "vela", "habilidad": [&"cartas", &"vela"], "de": "la vidente y Papá Noel", "solo": "solo la recogen",
		"color": Color(1.0, 0.65, 0.25),
		"modelo": "res://personajes/vidente/modelo/vela.glb", "alto": 0.0, "escala": 1.6},
	&"flechas": {"nombre": "haz de flechas", "habilidad": &"flechas", "de": "Cupido", "color": Color(1.0, 0.40, 0.65),
		"modelo": "res://personajes/cupido/modelo/flecha.glb", "alto": 0.12, "escala": 1.0, "copias": 5, "largo": 0.566,
		"recoger": "el haz de flechas", "solo": "solo las recoge", "lleno": "El carcaj está lleno"},
	&"cartuchos": {"nombre": "caja de cartuchos", "habilidad": &"armas", "de": "el cazador", "color": Color(1.0, 0.42, 0.30),
		"municion": "cartuchos", "alto": 0.0, "escala": 2.6, "lleno": "No caben más cartuchos"},
	&"balas": {"nombre": "caja de balas", "habilidad": &"armas", "de": "el cazador", "color": Color(1.0, 0.80, 0.35),
		"municion": "balas", "alto": 0.0, "escala": 2.6, "lleno": "No caben más balas"},
	&"adorno": {"nombre": "adorno", "adorno": true, "color": Color(1.0, 0.82, 0.30), "alto": 0.12, "escala": 1.0},
	&"racimo": {"nombre": "racimo de adornos", "adorno": true, "cuantos": 3, "color": Color(1.0, 0.82, 0.30), "alto": 0.16, "escala": 1.0},
	&"estrella": {"nombre": "estrella", "color": Objetivos.ORO, "alto": 0.45, "escala": 1.0},
	&"chocolate": {"nombre": "taza de chocolate caliente", "color": Color(1.0, 0.62, 0.35), "alto": 0.0, "escala": 2.4},
}
const CARTON := Color(0.62, 0.45, 0.28)
const LATON := Color(0.86, 0.68, 0.30)
const COBRE := Color(0.78, 0.45, 0.25)
const ROJO_CARTUCHO := Color(0.72, 0.12, 0.10)

const LOZA := Color(0.80, 0.10, 0.12)
const NATA := Color(0.97, 0.93, 0.86)
const CACAO := Color(0.23, 0.10, 0.05)

static var _cajas := {}                # "cartuchos" / "balas" / "taza" -> su malla

@export var tipo: StringName = &"vitalidad"

var _cuerpo: Node3D
var _t := randf() * TAU
var _color := Color.WHITE              # el de la bola (adornos)


func _ready() -> void:
	add_to_group(&"hallazgos")
	add_to_group(&"rompibles")             # los lobos no los recogen, pero los rompen de un zarpazo (Reparto)
	cerca = 1.9
	var d: Dictionary = TIPOS[tipo]
	if d.has("adorno"):                    # cada uno de un color, el mismo en todos los equipos (va por el nombre)
		_color = Objetivos.COLORES_ADORNO[absi(hash(String(name))) % Objetivos.COLORES_ADORNO.size()]
		d = d.duplicate()
		d.color = _color
	_cuerpo = _modelo(d)
	_cuerpo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cuerpo.scale = Vector3.ONE * d.escala
	Toon.vestir(_cuerpo)
	add_child(_cuerpo)
	var forma := CollisionShape3D.new()
	var bola := SphereShape3D.new()
	bola.radius = 0.28
	forma.shape = bola
	forma.position.y = 0.15
	add_child(forma)
	add_child(_halo(d.color))


# el modelo, o varios cruzados en abanico (las flechas: el origen está en la cola, se centran para que giren por el medio)
func _modelo(d: Dictionary) -> Node3D:
	if d.has("municion"):
		return Hallazgo.caja_municion(d.municion)
	if d.has("adorno"):
		return Objetivos.racimo(d.color, d.get("cuantos", 1), 0.14)
	if tipo == &"estrella":
		return Objetivos.icono_estrella(0.6)
	if tipo == &"chocolate":
		return Hallazgo.taza()
	var escena := load(d.modelo) as PackedScene
	if d.get("copias", 1) == 1:
		return escena.instantiate() as Node3D
	var n := Node3D.new()
	for i in int(d.copias):
		var c := escena.instantiate() as Node3D
		var giro := Basis(Vector3.UP, deg_to_rad(lerpf(-40.0, 40.0, i / (d.copias - 1.0)))) * Basis(Vector3.RIGHT, deg_to_rad(-10.0))
		c.transform = Transform3D(giro, giro * Vector3(0, 0, d.largo / 2.0) + Vector3(0, 0.015 * i, 0))
		n.add_child(c)
	return n


## La caja abierta de munición: "cartuchos", los 2 de una recarga de escopeta (rojos, de culote de latón), o "balas", las
## 7 de una recarga de rifle (de latón con la punta de cobre), de pie en su caja de cartón. Hecha a mano: mide unos cm
## (se agranda con "escala"). Es una sola malla con los colores en los vértices: en la mansión hay muchas a la vez.
static func caja_municion(cual: String) -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "Caja_" + cual
	var mi := MeshInstance3D.new()
	mi.name = "Caja"
	if not _cajas.has(cual):
		_cajas[cual] = _malla_de_caja(cual == "cartuchos")
	mi.mesh = _cajas[cual]
	raiz.add_child(mi)
	return raiz


static func _malla_de_caja(es_escopeta: bool) -> ArrayMesh:
	var filas := [2] if es_escopeta else [4, 3]
	var radio := 0.0105 if es_escopeta else 0.0058
	var paso := radio * 2.25
	var hondo := filas.size() * paso + 0.008
	var ancho: float = int(filas.max()) * paso + 0.008
	var alto := 0.032 if es_escopeta else 0.026
	var piezas := []                       # [malla, dónde, color]
	var bm := BoxMesh.new()
	bm.size = Vector3(ancho, alto, hondo)
	piezas.append([bm, Transform3D(Basis.IDENTITY, Vector3(0, alto / 2.0, 0)), CARTON])
	var tm := BoxMesh.new()                # la tapa, abierta hacia atrás
	tm.size = Vector3(ancho, 0.003, hondo)
	piezas.append([tm, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-70.0)), Vector3(0, alto + hondo / 2.0 * 0.34, -hondo / 2.0 - 0.012)), CARTON])
	for f in filas.size():
		var n: int = filas[f]
		for k in n:
			var x := (k - (n - 1) / 2.0) * paso
			var z := (f - (filas.size() - 1) / 2.0) * paso
			_cartucho(piezas, es_escopeta, radio, Vector3(x, 0.004, z))
	return _unir(piezas)


# una sola malla con todas las piezas ([malla, dónde, color]), con el color en los vértices
static func _unir(piezas: Array) -> ArrayMesh:
	var puntos := PackedVector3Array()
	var normales := PackedVector3Array()
	var colores := PackedColorArray()
	var indices := PackedInt32Array()
	for pieza: Array in piezas:
		var d: Array = (pieza[0] as PrimitiveMesh).get_mesh_arrays()
		var t: Transform3D = pieza[1]
		var primero := puntos.size()
		for v: Vector3 in d[Mesh.ARRAY_VERTEX]:
			puntos.append(t * v)
			colores.append((pieza[2] as Color).srgb_to_linear())
		for v: Vector3 in d[Mesh.ARRAY_NORMAL]:
			normales.append(t.basis * v)
		for i: int in d[Mesh.ARRAY_INDEX]:
			indices.append(primero + i)
	var todo := []
	todo.resize(Mesh.ARRAY_MAX)
	todo[Mesh.ARRAY_VERTEX] = puntos
	todo[Mesh.ARRAY_NORMAL] = normales
	todo[Mesh.ARRAY_COLOR] = colores
	todo[Mesh.ARRAY_INDEX] = indices
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, todo)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.6
	malla.surface_set_material(0, m)
	return malla


## La taza de chocolate caliente: roja con una cenefa de nata, el chocolate con sus nubes y un bastón de caramelo. También es
## una sola malla y mide unos cm.
static func taza() -> Node3D:
	if not _cajas.has("taza"):
		var piezas := []
		_disco(piezas, 0.036, 0.042, 0.012, 0.0, LOZA)
		_disco(piezas, 0.042, 0.044, 0.030, 0.012, LOZA)
		_disco(piezas, 0.0455, 0.0455, 0.014, 0.042, NATA)
		_disco(piezas, 0.044, 0.045, 0.024, 0.056, LOZA)
		_disco(piezas, 0.0465, 0.0465, 0.005, 0.080, NATA)
		_disco(piezas, 0.040, 0.040, 0.002, 0.0845, CACAO)
		var asa := TorusMesh.new()
		asa.inner_radius = 0.017
		asa.outer_radius = 0.028
		asa.rings = 16
		asa.ring_segments = 8
		piezas.append([asa, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.058, 0.046, 0.0)), LOZA])
		for nube: Vector3 in [Vector3(0.012, 0.091, 0.016), Vector3(-0.004, 0.090, -0.018), Vector3(0.022, 0.090, -0.008)]:
			var bm := BoxMesh.new()
			bm.size = Vector3(0.015, 0.012, 0.015)
			piezas.append([bm, Transform3D(Basis.from_euler(Vector3(0.2, nube.x * 90.0, 0.15)), nube), NATA])
		# el bastón: un palo inclinado que acaba en gancho, a rayas
		var camino: Array[Vector3] = []
		for i in 7:
			camino.append(Vector3(-0.012, 0.075, 0.010).lerp(Vector3(-0.034, 0.142, 0.010), i / 6.0))
		for i in range(1, 8):
			var a := PI * i / 7.0
			camino.append(Vector3(-0.034 - 0.014 * (1.0 - cos(a)), 0.142 + 0.016 * sin(a), 0.010))
		for i in camino.size() - 1:
			var v := camino[i + 1] - camino[i]
			var palo := CylinderMesh.new()
			palo.top_radius = 0.0052
			palo.bottom_radius = 0.0052
			palo.height = v.length() * 1.12
			palo.radial_segments = 8
			palo.rings = 1
			piezas.append([palo, Transform3D(Basis(Quaternion(Vector3.UP, v.normalized())), (camino[i] + camino[i + 1]) / 2.0),
				LOZA if i % 2 else NATA])
		_cajas["taza"] = _unir(piezas)
	var raiz := Node3D.new()
	raiz.name = "Taza"
	var mi := MeshInstance3D.new()
	mi.mesh = _cajas["taza"]
	raiz.add_child(mi)
	return raiz


static func _disco(piezas: Array, abajo: float, arriba: float, alto: float, y: float, color: Color) -> void:
	var cm := CylinderMesh.new()
	cm.bottom_radius = abajo
	cm.top_radius = arriba
	cm.height = alto
	cm.radial_segments = 20
	cm.rings = 1
	piezas.append([cm, Transform3D(Basis.IDENTITY, Vector3.UP * (y + alto / 2.0)), color])


static func _cartucho(piezas: Array, escopeta: bool, radio: float, en: Vector3) -> void:
	var partes: Array = [[0.018, LATON, radio * 1.06], [0.050, ROJO_CARTUCHO, radio]] if escopeta \
		else [[0.040, LATON, radio], [0.014, COBRE, radio * 0.55]]
	var y := 0.0
	for i in partes.size():
		var parte: Array = partes[i]
		var largo: float = parte[0]
		var cm := CylinderMesh.new()
		cm.height = largo
		cm.bottom_radius = parte[2] if i == 0 or escopeta else radio
		cm.top_radius = parte[2]
		cm.radial_segments = 10
		cm.rings = 1
		piezas.append([cm, Transform3D(Basis.IDENTITY, en + Vector3.UP * (y + largo / 2.0)), parte[1]])
		y += largo


# un brillo suave de cara a la cámara, para que se vea desde la puerta
func _halo(color: Color) -> MeshInstance3D:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(color, 0.55), Color(color, 0.16), Color(color, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = tex
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.75
	q.material = m
	var n := MeshInstance3D.new()
	n.mesh = q
	n.position.y = 0.15
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func _process(delta: float) -> void:
	_t += delta
	_cuerpo.position.y = TIPOS[tipo].alto * TIPOS[tipo].escala + 0.05 + 0.03 * sin(_t * 2.0)
	_cuerpo.rotation.y = _t * 0.8


func texto_de_uso(quien: Personaje) -> String:
	var d: Dictionary = TIPOS[tipo]
	if tipo == &"chocolate":
		return "E / X: beber el chocolate caliente (te cura del todo)" if usable(quien) else "Chocolate caliente: ya tienes toda la vida"
	if tipo == &"estrella":
		return "E / X: coger la estrella (una vida de más)" if usable(quien) else "Ya llevas una estrella"
	if d.has("adorno"):
		var o := Objetivos.de(self)
		var varios := int(d.get("cuantos", 1))
		if Objetivos.es_lobo(quien):
			return "%s para el árbol (de un zarpazo, se rompe)" % ("Un adorno" if varios == 1 else "Un racimo de %d adornos" % varios)
		if o and o.con_adorno.has(quien):
			return "Ya llevas un adorno: cuélgalo en el árbol %s" % Red.mapa().del_arbol
		if o == null:
			return ""
		return ("E / X: coger el adorno (para el árbol %s)" if varios == 1 else "E / X: coger el racimo (vale por " + str(varios)
			+ " adornos en el árbol %s)") % Red.mapa().del_arbol
	if quien is Lobo:
		return "%s (de un zarpazo, se rompe)" % (String(d.nombre).left(1).to_upper() + String(d.nombre).substr(1))
	if not _es_de(quien):
		return "%s (%s %s)" % [String(d.nombre).left(1).to_upper() + String(d.nombre).substr(1), d.get("solo", "solo la recoge"), d.de]
	if not quien.puede_recoger(tipo):
		return d.get("lleno", "No caben más pociones" if tipo == &"vitalidad" else "Ya la llevas")
	return "E / X: recoger " + d.get("recoger", "la " + d.nombre)


func usable(quien: Personaje) -> bool:
	return _puede(quien) if es_de_todos() else _es_de(quien) and quien.puede_recoger(tipo)


## ¿Lo coge cualquiera, sea del rol que sea? (los adornos y los premios de los escondites)
func es_de_todos() -> bool:
	return not TIPOS[tipo].has("habilidad")


# lo que es de todos, ¿lo puede coger ahora "quien"?
func _puede(quien: Personaje) -> bool:
	if tipo == &"chocolate":
		return not quien.muerto and not quien.esta_derribado() and quien.vida < quien.vida_maxima
	var o := Objetivos.de(self)
	if o == null:
		return false
	return o.puede_coger_estrella(quien) if tipo == &"estrella" else o.puede_coger_adorno(quien)


# ¿tiene la habilidad (o una de las habilidades) para recogerlo?
func _es_de(quien: Personaje) -> bool:
	var h: Variant = TIPOS[tipo].habilidad
	return (h as Array).any(quien.tiene) if h is Array else quien.tiene(h)


func usar(quien: Personaje) -> void:
	if tipo == &"chocolate":
		_beberse(quien)
		return
	if es_de_todos():
		var o := Objetivos.de(self)
		if o and _puede(quien):
			if tipo == &"estrella":
				o.coger_estrella(quien, false)
			else:
				o.coger_adorno(quien, _color, TIPOS[tipo].get("cuantos", 1))
				Sonidos.tocar(&"recoger", global_position + Vector3.UP * 0.3, -3.0)
			recogido.emit(self, quien)
			queue_free()
		return
	if quien.recoger(tipo):
		recogido.emit(self, quien)
		var son := {&"vitalidad": &"recoger_pocion", &"veneno": &"recoger_pocion", &"flechas": &"recoger_flechas",
			&"cartuchos": &"cartucho", &"balas": &"cartucho"}.get(tipo, &"recoger") as StringName
		Sonidos.tocar(son, global_position + Vector3.UP * 0.3, -3.0)
		queue_free()


# (en red, en todos: ya lo ha decidido el servidor) la vida la pone el servidor; los demás, el sonido y las chispas
func _beberse(quien: Personaje) -> void:
	quien.recibir_efecto(&"quitar_veneno", [])
	quien.curar(quien.vida_maxima)
	quien.sonar(&"beber", Vector3.INF, -4.0, false, true)
	quien.sonar(&"curar", Vector3.INF, -3.0, false, true)
	Efectos.chispazo(get_parent(), quien.global_position + Vector3.UP * 1.2, Vector3.UP, TIPOS[tipo].color, "Chocolate", 1.0)
	recogido.emit(self, quien)
	queue_free()


func libre_en_red(quien: Personaje) -> bool:
	return not is_queued_for_deletion() and (_puede(quien) if es_de_todos() else quien.puede_recoger(tipo))


## Todo lo que se recoge es de un rol (TIPOS: "habilidad"), menos los adornos y los premios.
func es_habilidad(_quien: Personaje) -> bool:
	return not es_de_todos()


func punto_de_uso() -> Vector3:
	return global_position + Vector3.UP * 0.2


## Un zarpazo de un lobo lo rompe (lo decide el servidor: Red.golpe), menos la estrella; los golpes de los demás no le hacen nada.
func recibir_golpe(_danio: float, _empuje: Vector3, autor: Node = null, _aturde := 0.0) -> void:
	if autor is Lobo and get_parent() is Reparto and tipo != &"estrella" and (not TIPOS[tipo].has("adorno") or Objetivos.es_lobo(autor)):
		(get_parent() as Reparto).romper_cosa(self)


## Se hace añicos: unas chispas de su color donde estaba.
func estallar() -> void:
	Sonidos.tocar(&"hallazgo_roto", global_position + Vector3.UP * 0.3, -1.0)
	var chispas := CPUParticles3D.new()
	chispas.one_shot = true
	chispas.emitting = true
	chispas.amount = 24
	chispas.lifetime = 0.7
	chispas.explosiveness = 1.0
	chispas.direction = Vector3.UP
	chispas.spread = 80.0
	chispas.initial_velocity_min = 1.5
	chispas.initial_velocity_max = 3.5
	chispas.gravity = Vector3(0, -6.0, 0)
	chispas.scale_amount_min = 0.5
	chispas.scale_amount_max = 1.0
	var malla := BoxMesh.new()
	malla.size = Vector3.ONE * 0.05
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = _color if TIPOS[tipo].has("adorno") else TIPOS[tipo].color
	malla.material = mat
	chispas.mesh = malla
	get_parent().add_child(chispas)
	chispas.global_position = global_position + Vector3.UP * 0.15
	chispas.finished.connect(chispas.queue_free)
