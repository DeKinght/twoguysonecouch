class_name WorkerMotion
extends RefCounted
## Ruch robotnika liczony na żywo i nakładany na animację bazową (stanie, noszenie, kucanie): kroki, kołysanie, zamach rąk,
## obrót w miejscu, lot i lądowanie, sięganie do niesionej rzeczy oraz krótkie gesty (popchnięcie, rzut, użycie, potknięcie).
##
## Gotowe klipy nie nadają się do nóg długości 30 cm przy biegu 6 m/s (stopy ślizgały się o całą drogę), więc nogi liczy IK:
## stopa stojąca jedzie do tyłu tak szybko, jak postać do przodu, a podeszwa nigdy nie schodzi pod podłogę.
##
## Wszystko w układzie postaci: metry, -Z = przód, +X = prawo, stopy na y = 0. Wołane przez CharacterModel:
## advance(delta) co klatkę i apply() po nałożeniu animacji. Nic nie leci po sieci - każdy liczy to z ruchu, który widzi.

## Punkty podeszwy względem kostki: pięta, śródstopie, czubek.
const SOLE: Array[Vector3] = [Vector3(0, -0.11, 0.10), Vector3(0, -0.11, -0.10), Vector3(0, -0.10, -0.19)]
const LEG_STRETCH: float = 1.22       ## kreskówkowe wydłużenie nogi i ręki, gdy cel jest za daleko
const ARM_STRETCH: float = 1.22
const TURN_LAG: float = 0.62          ## tyle [rad] tułów może się obrócić, zanim nogi zrobią krok w miejscu
const SIDES: Array[String] = ["L", "R"]
## Gesty: nazwa -> czas [s].
const ACTS: Dictionary = {"shove": 0.5, "throw": 0.55, "use": 0.5, "stumble": 0.7, "hurt": 0.45}
## Drobne odruchy przy staniu: nazwa -> czas [s].
const FIDGETS: Dictionary = {"look": 3.4, "helmet": 2.2, "sweat": 2.2, "belly": 2.6, "stretch": 2.8, "tap": 2.6}

# --- Wejście (ustawia CharacterModel / Player) ---
var velocity: Vector3 = Vector3.ZERO  ## względem podłoża, w układzie postaci [m/s]
var yaw: float = 0.0                  ## obrót postaci w świecie
var on_floor: bool = true
var crouch: float = 0.0
var holding: bool = false
var active: bool = false              ## leżenie, siedzenie i emotki mają własne animacje
var gear_in_hand: bool = false
var item: Node3D = null               ## niesiona rzecz (Grabbable) albo null
var item_size: Vector3 = Vector3.ZERO
var load_kg: float = 0.0              ## ile dźwiga ta osoba
var windup: float = 0.0               ## zamach do rzutu 0..1

var contacts: int = 0                 ## ile razy stopa dotknęła ziemi (rytm kroków)

var _m: CharacterModel
var _sk: Skeleton3D
var _to_char: Transform3D             ## szkielet -> postać
var _to_sk: Transform3D
var _base_to_char: Transform3D
var _bones: Dictionary = {}
var _rest: Dictionary = {}            ## kość -> spoczynek w układzie postaci
var _fingers: Array = []              ## [kość, spoczynek, obrót przy pełnym zaciśnięciu, kciuk]

var _w: float = 0.0
var _phase: float = 0.0
var _vel: Vector3 = Vector3.ZERO
var _acc: Vector3 = Vector3.ZERO
var _move: float = 0.0                ## 0 = stoi, 1 = idzie
var _stride: float = 0.0
var _duty: float = 0.6
var _run: float = 0.0
var _dir: Vector3 = Vector3.FORWARD
var _lag: float = 0.0
var _last_yaw: float = 0.0
var _has_yaw: bool = false
var _stepping: float = 0.0
var _air: float = 0.0
var _air_time: float = 0.0
var _fall_v: float = 0.0
var _land: float = 0.0
var _land_t: float = 9.0
var _time: float = 0.0
var _hold_w: float = 0.0
var _gear_w: float = 0.0
var _wind: float = 0.0
var _load: float = 0.0
var _hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _hands_w: float = 0.0
var _act: String = ""
var _act_t: float = 0.0
var _fidget: String = ""
var _fidget_t: float = 0.0
var _fidget_wait: float = 4.0
var _stretched: bool = false

var emote: String = ""                ## trwająca emotka (WorkerEmotes) - ustawia CharacterModel
var _emote_id: String = ""
var _emote_t: float = 0.0
var _emote_w: float = 0.0


