extends Node
## Ajustes gráficos (autoload "Graficos"). Tres niveles:
##  - ALTA: el juego como se ve en el escritorio. No toca nada: lo que hay en el proyecto y en las escenas.
##  - MEDIA: para móviles. Pinta el 3D a menos resolución (la interfaz sigue a la nativa), sin MSAA, con sombras más
##    baratas, sin brillo (glow), menos césped y nieve.
##  - BAJA: lo mismo, más recortado, para móviles flojos.
## En "Automático" (lo de salida) el escritorio va en ALTA y un móvil (Android, iOS o navegador de móvil) en MEDIA, y
## además la resolución del 3D se ajusta sola a los fotogramas que da el aparato (resolución dinámica).
##
## Y, en el ordenador, la pantalla: en una ventana, en una sin bordes que la ocupa entera, o a pantalla completa. La
## resolución es, en ventana, su tamaño; en las otras dos, a la que se pinta el 3D (la interfaz va siempre a la de la
## pantalla: así se lee igual de bien y no hay que cambiar la del monitor). Mientras no se elige nada, no se toca la ventana.
##
## Se elige en las opciones (Opciones) y se guarda en user://graficos.cfg. Para probar en el escritorio:
##   --wp-movil                simula un móvil (Automático elige MEDIA y resolución dinámica)
##   --wp-graficos=alta|media|baja   fuerza un nivel, sin guardarlo
##   --wp-fps                  enseña los fotogramas por segundo, la resolución del 3D y los dibujados (draw calls)
##
## Lo de las escenas (luces, entorno, césped, nieve) se ajusta al entrar cada nodo en el árbol (node_added), así que
## vale para cualquier mapa y no hay que tocar las escenas. Los recursos compartidos (el Environment) no se modifican: se
## duplican, para que volver a ALTA en la misma sesión deje todo como estaba.

signal pantalla_cambiada                ## el modo de la ventana o su tamaño, también si la cambia el jugador con el ratón

enum Nivel { ALTA, MEDIA, BAJA }

const MODOS: Array[StringName] = [&"auto", &"alta", &"media", &"baja"]
const NOMBRES := {&"auto": "Automático", &"alta": "Alta", &"media": "Media", &"baja": "Baja"}

const PANTALLAS: Array[StringName] = [&"ventana", &"sin_bordes", &"completa"]
const NOMBRES_PANTALLA := {&"ventana": "Ventana", &"sin_bordes": "Ventana sin bordes", &"completa": "Pantalla completa"}
## Los tamaños de ventana que se ofrecen: los que caben en la pantalla con su marco.
const TAMANOS: Array[Vector2i] = [Vector2i(960, 540), Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1280, 800),
	Vector2i(1366, 768), Vector2i(1440, 900), Vector2i(1600, 900), Vector2i(1680, 1050), Vector2i(1920, 1080), Vector2i(1920, 1200),
	Vector2i(2560, 1440), Vector2i(2560, 1600), Vector2i(3440, 1440), Vector2i(3840, 2160)]
## Y los altos a los que se puede pintar el 3D con la pantalla entera (el ancho sale de su forma), además del suyo.
const ALTOS: Array[int] = [540, 720, 900, 1080, 1200, 1440, 1800, 2160]
const MARCO := Vector2i(16, 40)         ## px del marco de la ventana, si aún no se ha visto

