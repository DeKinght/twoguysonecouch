class_name PedCop
extends Node3D
## Gliniarz (Pedestrian, "cop" w VARIANTS): pałka i wszystkie ruchy, których nie ma w modelu. Kosmetyczne, u każdego gracza
## liczone z jego kopii pieszego - host wysyła tylko nazwę gestu, jak u innych.
##
## Pałka wisi w kółku przy pasie na lewym biodrze. Do gestów z HELD prawa ręka sięga po nią na krzyż, a potem odkłada:
##  slap - klepie nią o lewą dłoń, baton - uniesiona w pogoni, swat - cios.
## Reszta: belt - kciuki za pasem, wag - palec wskazujący, salute - dwa palce do daszka, write - bloczek z mandatami,
## bribe - bierze do łapy i chowa do kieszeni. Przy oknie zatrzymanego auta (TrafficStop): lean - ręka na krawędzi okna, take - łapówka
## przez okno, plant - podrzuca torebkę do środka i zaraz ją „znajduje".
## Kiedy nic nie mówi, sam trzyma się za pas albo klepie pałką (habit).
##
## Co trzeci wychodzi na patrol z pączkiem (snack), niektórzy jeszcze z kawą: odgryza kęs za kęsem, a po ostatnim wyciąga zza pleców nowego.
## Gdy potrzebuje ręki (mandat, pałka, grożenie palcem), trzyma go w zębach. Przewrócony gubi go na dobre.
##
## Wymiary w metrach modelu (1,79 m wzrostu), osie jak w grze: x w prawo, y w górę, -z przód. Przeliczamy je przez `_u`.

const GESTURES: Array[String] = ["belt", "slap", "baton", "wag", "salute", "write", "lean", "bribe", "take", "plant", "donut"]
const HELD: Array[String] = ["slap", "baton", "swat"]
const NOD: Dictionary = {"lean": -13.0, "take": -13.0, "plant": -8.0, "bribe": 9.0}   ## głowa w górę do okna auta albo w dół na pieniądze [°]
const SILL: float = 1.27                         ## dolna krawędź szyby auta nad ziemią [m świata]
const HIP_Y: float = 0.608
const BELT_Y: float = 0.614
const HANG := Vector3(-0.322, 0.085, 0.045)      ## uchwyt pałki względem kości bioder
const HANG_TILT := Vector3(0.10, 0.0, -0.10)
const SLAP_TIME: float = 0.95
const PLANT_BACK: float = 0.75                   ## ręka po torebkę do tylnej kieszeni [s]
const PLANT_DROP: float = 1.55                   ## ...w oknie
const PLANT_SHOW: float = 2.35                   ## ...i już z powrotem, na pokaz
const CASH_AT: float = 0.8
const CASH_IN: float = 2.1
const WITH_DONUT: float = 0.34                   ## taka część gliniarzy ma pączka
const WITH_COFFEE: float = 0.13                  ## ...a taka (z tamtych) jeszcze kawę
const MEAL: float = 25.0                         ## jeden pączek [s]
const BITES: Array[float] = [3.0, 8.0, 13.0, 18.0]
const SIP: float = 10.4
const CHEW: float = 1.5                          ## ręka do ust i z powrotem [s]
const NEW_ONE: float = 21.5                      ## sięga za plecy po następnego
const MOUTH := Vector3(0.0, 0.125, -0.215)       ## usta względem kości głowy
const GLAZE: Array = ["d27d9f", "56301f", "dccaa8"]
const FADE_END: float = 55.0
const BLACK := Color("15151a")
const STEEL := Color("b9bcc4")
const SOUNDS: Dictionary = {"slap": ["res://assets/audio/player/shove.wav"]}

static var _meshes: Dictionary = {}

var ped: Pedestrian
var _arms: Array = []                ## [prawa, lewa]: [ramię, przedramię, dłoń, zaciśnięte palce]
var _baton: MeshInstance3D
var _loop: MeshInstance3D
var _props: Dictionary = {}          ## "cash" / "bag" / "pad" / "pen" -> MeshInstance3D
var _draw: float = 0.0               ## 0 pałka przy pasie .. 1 w dłoni
var _nod: float = 0.0
var _hit: int = -1                   ## numer klepnięcia, które już było słychać
var _dropped: RigidBody3D
var _t: float = 0.0
var _sweet: float = 1.0              ## los pieszego: < WITH_COFFEE pączek i kawa, < WITH_DONUT sam pączek
var _lost: bool = false
var _mourned: bool = false
var _spilled: Array[RigidBody3D] = []