func setup(model: CharacterModel) -> void:
	_m = model
	_sk = model.skeleton
	_to_char = model.transform.affine_inverse() * model._skeleton_in_parent()
	_base_to_char = _to_char
	_to_sk = _to_char.affine_inverse()
	for logical: String in CharacterModel.MIXAMO_BONES:
		var i: int = _sk.find_bone(CharacterModel.MIXAMO_BONES[logical])
		_bones[logical] = i
		_rest[logical] = _to_char * _sk.get_bone_global_rest(i)
	for side: String in SIDES:
		var prefix: String = "mixamorig_%sHand" % ("Left" if side == "L" else "Right")
		var a: int = _sk.find_bone(prefix + "Index1")
		var b: int = _sk.find_bone(prefix + "Pinky1")
		if a < 0 or b < 0:
			continue
		var axis: Vector3 = (_sk.get_bone_global_rest(a).origin - _sk.get_bone_global_rest(b).origin).normalized()
		if side == "L":
			axis = -axis
		for finger: String in CharacterModel.GRIP_FINGERS + (["Thumb"] as Array[String]):
			for j in 3:
				var i: int = _sk.find_bone(prefix + finger + str(j + 1))
				if i < 0:
					continue
				var full: float = CharacterModel.GRIP_THUMB[j] if finger == "Thumb" else CharacterModel.GRIP_ANGLES[j]
				var bg: Quaternion = _sk.get_bone_global_rest(i).basis.get_rotation_quaternion()
				_fingers.append([i, _sk.get_bone_rest(i).basis.get_rotation_quaternion(),
						bg.inverse() * Quaternion(axis, deg_to_rad(full)) * bg, side, finger == "Index"])
	_fidget_wait = randf_range(3.0, 9.0)


## Krótki gest (ACTS), od początku.
func act(name: String) -> void:
	if ACTS.has(name):
		_act = name
		_act_t = 0.0
		_fidget = ""


func fidget(name: String) -> void:
	_fidget = name
	_fidget_t = 0.0


# --- Czas ---------------------------------------------------------------------------------------------------------

func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	_time += delta
	_w = move_toward(_w, 1.0 if active else 0.0, delta * (7.0 if active else 9.0))
	var k: float = 1.0 - exp(-14.0 * delta)
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var before: Vector3 = _vel
	_vel = _vel.lerp(flat, k)
	_acc = _acc.lerp((_vel - before) / delta, 1.0 - exp(-7.0 * delta))
	var speed: float = _vel.length()
	if speed > 0.25:
		_dir = _dir.slerp(_vel / speed, minf(1.0, delta * 14.0)).normalized() if _dir.dot(_vel) > -0.9 * speed else _vel / speed
	_run = smoothstep(2.1, 4.0, speed) * (1.0 - 0.8 * crouch) * (0.35 if holding else 1.0)
	_turn(delta, speed)
	_flight(delta)
	_gait(delta, speed)

	_hold_w = move_toward(_hold_w, 1.0 if holding else 0.0, delta * 6.0)
	_gear_w = move_toward(_gear_w, 1.0 if gear_in_hand and not holding else 0.0, delta * 5.0)
	_wind = lerpf(_wind, windup, 1.0 - exp(-10.0 * delta))
	_load = lerpf(_load, clampf(load_kg / 45.0, 0.0, 1.0) if holding else 0.0, 1.0 - exp(-5.0 * delta))
	_reach_item(delta)
	if _act != "":
		_act_t += delta
		if _act_t >= float(ACTS[_act]):
			_act = ""
	_emote_w = move_toward(_emote_w, 1.0 if emote != "" else 0.0, delta * (9.0 if emote != "" else 6.0))
	if emote != "":
		_emote_t += delta
	_idle_life(delta, speed)


## Nogi zostają na ziemi, gdy gracz się rozgląda; dopiero dalszy obrót robi krok w miejscu.
func _turn(delta: float, speed: float) -> void:
	var turned: float = wrapf(yaw - _last_yaw, -PI, PI) if _has_yaw else 0.0
	_last_yaw = yaw
	_has_yaw = true
	if absf(turned) > 1.5:
		turned = 0.0  # teleport
	_lag = clampf(_lag - turned, -1.1, 1.1)
	if speed > 0.35 or not on_floor:
		_lag = lerpf(_lag, 0.0, 1.0 - exp(-12.0 * delta))
		_stepping = 0.0
	elif absf(_lag) > TURN_LAG or (_stepping > 0.0 and absf(_lag) > 0.04):
		_stepping = 1.0
		_lag = move_toward(_lag, 0.0, delta * (2.6 + absf(_lag) * 5.0))
	else:
		_stepping = 0.0


func _flight(delta: float) -> void:
	if on_floor:
		if _air_time > 0.12 and _fall_v < -1.5:
			_land = clampf(-_fall_v * 0.016, 0.0, 0.085)
			_land_t = 0.0
		_air_time = 0.0
		_fall_v = 0.0
	else:
		_air_time += delta
		_fall_v = minf(velocity.y, _fall_v * 0.98)
	_land_t += delta
	_air = move_toward(_air, 1.0 if _air_time > 0.07 else 0.0, delta * (9.0 if _air_time > 0.0 else 14.0))


## Długość kroku i rytm: krótkie nogi biegną częściej, a nie ślizgają się dalej.
func _gait(delta: float, speed: float) -> void:
	var go: bool = speed > 0.3 or _stepping > 0.0
	_move = move_toward(_move, 1.0 if go and on_floor else 0.0, delta * 7.0)
	_duty = lerpf(0.58, 0.31, _run)
	var longest: float = lerpf(0.30, 0.46, _run) * (1.0 - 0.1 * crouch)
	var rate: float = 2.4
	if speed > 0.3:
		rate = clampf(speed * _duty / longest, 1.5, 2.9 + speed * 0.28)
		_stride = lerpf(_stride, minf(speed * _duty / rate, longest), 1.0 - exp(-12.0 * delta))
	else:
		_stride = lerpf(_stride, 0.0, 1.0 - exp(-12.0 * delta))
	if not go and _move <= 0.0:
		_phase = 0.0
		return
	var prev: float = _phase
	_phase = fposmod(_phase + rate * delta, 1.0)
	if _phase < prev or (prev < 0.5 and _phase >= 0.5):
		contacts += 1


