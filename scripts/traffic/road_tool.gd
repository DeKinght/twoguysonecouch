class_name RoadTool
extends Node3D
## Co robotnik ma w rękach na robotach drogowych (RoadSite) i jak się przy tym rusza. Kosmetyczne, u każdego gracza z jego kopii pieszego;
## host mówi tylko, co kto robi (`act`).
##
##  dig - macha łopatą, lean - stoi oparty o łopatę, hammer - młot pneumatyczny, paint - pcha malowarkę, plug - walczy z rurą przepychaczką,
##  hatch - wystaje ze studzienki, smoke / beer / both - szlug, puszka albo jedno i drugie, "" - nic.
## Gesty rozmowy (Pedestrian.gesture) mają pierwszeństwo: papieros i puszka zostają wtedy w dłoni, a ręce robią swoje.

const DIG_TIME: float = 2.7
const PUFF_EVERY: float = 7.5
const SIP_EVERY: float = 9.0
const SHOVEL: float = 0.82           ## skala łopaty
const PALM: float = 0.045            ## o tyle dłoń dosuwa się do trzonka [m przy size = 1]
const CAN: float = 0.86
const SMOKE_TINT := Color(0.9, 0.9, 0.93)
## Usta względem kości głowy (osie head_of, size = 1).
const MOUTH: Dictionary = {16: Vector3(0.0, 0.118, -0.175), 17: Vector3(0.0, 0.1, -0.2)}
const SOUND_FAR: float = 34.0

var ped: Pedestrian
var act: String = "": set = _set_act
var aim := Vector3.ZERO              ## gdzie kopie / wierci / zatyka (świat)
var duck: float = 0.0                ## studzienka: 1 = schowany
var scoop := Color("1b1b1e")         ## co ma na łopacie
var tosses: int = 0                  ## ile razy już rzucił (RoadSite sypie wtedy grudki)

var _arms: Array = []
var _tools: Dictionary = {}          ## nazwa -> MeshInstance3D / Node3D
var _lump: MeshInstance3D
var _cig: Node3D
var _ember: StandardMaterial3D
var _can: Node3D
var _wisp: GPUParticles3D
var _w: float = 0.0                  ## 1 = ręce na narzędziu
var _t: float = 0.0
var _puff_t: float = 0.0
var _sip_t: float = 0.0
var _shown: String = ""
var _loop: AudioStreamPlayer3D
var _blew: bool = false


static func attach(to: Pedestrian) -> RoadTool:
	var t := RoadTool.new()
	t.name = "RoadTool"
	t.ped = to
	t.top_level = true
	for side: String in ["Right", "Left"]:
		t._arms.append(Briefcase._arm(to.skeleton, side))
	to.add_child(t)
	to.road_tool = t
	to.face.pace.props = true
	t._puff_t = randf() * 3.0
	t._sip_t = randf() * 3.0
	return t


func _set_act(v: String) -> void:
	if act == v:
		return
	act = v
	_t = 0.0


func smokes() -> bool:
	return act == "smoke" or act == "both"


func drinks() -> bool:
	return act == "beer" or act == "both"


## Narzędzie w rękach ma sens tylko, gdy stoi na nogach i nikt go nie trzyma za słowo.
func _hands_free() -> bool:
	return ped.state != Pedestrian.DOWN and ped.state != Pedestrian.UP and not ped.is_carrying()


## Po animacji i IK gestów (Pedestrian).
func pose(dt: float) -> void:
	var up: bool = _hands_free()
	var what: String = act if up else ""
	var tool: String = {"dig": "lopata", "lean": "lopata", "hammer": "mlot", "plug": "przepychaczka", "paint": "malowarka"}.get(what, "")
	if tool != _shown:
		if _shown != "" and up:
			_w = maxf(_w - dt * 4.0, 0.0)          # najpierw puszcza stare
		if _w <= 0.0 or not up:
			_w = 0.0
			_show(tool)
	elif tool != "":
		_w = minf(_w + dt * 3.0, 1.0)
	_t += dt
	var busy: bool = ped.gesture != "" and ped.gesture != "work" and ped.gesture != "listen"
	if _shown != "":
		_hold(_shown, dt)
	elif what == "hatch":
		_rim()
	_habits(dt, up, busy)
	_noise(up)