static func attach(to: Pedestrian) -> PedCop:
	var c := PedCop.new()
	c.name = "Cop"
	c.ped = to
	c.top_level = true
	c._t = Pedestrian._hash01(to.id, 991) * 60.0
	c._sweet = Pedestrian._hash01(to.id, 7717)
	c._arms = [Briefcase._arm(to.skeleton, "Right"), Briefcase._arm(to.skeleton, "Left")]
	c._baton = c._node("baton")
	c._loop = c._node("loop")
	to.add_child(c)
	return c


func _node(what: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(what)
	mi.visibility_range_end = FADE_END
	mi.scale = Vector3.ONE * _u()
	add_child(mi)
	return mi


func _prop(what: String) -> MeshInstance3D:
	if not _props.has(what):
		_props[what] = _node(what)
	return _props[what]


## Metr modelu w metrach świata.
func _u() -> float:
	return Pedestrian.SCALE * ped.size


## Biodra w świecie, osie jak w grze (przód -Z), razem z bujaniem w marszu i leżeniem.
func _hips() -> Transform3D:
	var sk: Skeleton3D = ped.skeleton
	var b: int = sk.find_bone("mixamorig_Hips")
	var t: Transform3D = sk.global_transform * sk.get_bone_global_pose(b)
	return Transform3D((t.basis.orthonormalized() * sk.get_bone_global_rest(b).basis.orthonormalized().inverse() * Basis(Vector3.UP, PI)).orthonormalized(), t.origin)


## Ma teraz pączka.
func snack() -> bool:
	return _sweet < WITH_DONUT and not _lost


## Dopiero co stracił pączka i jeszcze go nie opłakał (host, PedSocial).
func mourns() -> bool:
	var fresh: bool = _lost and not _mourned
	_mourned = _mourned or _lost
	return fresh


## Która to sekunda jedzenia - u wszystkich graczy ta sama.
func _meal() -> float:
	return fposmod((PedestrianManager.instance.host_now() if PedestrianManager.instance != null else _t) + ped.id * 7.3, MEAL)


## Ile kęsów już ugryzł (4 - nie ma pączka).
func _eaten(now: float) -> int:
	if now > NEW_ONE + 0.6:
		return 0
	return BITES.reduce(func(n: int, at: float) -> int: return n + int(now > at + CHEW * 0.5), 0)


## 0 ręka z pączkiem przed sobą .. 1 przy ustach.
static func _lift(now: float, at: float) -> float:
	return smoothstep(at, at + CHEW * 0.34, now) * (1.0 - smoothstep(at + CHEW * 0.66, at + CHEW, now))


## Co robi z rękami, gdy host niczego nie każe: u każdego gracza to samo (z zegara i numeru pieszego).
func habit() -> String:
	if ped.is_down() or not ped.visible or ped.rest_on != null or ped.sit.w > 0.05 or ped.is_carrying():
		return ""
	if snack():
		return "donut"
	var slot: int = int(floorf((PedestrianManager.instance.host_now() if PedestrianManager.instance != null else 0.0) / 9.0)) + ped.id
	var roll: float = Pedestrian._hash01(slot, 5381)
	if _speed() > 0.25:
		return "belt" if roll < 0.28 else ("slap" if roll < 0.5 else "")
	return "belt" if roll < 0.55 else ("slap" if roll < 0.9 else "")


func _speed() -> float:
	return ped.vel.length()


## Gliniarz jest niższy niż okno auta, więc patrzy do niego w górę: po animacji, przed rękami (Pedestrian).
func bend(dt: float) -> void:
	_nod = lerpf(_nod, float(NOD.get(ped.gesture, 0.0)) if not ped.is_down() else 0.0, 1.0 - exp(-dt * 5.0))
	if absf(_nod) < 0.3:
		return
	for part: String in ["mixamorig_Neck", "mixamorig_Head"]:
		var b: int = ped.skeleton.find_bone(part)
		if b >= 0:
			Pedestrian._rotate_global(ped.skeleton, b, Basis(Vector3.RIGHT, deg_to_rad(_nod * 0.5)))


# --- Ręce --------------------------------------------------------------------------------------------------------------

## Gdzie ma być dłoń w tym geście: [nadgarstek, osie uchwytu, łokieć]. `sgn` +1 prawa. Puste - ręka zostaje z animacji.
func reach(what: String, sgn: float, t: float, yaw: Basis, shoulder: Vector3) -> Array:
	var u: float = _u()
	var i: int = 0 if sgn > 0.0 else 1
	var fwd: Vector3 = -yaw.z
	var side: Vector3 = yaw.x * sgn
	var base: Vector3 = ped.global_position
	var at := Vector3.INF            # środek pięści
	var lay := Basis()
	var pole: Vector3 = side + Vector3.DOWN * 0.3 - fwd * 0.5
	match what:
		"belt":
			var h: Transform3D = _hips()
			at = h * (Vector3(sgn * 0.172, BELT_Y - HIP_Y - 0.035, -0.262) * u)
			lay = Pedestrian.palm_axes(i, -fwd * 0.8 - side * 0.6, Vector3.DOWN * 0.95 - side * 0.42 + fwd * 0.1)
		"slap":
			if sgn > 0.0:
				at = _fist(yaw)
				lay = _stick_axes(_slap_dir(t, yaw), fwd)
			else:
				var k: float = fposmod(t, SLAP_TIME) / SLAP_TIME
				at = _fist(yaw) - yaw.x * 0.335 * u + Vector3.DOWN * (0.055 + 0.02 * smoothstep(0.72, 0.8, k) * (1.0 - smoothstep(0.84, 1.0, k))) * u
				lay = Pedestrian.palm_axes(i, Vector3.UP + side * 0.15, fwd * 0.75 - side * 0.65)
		"baton":
			if sgn > 0.0:
				at = shoulder + (Vector3.UP * (0.14 + 0.02 * sin(t * 13.0)) + side * 0.13 + fwd * 0.06) * u
				lay = _stick_axes(_raised(yaw), Vector3.UP * 0.6 + fwd * 0.8)
				pole = side + Vector3.DOWN * 0.3
		"wag":
			if sgn > 0.0:
				var sway: float = sin(t * 10.0) * 0.34 * smoothstep(0.1, 0.4, t)
				at = shoulder + (fwd * 0.40 + Vector3.UP * 0.07 - side * 0.03 + side * -sway * 0.06) * u
				lay = Basis(fwd, sway) * Pedestrian.palm_axes(i, fwd - side * 0.5, Vector3.UP + fwd * 0.15)
				pole = Vector3.DOWN + side * 0.5
			else:
				return reach("belt", sgn, t, yaw, shoulder)
		"salute":
			if sgn > 0.0:
				var hd: Transform3D = ped.head_axes()
				var k: float = smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.75, 0.95, t))
				at = hd * (Vector3(lerpf(0.34, 0.285, k), lerpf(0.20, 0.365, k), lerpf(-0.30, -0.155, k)) * u)
				lay = Pedestrian.palm_axes(i, fwd * 0.8 + Vector3.DOWN * 0.4 + side * 0.1, -side * 0.7 + Vector3.UP * 0.7)
				pole = side + Vector3.DOWN * 0.15
			else:
				return reach("belt", sgn, t, yaw, shoulder)
		"write":
			if sgn > 0.0:
				var q: float = fposmod(t, 1.5)
				at = base + Vector3.UP * (0.885 + 0.012 * sin(t * 23.0)) * u + fwd * (0.41 + 0.012 * cos(t * 19.0)) * u + yaw.x * (0.02 + 0.07 * smoothstep(0.0, 1.2, q) * (1.0 - smoothstep(1.3, 1.5, q))) * u
				lay = Pedestrian.palm_axes(i, Vector3.DOWN - side * 0.7, fwd * 0.5 - side * 0.5 + Vector3.DOWN * 0.45)
			else:
				at = base + (Vector3.UP * 0.80 + fwd * 0.42 + side * 0.075) * u
				lay = Pedestrian.palm_axes(i, Vector3.UP - fwd * 0.45, fwd * 0.6 - side * 0.75 + Vector3.UP * 0.2)
		"lean":
			if sgn > 0.0:
				return reach("belt", sgn, t, yaw, shoulder)
			at = base + Vector3.UP * (SILL + 0.02) + (fwd * 0.34 + side * 0.36) * u      # dłoń na krawędzi okna
			lay = Pedestrian.palm_axes(i, Vector3.DOWN - fwd * 0.25, fwd + Vector3.DOWN * 0.15)
			pole = side + Vector3.DOWN * 0.6
		"bribe", "take":
			if sgn < 0.0:
				return reach("belt" if what == "bribe" else "lean", sgn, t, yaw, shoulder)
			var beg: float = 0.012 * sin(t * 15.0) * (1.0 - smoothstep(0.7, 0.8, t))      # dawaj, dawaj
			var out: Vector3 = base + (Vector3.UP * (1.02 + beg) + fwd * 0.55 + side * 0.10) * u if what == "bribe" else \
					base + Vector3.UP * (SILL + 0.10 + beg) + (fwd * 0.40 + side * 0.06) * u
			var chest: Vector3 = base + (Vector3.UP * (0.93 + 0.02 * absf(sin(t * 9.0)) * smoothstep(2.2, 2.3, t)) + fwd * 0.40) * u + side * 0.13 * u
			var k: float = smoothstep(1.15, 1.9, t)
			at = out.lerp(chest, k)
			lay = Pedestrian.palm_axes(i, Vector3.UP, fwd - side * 0.2) if k < 0.02 else \
					Pedestrian.palm_axes(i, Vector3.UP.lerp(-fwd, k), (fwd - side * 0.2).lerp(-side + Vector3.UP * 0.3, k))
		"donut":
			var now: float = _meal()
			var hd: Transform3D = ped.head_axes()
			var lips: Vector3 = hd * (MOUTH * u)
			if sgn < 0.0:
				if _sweet >= WITH_COFFEE:
					return reach("belt", sgn, t, yaw, shoulder) if _speed() < 0.25 else []
				at = (base + (Vector3.UP * 0.80 + fwd * 0.36 + side * 0.20) * u).lerp(lips + (fwd * 0.055 + side * 0.03 - Vector3.UP * 0.10) * u, _lift(now, SIP))
				lay = Pedestrian.palm_axes(i, -side, fwd - side * 0.25)
			else:
				var bite: float = BITES.reduce(func(most: float, b: float) -> float: return maxf(most, _lift(now, b)), 0.0)
				var behind: float = smoothstep(NEW_ONE - 0.5, NEW_ONE, now) * (1.0 - smoothstep(NEW_ONE + 0.7, NEW_ONE + 1.3, now))
				at = (base + (Vector3.UP * 0.88 + fwd * 0.38 + side * 0.17) * u).lerp(lips + (fwd * 0.115 + side * 0.055 - Vector3.UP * 0.055) * u, bite)
				at = at.lerp(_hips() * (Vector3(0.27, 0.02, 0.17) * u), behind)
				lay = Pedestrian.palm_axes(i, (-fwd * 0.7 - side * 0.7).lerp(-side, behind), (-side * 0.75 + Vector3.UP * 0.6 + fwd * 0.2).lerp(Vector3.DOWN - fwd * 0.2, behind))
			pole = side + Vector3.DOWN * 0.7
		"plant":
			if sgn < 0.0:
				return reach("lean", sgn, t, yaw, shoulder)
			var h: Transform3D = _hips()
			var back: Vector3 = h * (Vector3(0.27, 0.0, 0.17) * u)
			var window: Vector3 = base + Vector3.UP * (SILL + 0.12) + (fwd * 0.44 + side * 0.06) * u
			var show: Vector3 = base + (Vector3.UP * (1.50 + 0.015 * sin(t * 14.0)) + fwd * 0.30 + side * 0.36) * u
			at = back.lerp(window, smoothstep(PLANT_BACK, PLANT_DROP, t)).lerp(show, smoothstep(PLANT_DROP + 0.25, PLANT_SHOW, t))
			var k: float = smoothstep(PLANT_BACK, PLANT_DROP, t)
			lay = Pedestrian.palm_axes(i, (-side).lerp(Vector3.DOWN - side * 0.4, k), (Vector3.DOWN - fwd * 0.2).lerp(fwd, k))
			if t > PLANT_DROP:
				var s: float = smoothstep(PLANT_DROP + 0.25, PLANT_SHOW, t)
				lay = Basis(lay.get_rotation_quaternion().slerp(Pedestrian.palm_axes(i, -side - fwd * 0.3, Vector3.UP * 0.8 + fwd * 0.4).get_rotation_quaternion(), s))
	if not at.is_finite():
		return []
	# Najpierw na krzyż do pasa po pałkę.
	if sgn > 0.0 and what in ["slap", "baton"] and _draw < 1.0:
		var hang: Transform3D = _hang()
		var k: float = smoothstep(0.4, 1.0, _draw)
		at = (hang.origin + fwd * 0.03 * u).lerp(at, k)
		lay = Basis(_stick_axes(-hang.basis.z, fwd).get_rotation_quaternion().slerp(lay.get_rotation_quaternion(), k))
	return [at - lay * (Pedestrian.GRIP_AT * Vector3(sgn, 1.0, 1.0)) * ped.size, lay, pole]