## Emotka od początku ("" = koniec; poza schodzi płynnie).
func start_emote(id: String) -> void:
	emote = id
	if id != "":
		_emote_id = id
		_emote_t = 0.0
		_fidget = ""
		_act = ""


## Skok do chwili t (podgląd klatek).
func seek_emote(t: float) -> void:
	_emote_t = t
	_emote_w = 1.0


func _reach_item(delta: float) -> void:
	var ok: bool = holding and is_instance_valid(item) and item.is_inside_tree() and _m.is_inside_tree()
	_hands_w = move_toward(_hands_w, 1.0 if ok else 0.0, delta * 6.0)
	if not ok:
		return
	var to_item: Transform3D = item.global_transform.orthonormalized().affine_inverse() * _m.global_transform
	var half: Vector3 = item_size * 0.5
	for i in 2:
		var s: float = -1.0 if i == 0 else 1.0
		var shoulder: Vector3 = _rest["UpperArm." + SIDES[i]].origin
		# Miejsce na rzeczy najbliżej barku, trochę szerzej niż on - ręce obejmują ją z boków.
		var p: Vector3 = to_item * (shoulder + Vector3(s * 0.12, -0.06, 0.0))
		var at: Vector3 = to_item.affine_inverse() * p.clamp(-half, half)
		_hands[i] = _hands[i].lerp(at, 1.0 - exp(-20.0 * delta)) if _hands_w > 0.05 else at


func _idle_life(delta: float, speed: float) -> void:
	var still: bool = active and on_floor and speed < 0.2 and not holding and not gear_in_hand and crouch < 0.3 and _act == "" and _emote_w <= 0.0 \
			and _stepping == 0.0 and _wind < 0.05
	if not still:
		_fidget = ""
		_fidget_wait = maxf(_fidget_wait, 3.0)
		return
	if _fidget != "":
		_fidget_t += delta
		if _fidget_t >= float(FIDGETS[_fidget]):
			_fidget = ""
			_fidget_wait = randf_range(5.0, 12.0)
		return
	_fidget_wait -= delta
	if _fidget_wait <= 0.0:
		fidget(FIDGETS.keys().pick_random())


# --- Poza ---------------------------------------------------------------------------------------------------------

## Zebrane w tej klatce: przesunięcie bioder, obroty tułowia [stopnie: X w tył +, Y w lewo +, Z w lewo +] i cele dłoni.
var _hip_at: Vector3
var _hip_rot: Vector3
var _chest_rot: Vector3
var _head_rot: Vector3
var _arm_rot: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _elbow: Array[float] = [0.0, 0.0]
var _goal: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _goal_w: Array[float] = [0.0, 0.0]
var _curl: Array[float] = [0.0, 0.0]
var _index: Array[float] = [0.0, 0.0]                 ## wskazujący wyprostowany mimo zaciśniętej dłoni
var _on_head: Array[float] = [0.0, 0.0]               ## cel dłoni rusza się razem z głową
var _grab: Array[float] = [0.0, 0.0]                  ## w celu ma być środek dłoni, a nie nadgarstek
var _foot_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _foot_rot: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _foot_w: Array[float] = [0.0, 0.0]
var _pole_out: Array[float] = [0.0, 0.0]
var _wrist: Array[float] = [0.0, 0.0]
var _spin: float = 0.0


func apply() -> void:
	if _stretched:
		_stretched = false
		for logical: String in ["LowerLeg.L", "Foot.L", "LowerLeg.R", "Foot.R", "LowerArm.L", "Hand.L", "LowerArm.R", "Hand.R"]:
			_sk.set_bone_pose_position(_bones[logical], _sk.get_bone_rest(_bones[logical]).origin)
	if _w <= 0.0:
		return
	_to_char = _base_to_char
	_to_sk = _to_char.affine_inverse()
	_hip_at = Vector3.ZERO
	_hip_rot = Vector3.ZERO
	_chest_rot = Vector3.ZERO
	_head_rot = Vector3.ZERO
	for i in 2:
		_arm_rot[i] = Vector3.ZERO
		_elbow[i] = 0.0
		_goal_w[i] = 0.0
		_curl[i] = 0.3
		_index[i] = 0.0
		_on_head[i] = 0.0
		_grab[i] = 0.0
		_pole_out[i] = 0.0
		_wrist[i] = 0.0
		_foot_w[i] = 0.0
	_spin = 0.0
	_body()
	_arms()
	_gestures()
	if _emote_w > 0.0:
		WorkerEmotes.pose(self, _emote_id, _emote_t)
	# Obrót całej postaci (taniec): liczymy jak zwykle, tylko cały układ jest przekręcony.
	_to_char = _base_to_char
	if _spin != 0.0:
		_to_char = Transform3D(Basis(Vector3.UP, -_spin * _emote_w), Vector3.ZERO) * _base_to_char
		_hip_rot.y += rad_to_deg(_spin * _emote_w)
	_to_sk = _to_char.affine_inverse()
	_pose_body()
	_pose_arms()
	_pose_legs()
	_pose_fingers()


