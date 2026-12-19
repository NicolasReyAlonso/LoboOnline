class_name Musica
extends Node
## La música (la lleva Sonidos: Sonidos.musica). Cada sitio del juego pide la suya con poner(&"menu" | &"dia" | &"noche");
## si cambia el tema, uno se va y el otro entra poco a poco, y si es el mismo a otro volumen, sigue por donde iba. En la
## partida va floja, por debajo de los pasos y los golpes, que dicen dónde está cada uno. Suena en el bus "Musica".
## Los menús la ponen en su _ready; en el pueblo la cambia Ambiente con la hora.

const SILENCIO_DB := -60.0
const DB_POR_S := 20.0              ## lo deprisa que entra y se va

## ruta, y "desde": el segundo por el que empieza (y al que vuelve al acabar). Bitter_North tiene 11 s casi en silencio
## al principio, que en una noche de un minuto son demasiados. "seguir": al volver a él, por donde iba (si no, desde el principio).
const TEMAS := {
	&"pinos": {"ruta": "res://sound/music/Beneath_the_Pine_Boughs.mp3", "desde": 0.0, "seguir": true},
	&"norte": {"ruta": "res://sound/music/Bitter_North.mp3", "desde": 10.5, "seguir": false},
}
## sitio -> [tema, dB] (los dos temas están igual de altos: unos -14 dB de media)
const SITIOS := {&"menu": [&"pinos", -10.0], &"dia": [&"pinos", -20.0], &"noche": [&"norte", -18.0]}

var sitio := &""                    ## el que suena ahora ("" ninguno)
var _callada := 0.0                 # s que le quedan callada (callar)
var _tocan := {}                    # tema -> AudioStreamPlayer (se hacen la primera vez que suenan)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func poner(nuevo: StringName) -> void:
	if nuevo == sitio:
		return
	sitio = nuevo
	_callada = 0.0
	if not SITIOS.has(sitio):
		return
	var tema: StringName = SITIOS[sitio][0]
	var t: Dictionary = TEMAS[tema]
	var p := _tocan.get(tema) as AudioStreamPlayer
	if p == null:
		if not ResourceLoader.exists(t.ruta):
			return
		var s := load(t.ruta) as AudioStreamMP3
		s.loop = true
		s.loop_offset = t.desde
		p = AudioStreamPlayer.new()
		p.stream = s
		p.bus = Sonidos.BUS_MUSICA
		p.volume_db = SILENCIO_DB
		add_child(p)
		_tocan[tema] = p
		p.play(t.desde)
	elif p.stream_paused:
		p.stream_paused = false
		if not t.seguir:
			p.play(t.desde)


## Se va callando y vuelve a los "s" segundos, o antes si cambia de sitio (para que se oiga cómo ha acabado la partida).
func callar(s: float) -> void:
	_callada = s


## El tema que se oye (o que está entrando) ahora; "" si ninguno.
func tema() -> StringName:
	return SITIOS[sitio][0] if SITIOS.has(sitio) else &""


func _process(delta: float) -> void:
	_callada = maxf(_callada - delta, 0.0)
	var ahora := tema()
	for t: StringName in _tocan:
		var p := _tocan[t] as AudioStreamPlayer
		if p.stream_paused:
			continue
		var meta: float = SITIOS[sitio][1] if t == ahora and _callada <= 0.0 else SILENCIO_DB
		p.volume_db = move_toward(p.volume_db, meta, DB_POR_S * delta)
		if t != ahora and p.volume_db <= SILENCIO_DB:
			p.stream_paused = true