## Prawa pięść z pałką przy klepaniu.
func _fist(yaw: Basis) -> Vector3:
	return ped.global_position + (Vector3.UP * 0.80 - yaw.z * 0.45 + yaw.x * 0.20) * _u()


## Pałka w klepaniu: powoli w górę, szybko na dłoń.
func _slap_dir(t: float, yaw: Basis) -> Vector3:
	var k: float = fposmod(t, SLAP_TIME) / SLAP_TIME
	var a: float = 0.85 * smoothstep(0.05, 0.55, k) * (1.0 - smoothstep(0.62, 0.74, k))
	return -yaw.x * cos(a) + Vector3.UP * sin(a) - yaw.z * 0.10


static func _raised(yaw: Basis) -> Vector3:
	return (Vector3.UP + yaw.z * 0.45 - yaw.x * 0.12).normalized()


## Osie uchwytu dłoni, która trzyma pałkę skierowaną w `dir`, z palcami zagiętymi od strony `knuckles`.
static func _stick_axes(dir: Vector3, knuckles: Vector3) -> Basis:
	var z: Vector3 = -dir.normalized()
	var y: Vector3 = -(knuckles - z * knuckles.dot(z)).normalized()
	return Basis(y.cross(z), y, z)


## Pałka w kółku przy pasie.
func _hang() -> Transform3D:
	var h: Transform3D = _hips()
	return Transform3D(h.basis * Basis.from_euler(HANG_TILT) * Basis(Vector3.RIGHT, -PI * 0.5), h * (HANG * _u()))


