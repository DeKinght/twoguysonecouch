class_name PedDrunk
extends RefCounted
## Pijany przechodzień (żul - "drunk" w Pedestrian.VARIANTS). HOST: idzie zygzakiem po swoim chodniku, co chwilę zwalnia i łapie pion,
## a od czasu do czasu sam się przewraca (przyczyna "gleba"). Szturchnięty potrafi się położyć.
##
## U WSZYSTKICH: buja się cały (jak na pokładzie), tułów łapie równowagę w drugą stronę, a głowa opada.

const WEAVE: float = 0.34              ## [m] tak daleko schodzi na boki
const TILT: float = 0.085              ## [rad] przechył całego ciała
const TOPPLE: float = 0.35             ## szansa, że od szturchnięcia się przewróci
const FALL := Vector2(40.0, 110.0)     ## [s] marszu na oczach graczy do następnej gleby
const SEEN: float = 24.0               ## [m] sam przewraca się tylko tam, gdzie ktoś to zobaczy

var ped: Pedestrian
var w: float = 1.0                     ## ile buja (0 - leży, wstaje)
var _t: float = 0.0
var _fall: float = 0.0
var _nod: float = 0.0
var _bones: Array[int] = []


func _init(who: Pedestrian) -> void:
	ped = who
	_t = Pedestrian._hash01(who.id, 911) * 200.0
	_fall = randf_range(FALL.x, FALL.y)
	for b: String in ["Spine", "Spine2", "Neck", "Head"]:
		_bones.append(who.skeleton.find_bone("mixamorig_" + b))


## Powolne, nierówne bujanie -1..1; `k` - tempo, `at` - przesunięcie (żeby osie nie szły razem).
func _roll(k: float, at: float) -> float:
	return (sin(_t * k + at) + 0.6 * sin(_t * k * 1.73 + at * 2.1) + 0.35 * sin(_t * k * 0.41 + at * 0.7)) / 1.5


# --- Host ---------------------------------------------------------------------------------------------------------

## O ile schodzi teraz w bok od swojej ścieżki [m].
func weave() -> float:
	return WEAVE * clampf(_roll(1.05, 0.0), -1.0, 1.0)


## Mnożnik tempa: raz się rozpędza, raz prawie staje i łapie pion.
func tempo() -> float:
	return clampf(0.85 + 0.6 * _roll(0.62, 2.0), 0.12, 1.25)


func tick(dt: float) -> void:
	if ped.state != Pedestrian.WALK or ped.busy or ped.persistent or ped.awaited or ped._on_road or ped.sit.bench != null \
			or ped._hurry_t > 0.0 or ped.manager.traffic._nearest_player_dist(ped.global_position) > SEEN:
		return
	_fall -= dt
	if _fall <= 0.0:
		_fall = randf_range(FALL.x, FALL.y)
		topple(ped.facing().rotated(Vector3.UP, randf_range(-0.9, 0.9)), "gleba", 0)


func topple(dir: Vector3, cause: String, peer: int) -> void:
	ped.manager.knock(ped, dir * randf_range(0.9, 1.3) + Vector3.UP * 0.2, 1.05, false, cause, peer)


# --- U wszystkich -------------------------------------------------------------------------------------------------

func advance(st: int, dt: float) -> void:
	_t += dt
	w = 0.0 if st == Pedestrian.DOWN or st == Pedestrian.UP else move_toward(w, 1.0, dt * 0.8)
	_nod = move_toward(_nod, 1.0 if st == Pedestrian.SIT and ped.gesture == "" else 0.0, dt * 0.35)


## Powieki: ciężkie, a na ławce opadają do końca.
func lids() -> float:
	return lerpf(0.28 + 0.12 * _roll(0.4, 1.7), 1.0, smoothstep(0.45, 0.9, _nod))


## Przechył całej postaci: [przód-tył, na boki] w radianach.
func lean() -> Vector2:
	var k: float = TILT * w * (1.0 - 0.75 * ped.sit.w)
	return Vector2(0.65 * _roll(0.9, 1.0), _roll(1.05, 0.5)) * k


## Po animacji: tułów łapie równowagę, głowa lata i opada (na ławce przysypia).
func pose() -> void:
	if w <= 0.0:
		return
	var sk: Skeleton3D = ped.skeleton
	var side: float = _roll(1.05, 0.2)
	var drop: float = 0.16 + 0.12 * _roll(0.5, 3.0) + 0.42 * smoothstep(0.0, 1.0, _nod)
	var turns: Array = [Vector2(0.04 + 0.05 * _roll(0.7, 2.2), side * 0.09), Vector2(0.03, side * 0.07), Vector2(drop * 0.45, -side * 0.08),
			Vector2(drop * 0.55, _roll(0.8, 1.3) * 0.17)]
	for i in 4:
		if _bones[i] >= 0:
			var r: Vector2 = turns[i] * w
			Pedestrian._rotate_global(sk, _bones[i], Basis(Vector3(0, 0, 1), r.y) * Basis(Vector3(1, 0, 0), r.x))