## Lo que cambia cada nivel respecto a ALTA. Lo que no está, se queda como en el proyecto.
##   escala        resolución del 3D (1.0 = la de la pantalla)
##   escala_min    hasta dónde baja la resolución dinámica
##   msaa          suavizado de bordes (Viewport.MSAA_*)
##   aniso         filtrado anisotrópico de las texturas (Viewport.ANISOTROPY_*)
##   lod           Viewport.mesh_lod_threshold: más alto, menos triángulos de lejos
##   sombra_tam    lado del atlas de la sombra del sol y la luna (px)
##   sombra_calidad  filtro de las sombras (RenderingServer.SHADOW_QUALITY_*)
##   sombra_dist   m máximos de sombra; sombra_blur: difuminado máximo; sombra_cortes: true = un solo corte (ortogonal)
##   glow          el brillo del entorno
##   cesped_paso   multiplica la separación entre matojos (más: menos césped, y se siembra antes)
##   cesped_vista  multiplica hasta dónde se ve el césped
##   nieve         multiplica los copos
const PERFILES := {
	Nivel.ALTA: {},
	Nivel.MEDIA: {
		"escala": 0.75, "escala_min": 0.55, "msaa": Viewport.MSAA_DISABLED, "aniso": Viewport.ANISOTROPY_2X, "lod": 2.0,
		"sombra_tam": 2048, "sombra_calidad": RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, "sombra_dist": 36.0,
		"sombra_blur": 0.8, "sombra_cortes": true,
		"glow": false, "cesped_paso": 1.5, "cesped_vista": 0.8, "nieve": 0.6,
	},
	Nivel.BAJA: {
		"escala": 0.6, "escala_min": 0.5, "msaa": Viewport.MSAA_DISABLED, "aniso": Viewport.ANISOTROPY_DISABLED, "lod": 4.0,
		"sombra_tam": 1024, "sombra_calidad": RenderingServer.SHADOW_QUALITY_HARD, "sombra_dist": 28.0,
		"sombra_blur": 0.5, "sombra_cortes": true,
		"glow": false, "cesped_paso": 2.0, "cesped_vista": 0.55, "nieve": 0.3,
	},
}

# resolución dinámica
const VENTANA := 1.0                    ## s que se miden antes de decidir
const BAJAR_BAJO := 50.0                ## fps: por debajo, baja la resolución
const SUBIR_DESDE := 57.0               ## fps: por encima (el tope de una pantalla de 60 Hz), prueba a subirla
const PASO_ESCALA := 0.05
const ESPERA_SUBIR := 6.0               ## s sin subir tras bajar; se duplica si al subir se vuelve a bajar (hasta ESPERA_MAX)
const ESPERA_MAX := 60.0

## Lo que se ha elegido: auto, alta, media o baja.
var modo: StringName = &"auto"
## El nivel que se aplica (el elegido, o el que toca en Automático).
var nivel: Nivel = Nivel.ALTA
var mostrar_fps := false
## ventana, sin_bordes o completa.
var pantalla: StringName = &"ventana"
## El alto (px) al que se pinta el 3D con la pantalla entera (0: el suyo) y el tamaño elegido para la ventana (0: el del
## proyecto).
var alto_3d := 0
var tam_ventana := Vector2i.ZERO
## ¿Se puede tocar la ventana? No en las pruebas (cada una se abre con el tamaño que le hace falta).
var toca_ventana := true
var fichero := "user://graficos.cfg"    ## las pruebas ponen otro
## La resolución del 3D de ahora (baja y sube sola con la resolución dinámica).
var escala := 1.0
var dinamica := false

var _perfil: Dictionary = {}
var _original := {}
var _forzado := ""                      # --wp-graficos=
var _movil_forzado := false             # --wp-movil
var _marco := MARCO
var _t := 0.0
var _n := 0
var _espera := 0.0
var _espera_tras_bajar := ESPERA_SUBIR
var _subio_hace := -1.0
var _etiqueta: Label
var _capa: CanvasLayer
var _ultimo_texto := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wp-graficos="):
			_forzado = a.get_slice("=", 1)
		elif a == "--wp-movil":
			_movil_forzado = true
		elif a == "--wp-fps":
			mostrar_fps = true
		elif a.begins_with("--wp-prueba"):
			toca_ventana = false
	for a in OS.get_cmdline_args():
		if a.contains("res://pruebas/"):
			toca_ventana = false
	_guardar_originales()
	_cargar()
	get_tree().node_added.connect(_nodo)
	get_tree().root.size_changed.connect(func() -> void:
		_poner_escala()
		pantalla_cambiada.emit())
	aplicar()
	if pantalla != &"ventana" or tam_ventana != Vector2i.ZERO:
		_poner_ventana()