func _show(tool: String) -> void:
	for k: String in _tools:
		(_tools[k] as Node3D).visible = k == tool
	if tool != "" and not _tools.has(tool):
		var mi: MeshInstance3D = RoadKit.node(tool, 60.0)
		mi.scale = Vector3.ONE * ped.size
		mi.top_level = true
		add_child(mi)
		_tools[tool] = mi
		if tool == "lopata":
			_lump = MeshInstance3D.new()
			_lump.mesh = RoadKit._heap(scoop, 0.075, 0.07, 5)
			_lump.position = Vector3(0, -0.9, -0.005)
			_lump.rotation.x = -PI * 0.5
			_lump.visibility_range_end = 45.0
			_lump.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_lump.visible = false
			mi.add_child(_lump)
	_shown = tool


# --- Narzędzia ------------------------------------------------------------------------------------

func _hold(tool: String, dt: float) -> void:
	var h: float = ped.head_height()
	var yaw := Basis(Vector3.UP, ped.global_rotation.y)
	var fwd: Vector3 = -yaw.z
	var base := Vector3(ped.global_position.x, ped.floor_y(), ped.global_position.z)
	var mi: Node3D = _tools[tool]
	var w: float = smoothstep(0.0, 1.0, _w)
	match tool:
		"lopata":
			if act == "dig":
				_dig(mi, base, yaw, fwd, h, w)
			else:
				if _lump != null:
					_lump.visible = false
				var top: Vector3 = base + fwd * 0.25 * h + yaw.x * 0.05 * h + Vector3.UP * 1.0 * SHOVEL * ped.size
				_bend(0.16 * w, 0.0)
				mi.global_transform = _stick(top, Vector3(0.06, 1.0, -0.05), yaw, 0.35)
				# Obie dłonie jedna na drugiej na rączce.
				_grab(0, mi.global_transform * Vector3(0, 0.012, 0), Vector3.DOWN, fwd - yaw.x * 0.5, yaw.x + Vector3.DOWN * 0.3, w)
				_grab(1, mi.global_transform * Vector3(0, 0.05, 0), Vector3.DOWN, fwd + yaw.x * 0.6, -yaw.x + Vector3.DOWN * 0.3, w)
		"mlot":
			var shake := Vector3(sin(_t * 131.0), sin(_t * 173.0) * 1.4, cos(_t * 117.0)) * 0.0055 * (1.0 if _drilling() else 0.0)
			_bend(0.24 * w + shake.x * 2.0, shake.z * 1.5)
			var tip: Vector3 = base + fwd * 0.3 * h
			mi.global_transform = Transform3D(yaw * Basis(Vector3.RIGHT, 0.1 + shake.z) * Basis.from_scale(Vector3.ONE * ped.size), tip + shake + Vector3.UP * 0.01)
			for i in 2:
				_grab(i, mi.global_transform * Vector3(0.185 if i == 0 else -0.185, 0.728, 0.0), Vector3.DOWN, fwd, yaw.x * (1.0 if i == 0 else -1.0) + Vector3.DOWN * 0.2, w)
		"przepychaczka":
			var k: float = 0.5 + 0.5 * sin(_t * 6.5)
			_bend((0.55 + 0.14 * k) * w, 0.05 * sin(_t * 23.0))
			var foot: Vector3 = base + fwd * 0.36 * h + Vector3.UP * lerpf(0.13, 0.02, k)
			mi.global_transform = Transform3D(yaw * Basis(Vector3.RIGHT, 0.2) * Basis.from_scale(Vector3.ONE * ped.size), foot)
			_grab(0, mi.global_transform * Vector3(0, 0.58, 0), fwd, -yaw.x, yaw.x, w)
			_grab(1, mi.global_transform * Vector3(0, 0.44, 0), fwd, yaw.x, -yaw.x, w)
		"malowarka":
			_bend(0.14 * w, 0.0)
			mi.global_transform = Transform3D(yaw * Basis.from_scale(Vector3.ONE * ped.size), base + fwd * 0.68 * ped.size)
			for i in 2:
				_grab(i, mi.global_transform * Vector3(0.15 if i == 0 else -0.15, 0.69, 0.46), Vector3.DOWN, fwd, yaw.x * (1.0 if i == 0 else -1.0) + Vector3.DOWN * 0.5, w)


func _drilling() -> bool:
	return act == "hammer" and ped.gesture in ["", "work"] and _w > 0.8


