# Prueba de los sonidos del pueblo (tanda 3), en el mapa de verdad: las puertas al abrirse y al cerrarse (y al volver a
# empezar, sin sonar), la campana del campanario y la de la reja (tañen varias veces, cada vez más flojo), la reja al
# subir, bajar y llegar abajo, la barricada (golpe, rota, montada), recoger una poción, romper un hallazgo y la azada y
# que vuelva, la cama, el tic tac del reloj y el ambiente de día y de noche.
#   godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_sonido_pueblo.tscn
extends Node3D

var fallos := 0
var juego: Node
var v: Personaje


func _ready() -> void:
	Sonidos.registrar = true
	juego = (load("res://mapas/pueblo/pueblo.tscn") as PackedScene).instantiate()
	add_child(juego)
	juego.get_node("CicloDia").avanza = false
	await seg(1.0)
	_con("bruja")
	await seg(0.5)
	await _reloj_y_ambiente()
	await _puertas()
	await _campanas()
	await _barricada()
	await _cosas()
	await _cama()
	print("FALLOS ", fallos)
	get_tree().quit()


func _con(nombre: String) -> void:
	for f: FichaPersonaje in juego.fichas:
		if f.resource_path.contains("/%s/" % nombre):
			juego.jugar(f)
	v = juego.personaje


func _reloj_y_ambiente() -> void:
	comprobar("el reloj de la torre hace tic tac", Sonidos.registro.any(func(e: Dictionary) -> bool: return e.nombre == &"bucle_reloj"))
	var a := juego.get_node_or_null(^"Ambiente") as Ambiente
	comprobar("hay ambiente", a != null and is_instance_valid(a._dia) and is_instance_valid(a._noche))
	comprobar("de día solo el de día, de noche solo el de noche, y a medias al anochecer",
		Ambiente.noche(12.0) == 0.0 and Ambiente.noche(2.0) == 1.0 and absf(Ambiente.noche(CicloDia.ANOCHECE) - 0.5) < 0.01
		and absf(Ambiente.noche(CicloDia.AMANECE) - 0.5) < 0.01, [Ambiente.noche(12.0), Ambiente.noche(2.0)])
	var ciclo := juego.get_node("CicloDia") as CicloDia
	ciclo.hora = 12.0
	await seg(0.1)
	var dia_db: float = a._dia.volume_db
	var noche_db: float = a._noche.volume_db
	ciclo.hora = 1.0
	await seg(0.1)
	comprobar("a mediodía suena el día y a la una de la noche, la noche", dia_db > -10.0 and noche_db < -40.0
		and a._noche.volume_db > -10.0 and a._dia.volume_db < -40.0, [dia_db, noche_db, a._dia.volume_db, a._noche.volume_db])
	ciclo.hora = 12.0


func _puertas() -> void:
	var p := get_tree().get_nodes_in_group(&"puertas")[0] as Puerta
	var r := await _durante(0.3, func() -> void: p.usar(v))
	comprobar("la puerta suena al abrirse", not _de(r, "puerta_abrir").is_empty(), _nombres(r))
	r = await _durante(0.8, func() -> void: p.usar(v))
	comprobar("y al cerrarse, al llegar al marco", not _de(r, "puerta_cerrar").is_empty(), _nombres(r))
	p.usar(v)
	await seg(0.6)
	r = await _durante(0.8, func() -> void: p.reponer())
	comprobar("al volver a empezar se cierra sin sonar", _de(r, "puerta").is_empty(), _nombres(r))


func _campanas() -> void:
	var torre := get_tree().get_nodes_in_group(&"campanas_torre")[0] as CampanaTorre
	var r := await _durante(4.0, func() -> void: torre.recibir_golpe(1.0, Vector3.ZERO, null))
	var t := _de(r, "campana_torre")
	comprobar("la campana del campanario tañe varias veces", t.size() >= 3, t.size())
	comprobar("cada vez más flojo", t.size() >= 2 and float(t[-1].volumen_db) < float(t[0].volumen_db),
		t.map(func(e: Dictionary) -> String: return "%.1f" % e.volumen_db))
	var campanas := juego.find_children("*", "Campana", true, false)
	comprobar("hay campanas de reja", not campanas.is_empty())
	if campanas.is_empty():
		return
	var c := campanas[0] as Campana
	r = await _durante(1.5, func() -> void: c.recibir_golpe(1.0, Vector3.ZERO, null))
	comprobar("la de la reja tañe", not _de(r, "campana_pequena").is_empty(), _nombres(r))
	comprobar("y su reja sube con su ruido", not _de(r, "reja_subir").is_empty(), _nombres(r))
	r = await _durante(3.5, func() -> void: c.reja.reponer())
	comprobar("al bajar, su ruido y el golpe al llegar abajo", not _de(r, "reja_bajar").is_empty()
		and not _de(r, "reja_golpe").is_empty(), _nombres(r))


