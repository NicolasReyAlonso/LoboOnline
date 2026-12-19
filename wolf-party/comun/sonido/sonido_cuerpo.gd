class_name SonidoCuerpo
extends Node
## Los sonidos que salen del cuerpo de un personaje (lo crea Personaje): los pasos y el golpe del cuerpo contra el suelo
## cuando cae hecho un ragdoll. Mira los huesos, no la física: así suena igual en el dueño y en las copias de la red.
##   - pasos: cuando un pie (LeftFoot / RightFoot) baja hasta el suelo después de haberse levantado, andando o corriendo
##     (estado "suelo" con algo de velocidad), suena paso_<pie>_<suelo>_<andar|correr>; el suelo lo dice Suelos.
##   - hielo: en el suelo del grupo "hielo", si va deprisa y frena o tuerce (cuesta, y patina), resbala: hielo_resbalar.
##   - caída: derribado, cuando la cadera, que bajaba deprisa, se frena de golpe: caida_cuerpo_<suelo>, más fuerte cuanto
##     más deprisa caía.
## El volumen y el tono van con el peso del personaje (Personaje.peso): el lobo retumba, el elfo apenas se oye.

const PIES: Array[StringName] = [&"LeftFoot", &"RightFoot"]
const SUBE := 0.09            ## lo que tiene que levantarse el pie (fracción de la altura de la cadera) para contar otro paso
const TOCA := 0.035           ## a esta altura (fracción) o menos, el pie está en el suelo
const MUDO := 2.0             ## s andando sin que un pie suene: su altura de apoyo está mal (una pose rara) y se mide otra vez
const MIN_V := 0.4            ## m/s: más despacio no suena (arrastrar los pies en el sitio)
const ENTRE_PASOS := 0.12     ## s: dos pasos del mismo pie no pueden estar más juntos

var personaje: Personaje
var esqueleto: Skeleton3D
var _huesos: Array[int] = []
var _alto_cadera := 1.0
var _base: Array[float] = [INF, INF]      # la altura del hueso con el pie plantado, sobre el modelo (la más baja vista)
var _arriba: Array[bool] = [false, false]
var _ultimo: Array[float] = [-1.0, -1.0]
var _callado: Array[float] = [0.0, 0.0]   # s que lleva andando sin que suene ese pie
var _t := 0.0
var _cadera := -1
var _cadera_y := NAN
var _cadera_vy := 0.0
var _ultima_caida := -1.0
var _cadera_fisica: PhysicalBone3D
var _suelo_t := 0.0
var _suelo_ahora := &""                  # lo que pisa (se mira cada 0,25 s)
var _rapidez_antes := 0.0
var _v_antes := Vector3.ZERO
var _resbala_t := -1.0


static func crear(p: Personaje) -> SonidoCuerpo:
	var sk := p.modelo.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty():
		return null
	var s := SonidoCuerpo.new()
	s.name = "SonidoCuerpo"
	s.personaje = p
	s.esqueleto = sk[0]
	p.add_child(s)
	return s


func _ready() -> void:
	for n in PIES:
		_huesos.append(esqueleto.find_bone(n))
	_cadera = esqueleto.find_bone(&"Hips")
	if _cadera >= 0:
		_alto_cadera = maxf(esqueleto.get_bone_global_rest(_cadera).origin.y * absf(esqueleto.global_basis.get_scale().y), 0.3)


## El volumen (dB) y el tono de este personaje.
func volumen(extra := 0.0) -> float:
	return 7.0 * log(personaje.peso) / log(2.0) + extra
func tono() -> float:
	return pow(personaje.peso, -0.18)


func _physics_process(delta: float) -> void:
	_t += delta
	if not esqueleto.is_inside_tree():
		return
	_vigilar_caida(delta)
	_vigilar_hielo(delta)
	if _huesos.has(-1):
		return
	var andando := personaje.estado_anim == &"suelo" and personaje.rapidez > MIN_V and not personaje.esta_derribado() \
		and not personaje.en_bordillo()
	# sobre el modelo, no sobre el cuerpo: al acabar de subir a un canto el modelo va un momento apartado (Personaje._desfase)
	var suelo_y := personaje.modelo.global_position.y
	for i in 2:
		var y := (esqueleto.global_transform * esqueleto.get_bone_global_pose(_huesos[i])).origin.y - suelo_y
		if not andando:                  # parado o en el aire: el próximo paso empieza cuando el pie se levante
			_arriba[i] = false
			_callado[i] = 0.0
			continue
		_callado[i] += delta
		if _callado[i] > MUDO:
			_callado[i] = 0.0
			_base[i] = INF
		_base[i] = minf(_base[i], y)
		var h := (y - _base[i]) / _alto_cadera if not is_inf(_base[i]) else 1.0
		if h > SUBE:
			_arriba[i] = true
		elif _arriba[i] and h < TOCA:
			_arriba[i] = false
			_callado[i] = 0.0
			if _t - _ultimo[i] > ENTRE_PASOS:
				_ultimo[i] = _t
				_paso(i)