## ¿Es un móvil (o se simula con --wp-movil)?
func es_movil() -> bool:
	return _movil_forzado or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


## Elige cómo se juega (auto, alta, media o baja), lo guarda (salvo con guardar = false) y lo aplica.
func elegir(nuevo: StringName, guardar := true) -> void:
	if not nuevo in MODOS:
		return
	modo = nuevo
	if guardar:
		_guardar()
	aplicar()


func poner_fps(si: bool) -> void:
	mostrar_fps = si
	_guardar()
	_poner_etiqueta()


## "Automático (Media)", "Alta"...
func texto_modo() -> String:
	if modo == &"auto":
		return "%s (%s)" % [NOMBRES[&"auto"], NOMBRES[_nombre_nivel(nivel)]]
	return NOMBRES[modo]


## Pone el 3D como toca al modo de ahora. Lo de los mapas (luces, entorno...) se ajusta en los que se carguen después.
func aplicar() -> void:
	var elegido: String = _forzado if _forzado in ["alta", "media", "baja"] else String(modo)
	match elegido:
		"alta":
			nivel = Nivel.ALTA
		"media":
			nivel = Nivel.MEDIA
		"baja":
			nivel = Nivel.BAJA
		_:
			nivel = Nivel.MEDIA if es_movil() else Nivel.ALTA
	_perfil = PERFILES[nivel]
	dinamica = nivel != Nivel.ALTA and elegido == "auto"
	_reiniciar_medida()

	var raiz := get_tree().root
	escala = _perfil.get("escala", _original.escala)
	_poner_escala()
	raiz.msaa_3d = _perfil.get("msaa", _original.msaa)
	raiz.anisotropic_filtering_level = _perfil.get("aniso", _original.aniso)
	raiz.mesh_lod_threshold = _perfil.get("lod", _original.lod)
	RenderingServer.directional_shadow_atlas_set_size(_perfil.get("sombra_tam", _original.sombra_tam), _original.sombra_16)
	RenderingServer.directional_soft_shadow_filter_set_quality(_perfil.get("sombra_calidad", _original.sombra_calidad))
	_poner_etiqueta()


# los valores del proyecto, antes de tocar nada: es a lo que se vuelve en ALTA
func _guardar_originales() -> void:
	var raiz := get_tree().root
	_original = {
		"escala": raiz.scaling_3d_scale,
		"msaa": raiz.msaa_3d,
		"aniso": raiz.anisotropic_filtering_level,
		"lod": raiz.mesh_lod_threshold,
		"sombra_tam": int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", 4096)),
		"sombra_16": bool(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/16_bits", true)),
		"sombra_calidad": int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality", 2)),
	}


# Cada nodo que entra en el árbol (un mapa que se cargue después de elegir el nivel). En ALTA no se toca nada.
func _nodo(n: Node) -> void:
	if _perfil.is_empty():
		return
	if n is DirectionalLight3D:
		var l := n as DirectionalLight3D
		if _perfil.get("sombra_cortes", false):
			l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		l.directional_shadow_max_distance = minf(l.directional_shadow_max_distance, _perfil.sombra_dist)
		l.shadow_blur = minf(l.shadow_blur, _perfil.sombra_blur)
	elif n is WorldEnvironment:
		var w := n as WorldEnvironment
		# no se cambia el recurso (es de la escena y se comparte): se pone una copia a este nodo
		if w.environment and w.environment.glow_enabled and not _perfil.get("glow", true):
			w.environment = w.environment.duplicate()
			w.environment.glow_enabled = false
	elif n is Cesped:
		var c := n as Cesped
		c.paso *= _perfil.cesped_paso
		c.ver_hasta *= _perfil.cesped_vista
	elif n is Nevada:
		var nv := n as Nevada
		nv.amount = maxi(int(nv.amount * _perfil.nieve), 1)


# --- la pantalla y la resolución --------------------------------------------------------------------------------------

## ¿Tiene sentido elegir ventana y resolución? En un móvil o en la web, no.
func con_ventana() -> bool:
	return not es_movil() and not OS.has_feature("web")


## Pone el juego en ventana, sin bordes o a pantalla completa (PANTALLAS), y lo guarda.
func elegir_pantalla(cual: StringName) -> void:
	if not cual in PANTALLAS:
		return
	pantalla = cual
	_guardar()
	_poner_ventana()


## Las resoluciones que se pueden elegir ahora, de menos a más: los tamaños de ventana que caben o, con la pantalla entera,
## a los que se puede pintar el 3D.
func resoluciones() -> Array[Vector2i]:
	var r: Array[Vector2i] = []
	if pantalla == &"ventana":
		var cabe := _hueco().size - _marco
		for t in TAMANOS:
			if t.x <= cabe.x and t.y <= cabe.y:
				r.append(t)
	else:
		var toda := _toda()
		for alto in ALTOS:
			if alto < toda.y:
				r.append(_con_alto(alto))
		r.append(toda)
	var suya := resolucion()                  # la de ahora puede ser otra (la ha estirado con el ratón, otro monitor)
	if not suya in r:
		r.append(suya)
		r.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x * a.y < b.x * b.y)
	return r