## Po animacji i IK gestów (Pedestrian): pałka, palce i to, co ma w dłoni.
func pose(dt: float) -> void:
	_t += dt
	var g: String = ped._gest_last if ped._gest_w > 0.02 else ""
	var u: float = _u()
	var yaw := Basis(Vector3.UP, ped.global_rotation.y)
	var held: bool = g in HELD and not ped.is_down()
	var ending: bool = held and ped.gesture != g and habit() != g
	_draw = move_toward(_draw, 1.0 if held and not ending else 0.0, dt * (9.0 if g == "swat" else 2.6))
	var hang: Transform3D = _hang()
	_loop.global_transform = Transform3D(hang.basis.scaled(Vector3.ONE * u), hang.origin)
	if _baton.visible:
		var t: Transform3D = hang
		var k: float = clampf((_draw - 0.35) * 8.0, 0.0, 1.0)
		if k > 0.0 and not ped.is_down():
			var dir: Vector3 = -ped.grip(0).basis.z
			if g == "swat":          # przedłuża rękę: znad głowy w dół przed siebie, jak laska babci
				var s: float = smoothstep(0.16, 0.34, ped._gest_t)
				dir = (Vector3.UP * lerpf(1.0, -0.25, s) - yaw.z * lerpf(-0.35, 1.0, s)).normalized()
			t = hang.interpolate_with(Transform3D(_stick_axes(dir, -yaw.z + Vector3.UP * 0.1), ped.grip(0).origin), k)
		_baton.global_transform = Transform3D(t.basis.orthonormalized().scaled(Vector3.ONE * u), t.origin)
	_curl(0, maxf(smoothstep(0.3, 0.45, _draw), ped._gest_w * (1.0 if g in ["wag", "write", "plant"] else (0.55 if g == "donut" else 0.0))), g == "wag")
	_curl(1, ped._gest_w * (0.55 if g == "write" else (0.6 if g == "donut" and _sweet < WITH_COFFEE else 0.0)), false)
	if g == "slap" and _draw >= 1.0:
		var n: int = int(floorf(ped._gest_t / SLAP_TIME + 0.27))
		if n != _hit:
			if _hit >= 0 and n > _hit:
				_sound("slap", _baton.global_position, -17.0)
			_hit = n
	else:
		_hit = -1
	_hold_props(g, yaw, u)


