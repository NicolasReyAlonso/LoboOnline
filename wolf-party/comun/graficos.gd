extends Node
## Ajustes gráficos (autoload "Graficos"). Tres niveles:
##  - ALTA: el juego como se ve en el escritorio. No toca nada: lo que hay en el proyecto y en las escenas.
##  - MEDIA: para móviles. Pinta el 3D a menos resolución (la interfaz sigue a la nativa), sin MSAA, con sombras más
##    baratas, sin brillo (glow), menos césped y nieve.
##  - BAJA: lo mismo, más recortado, para móviles flojos.
## En "Automático" (lo de salida) el escritorio va en ALTA y un móvil (Android, iOS o navegador de móvil) en MEDIA, y
## además la resolución del 3D se ajusta sola a los fotogramas que da el aparato (resolución dinámica).
##
## Se elige en el menú principal (se guarda en user://graficos.cfg). Para probar en el escritorio:
##   --wp-movil                simula un móvil (Automático elige MEDIA y resolución dinámica)
##   --wp-graficos=alta|media|baja   fuerza un nivel, sin guardarlo
##   --wp-fps                  enseña los fotogramas por segundo, la resolución del 3D y los dibujados (draw calls)
##
## Lo de las escenas (luces, entorno, césped, nieve) se ajusta al entrar cada nodo en el árbol (node_added), así que
## vale para cualquier mapa y no hay que tocar las escenas. Los recursos compartidos (el Environment) no se modifican: se
## duplican, para que volver a ALTA en la misma sesión deje todo como estaba.

enum Nivel { ALTA, MEDIA, BAJA }

const MODOS: Array[StringName] = [&"auto", &"alta", &"media", &"baja"]
const NOMBRES := {&"auto": "Automático", &"alta": "Alta", &"media": "Media", &"baja": "Baja"}
const FICHERO := "user://graficos.cfg"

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
## La resolución del 3D de ahora (baja y sube sola con la resolución dinámica).
var escala := 1.0
var dinamica := false

var _perfil: Dictionary = {}
var _original := {}
var _forzado := ""                      # --wp-graficos=
var _movil_forzado := false             # --wp-movil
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
	_guardar_originales()
	_cargar()
	get_tree().node_added.connect(_nodo)
	aplicar()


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


## El siguiente modo de la lista (para un botón que los recorre).
func siguiente_modo() -> void:
	elegir(MODOS[(MODOS.find(modo) + 1) % MODOS.size()])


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
	raiz.scaling_3d_scale = escala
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


# --- resolución dinámica y contador de fps ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if mostrar_fps:
		_ultimo_texto -= delta
		if _ultimo_texto <= 0.0:
			_ultimo_texto = 0.4
			_etiqueta.text = "%d fps · 3D %d%% · %d dibujos · %s" % [Engine.get_frames_per_second(), roundi(escala * 100.0),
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
	get_tree().root.scaling_3d_scale = escala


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
	if cfg.load(FICHERO) != OK:
		return
	var m := StringName(cfg.get_value("graficos", "modo", "auto"))
	modo = m if m in MODOS else &"auto"
	mostrar_fps = mostrar_fps or bool(cfg.get_value("graficos", "fps", false))


func _guardar() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graficos", "modo", String(modo))
	cfg.set_value("graficos", "fps", mostrar_fps)
	cfg.save(FICHERO)