func _body() -> void:
	var ground: float = 1.0 - _air
	var go: float = _move * ground
	var walk: float = clampf(_vel.length() / 1.4, 0.0, 1.0) * go
	var mid: float = _phase - _duty * 0.5            # 0 = lewa stopa w połowie stania
	# Biodra: niżej w ruchu, żeby nogi sięgały; w biegu lot między krokami, w chodzie wahadło nad stopą.
	_hip_at.y -= lerpf(0.012, 0.034, _run) * go + 0.03 * _load
	_hip_at.y -= cos(mid * TAU * 2.0) * lerpf(-0.009, 0.036, _run) * maxf(walk, 0.35 * _stepping * go)
	_hip_at.x -= cos(mid * TAU) * lerpf(0.026, 0.012, _run) * maxf(walk, 0.5 * _stepping * go)
	# Brzuchaty chód: tułów kiwa się nad stojącą nogą, miednica idzie za nogą z przodu, klatka odwrotnie.
	var rock: float = cos(mid * TAU) * lerpf(5.0, 3.0, _run) * walk
	var twist: float = cos(_phase * TAU) * lerpf(7.0, 11.0, _run) * walk * -_dir.z
	_hip_rot += Vector3(0, -twist, rock)
	_chest_rot += Vector3(0, twist * (1.9 - 1.4 * _hold_w), -rock * 0.45)
	_head_rot += Vector3(0, -twist * (0.9 - 0.4 * _hold_w), -rock * 0.4)
	# Pochylenie w stronę ruchu i przeciążenie: rusza - do przodu, hamuje - do tyłu.
	var lean: Vector3 = _dir * lerpf(3.0, 11.0, _run) * walk * (1.0 - 0.6 * _hold_w) + (_acc * 0.75).limit_length(11.0) * ground
	_hip_rot += Vector3(lean.z * 0.45, 0, -lean.x * 0.45)
	_chest_rot += Vector3(lean.z * 0.55, 0, -lean.x * 0.45)
	_head_rot += Vector3(-lean.z * 0.7, 0, lean.x * 0.6)
	# Głowa lekko dogania ruch tułowia.
	_head_rot.x += sin(mid * TAU * 2.0) * lerpf(1.0, 2.6, _run) * walk
	# Ciężar odchyla do tyłu i drży.
	_chest_rot.x += 7.0 * _load
	_head_rot.x -= 4.0 * _load
	_head_rot.z += sin(_time * 34.0) * 0.7 * smoothstep(0.6, 1.0, _load)
	# Stanie: ciężar przechodzi z nogi na nogę, brzuch oddycha.
	var rest: float = (1.0 - _move) * ground * (1.0 - _hold_w * 0.7)
	var shift: float = sin(_time * 0.55) + 0.35 * sin(_time * 1.27 + 1.0)
	_hip_at.x += shift * 0.013 * rest
	_hip_at.y += (sin(_time * 2.1) * 0.003 - absf(shift) * 0.004) * rest
	_hip_rot.z -= shift * 1.8 * rest
	_chest_rot += Vector3(sin(_time * 2.1) * 1.2, 0, shift * 2.0) * rest
	# Nogi zostały z tyłu za obrotem: biodra trochę też, klatka i głowa patrzą już w nową stronę.
	var lag: float = rad_to_deg(_lag) * ground
	_hip_rot.y += lag * 0.62
	_chest_rot.y -= lag * lerpf(0.42, 0.62, _hold_w)
	_head_rot.y -= lag * lerpf(0.20, 0.0, _hold_w)
	# Lądowanie: ugięcie i odbicie.
	if _land_t < 0.7:
		var dip: float = _land * exp(-_land_t * 6.0) * cos(_land_t * 11.0) * ground
		_hip_at.y -= dip
		_chest_rot.x -= dip * 170.0
		_head_rot.x += dip * 90.0
		for i in 2:
			_arm_rot[i].z += (-1.0 if i == 0 else 1.0) * dip * 420.0
	# Lot: w górę kolana pod brzuch, w dół ręce szukają powietrza.
	var up: float = clampf(velocity.y / 4.0, 0.0, 1.0) * _air
	var down: float = smoothstep(2.0, 7.5, -velocity.y) * _air
	_chest_rot.x += -6.0 * up + 5.0 * down
	_hip_rot.x += 5.0 * down