## Jedno machnięcie: nabiera z pryzmy po lewej, prostuje się i zsypuje na prawo przed siebie.
func _dig(mi: Node3D, base: Vector3, yaw: Basis, fwd: Vector3, h: float, w: float) -> void:
	var p: float = fposmod(_t / DIG_TIME, 1.0)
	var keys: Array = [   # [kiedy, ostrze (bok, góra, przód), rączka, pochylenie, skręt]
		[0.0, Vector3(-0.30, 0.02, 0.78), Vector3(0.08, 0.52, 0.18), 0.5, 0.35],
		[0.16, Vector3(-0.34, 0.0, 0.92), Vector3(0.08, 0.41, 0.31), 0.62, 0.4],
		[0.42, Vector3(-0.1, 0.33, 0.84), Vector3(0.20, 0.50, 0.15), 0.22, 0.05],
		[0.62, Vector3(0.28, 0.24, 0.86), Vector3(0.18, 0.54, 0.15), 0.3, -0.35],
		[0.72, Vector3(0.34, 0.10, 0.90), Vector3(0.20, 0.52, 0.20), 0.42, -0.4],
		[1.0, Vector3(-0.30, 0.02, 0.78), Vector3(0.08, 0.52, 0.18), 0.5, 0.35]]
	var k: int = 0
	while k < keys.size() - 2 and p > float(keys[k + 1][0]):
		k += 1
	var f: float = smoothstep(float(keys[k][0]), float(keys[k + 1][0]), p)
	var tip: Vector3 = (keys[k][1] as Vector3).lerp(keys[k + 1][1], f)
	var top: Vector3 = (keys[k][2] as Vector3).lerp(keys[k + 1][2], f)
	_bend(lerpf(keys[k][3], keys[k + 1][3], f) * w, 0.0, lerpf(keys[k][4], keys[k + 1][4], f) * w)
	var a: Vector3 = base + (yaw.x * top.x + Vector3.UP * top.y + fwd * top.z) * h
	var b: Vector3 = base + (yaw.x * tip.x + Vector3.UP * tip.y + fwd * tip.z) * h
	var y: Vector3 = (a - b).normalized()
	var roll: float = lerpf(0.0, -1.9, smoothstep(0.64, 0.74, p)) * (1.0 - smoothstep(0.86, 1.0, p))      # zsypuje
	var x: Vector3 = y.cross(fwd).normalized()
	mi.global_transform = Transform3D(Basis(x, y, x.cross(y)) * Basis(Vector3.UP, PI + roll) * Basis.from_scale(Vector3.ONE * SHOVEL * ped.size), a)
	var full: bool = p > 0.17 and p < 0.69 and w > 0.9
	if _lump.visible and not full and p >= 0.69:
		tosses += 1
		_play("gravel", -6.0)
	_lump.visible = full
	_grab(0, a, yaw.x * -0.4 + Vector3.DOWN, fwd, yaw.x + Vector3.DOWN * 0.4, w)
	_grab(1, a.lerp(b, 0.47), Vector3.UP, yaw.x, -yaw.x + Vector3.DOWN * 0.6, w)


## Trzonek pionowo: górny koniec w `top`, przechylony jak `lean`.
func _stick(top: Vector3, lean: Vector3, yaw: Basis, spin: float) -> Transform3D:
	var y: Vector3 = (yaw * lean).normalized()
	var x: Vector3 = y.cross(yaw.z).normalized()
	return Transform3D(Basis(x, y, x.cross(y)) * Basis(Vector3.UP, spin) * Basis.from_scale(Vector3.ONE * SHOVEL * ped.size), top)


## Dłoń `i` zaciśnięta w punkcie `at`: wnętrzem do `palm`, palcami w `fingers`, łokieć w stronę `elbow`.
func _grab(i: int, at: Vector3, palm: Vector3, fingers: Vector3, elbow: Vector3, w: float) -> void:
	if w <= 0.0:
		return
	var sk: Skeleton3D = ped.skeleton
	var arm: Array = _arms[i]
	var axes: Basis = Pedestrian.palm_axes(i, palm.normalized(), fingers.normalized())
	var wrist: Vector3 = at - axes * (Pedestrian.GRIP_AT * Vector3(-1.0 if i == 1 else 1.0, 1.0, 1.0)) * ped.size + palm.normalized() * PALM * ped.size
	var to_sk: Transform3D = sk.global_transform.affine_inverse()
	ped._two_bone(arm[0], arm[1], arm[2], to_sk * wrist, (to_sk.basis * elbow).normalized(), w)
	ped.turn_hand(i, axes, w)
	_fist(i, w)