## Palce w pięść (`w`), przy grożeniu palcem wskazujący zostaje prosty.
func _curl(i: int, w: float, pointing: bool) -> void:
	if w < 0.02:
		return
	var sk: Skeleton3D = ped.skeleton
	for f: Array in _arms[i][3]:
		if pointing and sk.get_bone_name(f[0]).contains("Index"):
			continue
		sk.set_bone_pose_rotation(f[0], sk.get_bone_pose_rotation(f[0]).slerp(f[1], minf(1.0, w)))


func _hold_props(g: String, yaw: Basis, u: float) -> void:
	var t: float = ped._gest_t
	var show: Dictionary = {}
	if not ped.is_down() and ped._gest_w > 0.6:
		match g:
			"bribe", "take":
				if t > CASH_AT and t < CASH_IN:
					show["cash"] = 0
			"plant":
				if t > PLANT_BACK * 0.8:
					show["bag"] = 0
			"write":
				show["pad"] = 1
				show["pen"] = 0
	var treat: String = ""
	var in_teeth: bool = false
	if snack() and not ped.is_down() and ped.visible and not ped.is_carrying():
		var now: float = _meal()
		var bites: int = _eaten(now)
		if bites < 4 and not (now > NEW_ONE and now < NEW_ONE + 0.6):
			treat = "donut%d%d" % [int(_sweet * 1000.0) % GLAZE.size(), bites]
			in_teeth = g != "donut" or ped._gest_w < 0.6
			show[treat] = 0
		if _sweet < WITH_COFFEE and g == "donut" and ped._gest_w > 0.6:
			show["coffee"] = 1
	for what: String in _props:
		(_props[what] as MeshInstance3D).visible = show.has(what)
	if in_teeth:
		show.erase(treat)
		var hd: Transform3D = ped.head_axes()
		_place_donut(treat, hd * ((MOUTH + Vector3(0, 0.0, -0.052)) * u), hd.basis.y - hd.basis.z * 0.25, hd.basis.z, u)
	for what: String in show:
		var i: int = show[what]
		var h: Transform3D = ped.grip(i)
		var b: Basis = h.basis
		var at: Vector3 = h.origin
		if what == treat:
			var fwd: Vector3 = -yaw.z
			var up: float = clampf((at.y - ped.global_position.y) / u - 0.9, 0.0, 0.3) / 0.3      # przy ustach leży płasko, przed sobą widać lukier
			_place_donut(what, at + (Vector3.UP * (0.058 + 0.012 * int(treat[6])) - yaw.x * 0.035) * u, (fwd + Vector3.UP * 0.75).lerp(Vector3.UP - fwd * 0.2, up), (Vector3.UP - fwd * 0.6).lerp(-fwd, up), u)
			continue
		match what:
			"coffee":
				at += -b.y * 0.03 * u
				b = yaw * Basis(Vector3.RIGHT, 0.55 * _lift(_meal(), SIP))
			"cash":
				at += -b.y * 0.045 * u - b.x * 0.02 * u
				b = b * Basis(Vector3.BACK, PI * 0.5)
			"bag":
				at += (-b.y * 0.05) * u + Vector3.DOWN * 0.035 * u
				b = yaw
			"pad":
				at += (b.x * 0.035 - b.y * 0.045) * u
				b = Basis(yaw.x, 0.0) * yaw * Basis(Vector3.RIGHT, 0.45)
			"pen":
				at += (-b.y * 0.05) * u
				b = yaw * Basis(Vector3.BACK, -0.35) * Basis(Vector3.RIGHT, -0.45)
		_prop(what).global_transform = Transform3D(b.orthonormalized().scaled(Vector3.ONE * u), at)