func _arms() -> void:
	var go: float = _move * (1.0 - _air) * clampf(_vel.length() / 1.2, 0.0, 1.0)
	var free: float = 1.0 - _hold_w
	var swing: float = cos(_phase * TAU) * lerpf(24.0, 36.0, _run) * go * lerpf(0.45, 1.0, absf(_dir.z)) * -signf(_dir.z + 0.0001)
	var down: float = smoothstep(2.0, 7.5, -velocity.y) * _air
	for i in 2:
		var s: float = -1.0 if i == 0 else 1.0
		var mine: float = swing * s
		_arm_rot[i].x += (mine - 6.0 * _run * go) * free
		_arm_rot[i].z += s * (lerpf(1.0, 4.0, _run) * go + 3.0 * absf(sin(_time * 1.05)) * (1.0 - go)) * free
		_elbow[i] += (lerpf(8.0, 66.0, _run) * go + maxf(mine, 0.0) * 0.45) * free
		_curl[i] = lerpf(0.14, 0.95, maxf(_run, 0.35) * go)
		# Lot
		_arm_rot[i].z += s * (26.0 * _air + down * (30.0 + sin(_time * 21.0 + float(i) * 0.7) * 24.0)) * free
		_arm_rot[i].x += (10.0 * _air + down * sin(_time * 17.0 + float(i) * PI) * 26.0) * free
		_elbow[i] += 18.0 * _air * free
		# Niesiona rzecz: dłonie idą do niej, a nie w powietrze przed sobą.
		if _hands_w > 0.0:
			_goal[i] = _hands[i]
			_goal_w[i] = _hands_w
			_curl[i] = 0.35
	if _gear_w > 0.0:
		_arm_rot[1].x += 14.0 * _gear_w
		_elbow[1] += 52.0 * _gear_w
		_curl[1] = lerpf(_curl[1], 0.85, _gear_w)
	if _wind > 0.01:
		# Zamach: tułów w tył i w bok, rzecz nad ramię.
		_chest_rot += Vector3(15.0, -10.0, 0.0) * _wind
		_hip_rot.x += 5.0 * _wind
		_hip_at += Vector3(0, -0.03, 0.035) * _wind
		_head_rot += Vector3(-12.0, 8.0, 0.0) * _wind


## Obwiednia gestu: narasta do `a`, trzyma do `b`, wraca do końca.
static func _env(t: float, a: float, b: float, end: float) -> float:
	return smoothstep(0.0, a, t) * (1.0 - smoothstep(b, end, t))


func _hand_to(i: int, at: Vector3, w: float) -> void:
	_goal[i] = _goal[i].lerp(at, w) if _goal_w[i] > 0.0 else at
	_goal_w[i] = maxf(_goal_w[i], w)


func _gestures() -> void:
	match _act:
		"shove":
			var back: float = _env(_act_t, 0.07, 0.08, 0.15)
			var push: float = _env(_act_t - 0.08, 0.07, 0.17, 0.42)
			var w: float = _env(_act_t, 0.07, 0.28, 0.5)
			_chest_rot.x += 9.0 * back - 17.0 * push
			_hip_rot.x -= 5.0 * push
			_hip_at += Vector3(0, -0.025, 0.03 * back - 0.07 * push)
			_head_rot.x += 13.0 * push
			for i in 2:
				var s: float = -1.0 if i == 0 else 1.0
				_hand_to(i, Vector3(s * 0.15, 0.80 + 0.03 * push, lerpf(-0.20, -0.56, push)), w)
				_curl[i] = 0.0
		"throw":
			var go: float = _env(_act_t, 0.09, 0.20, 0.55)
			_chest_rot += Vector3(-24.0, 12.0, 0.0) * go
			_hip_rot.x -= 6.0 * go
			_hip_at += Vector3(0, -0.035, -0.06) * go
			_head_rot.x += 18.0 * go
			for i in 2:
				_hand_to(i, Vector3((-1.0 if i == 0 else 1.0) * 0.17, lerpf(1.12, 0.92, smoothstep(0.0, 0.2, _act_t)), -0.52), go)
				_curl[i] = 0.0
		"use":
			var w: float = _env(_act_t, 0.12, 0.24, 0.5)
			_hand_to(1, Vector3(0.12, 0.86, -0.55), w)
			_chest_rot += Vector3(-4.0, 9.0, 0.0) * w
			_curl[1] = 0.2
		"stumble":
			var w: float = _env(_act_t, 0.08, 0.35, 0.7)
			_chest_rot.x -= 26.0 * w
			_hip_at += Vector3(0, -0.04, -0.03) * w
			_head_rot.x += 20.0 * w
			for i in 2:
				var s: float = -1.0 if i == 0 else 1.0
				_arm_rot[i] += Vector3(sin(_act_t * 26.0 + float(i) * PI) * 55.0, 0, s * 62.0) * w * (1.0 - _hold_w)
		"hurt":
			var w: float = _env(_act_t, 0.05, 0.12, 0.45)
			_chest_rot += Vector3(-10.0, 0, 9.0) * w
			_head_rot += Vector3(-8.0, 0, 14.0) * w
			_hip_at.y -= 0.025 * w
	if _fidget != "":
		_pose_fidget(_fidget_t, float(FIDGETS[_fidget]))