func _fist(i: int, w: float) -> void:
	for f: Array in _arms[i][3]:
		ped.skeleton.set_bone_pose_rotation(f[0], ped.skeleton.get_bone_pose_rotation(f[0]).slerp(f[1], w))


## Pochyla tułów do przodu (`ahead`), na bok i skręca [rad].
func _bend(ahead: float, side: float, turn: float = 0.0) -> void:
	var sk: Skeleton3D = ped.skeleton
	var yaw := Basis(Vector3.UP, ped.global_rotation.y)
	var b: Basis = sk.global_transform.basis.orthonormalized()
	var r: Basis = yaw * Basis(Vector3.UP, turn * 0.5) * Basis(Vector3.RIGHT, -ahead * 0.5) * Basis(Vector3.BACK, side * 0.5) * yaw.inverse()
	for bone: String in ["mixamorig_Spine", "mixamorig_Spine1"]:
		var i: int = sk.find_bone(bone)
		if i >= 0:
			Pedestrian._rotate_global(sk, i, b.inverse() * r * b)
	var head: int = sk.find_bone("mixamorig_Head")
	if head >= 0 and ahead > 0.0:      # głowa nie wisi, patrzy na robotę
		Pedestrian._rotate_global(sk, head, b.inverse() * (yaw * Basis(Vector3.RIGHT, ahead * 0.45) * yaw.inverse()) * b)


## Studzienka: łokcie na krawędzi włazu.
func _rim() -> void:
	var w: float = 1.0 - smoothstep(0.15, 0.6, duck)
	if w <= 0.0 or ped.gesture not in ["", "work", "listen"]:
		return
	var yaw := Basis(Vector3.UP, ped.global_rotation.y)
	var fwd: Vector3 = -yaw.z
	for i in 2:
		var s: float = 1.0 if i == 0 else -1.0
		var at: Vector3 = aim + yaw.x * s * 0.2 + fwd * 0.3 + Vector3.UP * 0.03
		var arm: Array = _arms[i]
		var axes: Basis = Pedestrian.palm_axes(i, Vector3.DOWN, fwd - yaw.x * s * 0.8)
		var to_sk: Transform3D = ped.skeleton.global_transform.affine_inverse()
		ped._two_bone(arm[0], arm[1], arm[2], to_sk * (at - fwd * 0.07), (to_sk.basis * (yaw.x * s + Vector3.UP * 0.15)).normalized(), w)
		ped.turn_hand(i, axes, w)


# --- Szlug i piwo ------------------------------------------------------------------------------------

func _habits(dt: float, up: bool, busy: bool) -> void:
	var cig: bool = up and smokes()
	var can: bool = up and drinks()
	if cig and _cig == null:
		_make_cigarette()
	if can and _can == null:
		_can = EmoteBeer.build_can()
		_can.scale = Vector3.ONE * 0.86 * ped.size
		add_child(_can)
	if _cig != null:
		_cig.visible = cig
		_wisp.emitting = cig and _near()
	if _can != null:
		_can.visible = can
	var puff: float = 0.0
	var sip: float = 0.0
	if cig and not (busy and _puff_t < 0.3):
		_puff_t += dt
		puff = _reach(_puff_t, PUFF_EVERY, 0.9, 1.5)
		_ember.emission_energy_multiplier = lerpf(1.2, 5.0, smoothstep(0.9, 1.0, puff))
		var q: float = fposmod(_puff_t, PUFF_EVERY)
		if q > 3.5 and q < 4.3:
			if not _blew:
				_blew = true
				_exhale()
		else:
			_blew = false
	if can and puff <= 0.0 and not (busy and fposmod(_sip_t, SIP_EVERY) < 0.3):
		_sip_t += dt
		sip = _reach(_sip_t, SIP_EVERY, 0.9, 1.7)
		if sip > 0.98 and fposmod(_sip_t, SIP_EVERY) - dt <= 1.1:
			_play("gulp", -8.0)
	if cig:
		_smoke_arm(puff, busy)
	if can:
		_can_arm(sip, busy)


