class_name PedSit
extends RefCounted
## Przechodzień i ławka (ParkBench). HOST: idąc chodnikiem, czasem skręca do wolnego miejsca, siada (Pedestrian.SIT), po jakimś czasie
## wstaje (RISE) i idzie dalej. Kto zabierze ławkę, ten go z niej zrzuca (spill).
##
## U WSZYSTKICH: poza na podstawie stanu z hosta. Biodra są tam, gdzie u stojącego, więc cała postać jest wyżej albo niżej niż ziemia (sink), uda idą
## do przodu, a łydki zwisają i bujają się - każdy charakter po swojemu.

const TOP: float = 0.47               ## [m] siedzisko nad ziemią (ParkBench.KINDS różnią się o 2 cm)
const TURN: float = 0.45              ## [s] odwraca się tyłem do ławki
const DOWN: float = 0.55              ## [s] siada albo wstaje
const STAY := Vector2(25.0, 70.0)
const STAY_LONG := Vector2(60.0, 220.0)   ## kto pojawił się od razu na ławce
const REST := Vector2(50.0, 130.0)    ## [s] tyle nie siada znowu
const SEEK: float = 5.0               ## [m] z tak daleka widzi wolne miejsce
const CHANCE: float = 0.3               ## żul siada częściej i na dłużej ("bench" w Pedestrian.VARIANTS)
const MOST: float = 0.3               ## najwyżej taka część przechodniów siedzi
const GIVE_UP: float = 12.0           ## [s] tyle najdłużej idzie do ławki
const TWIST: float = 0.5              ## [rad] o tyle obraca się na ławce do rozmówcy
## Spód pośladków pod kością bioder, plecy za nią i wierzch uda nad kością [m] przy size = 1, wg rodzaju (z posadzonych siatek).
const SEAT_OF: Array = [[0.098, 0.225, 0.075], [0.23, 0.213, 0.075], [0.07, 0.227, 0.05], [0.158, 0.201, 0.10], [0.112, 0.148, 0.05],
		[0.185, 0.166, 0.03], [0.168, 0.246, 0.085], [0.068, 0.157, 0.06], [0.118, 0.151, 0.065], [0.163, 0.24, 0.07], [0.163, 0.24, 0.07],
		[0.158, 0.154, 0.065], [0.137, 0.194, 0.06], [0.048, 0.135, 0.06], [0.112, 0.162, 0.045], [0.15, 0.158, 0.055], [0.13, 0.166, 0.055], [0.162, 0.246, 0.07], [0.177, 0.168, 0.06],
		[0.127, 0.173, 0.06], [0.118, 0.194, 0.02], [0.14, 0.189, 0.065], [0.13, 0.19, 0.06], [0.165, 0.215, 0.075]]
## Szerocy w pasie nie sięgają do ud - opierają się dłońmi o ławkę obok bioder.
const WIDE: Array[int] = [0, 6, 7, 9, 10, 17, 23]
## Jak buja nogami: [wychylenie łydki [rad], tempo [Hz], kolana na boki [°], przesunięcie drugiej nogi].
const STYLE: Dictionary = {
	"wesoly": [0.62, 0.72, 5.0, PI],
	"spokojny": [0.34, 0.42, 7.0, PI],
	"nerwus": [0.10, 2.6, 6.0, 0.6],
	"zadziorny": [0.12, 0.3, 19.0, PI * 0.5],
	"tchorz": [0.20, 0.9, 1.0, 0.0],
}

var ped: Pedestrian
var bench: ParkBench                  ## host: idzie tu albo tu siedzi
var seat: int = 0
var w: float = 0.0                    ## 0 = stoi, 1 = siedzi
var cool: float = 0.0
var stay: float = 0.0
var fond: float = 1.0                 ## jak bardzo lubi ławki
var hip: float = 0.7                  ## [m] biodra nad stopami, gdy stoi
var thigh: float = 0.16
var ahead: float = 0.0                ## [m] biodra za osią postaci
var _t: float = 0.0
var _since: float = 0.0               ## [s] ile już w tym stanie
var _way_t: float = 0.0               ## [s] ile już idzie do ławki
var _last: int = -1
var _seek_t: float = 0.0
var _seen: ParkBench                  ## przy tej już się zastanawiał
var _yaw: float = 0.0
var _style: Array = STYLE["spokojny"]
var _arms: float = 0.0
var _bones: Dictionary = {}


