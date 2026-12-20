class_name Bebedor
extends RefCounted
## Beberse las pociones de vitalidad que se recogen por las casas, para los que no son la bruja (ella tiene las suyas):
## Papá Noel (le curan) y Baltasar (le dan maná). Lleva cuántas tiene, la botella en la mano derecha y la animación de beber de la bruja
## (personajes/bruja/beber.gd) hecha sobre su esqueleto, con los dedos de un clip en el que cierra el puño.
##
## El personaje: preparar() en _preparar_modelo, meter() en su árbol de animación (un OneShot "beber" de cintura para
## arriba), pasar() en cada paso de física (true cuando toca curarse) y empezar() desde un método que mande con
## en_todos(). Las pociones las recoge con la habilidad &"beber" de su ficha (Hallazgo).

const Beber = preload("res://personajes/bruja/beber.gd")
const BOTELLA := preload("res://personajes/bruja/modelo/pocion_azul.glb")
const TRAGA := Beber.LLEGA + 0.35        ## s: cuando se cura, con la botella ya empinada (como la bruja)
const ANIMACION := &"trago/beber"

var cuantas := 0
var maximo := 3
var cura := 50.0
var botella: Node3D
var _t := -1.0
var _arbol: AnimationTree


## Dónde se agarra la botella con el esqueleto en reposo (pose T): [punto, eje de la botella]. Sale de los huesos de la
## mano derecha: dentro del puño, bajo los nudillos, y la botella a lo largo de la fila de nudillos hacia el pulgar.
## Con la bruja da su agarre de props.json.
static func agarre(sk: Skeleton3D) -> Array:
	var reposo := func(n: String) -> Vector3: return sk.get_bone_global_rest(sk.find_bone(n)).origin
	var mano: Vector3 = reposo.call("RightHand")
	var medio: Vector3 = reposo.call("RightMiddleProximal")
	var nudillos: Vector3 = (reposo.call("RightLittleProximal") - reposo.call("RightIndexProximal")).normalized()
	var dedos := (medio - mano).normalized()
	var palma := dedos.cross(nudillos).normalized()
	if palma.y > 0.0:
		palma = -palma                   # en pose T las palmas miran abajo
	var largo := mano.distance_to(medio)
	return [medio - dedos * largo * 0.15 + palma * largo * 0.58, -nudillos]


## Hace la animación (en la biblioteca "trago" de "ap") y pone la botella en la mano. "agarrando": un clip en cuyo
## instante "t" la mano derecha está cerrada. "escala": de la botella, para manos más grandes que las de la bruja.
func preparar(ap: AnimationPlayer, sk: Skeleton3D, agarrando: StringName, t: float, escala := 1.0) -> void:
	var a := agarre(sk)
	var lib := AnimationLibrary.new()
	lib.add_animation(&"beber", Beber.hacer(ap.get_animation(&"reposo"), ap.get_animation(agarrando), t, sk, a[0], a[1]))
	ap.add_animation_library(&"trago", lib)
	var mano := BoneAttachment3D.new()
	mano.name = "ManoBotella"
	sk.add_child(mano)
	mano.bone_name = "RightHand"
	botella = BOTELLA.instantiate() as Node3D
	mano.add_child(botella)
	var sitio := Transform3D(Basis(Quaternion(Vector3.UP, a[1])).scaled(Vector3.ONE * escala), a[0])
	botella.transform = sk.get_bone_global_rest(sk.find_bone("RightHand")).affine_inverse() * sitio
	botella.visible = false


## Mete el OneShot "beber" encima de "antes" en "raiz" y devuelve su nombre (para conectarlo a la salida). "filtrar"
## deja el nodo que se le pase solo de cintura para arriba.
func meter(raiz: AnimationNodeBlendTree, antes: String, filtrar: Callable) -> String:
	var clip := AnimationNodeAnimation.new()
	clip.animation = ANIMACION
	raiz.add_node("p_beber", clip)
	var uno := AnimationNodeOneShot.new()
	uno.fadein_time = 0.15
	uno.fadeout_time = 0.25
	filtrar.call(uno)
	raiz.add_node("beber", uno)
	raiz.connect_node("beber", 0, antes)
	raiz.connect_node("beber", 1, "p_beber")
	return "beber"


func bebiendo() -> bool:
	return _t >= 0.0


## ¿Puede empezar a beber? "hace_falta": si le sirve de algo (le falta vida, o maná; envenenado, siempre). Cada personaje añade lo suyo
## (no estar pegando...).
func puede(p: Personaje, hace_falta: bool) -> bool:
	return cuantas > 0 and (hace_falta or p.veneno != null) and _t < 0.0 and p.fase == Personaje.Fase.SUELO \
		and not p.esta_derribado() and not p.esta_aturdido() and p.cama == null


func empezar(arbol: AnimationTree) -> void:
	_arbol = arbol
	_t = 0.0
	arbol.set(&"parameters/beber/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Lo deja a medias (un golpe que lo tumba o lo aturde, saltar...): la poción no se gasta si aún no había tragado.
func cortar() -> void:
	_t = -1.0
	if botella:
		botella.visible = false
	if _arbol:
		_arbol.set(&"parameters/beber/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)


## Cada paso de física: true en el momento de curarse (y entonces ya ha gastado la poción).
func pasar(p: Personaje, delta: float) -> bool:
	if _t < 0.0:
		return false
	if p.esta_derribado() or p.esta_aturdido() or p.fase == Personaje.Fase.AIRE or p.en_bordillo() or p.cama:
		cortar()
		return false
	var antes := _t
	_t += delta
	if antes <= 0.0:
		p.sonar(&"beber", Vector3.INF, -4.0, false, true)
	var traga := antes < TRAGA and _t >= TRAGA
	if traga:
		cuantas = maxi(cuantas - 1, 0)
		p.recibir_efecto(&"quitar_veneno", [])         # (solo cuenta en el servidor)
		p.sonar(&"curar", Vector3.INF, -3.0, false, true)
	botella.visible = _t > 0.12 and _t < Beber.DURA - 0.15
	if _t >= Beber.DURA:
		_t = -1.0
		botella.visible = false
	return traga