func _barricada() -> void:
	var bs := juego.find_children("*", "Barricada", true, false)
	comprobar("hay barricadas", not bs.is_empty())
	if bs.is_empty():
		return
	var b := bs[0] as Barricada
	var r := await _durante(0.4, func() -> void: b.recibir_golpe(1.0, Vector3.ZERO, null))
	comprobar("un golpe en la barricada", not _de(r, "barricada_golpe").is_empty(), _nombres(r))
	r = await _durante(0.4, func() -> void: b.recibir_golpe(10000.0, Vector3.ZERO, null))
	comprobar("se rompe", not _de(r, "barricada_rota").is_empty(), _nombres(r))
	r = await _durante(0.4, func() -> void: b.reponer())
	comprobar("y la vuelven a montar", not _de(r, "barricada_montar").is_empty(), _nombres(r))
	r = await _durante(0.4, func() -> void: b.reponer())
	comprobar("montarla entera no suena", _de(r, "barricada").is_empty(), _nombres(r))


func _cosas() -> void:
	var reparto := juego.find_children("*", "Reparto", true, false)[0] as Reparto
	var pociones := reparto.find_children("*", "Hallazgo", false, false).filter(
		func(h: Hallazgo) -> bool: return h.tipo == &"vitalidad")
	comprobar("hay pociones por las casas", pociones.size() >= 2, pociones.size())
	if pociones.size() >= 2:
		v.vitalidades = 0          # que le quepa
		var r := await _durante(0.3, func() -> void: (pociones[0] as Hallazgo).usar(v))
		comprobar("recoger una poción suena a botella", not _de(r, "recoger_pocion").is_empty(), _nombres(r))
		r = await _durante(0.3, func() -> void: (pociones[1] as Hallazgo).estallar())
		comprobar("un lobo rompe una: cristal", not _de(r, "hallazgo_roto").is_empty(), _nombres(r))
	var azadas := juego.find_children("*", "Azada", true, false)
	if not azadas.is_empty():
		var az := azadas[0] as Azada
		var r := await _durante(0.3, func() -> void: az.romper(az.global_position))
		comprobar("la azada rota", not _de(r, "azada_rota").is_empty(), _nombres(r))
		az._falta = 0.1
		r = await _durante(0.5, func() -> void: pass)
		comprobar("y vuelve", not _de(r, "reaparecer").is_empty(), _nombres(r))


func _cama() -> void:
	var camas := juego.find_children("*", "Cama", true, false)
	var r := await _durante(0.5, func() -> void: v.acostarse(camas[0] as Cama))
	comprobar("meterse en la cama", not _de(r, "cama").is_empty(), _nombres(r))
	v.salir_de_la_cama()


func _durante(s: float, que: Callable) -> Array[Dictionary]:
	Sonidos.registro.clear()
	que.call()
	await seg(s)
	return Sonidos.registro.duplicate()


func _de(r: Array, prefijo: String) -> Array[Dictionary]:
	var o: Array[Dictionary] = []
	for e: Dictionary in r:
		if String(e.nombre).begins_with(prefijo):
			o.append(e)
	return o


func _nombres(r: Array) -> Array:
	return r.map(func(e: Dictionary) -> String: return String(e.nombre))


func comprobar(que: String, bien: bool, dato: Variant = null) -> void:
	if not bien:
		fallos += 1
	print("PRUEBA %s %s  %s" % ["ok   " if bien else "FALLA", que, dato if dato != null else ""])


func seg(s: float) -> void:
	await get_tree().create_timer(s).timeout