## La resolución de ahora: el tamaño de la ventana o, con la pantalla entera, a la que se pinta el 3D.
func resolucion() -> Vector2i:
	if pantalla == &"ventana":
		return get_tree().root.size
	return _toda() if alto_3d <= 0 or alto_3d >= _toda().y else _con_alto(alto_3d)


func elegir_resolucion(r: Vector2i) -> void:
	if pantalla == &"ventana":
		tam_ventana = r
		_poner_ventana()
	else:
		alto_3d = 0 if r.y >= _toda().y else r.y
		_poner_escala()
	_guardar()
	pantalla_cambiada.emit()


## "1280 × 720", o "1920 × 1080 (nativa)" si es la de la pantalla.
func texto_resolucion() -> String:
	var r := resolucion()
	return "%d × %d%s" % [r.x, r.y, " (nativa)" if pantalla != &"ventana" and r == _toda() else ""]


func _con_alto(alto: int) -> Vector2i:
	var toda := _toda()
	return Vector2i(roundi(float(toda.x) * alto / toda.y), alto)


# la pantalla en la que está la ventana, y el sitio que deja libre la barra de tareas (sin pantalla, --headless, uno cualquiera)
func _toda() -> Vector2i:
	var t := DisplayServer.screen_get_size()
	return t if t.y > 0 else Vector2i(1920, 1080)


func _hueco() -> Rect2i:
	var r := DisplayServer.screen_get_usable_rect()
	return r if r.size.y > 0 else Rect2i(Vector2i.ZERO, _toda())


func _poner_ventana() -> void:
	if not toca_ventana or not con_ventana() or Engine.is_embedded_in_editor():    # (metido en el editor no se puede)
		return
	var w := get_tree().root
	match pantalla:
		&"sin_bordes":
			w.mode = Window.MODE_FULLSCREEN                  # la de Godot: del tamaño de la pantalla, sin bordes
		&"completa":
			w.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		_:
			w.mode = Window.MODE_WINDOWED
			var tam := tam_ventana
			if tam == Vector2i.ZERO:
				tam = Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"),
					ProjectSettings.get_setting("display/window/size/viewport_height"))
			var con_marco := w.get_size_with_decorations() - w.size
			if con_marco.y > 0:
				_marco = con_marco
			var hueco := _hueco()
			w.size = tam.min(hueco.size - _marco)            # el monitor puede ser ahora más pequeño
			w.position = hueco.position + (hueco.size - w.size - _marco) / 2 + Vector2i(_marco.x / 2, _marco.y - _marco.x / 2)
	_poner_escala()
	pantalla_cambiada.emit()


# la resolución del 3D: la del nivel (o la dinámica) y, con la pantalla entera, la elegida
func _poner_escala() -> void:
	var raiz := get_tree().root
	var parte := 1.0
	if toca_ventana and con_ventana() and pantalla != &"ventana" and alto_3d > 0:
		parte = minf(float(alto_3d) / _toda().y, 1.0)
	raiz.scaling_3d_scale = clampf(escala * parte, 0.25, 2.0)