func _pose_fidget(t: float, end: float) -> void:
	var w: float = _env(t, 0.45, end - 0.55, end)
	match _fidget:
		"look":
			var side: float = _env(t, 0.5, 1.2, 1.7) - _env(t - 1.6, 0.5, 1.2, 1.7)
			_head_rot += Vector3(0, 38.0, 3.0) * side
			_chest_rot.y += 12.0 * side
		"helmet":  # poprawia kask
			_hand_to(1, Vector3(0.21, 1.13 + 0.012 * sin(t * 14.0) * w, -0.18), w)
			_head_rot += Vector3(-7.0 + sin(t * 14.0) * 2.0, -4.0, -5.0) * w
			_curl[1] = 0.55
		"sweat":  # ociera czoło przedramieniem
			var wipe: float = smoothstep(0.6, 1.35, t)
			_hand_to(1, Vector3(lerpf(-0.02, 0.24, wipe), 1.06, -0.24), w)
			_head_rot += Vector3(6.0, lerpf(9.0, -12.0, wipe), 0) * w
			_curl[1] = 0.7
		"belly":  # klepie się po brzuchu
			for i in 2:
				var s: float = -1.0 if i == 0 else 1.0
				_hand_to(i, Vector3(s * 0.17, 0.56 + 0.02 * absf(sin(t * 9.0)), -0.27 - 0.035 * absf(sin(t * 9.0))), w)
				_curl[i] = 0.12
			_chest_rot.x += 6.0 * w
			_head_rot.x -= 12.0 * w
		"stretch":  # prostuje krzyż, ręce na biodra
			for i in 2:
				_hand_to(i, Vector3((-1.0 if i == 0 else 1.0) * 0.235, 0.545, 0.04), w)
				_pole_out[i] = w
				_curl[i] = 0.5
			var bend: float = _env(t - 0.5, 0.6, 1.3, 1.9)
			_chest_rot.x += 15.0 * bend
			_hip_at.z -= 0.035 * bend
			_head_rot.x += 14.0 * bend
		"tap":  # tupie, czekając
			for i in 2:
				_hand_to(i, Vector3((-1.0 if i == 0 else 1.0) * 0.235, 0.545, -0.075), w)
				_pole_out[i] = w
				_curl[i] = 0.6
			_head_rot += Vector3(-3.0, -14.0, 6.0) * w
			_hip_at.x -= 0.02 * w


# --- Klocki dla WorkerEmotes (waga emotki doliczana tutaj) -------------------------------------------------------

func hips(offset: Vector3) -> void:
	_hip_at += offset * _emote_w


func pelvis(deg: Vector3) -> void:
	_hip_rot += deg * _emote_w


func chest(deg: Vector3) -> void:
	_chest_rot += deg * _emote_w


func head(deg: Vector3) -> void:
	_head_rot += deg * _emote_w


## Dłoń i (0 = lewa) do punktu; on_head: punkt należy do głowy; grab: punkt ma trafić we wnętrze dłoni.
func hand(i: int, at: Vector3, w: float, on_head: float, grab: float) -> void:
	w = clampf(w, 0.0, 1.0) * _emote_w
	if w <= 0.0:
		return
	var before: float = _goal_w[i]
	var mix_in: float = w / maxf(w + before * (1.0 - w), 0.0001)
	_goal[i] = _goal[i].lerp(at, mix_in)
	_on_head[i] = lerpf(_on_head[i], on_head, mix_in)
	_grab[i] = lerpf(_grab[i], grab, mix_in)
	_goal_w[i] = 1.0 - (1.0 - before) * (1.0 - w)


## Ręka na biodrze, łokieć na zewnątrz.
func akimbo(i: int, w: float) -> void:
	var s: float = -1.0 if i == 0 else 1.0
	hand(i, Vector3(s * 0.235, 0.545, -0.075), w, 0.0, 0.0)
	_pole_out[i] = maxf(_pole_out[i], clampf(w, 0.0, 1.0) * _emote_w)
	_curl[i] = lerpf(_curl[i], 0.6, w)


## Zgięcie nadgarstka [°]: + wierzchem do góry (dłoń prosto), - opada.
func wrist(i: int, deg: float, w: float = 1.0) -> void:
	_wrist[i] = lerpf(_wrist[i], deg, clampf(w, 0.0, 1.0) * _emote_w)


func curl(i: int, amount: float) -> void:
	_curl[i] = lerpf(_curl[i], amount, _emote_w)


func point(i: int, w: float) -> void:
	_index[i] = maxf(_index[i], w * _emote_w)
	_curl[i] = lerpf(_curl[i], 0.95, w * _emote_w)


## Stopa: przesunięcie od zwykłego miejsca (y = nad ziemią), czubek w górę [°] i obrót na boki [°].
func foot(i: int, offset: Vector3, pitch: float, turn: float, w: float) -> void:
	w = clampf(w, 0.0, 1.0) * _emote_w
	var mix_in: float = w / maxf(w + _foot_w[i] * (1.0 - w), 0.0001) if w > 0.0 else 0.0
	_foot_at[i] = _foot_at[i].lerp(offset, mix_in)
	_foot_rot[i] = _foot_rot[i].lerp(Vector2(pitch, turn), mix_in)
	_foot_w[i] = 1.0 - (1.0 - _foot_w[i]) * (1.0 - w)


func spin(angle: float) -> void:
	_spin = angle


# --- Nakładanie na kości ------------------------------------------------------------------------------------------

static func _euler(deg: Vector3) -> Quaternion:
	return Quaternion.from_euler(deg * (PI / 180.0))


## Kość w układzie postaci.
func _pose(logical: String) -> Transform3D:
	return _to_char * _sk.get_bone_global_pose(_bones[logical])


## Obraca kość o q (osie postaci) wokół jej własnego początku.
func _turn_bone(logical: String, q: Quaternion) -> void:
	var i: int = _bones[logical]
	var c: Quaternion = _to_sk.basis.get_rotation_quaternion()
	var pg: Quaternion = _parent_rotation(i)
	_sk.set_bone_pose_rotation(i, (pg.inverse() * (c * q * c.inverse()) * pg * _sk.get_bone_pose_rotation(i)).normalized())