## Pączek w świecie: środek, strona z lukrem i strona, z której jest gryziony.
func _place_donut(what: String, at: Vector3, icing: Vector3, bitten: Vector3, u: float) -> void:
	var y: Vector3 = icing.normalized()
	var z: Vector3 = (bitten - y * bitten.dot(y)).normalized()
	var mi: MeshInstance3D = _prop(what)
	mi.visible = true
	mi.global_transform = Transform3D(Basis(y.cross(z), y, z).scaled(Vector3.ONE * u), at)


func _sound(what: String, at: Vector3, db: float) -> void:
	var list: Array = SOUNDS[what]
	var path: String = list[randi() % list.size()]
	if not ResourceLoader.exists(path) or get_viewport().get_camera_3d() == null \
			or get_viewport().get_camera_3d().global_position.distance_to(at) > 14.0:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path)
	p.volume_db = db
	p.pitch_scale = randf_range(1.35, 1.6)
	p.unit_size = 3.0
	p.max_distance = 14.0
	p.bus = &"Effects"
	add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()


# --- Gleba -------------------------------------------------------------------------------------------------------------

func _exit_tree() -> void:
	if is_instance_valid(_dropped):
		_dropped.queue_free()
	_sweep()


func _sweep() -> void:
	for b: RigidBody3D in _spilled:
		if is_instance_valid(b):
			b.queue_free()
	_spilled.clear()


## Pączek (i kawa) lecą na chodnik. Następnego już nie będzie.
func _spill(push: Vector3) -> void:
	_sweep()
	_lost = true
	for what: String in _props:
		var mi: MeshInstance3D = _props[what]
		if not mi.visible or not (what.begins_with("donut") or what == "coffee"):
			continue
		var at: Transform3D = mi.global_transform.orthonormalized()
		var body: RigidBody3D = _loose(what, at, CylinderShape3D.new(), 0.12)
		body.linear_velocity = push.limit_length(4.0) * 0.5 + Vector3(randf_range(-0.8, 0.8), randf_range(1.8, 2.8), randf_range(-0.8, 0.8))
		body.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		_spilled.append(body)


## Rzecz z ręki jako zwykły przedmiot na ziemi (tylko u tego gracza).
func _loose(what: String, at: Transform3D, shape: Shape3D, mass: float) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.collision_layer = 0
	body.collision_mask = 1
	body.mass = mass
	var cs := CollisionShape3D.new()
	if shape is CylinderShape3D:
		var box: AABB = mesh(what).get_aabb()
		shape.radius = box.size.x * 0.5 * _u()
		shape.height = box.size.y * _u()
		cs.position = Vector3.UP * box.get_center().y * _u()
	cs.shape = shape
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(what)
	mi.scale = Vector3.ONE * _u()
	mi.visibility_range_end = FADE_END
	body.add_child(mi)
	ped.get_parent().add_child(body)
	body.global_transform = at
	return body