## 0 = ręka na dole, 1 = przy ustach; cykl `every`, droga `move` i trzymanie `stay` [s].
static func _reach(t: float, every: float, move: float, stay: float) -> float:
	var q: float = fposmod(t, every)
	return smoothstep(0.2, 0.2 + move, q) * (1.0 - smoothstep(0.2 + move + stay, 0.2 + move * 2.0 + stay, q))


## Luźno przed brzuchem, na wysokości pasa.
func _low(i: int) -> Vector3:
	var h: float = ped.head_height()
	var yaw := Basis(Vector3.UP, ped.global_rotation.y)
	return ped.global_position - yaw.z * (float(Pedestrian.FIGURE[ped.variant][0]) + 0.08) * ped.size + yaw.x * (1.0 if i == 0 else -1.0) * 0.15 * h + Vector3.UP * 0.49 * h


func _arm_to(i: int, at: Vector3, axes: Basis, k: float, w: float) -> void:
	var yaw := Basis(Vector3.UP, ped.global_rotation.y)
	var s: float = 1.0 if i == 0 else -1.0
	var wrist: Vector3 = at - axes * (Pedestrian.GRIP_AT * Vector3(s, 1.0, 1.0)) * ped.size
	var arm: Array = _arms[i]
	var to_sk: Transform3D = ped.skeleton.global_transform.affine_inverse()
	ped._two_bone(arm[0], arm[1], arm[2], to_sk * wrist, (to_sk.basis * (yaw.x * s * lerpf(0.7, 1.0, k) + Vector3.DOWN + yaw.z * 0.3 * (1.0 - k))).normalized(), w)
	ped.turn_hand(i, axes, w)
	_fist(i, w)


## Prawa z papierosem, `k` = 1 przy ustach.
func _smoke_arm(k: float, busy: bool) -> void:
	var yaw := Basis(Vector3.UP, ped.global_rotation.y)
	var head: Transform3D = ped.head_axes()
	var lips: Vector3 = head * (_mouth() * ped.size)
	var w: float = 1.0 if not busy else k
	if w > 0.01:
		var low: Basis = Pedestrian.palm_axes(0, -yaw.x, -yaw.z + Vector3.UP * 0.25)
		var high: Basis = Pedestrian.palm_axes(0, head.basis * Vector3(-0.5, 0.0, 1.0), head.basis * Vector3(-0.35, 0.95, 0.0))
		var axes := Basis(low.get_rotation_quaternion().slerp(high.get_rotation_quaternion(), k))
		var at: Vector3 = _low(0).lerp(lips + head.basis * Vector3(0.085, -0.075, -0.075) * ped.size, k) - yaw.z * 0.12 * sin(k * PI)
		_arm_to(0, at, axes, k, w)
	else:
		_fist(0, 1.0)
	var g: Transform3D = ped.grip(0)
	var big: Basis = Basis.from_scale(Vector3.ONE * ped.size)
	var free := Transform3D(EmoteFx.basis_along((g.basis * Vector3(0.35, -0.55, -1.0)).normalized()) * big, g * (Vector3(0.0, -0.035, -0.035) * ped.size))
	var out: Vector3 = (head.basis * Vector3(-0.3, -0.1, -1.0)).normalized()
	_cig.global_transform = free.interpolate_with(Transform3D(EmoteFx.basis_along(out) * big, lips), smoothstep(0.7, 0.97, k))      # w ustach filtr siedzi w wargach
	_wisp.global_position = _cig.global_transform * Vector3(0, EmoteSmoke.FILTER_LEN + EmoteSmoke.PAPER_LEN * 0.7, 0)