func _init(who: Pedestrian) -> void:
	ped = who
	fond = float(ped._v.get("bench", 1.0))
	cool = randf_range(4.0, 40.0) / fond
	_t = randf() * 20.0
	_style = STYLE[PedSocial.temper_for(ped.id, ped.variant)]
	var sk: Skeleton3D = ped.skeleton
	_bones = bones_of(sk)
	var k: float = sk.global_basis.get_scale().y
	hip = sk.get_bone_global_rest(_bones["Hips"]).origin.y * k
	ahead = -sk.get_bone_global_rest(_bones["Hips"]).origin.z * k
	thigh = sk.get_bone_global_rest(_bones["LeftUpLeg"]).origin.distance_to(sk.get_bone_global_rest(_bones["LeftLeg"]).origin) * k


func bottom() -> float:
	return float(SEAT_OF[ped.variant][0]) * ped.size


## O ile stopy "stojącej" postaci są pod ziemią, gdy siedzi (ujemne = nad nią: kto ma krótkie nogi, ten siedzi wyżej, niż stoi).
func sink() -> float:
	return hip - TOP - bottom()


# --- Host ---------------------------------------------------------------------------------------------------------

## Gdzie jest postać, gdy siedzi (świat).
func perch() -> Vector3:
	var at: Vector3 = bench.place(seat)
	return bench.to_global(Vector3(at.x, at.y + bottom() - hip, bench.hips_z(thigh, float(SEAT_OF[ped.variant][1]) * ped.size) + ahead))


## Idzie chodnikiem: czasem wybiera wolne miejsce w zasięgu wzroku. Potem do niego dochodzi.
func walk(dt: float) -> void:
	cool -= dt
	if bench != null:
		_approach(dt)
		return
	_seek_t -= dt
	if _seek_t > 0.0 or cool > 0.0:
		return
	_seek_t = randf_range(0.5, 0.9)
	if ped.persistent or ped.crew or ped.busy or ped.awaited or ped.has_goal or not ped.route.is_empty() or ped.pause_t > 0.0 or ped._hurry_t > 0.0 \
			or ped._on_road or ped.node_a < 0:
		return
	for b: ParkBench in ped.manager.benches_near(ped.global_position):
		if b == _seen or b.global_position.distance_to(ped.global_position) > SEEK:
			continue
		_seen = b
		var company: bool = b.folk[0] != null or b.folk[1] != null
		if randf() > (CHANCE * 1.4 if company else CHANCE) * fond or ped.manager.seated_share() >= MOST:
			continue
		if take(b):
			ped.has_goal = true
			ped.goal = b.to_global(b.front(seat))
			ped.goal_slack = 0.16
			return


## Rezerwuje wolne miejsce, do którego da się dojść.
func take(b: ParkBench, seen: bool = true) -> bool:
	if b.item != null or not b.usable():
		return false
	var first: int = randi() % 2
	for i: int in [first, 1 - first]:
		if b.folk[i] != null or b.seats[i] != 0:
			continue
		if seen:
			var to: Vector3 = (b.to_global(b.front(i)) - ped.global_position) * Vector3(1, 0, 1)
			if to.length() > 0.3 and ped._clear_dist(ped.global_position, to.normalized(), to.length()) < to.length() - 0.02:
				continue
		bench = b
		seat = i
		b.folk[i] = ped
		_way_t = 0.0
		return true
	return false