## Przewrócony gubi pałkę tylko wtedy, gdy miał ją w ręce - zza pasa nie wypada.
func drop(push: Vector3) -> void:
	if snack():
		_spill(push)
	for what: String in _props:
		(_props[what] as MeshInstance3D).visible = false
	if _draw < 0.5 or not _baton.visible:
		_draw = 0.0
		return
	_draw = 0.0
	_baton.visible = false
	if is_instance_valid(_dropped):
		_dropped.queue_free()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.02
	cap.height = 0.5 * _u()
	var body: RigidBody3D = _loose("baton", _baton.global_transform.orthonormalized(), cap, 0.6)
	(body.get_child(0) as Node3D).transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -0.18 * _u()))
	body.linear_velocity = push.limit_length(5.0) * 0.6 + Vector3.UP * 1.4
	body.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9))
	_dropped = body


func take_back() -> void:
	if is_instance_valid(_dropped):
		_dropped.queue_free()
	_dropped = null
	_baton.visible = true
	_draw = 0.0


# --- Budowa ------------------------------------------------------------------------------------------------------------

static func warm() -> void:
	for what: String in ["baton", "loop", "cash", "bag", "pad", "pen", "coffee"]:
		mesh(what)
	for k in GLAZE.size():
		for bites in 4:
			mesh("donut%d%d" % [k, bites])


## Siatki w metrach modelu. Pałka: środek układu w uchwycie, koniec w -Z.
static func mesh(what: String) -> ArrayMesh:
	if _meshes.has(what):
		return _meshes[what]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if what.begins_with("donut"):
		_donut(st, Color(GLAZE[int(what[5])]), int(what[6]))
	match what:
		"coffee":                    # papierowy kubek z opaską i pokrywką
			WalkingCane._tube(st, [[Vector3(0, -0.075, 0), 0.0], [Vector3(0, -0.075, 0), 0.031], [Vector3(0, 0.060, 0), 0.043]], Color("f2ede2"))
			WalkingCane._tube(st, [[Vector3(0, -0.035, 0), 0.0355], [Vector3(0, -0.034, 0), 0.0375], [Vector3(0, 0.026, 0), 0.0428], [Vector3(0, 0.027, 0), 0.0405]], Color("8a5a34"))
			WalkingCane._tube(st, [[Vector3(0, 0.058, 0), 0.0465], [Vector3(0, 0.068, 0), 0.0465], [Vector3(0, 0.070, 0), 0.040], [Vector3(0, 0.080, 0), 0.037], [Vector3(0, 0.080, 0), 0.0]], Color("2b2b2e"))
		"baton":
			var line: Array = [[Vector3(0, 0, 0.088), 0.017], [Vector3(0, 0, 0.082), 0.026], [Vector3(0, 0, 0.066), 0.0265]]
			for i in 7:              # karbowany uchwyt
				var z: float = 0.06 - i * 0.02
				line.append([Vector3(0, 0, z), 0.0215])
				line.append([Vector3(0, 0, z - 0.010), 0.0245])
			line.append([Vector3(0, 0, -0.078), 0.0215])
			WalkingCane._tube(st, line, BLACK)
			WalkingCane._tube(st, [[Vector3(0, 0, -0.072), 0.030], [Vector3(0, 0, -0.078), 0.034], [Vector3(0, 0, -0.088), 0.034], [Vector3(0, 0, -0.094), 0.030]], STEEL)
			WalkingCane._tube(st, [[Vector3(0, 0, -0.09), 0.0235], [Vector3(0, 0, -0.44), 0.0265], [Vector3(0, 0, -0.455), 0.0245], [Vector3(0, 0, -0.464), 0.016]], BLACK.lightened(0.05))
		"loop":                      # kółko na pałkę i skórzany pasek, którym wisi u pasa
			var ring: Array = []
			for i in 13:
				var a: float = TAU * i / 12.0
				ring.append(Vector3(cos(a) * 0.040, sin(a) * 0.040, -0.062))
			Specs.tube(st, PackedVector3Array(ring), 0.007, 0.007, STEEL, 6)
			Specs.tube(st, PackedVector3Array([Vector3(0.038, 0, -0.062), Vector3(0.054, 0.0, -0.066), Vector3(0.060, 0.0, -0.095)]), 0.011, 0.014, BLACK, 6)
		"cash":
			_box(st, Vector3.ZERO, Vector3(0.155, 0.006, 0.072), Color("5f9a56"))
			_box(st, Vector3.ZERO, Vector3(0.050, 0.0085, 0.046), Color("dfe8cf"))
		"bag":
			_box(st, Vector3(0, -0.030, 0), Vector3(0.085, 0.060, 0.030), Color("f4f6f8"))
			_box(st, Vector3(0, 0.012, 0), Vector3(0.092, 0.036, 0.010), Color("cfdbe4"))
			_box(st, Vector3(0, 0.032, 0), Vector3(0.096, 0.008, 0.014), Color("3b6fc0"))
		"pad":
			_box(st, Vector3.ZERO, Vector3(0.125, 0.016, 0.175), Color("24262e"))
			_box(st, Vector3(0, 0.010, 0.006), Vector3(0.112, 0.006, 0.150), Color("f6efc8"))
			_box(st, Vector3(0, 0.014, -0.077), Vector3(0.118, 0.012, 0.018), STEEL)
			for i in 4:
				_box(st, Vector3(-0.008, 0.0134, -0.046 + i * 0.026), Vector3(0.078, 0.0012, 0.005), Color("6d7390"))
		"pen":
			WalkingCane._tube(st, [[Vector3(0, -0.055, 0), 0.002], [Vector3(0, -0.040, 0), 0.0065], [Vector3(0, 0.075, 0), 0.0065], [Vector3(0, 0.08, 0), 0.004]], Color("20409a"))
	st.index()
	var m: ArrayMesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.38 if what in ["baton", "loop"] else 0.7
	m.surface_set_material(0, mat)
	_meshes[what] = m
	return m