func _parent_rotation(bone: int) -> Quaternion:
	var parent: int = _sk.get_bone_parent(bone)
	return Quaternion.IDENTITY if parent < 0 else _sk.get_bone_global_pose(parent).basis.get_rotation_quaternion()


func _pose_body() -> void:
	var hips: int = _bones["Hips"]
	_sk.set_bone_pose_position(hips, _sk.get_bone_pose_position(hips) + _to_sk.basis * (_hip_at * _w))
	_turn_bone("Hips", _euler(_hip_rot * _w))
	_turn_bone("Spine", _euler(_chest_rot * 0.5 * _w))
	_turn_bone("Chest", _euler(_chest_rot * 0.5 * _w))
	_turn_bone("Neck", _euler(_head_rot * 0.35 * _w))
	_turn_bone("Head", _euler(_head_rot * 0.65 * _w))


func _pose_arms() -> void:
	for i in 2:
		var side: String = SIDES[i]
		_turn_bone("UpperArm." + side, _euler(_arm_rot[i] * _w))
		# Łokieć zgina się w płaszczyźnie, w której ręka się buja.
		var axis: Vector3 = Quaternion(Vector3.FORWARD, deg_to_rad(-_arm_rot[i].z * 0.5)) * Vector3.RIGHT
		_turn_bone("LowerArm." + side, Quaternion(axis.normalized(), deg_to_rad(_elbow[i] * _w)))
		var w: float = _goal_w[i] * _w
		if w > 0.001:
			var s: float = -1.0 if i == 0 else 1.0
			var at: Vector3 = _goal[i]
			if _on_head[i] > 0.0:
				at = at.lerp(_pose("Head") * ((_rest["Head"] as Transform3D).affine_inverse() * at), _on_head[i])
			if _grab[i] > 0.0:
				var elbow: Vector3 = _pose("UpperArm." + side).origin + Vector3(s * 0.12, -0.14, 0)
				at -= (at - elbow).normalized() * 0.085 * _grab[i]
			_two_bone("UpperArm." + side, "LowerArm." + side, "Hand." + side, at, Vector3(s * 0.75, -1.0, 0.35).lerp(Vector3(s * 1.0, 0.15, 0.45), _pole_out[i]), ARM_STRETCH, w)


func _pose_legs() -> void:
	var go: float = _move * (1.0 - _air)
	var lag := Quaternion(Vector3.UP, _lag * (1.0 - _air))
	var walk: float = clampf(_vel.length() / 1.0, 0.0, 1.0)
	for i in 2:
		var side: String = SIDES[i]
		var s: float = -1.0 if i == 0 else 1.0
		var ankle: Vector3 = _rest["Foot." + side].origin
		var ph: float = fposmod(_phase + 0.5 * i, 1.0)
		var step := Vector3.ZERO
		var clear: float = 0.0
		var pitch: float = 0.0                       # + = czubek w górę
		var ahead: float = -_dir.z                   # 1 = przodem, -1 = tyłem
		if ph < _duty:
			var u: float = ph / _duty
			step = _dir * _stride * (0.5 - u)
			pitch = (lerpf(13.0, 0.0, smoothstep(0.0, 0.25, u)) - lerpf(26.0, 38.0, _run) * smoothstep(0.62, 1.0, u)) * ahead
		else:
			var u: float = (ph - _duty) / (1.0 - _duty)
			step = _dir * _stride * (-0.5 + smoothstep(0.0, 1.0, u))
			var kick: float = sin(PI * u) * (1.0 - u) * _run
			step -= _dir * kick * 0.10
			clear = sin(PI * pow(u, 0.85)) * lerpf(0.05, 0.07, _run) * lerpf(0.6, 1.0, walk) + kick * 0.03
			pitch = lerpf(-lerpf(26.0, 38.0, _run), 13.0, smoothstep(0.15, 0.95, u)) * ahead - kick * 48.0 * maxf(ahead, 0.0)
		if ahead < 0.0:
			pitch *= 0.45
		pitch *= walk * go
		clear *= go
		step *= go
		var tap: float = maxf(sin(_fidget_t * 15.0), 0.0) * 17.0 * _env(_fidget_t, 0.5, 2.0, 2.4) if _fidget == "tap" and i == 1 else 0.0
		pitch += tap
		ankle.x += s * (0.03 * crouch - 0.025 * _run * go)
		var turn: Quaternion = lag * Quaternion(Vector3.RIGHT, deg_to_rad(pitch))
		# Kostka tak wysoko, żeby najniższy punkt podeszwy był dokładnie `clear` nad ziemią, a śródstopie na swoim miejscu.
		var low: float = 9.0
		for p: Vector3 in SOLE:
			low = minf(low, (turn * p).y)
		var ball: Vector3 = lag * SOLE[1] - turn * SOLE[1]
		var pivot: float = 1.0 if tap == 0.0 else 0.0
		var goal: Vector3 = lag * Vector3(ankle.x, 0, ankle.z) + step + Vector3(ball.x, 0, ball.z) * pivot
		goal.y = clear - low
		if _air > 0.0:
			# W locie stopy są pod biodrami, a nie na podłodze.
			var hip: Vector3 = _pose("UpperLeg." + side).origin
			var fall: float = smoothstep(1.0, 6.0, -velocity.y)
			var paddle: float = _time * 13.0 + PI * i
			var fly: Vector3 = hip + Vector3(s * 0.03, -0.155 + (0.045 if i == 0 else 0.0) * (1.0 - fall), (-0.075 if i == 0 else 0.055) * (1.0 - fall))
			fly += Vector3(0, sin(paddle) * 0.035, cos(paddle) * 0.075) * fall
			goal = goal.lerp(fly, _air)
			turn = turn.slerp(Quaternion(Vector3.RIGHT, deg_to_rad((-14.0 if i == 0 else -38.0) - 12.0 * fall)), _air)
		var knee: Vector3 = lag * Vector3(s * 0.22, 0.05, -1.0)
		if _foot_w[i] > 0.0:
			var own: Quaternion = Quaternion(Vector3.UP, deg_to_rad(_foot_rot[i].y)) * Quaternion(Vector3.RIGHT, deg_to_rad(_foot_rot[i].x))
			var under: float = 9.0
			for p: Vector3 in SOLE:
				under = minf(under, (own * p).y)
			var place := Vector3(ankle.x + _foot_at[i].x, _foot_at[i].y - under, ankle.z + _foot_at[i].z)
			goal = goal.lerp(place, _foot_w[i])
			turn = turn.slerp(own, _foot_w[i])
			knee = knee.lerp(Vector3(s * 0.2, 1.0 if _hip_rot.x > 40.0 else 0.05, -1.0), _foot_w[i])
		_two_bone("UpperLeg." + side, "LowerLeg." + side, "Foot." + side, goal, knee, LEG_STRETCH, _w)
		_set_rotation("Foot." + side, turn * (_rest["Foot." + side] as Transform3D).basis.get_rotation_quaternion(), _w)