func _approach(dt: float) -> void:
	if ped.pause_t > 0.0 or ped.busy:
		return                              # po drodze ktoś go zagadał
	_way_t += dt
	var to: Vector3 = (ped.goal - ped.global_position) * Vector3(1, 0, 1)
	if to.length() < 0.24:
		ped.has_goal = false
		ped.goal_slack = 0.55
		_yaw = ped.rotation.y
		ped._set_state(Pedestrian.SIT)
		stay = randf_range(STAY.x, STAY.y) * fond
	elif _way_t > GIVE_UP:
		quit()


## Od razu na ławce (pojawia się poza wzrokiem graczy).
func start() -> void:
	ped._set_state(Pedestrian.SIT)
	ped._state_t = TURN + DOWN
	_since = TURN + DOWN
	_last = Pedestrian.SIT
	w = 1.0
	stay = randf_range(STAY_LONG.x, STAY_LONG.y)
	var back: Vector3 = bench.global_basis.z
	_yaw = atan2(-back.x, -back.z)
	ped.global_position = perch()
	ped.rotation.y = _yaw


## Siedzi, siada albo wstaje.
func tick(dt: float) -> void:
	ped.vel = Vector3.ZERO
	ped._push = Vector3.ZERO
	if bench == null:                       # nie powinno się zdarzyć: ławki już nie ma
		ped._set_state(Pedestrian.WALK)
		return
	var out: Vector3 = bench.global_basis.z
	var home: float = atan2(-out.x, -out.z)
	var t: float = ped._state_t
	var front: Vector3 = bench.to_global(bench.front(seat))
	front.y = ped._ground_y
	if ped.state == Pedestrian.SIT:
		ped.pause_t = maxf(ped.pause_t - dt, 0.0)
		if ped.pause_t <= 0.0 and not ped.busy:
			ped.face_on = false
		if t < TURN + DOWN:
			ped.rotation.y = lerp_angle(_yaw, home, smoothstep(0.0, TURN + 0.1, t))
			ped.global_position = ped.global_position.lerp(front, minf(dt * 8.0, 1.0)) if t < TURN else front.lerp(perch(), smoothstep(0.0, DOWN, t - TURN))
		else:
			ped.global_position = perch()
			var want: float = home
			if ped.face_on and ped.busy:    # do rozmówcy obraca się tylko trochę
				var to: Vector3 = ped.face_target - ped.global_position
				want += clampf(wrapf(atan2(-to.x, -to.z) - home, -PI, PI), -TWIST, TWIST)
			ped.rotation.y = lerp_angle(ped.rotation.y, want, minf(1.0, dt * 4.0))
			if ped._hurry_t > 0.0 or t > stay and not ped.busy and _way_out():
				rise()
	else:
		ped.rotation.y = lerp_angle(ped.rotation.y, home, minf(1.0, dt * 6.0))
		ped.global_position = perch().lerp(front, smoothstep(0.0, DOWN, t))
		if t >= DOWN:
			quit()
			ped._set_state(Pedestrian.WALK)
	ped._update_anim(0.0, ped.state, dt)


## Kto siadł na ławce daleko od chodnika, nie wstaje sam z siebie - nie miałby dokąd pójść.
func _way_out() -> bool:
	if ped.node_a >= 0:
		return true
	stay = ped._state_t + 20.0
	var n: int = ped.manager.graph.nearest(ped.global_position, 16.0)
	if n < 0:
		return false
	var from: Vector3 = bench.to_global(bench.front(seat))
	var to: Vector3 = (ped.manager.graph.pos[n] - from) * Vector3(1, 0, 1)
	return ped._clear_dist(from, to.normalized(), to.length()) >= to.length() - 0.05


func rise() -> void:
	if ped.state == Pedestrian.SIT:
		ped._set_state(Pedestrian.RISE)