## Pączek z dziurką: +Y lukier, od strony +Z ubywa go z każdym kęsem.
static func _donut(st: SurfaceTool, glaze: Color, bites: int) -> void:
	const BIG: float = 0.056
	const FAT: float = 0.031
	const SIDES: int = 14
	var gap: float = [0.0, 0.62, 1.15, 1.65][bites]                   # pół wygryzionego kąta
	var steps: int = 30 - bites * 5
	var dough := Color("c98a45")
	var ring := func(a: float, k: float, r: float) -> Array:          # [punkt, kierunek na zewnątrz]
		var out := Vector3(sin(a), 0, cos(a))
		var n: Vector3 = out * cos(k) + Vector3.UP * sin(k)
		return [out * BIG + n * r * Vector3(1.0, 0.86, 1.0), n]
	for i in steps:
		var a0: float = lerpf(gap, TAU - gap, float(i) / steps)
		var a1: float = lerpf(gap, TAU - gap, float(i + 1) / steps)
		for j in SIDES:
			var k0: float = TAU * j / SIDES
			var k1: float = TAU * (j + 1) / SIDES
			# Lukier sięga trochę niżej raz tu, raz tam - jak zastygła polewa.
			var iced: bool = sin((k0 + k1) * 0.5) > -0.12 + 0.24 * sin(a0 * 5.0)
			var r0: float = FAT * (1.07 if iced else 1.0)
			var c: Color = glaze if iced else dough.lightened(0.12 if absf(sin(k0)) < 0.45 else 0.0)
			var q: Array = [ring.call(a0, k0, r0), ring.call(a1, k0, r0), ring.call(a1, k1, r0), ring.call(a0, k1, r0)]
			st.set_color(c)
			for o: int in [0, 2, 1, 0, 3, 2]:
				st.set_normal(q[o][1])
				st.add_vertex(q[o][0])
	if bites > 0:                                                     # miękki środek w miejscu ugryzienia
		for e: float in [gap, TAU - gap]:
			var n := Vector3(cos(e), 0, -sin(e)) * (-1.0 if e == gap else 1.0)
			st.set_color(Color("f0cf8e"))
			st.set_normal(n)
			for j in SIDES:
				var p0: Vector3 = ring.call(e, TAU * j / SIDES, FAT)[0]
				var p1: Vector3 = ring.call(e, TAU * (j + 1) / SIDES, FAT)[0]
				var mid: Vector3 = Vector3(sin(e), 0, cos(e)) * BIG - n * 0.006
				for v: Vector3 in ([mid, p0, p1] if e == gap else [mid, p1, p0]):
					st.add_vertex(v)
	for i in 26:                                                      # posypka
		var a: float = fposmod(i * 2.399, TAU)
		if a < gap + 0.12 or a > TAU - gap - 0.12:
			continue
		var at: Array = ring.call(a, 0.75 + 0.85 * fposmod(i * 0.618, 1.0) * 2.0, FAT * 1.09)
		_box(st, at[0], Vector3(0.0085, 0.0035, 0.0035) if i % 2 == 0 else Vector3(0.0035, 0.0035, 0.0085), Color(["f6d04d", "59b6e8", "f4f4f0", "7ccb6a", "e2504c"][i % 5]))


static func _box(st: SurfaceTool, at: Vector3, size: Vector3, color: Color) -> void:
	st.set_color(color)
	var h: Vector3 = size * 0.5
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var a := Vector3.ZERO
			a[(axis + 1) % 3] = 1.0
			var b: Vector3 = n.cross(a)
			var q: Array = []
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				q.append(at + (n + a * c.x + b * c.y) * h)
			st.set_normal(n)
			for k: int in [0, 2, 1, 0, 3, 2]:
				st.add_vertex(q[k])