## Lewa z puszką: dłoń obejmuje ją z boku, a przy ustach puszka przechyla się nad brodą.
func _can_arm(k: float, busy: bool) -> void:
	var yaw := Basis(Vector3.UP, ped.global_rotation.y)
	var head_bone: int = ped.skeleton.find_bone("mixamorig_Head")
	var sk_b: Basis = ped.skeleton.global_transform.basis.orthonormalized()
	var tip: float = smoothstep(0.55, 1.0, k)
	if tip > 0.0:
		Pedestrian._rotate_global(ped.skeleton, head_bone, sk_b.inverse() * (yaw * Basis(Vector3.RIGHT, 0.3 * tip) * yaw.inverse()) * sk_b)
	var big: Basis = Basis.from_scale(Vector3.ONE * CAN * ped.size)
	var w: float = 1.0 if not busy else k
	if w <= 0.01:                     # gestykuluje: puszka jedzie z dłonią
		_fist(1, 1.0)
		var g: Transform3D = ped.grip(1)
		_can.global_transform = Transform3D(g.basis.orthonormalized() * Basis(Vector3.RIGHT, -PI * 0.5) * big, g.origin + g.basis.x * 0.02 * ped.size)
		return
	var head: Transform3D = ped.head_axes()
	var lips: Vector3 = head * (_mouth() * ped.size)
	var up: Vector3 = Vector3.UP.slerp((head.basis * Vector3(0.0, -0.05, 1.0)).normalized(), tip * 0.93)
	var at_lips: Vector3 = lips - up * EmoteBeer.CAN_HEIGHT * 0.44 * CAN * ped.size + head.basis * Vector3(0.0, -0.75 * (1.0 - tip) , -1.0) * EmoteBeer.CAN_RADIUS * 0.7 * ped.size
	var at: Vector3 = _low(1).lerp(at_lips, smoothstep(0.0, 0.85, k)) - yaw.z * 0.1 * sin(k * PI)
	var side: Vector3 = (yaw.x.slerp(head.basis.x, k) - up * (yaw.x.slerp(head.basis.x, k)).dot(up)).normalized()
	var axes := Basis(side, (-up).cross(side), -up)
	_arm_to(1, at - side * 0.012 * ped.size, axes, k, w)
	_can.global_transform = Transform3D(Basis(side, up, side.cross(up)) * big, at)


func _mouth() -> Vector3:
	return MOUTH.get(ped.variant, Vector3(0, 0.11, -0.18))


func _make_cigarette() -> void:
	_cig = Node3D.new()
	add_child(_cig)
	var filter: MeshInstance3D = EmoteFx.cylinder(EmoteSmoke.CIG_RADIUS * 0.8, EmoteSmoke.FILTER_LEN, EmoteFx.mat(Color(0.86, 0.55, 0.25)))
	filter.position.y = EmoteSmoke.FILTER_LEN * 0.5
	_cig.add_child(filter)
	var len_m: float = EmoteSmoke.PAPER_LEN * 0.7
	var paper: MeshInstance3D = EmoteFx.cylinder(EmoteSmoke.CIG_RADIUS * 0.8, len_m, EmoteFx.mat(Color(0.96, 0.95, 0.92)))
	paper.position.y = EmoteSmoke.FILTER_LEN + len_m * 0.5
	_cig.add_child(paper)
	_ember = EmoteFx.mat(Color(1.0, 0.35, 0.08), 1.2)
	var tip: MeshInstance3D = EmoteFx.cylinder(EmoteSmoke.CIG_RADIUS * 0.85, 0.008, _ember)
	tip.position.y = EmoteSmoke.FILTER_LEN + len_m + 0.003
	_cig.add_child(tip)
	_wisp = EmoteFx.smoke_emitter(8, 2.0, 0.045, 2.4, SMOKE_TINT, Vector3.UP, 9.0, 0.05, 0.12, 0.22)
	add_child(_wisp)


func _exhale() -> void:
	if not _near():
		return
	var head: Transform3D = ped.head_axes()
	var p: GPUParticles3D = EmoteFx.smoke_emitter(14, 1.7, 0.1, 3.2, SMOKE_TINT, head.basis * Vector3(0, 0.15, -1), 14.0, 0.45, 0.8)
	p.one_shot = true
	p.explosiveness = 0.5
	add_child(p)
	p.top_level = true
	p.global_position = head * (_mouth() * ped.size)
	p.emitting = true
	p.finished.connect(p.queue_free)


# --- Dźwięk -----------------------------------------------------------------------------------------

func _near() -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d()
	return cam != null and cam.global_position.distance_squared_to(ped.global_position) < SOUND_FAR * SOUND_FAR


func _noise(up: bool) -> void:
	var on: bool = up and _drilling() and _near()
	if on and _loop == null:
		_loop = AudioStreamPlayer3D.new()
		_loop.stream = RoadSounds.hammer()
		_loop.unit_size = 5.0
		_loop.max_distance = SOUND_FAR
		_loop.volume_db = -5.0
		_loop.bus = &"Effects"
		add_child(_loop)
	if _loop != null:
		_loop.global_position = ped.global_position
		if on != _loop.playing:
			_loop.playing = on


func _play(what: String, db: float) -> void:
	if _near():
		RoadSounds.play(self, what, ped.global_position, db)
