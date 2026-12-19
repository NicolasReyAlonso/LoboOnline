class_name Ambiente
extends Node
## El ambiente de fondo de un mapa con ciclo de día y noche (CicloDia): el viento suave de día (bucle_dia) y el de noche,
## más frío y con ráfagas que silban (bucle_noche). También cambia la música (Musica) de la de día a la de noche. Pasa de uno a otro poco a poco alrededor del amanecer y del
## anochecer. Suena igual en todas partes (bus "Ambiente" de Sonidos). Lo pone el mapa: Ambiente.poner(self, ciclo).

const FUNDIDO_H := 1.0          ## horas que tarda en pasar del de día al de noche (centradas en AMANECE / ANOCHECE)
const VOLUMEN_DB := -8.0

var ciclo: CicloDia
var _dia: Node
var _noche: Node


static func poner(mapa: Node, su_ciclo: CicloDia) -> Ambiente:
	var a := Ambiente.new()
	a.name = "Ambiente"
	a.ciclo = su_ciclo
	mapa.add_child(a)
	return a


func _ready() -> void:
	_dia = Sonidos.bucle(&"bucle_dia", null, -80.0)
	_noche = Sonidos.bucle(&"bucle_noche", null, -80.0)
	_poner(true)


func _exit_tree() -> void:
	for p in [_dia, _noche]:
		if is_instance_valid(p):
			p.queue_free()


func _process(_delta: float) -> void:
	_poner(false)


## Lo de noche que suena (0 de día, 1 de noche) a la hora "h".
static func noche(h: float) -> float:
	var al_anochecer := clampf((h - (CicloDia.ANOCHECE - FUNDIDO_H / 2.0)) / FUNDIDO_H, 0.0, 1.0)
	var al_amanecer := clampf((h - (CicloDia.AMANECE - FUNDIDO_H / 2.0)) / FUNDIDO_H, 0.0, 1.0)
	return al_anochecer if h >= 12.0 else 1.0 - al_amanecer


func _poner(_de_golpe: bool) -> void:
	var n := noche(ciclo.hora) if is_instance_valid(ciclo) else 0.0
	Sonidos.musica.poner(&"noche" if n > 0.5 else &"dia")
	if is_instance_valid(_dia):
		_dia.volume_db = VOLUMEN_DB + linear_to_db(maxf(1.0 - n, 0.001))
	if is_instance_valid(_noche):
		_noche.volume_db = VOLUMEN_DB + linear_to_db(maxf(n, 0.001))