func _pose_fingers() -> void:
	for f: Array in _fingers:
		var side: int = 0 if f[3] == "L" else 1
		var amount: float = _curl[side] * (1.0 - _index[side] if f[4] else 1.0)
		var q: Quaternion = (f[1] as Quaternion) * Quaternion.IDENTITY.slerp(f[2], amount)
		_sk.set_bone_pose_rotation(f[0], _sk.get_bone_pose_rotation(f[0]).slerp(q, _w))


## Obrót kości w osiach postaci (z wagą).
func _set_rotation(logical: String, q: Quaternion, w: float) -> void:
	var i: int = _bones[logical]
	var c: Quaternion = _to_sk.basis.get_rotation_quaternion()
	var local: Quaternion = (_parent_rotation(i).inverse() * c * q).normalized()
	_sk.set_bone_pose_rotation(i, _sk.get_bone_pose_rotation(i).slerp(local, w))


## IK dwóch kości: koniec (stopa, dłoń) trafia w `goal`, zgięcie w stronę `pole`. Za daleki cel lekko rozciąga kończynę.
func _two_bone(a: String, b: String, c: String, goal: Vector3, pole: Vector3, stretch: float, w: float) -> void:
	var start: Vector3 = _pose(a).origin
	var ra: Vector3 = (_rest[b] as Transform3D).origin - (_rest[a] as Transform3D).origin
	var rb: Vector3 = (_rest[c] as Transform3D).origin - (_rest[b] as Transform3D).origin
	var to: Vector3 = goal - start
	var dist: float = maxf(to.length(), 0.02)
	var dir: Vector3 = to / dist
	var k: float = lerpf(1.0, clampf(dist / (ra.length() + rb.length()) * 1.002, 1.0, stretch), w)
	var la: float = ra.length() * k
	var lb: float = rb.length() * k
	dist = clampf(dist, absf(la - lb) + 0.005, (la + lb) * 0.9995)
	var bend: float = acos(clampf((la * la + dist * dist - lb * lb) / (2.0 * la * dist), -1.0, 1.0))
	var side: Vector3 = dir.cross(pole)
	if side.length() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized()
	var da: Vector3 = Quaternion(side, bend) * dir
	var db: Vector3 = (start + dir * dist - (start + da * la)).normalized()
	_aim(a, ra, da, side, w)
	_aim(b, rb, db, side, w)
	if a.begins_with("UpperArm"):
		var i: int = 0 if a.ends_with("L") else 1
		if absf(_wrist[i]) > 0.5:
			_turn_bone(c, Quaternion(side, deg_to_rad(-_wrist[i])))
	if k > 1.0:
		_stretched = true
		for bone: String in [b, c]:
			_sk.set_bone_pose_position(_bones[bone], _sk.get_bone_rest(_bones[bone]).origin * k)


## Kieruje kość (w spoczynku wzdłuż `from`) w stronę `to`, z osią zgięcia `side`.
func _aim(logical: String, from: Vector3, to: Vector3, side: Vector3, w: float) -> void:
	# Kolana i łokcie zginają się wokół osi poprzecznej, tylko w przeciwne strony.
	var rest_side := Vector3.RIGHT if logical.contains("Leg") else Vector3.LEFT
	var f0: Basis = _frame(from.normalized(), rest_side)
	var f1: Basis = _frame(to, side)
	_set_rotation(logical, (f1 * f0.inverse()).get_rotation_quaternion() * (_rest[logical] as Transform3D).basis.get_rotation_quaternion(), w)


static func _frame(y: Vector3, x: Vector3) -> Basis:
	var xx: Vector3 = (x - y * x.dot(y)).normalized()
	return Basis(xx, y, xx.cross(y))