# --- resolución dinámica y contador de fps ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if mostrar_fps:
		_ultimo_texto -= delta
		if _ultimo_texto <= 0.0:
			_ultimo_texto = 0.4
			_etiqueta.text = "%d fps · 3D %d%% · %d dibujos · %s" % [Engine.get_frames_per_second(), roundi(get_tree().root.scaling_3d_scale * 100.0),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), NOMBRES[_nombre_nivel(nivel)]]
	if not dinamica:
		return
	var real := delta / maxf(Engine.time_scale, 0.0001)      # la cámara lenta no es un aparato lento
	if real > 0.25:                                           # una carga o un parón: esa ventana no vale
		_reiniciar_medida()
		return
	_t += real
	_n += 1
	_espera = maxf(_espera - real, 0.0)
	if _t < VENTANA:
		return
	var fps := _n / _t
	_t = 0.0
	_n = 0
	var minima: float = _perfil.escala_min
	var maxima: float = _perfil.escala
	if fps < BAJAR_BAJO and escala > minima + 0.001:
		_cambiar_escala(maxf(escala - PASO_ESCALA * (2.0 if fps < 30.0 else 1.0), minima))
		if _subio_hace >= 0.0 and Time.get_ticks_msec() / 1000.0 - _subio_hace < 8.0:
			_espera_tras_bajar = minf(_espera_tras_bajar * 2.0, ESPERA_MAX)   # subir no funcionó: tarda más en volver a probar
		_espera = _espera_tras_bajar
		_subio_hace = -1.0
	elif fps >= SUBIR_DESDE and escala < maxima - 0.001 and _espera <= 0.0:
		_cambiar_escala(minf(escala + PASO_ESCALA, maxima))
		_subio_hace = Time.get_ticks_msec() / 1000.0
		_espera = ESPERA_SUBIR


func _cambiar_escala(nueva: float) -> void:
	escala = snappedf(nueva, 0.01)
	_poner_escala()


func _reiniciar_medida() -> void:
	_t = 0.0
	_n = 0


func _poner_etiqueta() -> void:
	if not mostrar_fps:
		if _capa:
			_capa.queue_free()
			_capa = null
			_etiqueta = null
		return
	if _capa:
		return
	_capa = CanvasLayer.new()
	_capa.layer = 120
	add_child(_capa)
	_etiqueta = Label.new()
	_etiqueta.add_theme_font_size_override(&"font_size", 16)
	_etiqueta.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_etiqueta.add_theme_constant_override(&"outline_size", 5)
	_etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(_etiqueta)
	_etiqueta.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_etiqueta.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_etiqueta.offset_top = 6.0
	_etiqueta.offset_right = -10.0


static func _nombre_nivel(n: Nivel) -> StringName:
	return [&"alta", &"media", &"baja"][n]


# --- guardar ---------------------------------------------------------------------------------------------------------

func _cargar() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(fichero) != OK:
		return
	var m := StringName(cfg.get_value("graficos", "modo", "auto"))
	modo = m if m in MODOS else &"auto"
	mostrar_fps = mostrar_fps or bool(cfg.get_value("graficos", "fps", false))
	var p := StringName(cfg.get_value("pantalla", "modo", "ventana"))
	pantalla = p if p in PANTALLAS else &"ventana"
	var tam: Variant = cfg.get_value("pantalla", "ventana", Vector2i.ZERO)
	tam_ventana = tam if tam is Vector2i else Vector2i.ZERO
	alto_3d = maxi(int(cfg.get_value("pantalla", "alto_3d", 0)), 0)


func _guardar() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graficos", "modo", String(modo))
	cfg.set_value("graficos", "fps", mostrar_fps)
	cfg.set_value("pantalla", "modo", String(pantalla))
	cfg.set_value("pantalla", "ventana", tam_ventana)
	cfg.set_value("pantalla", "alto_3d", alto_3d)
	cfg.save(fichero)