## Rezygnuje z ławki: idzie dalej swoją drogą.
func quit() -> void:
	if bench == null:
		return
	if bench.folk[seat] == ped:
		bench.folk[seat] = null
	bench = null
	cool = randf_range(REST.x, REST.y) / fond
	if ped.has_goal and ped.chasing == null and not ped.persistent:
		ped.has_goal = false
		ped.goal_slack = 0.55
	if ped.node_a < 0 and ped.manager != null:
		ped._to_sidewalk()


## Gracz `peer` klapnął na miejsce, do którego właśnie szedł.
func beaten(peer: int) -> void:
	var there: bool = ped.state == Pedestrian.WALK
	quit()
	if there:
		ped.manager.social.on_seat_taken(ped, peer)
	elif ped.is_seated():
		ped._set_state(Pedestrian.WALK)


## Host: ławka uciekła spod tyłka (`peer` - kto ją zabrał, 0 = auto albo nikt z ekipy).
func spill(peer: int) -> void:
	var sat: bool = ped.is_seated() and w > 0.3
	var out: Vector3 = bench.global_basis.z if bench != null else ped.facing()
	quit()
	if not sat:
		if ped.is_seated():
			ped._set_state(Pedestrian.WALK)
		return
	var side: Vector3 = out.cross(Vector3.UP) * randf_range(-0.5, 0.5)
	ped.manager.knock(ped, (out + side) * randf_range(0.95, 1.35) + Vector3.UP * randf_range(1.35, 1.75), 0.8, false, "lawka", peer)


# --- Poza (u wszystkich) ------------------------------------------------------------------------------------------

func advance(st: int, dt: float) -> void:
	_since = _since + dt if st == _last else 0.0
	_last = st
	var on: bool = st == Pedestrian.SIT and _since >= TURN
	if st == Pedestrian.DOWN or st == Pedestrian.UP:
		w = 0.0
	else:
		w = move_toward(w, 1.0 if on else 0.0, dt / DOWN)
	_t += dt


## Po animacji (Pedestrian): nogi i - gdy nie gestykuluje ani nic nie trzyma - ręce na udach.
func pose(dt: float) -> void:
	if w <= 0.0:
		_arms = 0.0
		return
	var sk: Skeleton3D = ped.skeleton
	var k: float = smoothstep(0.0, 1.0, w)
	legs(sk, _bones, k, _swing(0), _swing(1), float(_style[2]))
	var free: bool = not Pedestrian._gesture_clips.has(ped._clip) and ped._gest_w < 0.05 and not ped.is_carrying()
	_arms = move_toward(_arms, 1.0 if free else 0.0, dt * 3.0)
	var a: float = k * smoothstep(0.0, 1.0, _arms)
	if a <= 0.001:
		return
	for i in 2:
		var side: String = ["Right", "Left"][i]
		if i == 0 and (ped._cane != null or ped._phone != null and ped._phone._own):
			continue                        # laska i telefon mają swoją rękę
		var sg: float = 1.0 if i == 0 else -1.0
		var yaw := Basis(Vector3.UP, ped.rotation.y)
		var hipj: Vector3 = sk.global_transform * sk.get_bone_global_pose(_bones[side + "UpLeg"]).origin
		var lay: Basis
		var on: Vector3
		if ped.variant in WIDE:
			lay = Pedestrian.palm_axes(i, Vector3.DOWN - yaw.x * sg * 0.5, -yaw.z * 0.8 + yaw.x * sg * 0.35 + Vector3.DOWN * 0.45)
			var arm: Vector3 = sk.global_transform * sk.get_bone_global_pose(_bones[side + "Arm"]).origin
			on = Vector3(arm.x, hipj.y, arm.z) + yaw.x * sg * 0.075 * ped.size - yaw.z * 0.03
			on.y = ped.floor_y() + TOP + 0.045
		else:
			var knee: Vector3 = sk.global_transform * sk.get_bone_global_pose(_bones[side + "Leg"]).origin
			lay = Pedestrian.palm_axes(i, Vector3.DOWN, -yaw.z + yaw.x * -sg * 0.35 + Vector3.DOWN * 0.15)
			on = hipj.lerp(knee, 0.72) + Vector3.UP * (float(SEAT_OF[ped.variant][2]) + 0.015) * ped.size
		var wrist: Vector3 = on - lay * (Pedestrian.GRIP_AT * Vector3(sg, 1.0, 1.0)) * ped.size
		var to_sk: Transform3D = sk.global_transform.affine_inverse()
		Pedestrian.two_bone(sk, _bones[side + "Arm"], _bones[side + "ForeArm"], _bones[side + "Hand"], to_sk * wrist,
				(to_sk.basis * (yaw.x * sg * 0.9 + yaw.z * 0.5 + Vector3.DOWN * 0.3)).normalized(), a)
		Pedestrian.hand_turn(sk, i, lay, a)