func _paso(i: int) -> void:
	var donde := (esqueleto.global_transform * esqueleto.get_bone_global_pose(_huesos[i])).origin
	var suelo := _suelo()
	if suelo == &"":
		return
	var correr := personaje.rapidez >= personaje.marchas.velocidad(&"trotar") * 0.95 if personaje.marchas else false
	Sonidos.tocar(&"paso_%s_%s_%s" % [personaje.pie_sonido, suelo, "correr" if correr else "andar"], donde,
		volumen(-1.0 if not correr else 1.0), tono())


# resbalar en el hielo: cuando, deprisa, va frenando o torciendo (en el hielo cuesta, y los pies patinan)
func _vigilar_hielo(delta: float) -> void:
	_suelo_t -= delta
	if _suelo_t <= 0.0:
		_suelo_t = 0.25
		_suelo_ahora = _suelo() if personaje.estado_anim == &"suelo" else &""
	var v := Vector3(personaje.velocity.x, 0.0, personaje.velocity.z)
	var rapidez := v.length()
	var frena := (_rapidez_antes - rapidez) / maxf(delta, 1e-3)
	var gira := 0.0
	if rapidez > 0.3 and _v_antes.length() > 0.3:
		gira = rad_to_deg(_v_antes.angle_to(v)) / maxf(delta, 1e-3)
	_rapidez_antes = rapidez
	_v_antes = v
	if _suelo_ahora != Suelos.HIELO or rapidez < 1.2 or personaje.esta_derribado():
		return
	if (frena > 0.5 or gira > 25.0) and _t - _resbala_t > 0.45:
		_resbala_t = _t
		Sonidos.tocar(&"hielo_resbalar", personaje.global_position + Vector3.UP * 0.1, volumen(-6.0 + minf(rapidez, 6.0)),
			tono(), personaje)


## El suelo que tiene debajo ("" si no hay: está en el aire).
func _suelo() -> StringName:
	return Suelos.debajo(personaje.get_world_3d(), personaje.global_position, [personaje.get_rid()])


# la altura de la cadera: la del hueso físico si está hecho un ragdoll (el esqueleto puede no enterarse hasta después)
func _y_cadera() -> float:
	var sim := personaje._derribo_sim
	if sim != null and is_instance_valid(sim):
		if _cadera_fisica == null or not is_instance_valid(_cadera_fisica) or _cadera_fisica.get_parent() != sim:
			_cadera_fisica = null
			for f in sim.get_children():
				if f is PhysicalBone3D and (f as PhysicalBone3D).bone_name == &"Hips":
					_cadera_fisica = f
		if _cadera_fisica != null:
			return _cadera_fisica.global_position.y
	return (esqueleto.global_transform * esqueleto.get_bone_global_pose(_cadera)).origin.y


func _vigilar_caida(delta: float) -> void:
	if _cadera < 0 or delta <= 0.0:
		return
	var y := _y_cadera()
	if is_nan(_cadera_y):
		_cadera_y = y
		return
	var vy := (y - _cadera_y) / delta
	_cadera_y = y
	if personaje.esta_derribado() and _cadera_vy < -1.2 and vy > -0.35 and _t - _ultima_caida > 0.3:
		_ultima_caida = _t
		var s := Suelos.debajo(personaje.get_world_3d(), Vector3(personaje.global_position.x, y, personaje.global_position.z),
			[personaje.get_rid()], 1.5)
		Sonidos.tocar(&"caida_cuerpo_%s" % (s if s != &"" else Suelos.NIEVE), Vector3(personaje.global_position.x, y, personaje.global_position.z),
			volumen(clampf((-_cadera_vy - 4.0) * 2.0, -8.0, 3.0)), tono())
		_cadera_vy = 0.0
		return
	# lo más deprisa que bajaba (se va olvidando: el frenazo puede tardar un par de pasos de física)
	_cadera_vy = minf(vy, _cadera_vy * 0.85) if vy < 0.0 else vy