func _swing(i: int) -> float:
	var big: float = 0.75 + 0.25 * sin(_t * 0.6 + ped.id)
	return 0.16 + float(_style[0]) * big * sin(_t * TAU * float(_style[1]) + float(_style[3]) * i)


## Kości potrzebne do siedzenia: nazwa bez przedrostka -> numer.
static func bones_of(sk: Skeleton3D) -> Dictionary:
	var out: Dictionary = {}
	for b: String in ["Hips", "LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot", "LeftArm", "LeftForeArm", "LeftHand",
			"RightArm", "RightForeArm", "RightHand"]:
		out[b] = sk.find_bone("mixamorig_" + b)
	return out


## Sadza szkielet Mixamo z wagą `k`: biodra prosto i na wysokości stania, uda poziomo do przodu, łydki w dół z wychyleniem right / left [rad].
static func legs(sk: Skeleton3D, bones: Dictionary, k: float, right: float, left: float, apart: float) -> void:
	var hb: int = bones["Hips"]
	var rest: Transform3D = sk.get_bone_global_rest(hb)
	var now: Transform3D = sk.get_bone_global_pose(hb)
	var parent: int = sk.get_bone_parent(hb)
	var up: Transform3D = sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
	sk.set_bone_pose_position(hb, up.affine_inverse() * now.origin.lerp(rest.origin, k))
	_turn(sk, hb, Basis(Vector3.RIGHT, -0.07) * rest.basis.orthonormalized(), k)
	for i in 2:
		var side: String = ["Right", "Left"][i]
		var out := Basis(Vector3.UP, deg_to_rad(apart) * (-1.0 if i == 0 else 1.0))
		var a: float = right if i == 0 else left
		_aim(sk, bones[side + "UpLeg"], bones[side + "Leg"], out * Basis(Vector3.RIGHT, -PI * 0.5 + 0.10), k)
		_aim(sk, bones[side + "Leg"], bones[side + "Foot"], out * Basis(Vector3.RIGHT, -a), k)
		_turn(sk, bones[side + "Foot"], out * Basis(Vector3.RIGHT, 0.12 - a * 0.7) * sk.get_bone_global_rest(bones[side + "Foot"]).basis.orthonormalized(), k)


## Kość `b` prosto w dół, w stronę kości `c`, a potem obrócona o `r` (układ szkieletu).
static func _aim(sk: Skeleton3D, b: int, c: int, r: Basis, k: float) -> void:
	var rest: Transform3D = sk.get_bone_global_rest(b)
	var dir: Vector3 = (sk.get_bone_global_rest(c).origin - rest.origin).normalized()
	_turn(sk, b, r * Basis(Quaternion(dir, Vector3.DOWN)) * rest.basis.orthonormalized(), k)


## Obraca kość z wagą `k` tak, żeby stała w układzie szkieletu jak `want`.
static func _turn(sk: Skeleton3D, b: int, want: Basis, k: float) -> void:
	var now: Quaternion = sk.get_bone_global_pose(b).basis.get_rotation_quaternion()
	Pedestrian._rotate_global(sk, b, Basis(now.slerp(want.get_rotation_quaternion(), k) * now.inverse()))
