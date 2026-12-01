class_name TrafficCar
extends RigidBody3D
## Auto z ruchu ulicznego (model z Kenney Car Kit, skrętne koła).
##
## FIZYKA (host): prawdziwe ciało sztywne bez tarcia z silnika fizyki - przyczepność opon
## liczymy sami: siła wzdłużna (gaz / hamulec) i boczna (opona trzyma tor) razem nie
## przekraczają µ·m·g. Mocne uderzenie (van, inne auto) daje prędkość boczną większą niż
## przyczepność - auto ślizga się, obraca, może wylecieć z drogi albo się przewrócić.
## Skręt: moment obrotowy dąży do prędkości obrotu z modelu rowerowego (v·tg(skręt)/rozstaw osi).
##
## SI (host, 10x/s): jedzie środkiem swojego pasa (pure pursuit po torze z TrafficManager),
## zwalnia przed zakrętami, czeka na pierwszeństwo przed skrzyżowaniem, trzyma odstęp od
## aut i vanów, hamuje przed pieszymi - ale dopiero po czasie reakcji kierowcy i z
## ograniczonym opóźnieniem, więc może nie wyhamować. Po uderzeniu chwilę stoi (szok),
## potem wraca na pas (w razie potrzeby cofając), a gdy drogę na dłużej blokuje stojący
## van lub gracz - trąbi i omija go lewym pasem, jeśli z naprzeciwka nic nie jedzie.
##
## KIEROWCA: każde auto losuje poziom agresji (0 = spokojny, 1 = narwany). Od niego zależą:
## prędkość, przyspieszanie, późne hamowanie, odstęp od poprzedzającego, szybkość w zakrętach,
## cierpliwość (po ilu sekundach omija przeszkodę), zapas przy wyprzedzaniu i trąbienie.
## Agresywni wyprzedzają też wolno jadące auta (śmieciarka, ciężarówka) na prostym odcinku.
## Do tego każdy trochę inaczej trzyma pas (przesunięcie + lekkie "pływanie").
##
## KOLEJKA: auto stojące za trwałą przeszkodą (van, gracz, rozbite auto) ma `stuck_flag`;
## auta za nim wiedzą, że to nie zwykła kolejka do skrzyżowania, i też mogą omijać.
##
## KLIENT: ciało zamrożone (kinematyczne - gracze się od niego odbijają), pozycja z interpolacji.

enum { DRIVE, SHOCK, RECOVER, REVERSE }

const G: float = 9.8
const MU: float = 0.9             ## przyczepność opon (sucha jezdnia)
const ACCEL: float = 2.6           ## (średni kierowca - patrz `accel`)
const BRAKE_COMFORT: float = 3.0   ## (średni kierowca - patrz `brake_comfort`)
const BRAKE_PED: float = 7.0      ## hamowanie awaryjne przed pieszym (i tak ogranicza je µ·g)
const BRAKE_MAX: float = 9.0
const KNOCK_SPEED: float = 2.5
const STOP_BEHIND_OBSTACLE: float = 5.0  ## odstęp za nieruchomą przeszkodą (miejsce na wyjazd w bok)
const PASS_MARGIN: float = 0.45   ## odstęp w bok od mijanej przeszkody [m]
const MAX_RIGHT_NUDGE: float = 1.0  ## najwyżej tyle w prawo (w stronę krawężnika) przy omijaniu
const QUICK_NUDGE: float = 1.8    ## do tylu metrów w bok omija w biegu, bez zatrzymania
## Najdalej w lewo przy omijaniu (oś przeciwnego pasa to 2,9 m) - dalej już się nie zmieści.
const MAX_LEFT_SHIFT: float = TrafficManager.LANE * 2.0 + 0.9
const WHEEL_NAMES: Array[String] = ["wheel-front-left", "wheel-front-right", "wheel-back-left", "wheel-back-right"]

var id: int = 0
var manager: TrafficManager
var model_scene: PackedScene
var half_w: float = 1.1
var half_l: float = 1.9
var wheelbase: float = 2.4
var wheel_r: float = 0.45
var steer: float = 0.0
var unseen: float = 0.0
## Ciężkie auto (ciężarówka, śmieciarka, dostawczak) - wolniejsze. Ustawia TrafficManager.
var heavy: bool = false

# --- Charakter kierowcy (losowany na hoście) ---
var aggr: float = 0.5              ## agresja 0..1
var accel: float = ACCEL
var brake_comfort: float = BRAKE_COMFORT
var follow_gap: float = 2.2        ## odstęp od poprzedzającego przy staniu [m]
var overtake_wait: float = 3.0     ## tyle sekund stania za przeszkodą, zanim ją wyminie
var curve_factor: float = 1.0      ## mnożnik prędkości w zakrętach
var shift_rate: float = 1.6        ## jak szybko zjeżdża w bok [m/s]
var lane_bias: float = 0.0         ## stałe przesunięcie na pasie [m]
var _wobble: float = 0.0           ## faza "pływania" po pasie i wahań prędkości
## Stoi za trwałą przeszkodą (nie w zwykłej kolejce do skrzyżowania) - widzą to auta za nim.
var stuck_flag: bool = false

# --- SI (host) ---
var legs: Array = []              ## kolejne odcinki trasy (TrafficManager.make_leg)
var leg_s: float = 0.0            ## postęp na legs[0] [m]
var cruise: float = 11.0
var reaction: float = 0.8
var state: int = DRIVE
var _state_t: float = 0.0
var _shock_time: float = 1.5
var _speed_cmd: float = 0.0
var _curv: float = 0.0
var _rev_curv: float = 0.0
var _ai_timer: float = 0.0
var _odo: float = 0.0
var _reserved: Dictionary = {}    ## skrzyżowanie -> true (mamy przejazd)
var _release_at: Array = []       ## [skrzyżowanie, przebieg, przy którym zwalniamy]
var _ped_alert_at: float = -1.0
var _ped_last: float = -10.0
var _honk_cd: float = 0.0
var _stuck_t: float = 0.0
var _blocked_t: float = 0.0
var _shift: float = 0.0           ## przesunięcie toru w bok (ujemne = lewy pas, omijanie)
var _shift_target: float = 0.0
var _shift_until: float = 0.0
var _backoff_t: float = 0.0       ## cofa kawałek, żeby zrobić miejsce na wyjazd w bok
var _passing: TrafficCar = null   ## wyprzedzane jadące auto
var _follow_slow_t: float = 0.0   ## jak długo wlecze się za wolnym autem
var _prev_vel: Vector3 = Vector3.ZERO
var _age: float = 0.0
var _center_z: float = 0.0
var _lat_err: float = 0.0
var _lat_left: float = 0.0        ## o ile środek auta jest na lewo od toru (ze znakiem) [m]
var _head_err: float = 0.0

# --- Klient ---
var _buf: Array = []              ## [czas hosta, pozycja, obrót, prędkość, skręt]
var _net_speed: float = 0.0

# --- Wygląd i dźwięk ---
var _wheels: Array = []           ## [węzeł koła, przednie?]
var _spin: float = 0.0
var _engine: AudioStreamPlayer3D
var _horn: AudioStreamPlayer3D


func _ready() -> void:
	collision_layer = 1        # jak świat i van: gracze się od nas odbijają
	collision_mask = 1 | 4     # świat, inne auta, van, przedmioty (graczy potrącamy sami)
	can_sleep = false
	var mat := PhysicsMaterial.new()
	mat.friction = 0.0         # tarcie opon liczymy sami
	mat.bounce = 0.1
	physics_material_override = mat
	angular_damp = 0.8
	_build_visual()
	var rng := RandomNumberGenerator.new()
	rng.seed = id * 7919 + 13
	aggr = clampf(rng.randfn(0.5, 0.24), 0.0, 1.0)
	cruise = lerpf(8.3, 13.8, aggr) * rng.randf_range(0.93, 1.07) * (0.8 if heavy else 1.0)
	accel = lerpf(1.8, 3.5, aggr) * (0.75 if heavy else 1.0)
	brake_comfort = lerpf(2.4, 4.2, aggr)
	follow_gap = lerpf(3.4, 1.5, aggr) + rng.randf_range(-0.2, 0.3)
	overtake_wait = lerpf(6.0, 0.8, aggr) + rng.randf_range(0.0, 1.2)
	curve_factor = lerpf(0.85, 1.22, aggr)
	shift_rate = lerpf(1.2, 2.7, aggr)
	lane_bias = rng.randf_range(-0.22, 0.18)
	_wobble = rng.randf() * TAU
	reaction = rng.randf_range(0.55, 1.15) if rng.randf() > 0.12 else rng.randf_range(1.4, 1.9)  # zagapieni
	reaction *= lerpf(1.15, 0.85, aggr)
	_ai_timer = rng.randf() * 0.1
	_horn = AudioStreamPlayer3D.new()
	_horn.stream = manager.horn_stream
	_horn.unit_size = 9.0
	_horn.max_distance = 90.0
	_horn.position = Vector3(0, 0.6, half_l)
	add_child(_horn)
	if not manager.is_host():
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true


func _build_visual() -> void:
	var s: float = TrafficManager.SCALE
	var visual: Node3D = model_scene.instantiate()
	visual.name = "Model"
	visual.scale = Vector3.ONE * s
	add_child(visual)
	var body := AABB()
	var first: bool = true
	var meshes: Array = visual.find_children("*", "MeshInstance3D", true, false)
	for mi: MeshInstance3D in meshes:
		mi.visibility_range_end = 230.0
		mi.visibility_range_end_margin = 20.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if String(mi.name).begins_with("wheel"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		var a: AABB = mi.transform * mi.get_aabb()
		body = a if first else body.merge(a)
		first = false
	half_w = body.size.x * s * 0.5
	half_l = body.size.z * s * 0.5
	_center_z = body.get_center().z * s
	var fronts: Array[float] = []
	var backs: Array[float] = []
	for wheel_name: String in WHEEL_NAMES:
		var mesh := visual.find_child(wheel_name, true, false) as MeshInstance3D
		if mesh == null:
			continue
		var mc: Vector3 = mesh.get_aabb().get_center()
		var center: Vector3 = (mesh.position + mc) * s
		wheel_r = mesh.get_aabb().size.y * s * 0.5
		var holder := Node3D.new()
		holder.position = center
		add_child(holder)
		mesh.reparent(holder, false)
		mesh.scale = Vector3.ONE * s
		mesh.position = -mc * s
		var front: bool = wheel_name.begins_with("wheel-front")
		_wheels.append([holder, front])
		(fronts if front else backs).append(center.z)
	if not fronts.is_empty() and not backs.is_empty():
		wheelbase = maxf(fronts[0] - backs[0], 1.5)
	# Kolizja: nadwozie (prostopadłościan nad jezdnią) + 4 kule w miejscu kół. Jezdni dotykają
	# tylko kule - płaskie dno zahaczałoby o styki brył podłoża (tzw. ghost collisions).
	var h: float = body.size.y * s
	var bottom: float = minf(wheel_r * 0.9, h * 0.35)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(half_w * 2.0 * 0.96, h * 0.85 - bottom, half_l * 2.0 * 0.97)
	shape.shape = box
	shape.position = Vector3(0, bottom + box.size.y * 0.5, _center_z)
	add_child(shape)
	for w: Array in _wheels:
		var ball := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = wheel_r
		ball.shape = sphere
		var wp: Vector3 = (w[0] as Node3D).position
		ball.position = Vector3(wp.x * 0.8, wheel_r, wp.z)
		add_child(ball)
	var area: float = (half_w * 2.0) * (half_l * 2.0)
	mass = 1150.0 * area / (1.5 * 2.55 * s * s)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.35, _center_z)
	var w: float = half_w * 2.0
	var l: float = half_l * 2.0
	inertia = Vector3(mass * (h * h + l * l) / 12.0, mass * (w * w + l * l) / 12.0, mass * (w * w + h * h) / 12.0)


func forward() -> Vector3:
	var f: Vector3 = global_basis.z
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD


func speed() -> float:
	return linear_velocity.dot(forward()) if manager.is_host() else _net_speed


# --- Trasa -------------------------------------------------------------------------------------

func start_route(m: Vector2i, din: int) -> void:
	legs = [manager.make_leg(m, din, manager.pick_exit(m, din))]
	_plan()
	_project()
	linear_velocity = forward() * cruise * 0.7
	_prev_vel = linear_velocity


func _plan() -> void:
	var ahead: float = -leg_s
	for leg: Dictionary in legs:
		ahead += leg["len"]
	while ahead < 60.0 and legs.size() < 12:
		var last: Dictionary = legs[-1]
		var nm: Vector2i = last["m"] + WorldGenerator.DIRS[last["dout"]]
		if not manager.has_road(nm):
			break
		var leg: Dictionary = manager.make_leg(nm, last["dout"], manager.pick_exit(nm, last["dout"]))
		legs.append(leg)
		ahead += leg["len"]


## Rzut auta na tor: aktualizuje leg_s, zdejmuje przejechane odcinki, liczy błąd boczny i kąta.
func _project() -> void:
	if legs.is_empty():
		return
	var p: Vector3 = global_position
	p.y = 0.0
	var best_d: float = INF
	var best_leg: int = 0
	var best_s: float = 0.0
	var best_t: Vector3 = forward()
	var best_p: Vector3 = p
	for li in mini(2, legs.size()):
		var leg: Dictionary = legs[li]
		var pts: PackedVector3Array = leg["pts"]
		var cum: PackedFloat32Array = leg["cum"]
		for k in range(1, pts.size()):
			var a: Vector3 = pts[k - 1]
			var seg: Vector3 = pts[k] - a
			var len2: float = maxf(seg.length_squared(), 0.0001)
			var t: float = clampf((p - a).dot(seg) / len2, 0.0, 1.0)
			if li == 0 and k == 1:
				t = minf((p - a).dot(seg) / len2, 1.0)  # za początkiem toru (po cofnięciu) - dalej po prostej
			var d: float = p.distance_squared_to(a + seg * t)
			if d < best_d - 0.01:
				best_d = d
				best_leg = li
				best_s = cum[k - 1] + sqrt(len2) * t
				best_t = seg.normalized()
				best_p = a + seg * t
	while best_leg > 0:
		_pop_leg()
		best_leg -= 1
	leg_s = best_s
	if legs.size() > 1 and leg_s >= float(legs[0]["len"]) - 0.05:
		leg_s -= legs[0]["len"]
		_pop_leg()
	_lat_err = sqrt(best_d)
	_lat_left = (p - best_p).dot(-best_t.cross(Vector3.UP))
	var f: Vector3 = forward()
	_head_err = absf(atan2(f.cross(best_t).y, f.dot(best_t)))
	_plan()


func _pop_leg() -> void:
	var leg: Dictionary = legs.pop_front()
	if _reserved.has(leg["m"]):
		_release_at.append([leg["m"], _odo + half_l + 1.5])


## Punkt toru `s` metrów od początku legs[0] (z przesunięciem w bok) i kierunek toru.
func _point_at(s: float) -> Array:
	if s < 0.0 and not legs.is_empty():
		var p0: PackedVector3Array = legs[0]["pts"]
		var d0: Vector3 = (p0[1] - p0[0]).normalized()
		return [p0[0] + d0 * s + d0.cross(Vector3.UP) * _offset(), d0]
	for leg: Dictionary in legs:
		if s <= leg["len"]:
			var pts: PackedVector3Array = leg["pts"]
			var cum: PackedFloat32Array = leg["cum"]
			for k in range(1, pts.size()):
				if s <= cum[k] or k == pts.size() - 1:
					var seg_len: float = maxf(cum[k] - cum[k - 1], 0.001)
					var t: float = clampf((s - cum[k - 1]) / seg_len, 0.0, 1.0)
					var dir: Vector3 = (pts[k] - pts[k - 1]).normalized()
					return [pts[k - 1].lerp(pts[k], t) + dir.cross(Vector3.UP) * _offset(), dir]
		s -= leg["len"]
	var last: Dictionary = legs[-1]
	var lp: PackedVector3Array = last["pts"]
	return [lp[-1], (lp[-1] - lp[-2]).normalized()]


## Przesunięcie toru w bok: omijanie / wyprzedzanie + nawyk kierowcy (bliżej środka albo
## krawężnika) i lekkie "pływanie" po pasie. Przy omijaniu nawyk nie przeszkadza.
func _offset() -> float:
	var habit: float = lane_bias + sin(_odo * 0.045 + _wobble) * 0.12
	return _shift + habit * clampf(1.0 - absf(_shift), 0.0, 1.0)


## Prędkość, którą kierowca chce jechać teraz (lekko się waha, przy wyprzedzaniu wyższa).
func _cruise_now() -> float:
	var c: float = cruise * (1.0 + sin(_age * 0.13 + _wobble) * 0.05)
	if _passing != null:
		c *= lerpf(1.1, 1.3, aggr)
	return c


func release_all() -> void:
	for m: Vector2i in _reserved:
		manager.release_junction(id, m)
	for leg: Dictionary in legs:
		if leg["junction"]:
			manager.release_junction(id, leg["m"])
	_reserved.clear()
	_release_at.clear()


# --- Pętla hosta -------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not manager.is_host():
		return
	_state_t += delta
	_age += delta
	if _age < 0.05:
		linear_velocity = forward() * cruise * 0.7  # start w ruchu (ustawione przed 1. krokiem fizyki ginie)
	var v: Vector3 = linear_velocity
	if (v - _prev_vel).length() > 3.5 and state != SHOCK and _age > 0.3:
		_enter_shock(randf_range(1.2, 2.2))  # coś w nas uderzyło
	_prev_vel = v
	_odo += absf(speed()) * delta
	_ai_timer -= delta
	if _ai_timer <= 0.0:
		_ai_timer = 0.1
		_ai(0.1)
	_drive(delta)
	_knock_pedestrians()
	_update_wheels(delta, speed())


func _enter_shock(duration: float) -> void:
	state = SHOCK
	_state_t = 0.0
	_shock_time = duration
	_shift_target = 0.0


func _grounded() -> bool:
	return global_basis.y.y > 0.75 and global_position.y < 0.8


func _drive(delta: float) -> void:
	var target_steer: float = clampf(atan(wheelbase * _curv), -0.8, 0.8)  # ciasny skręt w prawo: R 3,2 m
	steer = move_toward(steer, target_steer, delta * 4.0)
	var v: Vector3 = linear_velocity
	if not _grounded():
		if global_position.y < 1.6:  # leży na boku albo na dachu - szoruje o jezdnię
			var hv := Vector3(v.x, 0.0, v.z)
			apply_central_force(-hv.limit_length(1.0) * 6.0 * mass)
		return
	var f: Vector3 = forward()
	var lat: Vector3 = f.cross(Vector3.UP)
	var vf: float = v.dot(f)
	var vl: float = v.dot(lat)
	var grip: float = MU * G
	var a_long: float = (_speed_cmd - vf) * 2.5
	if _speed_cmd < 0.0 and vf <= 0.5:
		a_long = clampf(a_long, -2.0, BRAKE_MAX)  # cofanie powoli
	else:
		a_long = clampf(a_long, -BRAKE_MAX, accel)
	var a_lat: float = clampf(-vl / delta * 0.5, -grip, grip)
	var acc := Vector2(a_long, a_lat)
	if acc.length() > grip:
		acc = acc.normalized() * grip  # koło tarcia: hamując mocno, słabiej trzymamy tor
	apply_central_force((f * acc.x + lat * acc.y) * mass)
	# Obrót: w poślizgu (duża prędkość boczna) kierownica prawie nic nie daje.
	var control: float = clampf(1.0 - (absf(vl) - 1.5) / 4.0, 0.1, 1.0)
	var w_target: float = vf * tan(steer) / wheelbase
	var dw: float = w_target - angular_velocity.y
	apply_torque(Vector3.UP * clampf(dw * 10.0, -6.0, 6.0) * inertia.y * control)


func _ai(dt: float) -> void:
	_honk_cd -= dt
	_shift = move_toward(_shift, _shift_target, dt * shift_rate)
	for i in range(_release_at.size() - 1, -1, -1):
		if _odo >= _release_at[i][1]:
			manager.release_junction(id, _release_at[i][0])
			_reserved.erase(_release_at[i][0])
			_release_at.remove_at(i)
	match state:
		SHOCK:
			_speed_cmd = 0.0
			_curv = 0.0
			if _state_t > _shock_time:
				state = RECOVER
				_state_t = 0.0
			return
		REVERSE:
			_speed_cmd = -2.5
			_curv = _rev_curv
			if _state_t > (1.6 if _rev_curv == 0.0 else 2.0):
				state = RECOVER
				_state_t = 0.0
				_end_pass()
			return
	if legs.is_empty():
		_reroute()
	_project()
	if state == DRIVE and (_lat_err > 2.5 + absf(_shift) or _head_err > 1.1):
		state = RECOVER
		_state_t = 0.0
		release_all()
		_end_pass()
	if state == RECOVER:
		_recover(dt)
		return
	var v: float = speed()
	if _backoff_t > 0.0:
		# Za blisko przeszkody, żeby wyjechać w bok - kawałek do tyłu, prosto.
		_backoff_t -= dt
		_speed_cmd = -2.0
		_curv = 0.0
		if not _free_behind(1.5):
			_backoff_t = 0.0
		return
	var ld: float = clampf(2.5 + absf(v) * 0.45, 3.0, 9.0)
	_steer_to((_point_at(leg_s + ld)[0]) as Vector3)
	_speed_cmd = minf(minf(_target_speed(v), _obstacle_speed(v, dt)), _swing_speed())
	_update_pass(dt)
	# Utknął (np. zaczepił o latarnię) - kawałek do tyłu.
	if _speed_cmd > 1.5 and absf(v) < 0.3:
		_stuck_t += dt
		if _stuck_t > 3.0:
			_stuck_t = 0.0
			if _shift_target != 0.0 and _free_behind(2.0):
				_backoff_t = 1.3  # zahaczył o omijaną przeszkodę - kawałek do tyłu i jeszcze raz
			else:
				state = REVERSE
				_state_t = 0.0
				_rev_curv = 0.25 if randf() < 0.5 else -0.25
	else:
		_stuck_t = 0.0
	if _shift_target != 0.0 and _odo > _shift_until:
		if _shift_target < 0.0 and not _lane_clear_alongside():
			_shift_until = _odo + 2.0  # obok nas na naszym pasie jeszcze ktoś jest - jedziemy dalej
		else:
			_end_pass()


func _end_pass() -> void:
	_shift_target = 0.0
	_passing = null


func _steer_to(target: Vector3) -> void:
	var to: Vector3 = target - global_position
	to.y = 0.0
	var f: Vector3 = forward()
	var alpha: float = atan2(f.cross(to).y, f.dot(to))
	_curv = 2.0 * sin(alpha) / maxf(to.length(), 1.0)


static func _stop_speed(dist: float, decel: float) -> float:
	return sqrt(2.0 * decel * dist) if dist > 0.3 else 0.0


## Prędkość z ograniczeń trasy: zakręty i pierwszeństwo na najbliższym skrzyżowaniu.
func _target_speed(v: float) -> float:
	var vt: float = _cruise_now()
	var dist: float = -leg_s
	for leg: Dictionary in legs:
		var limit: float = float(leg["limit"]) * curve_factor
		if limit < vt:
			vt = minf(vt, sqrt(limit * limit + 2.0 * brake_comfort * maxf(dist - 1.0, 0.0)))
		dist += leg["len"]
		if dist > 60.0:
			break
	dist = -leg_s
	for i in legs.size():
		var leg: Dictionary = legs[i]
		if leg["junction"] and not _reserved.has(leg["m"]):
			if i == 0:
				manager.request_junction(self, leg)  # już stoimy w środku - wyjeżdżamy
				_reserved[leg["m"]] = true
			else:
				var stop: float = dist - half_l - 2.0  # linia zatrzymania z zapasem na skręcających
				if stop < v * v / (2.0 * brake_comfort) + 5.0:
					if manager.request_junction(self, leg):
						_reserved[leg["m"]] = true
					else:
						vt = minf(vt, _stop_speed(stop, brake_comfort * 1.3))
				break
		dist += leg["len"]
		if dist > 60.0:
			break
	return vt


## Prędkość z przeszkód na torze przed nami (auta, vany, piesi). Tu też decyzje o omijaniu
## stojących przeszkód i wyprzedzaniu wolnych aut.
func _obstacle_speed(v: float, dt: float) -> float:
	var sense: float = clampf(v * v / (2.0 * brake_comfort) + 12.0, 14.0, 42.0)
	var me: Vector3 = global_position
	var near: Array = []
	for o: Array in manager.obstacles:
		if o[4] != self and (o[0] as Vector3).distance_squared_to(me) < (sense + 6.0) * (sense + 6.0):
			near.append(o)
	var hit: Array = []
	var hit_s: float = 0.0
	if not near.is_empty():
		var s: float = 1.0
		while s <= sense and hit.is_empty():
			var p: Vector3 = _point_at(leg_s + s)[0]
			for o: Array in near:
				var d: Vector2 = Vector2(p.x - o[0].x, p.z - o[0].z)
				if d.length() < half_w + o[1] + 0.25:
					hit = o
					hit_s = s
					break
			s += 1.5
	var vt: float = INF
	var now: float = manager.time
	if hit.is_empty():
		_blocked_t = 0.0
		_follow_slow_t = 0.0
		stuck_flag = false
		if now - _ped_last > 1.0:
			_ped_alert_at = -1.0
		return vt
	var gap: float = hit_s - half_l
	var f: Vector3 = forward()
	if hit[3] == TrafficManager.OBS_PED:
		_ped_last = now
		stuck_flag = false
		if _ped_alert_at < 0.0:
			_ped_alert_at = now + reaction  # kierowca jeszcze nie zauważył
		if now >= _ped_alert_at:
			vt = _stop_speed(gap - 3.0, BRAKE_PED)  # staje ~3 m przed człowiekiem
			if absf(v) < 0.5 and _honk_cd <= 0.0 and now - _ped_alert_at > lerpf(2.5, 0.8, aggr):
				_honk_cd = randf_range(3.0, 6.0) * lerpf(1.3, 0.6, aggr)
				manager.honk(self)
		else:
			vt = absf(v) + 0.5  # jeszcze jedzie jak jechał
		return vt
	var hit_vel: Vector3 = hit[2]
	var lead: float = maxf(hit_vel.dot(f), 0.0)
	var stationary: bool = lead < 0.5 and hit_vel.length() < 0.5
	var blocker_stuck: bool = stationary and _is_stuck(hit)
	# Za trwałą przeszkodą staje dalej - zostaje miejsce, żeby wyjechać w bok i ją wyminąć.
	var keep: float = follow_gap
	if blocker_stuck:
		keep = maxf(follow_gap, STOP_BEHIND_OBSTACLE * lerpf(1.0, 0.8, aggr))
	vt = sqrt(lead * lead + 2.0 * brake_comfort * maxf(gap - keep, 0.0)) if gap > keep else lead * 0.5
	# Przeszkoda tylko trochę wystaje na pas (np. van przy krawężniku) - lekko odbija w bok
	# w biegu, bez zatrzymywania się, jeśli z naprzeciwka nic nie jedzie.
	if blocker_stuck and _shift_target == 0.0 and gap < 30.0:
		var quick: Vector3 = _blocked_span()
		if quick.z <= QUICK_NUDGE:
			_shift_target = quick.z
			_shift_until = _odo + quick.x + half_l + 4.0
		elif quick.y <= QUICK_NUDGE and _can_overtake(quick.x):  # (QUICK_NUDGE < MAX_LEFT_SHIFT)
			_shift_target = -quick.y
			_shift_until = _odo + quick.x + half_l + 4.0
	# Wolne auto przed nami (ciężarówka, spokojny kierowca) - agresywny je wyprzedza.
	if not stationary and hit[3] == TrafficManager.OBS_CAR and is_instance_valid(hit[4]) \
			and _shift_target == 0.0 and gap < 20.0 and lead > 1.0 and _cruise_now() - lead > lerpf(4.0, 2.0, aggr):
		_follow_slow_t += dt
		if _follow_slow_t > overtake_wait + 2.0 and aggr > 0.35:
			_follow_slow_t = 0.0
			_try_pass_moving(hit[4] as TrafficCar, gap, lead)
		elif _follow_slow_t > 6.0 and aggr > 0.7 and _honk_cd <= 0.0:
			_honk_cd = randf_range(6.0, 12.0)
			manager.honk(self)
	else:
		_follow_slow_t = 0.0
	if absf(v) < 0.5 and stationary:
		_blocked_t += dt
		stuck_flag = blocker_stuck
		if blocker_stuck and _honk_cd <= 0.0 and _blocked_t > lerpf(4.5, 1.2, aggr) \
				and (hit[3] != TrafficManager.OBS_CAR or aggr > 0.65):
			_honk_cd = randf_range(4.0, 8.0) * lerpf(1.4, 0.6, aggr)
			manager.honk(self)
		if _blocked_t > overtake_wait + 8.0 and _shift_target != 0.0:
			_end_pass()  # odbicie w bok nie wystarczyło - ocena od nowa
			_blocked_t = overtake_wait * 0.5
		if blocker_stuck and _blocked_t > overtake_wait and _shift_target == 0.0:
			# Gdzie kończą się stojące przeszkody i o ile trzeba zjechać w bok, żeby je minąć.
			var info: Vector3 = _blocked_span()
			if info.z <= MAX_RIGHT_NUDGE:
				# Przeszkoda wystaje z lewej (np. z przeciwnego pasa) - lekko w prawo, na swoim pasie.
				_shift_target = info.z
				_shift_until = _odo + info.x + half_l + 4.0
			elif info.y <= MAX_LEFT_SHIFT and _can_overtake(info.x):
				# Tylko tyle w lewo, ile trzeba (+ zapas) - nie cały przeciwny pas.
				_shift_target = -info.y
				_shift_until = _odo + info.x + half_l + 4.0
				# Za blisko, żeby wyjechać zza przeszkody - najpierw kawałek do tyłu (tylko gdy
				# wyprzedzanie jest możliwe; w kolejce bez szans nikt nie cofa).
				if gap < 4.2 and _free_behind(2.5):
					_backoff_t = clampf((4.6 - gap) / 2.0, 0.4, 1.6)
			else:
				_blocked_t = overtake_wait * 0.6  # nie da się teraz - spróbuje znowu za chwilę
	else:
		_blocked_t = 0.0
		if absf(v) > 1.0:
			stuck_flag = false
	return vt


## Wyjeżdżając w bok zza przeszkody: dopóki auto nie jest jeszcze na przesuniętym torze,
## toczy się powoli (ostry skręt), a jeśli na wprost przed maską coś stoi - staje i cofa kawałek
## (tor jest już wolny, ale nadwozie jeszcze nie).
func _swing_speed() -> float:
	if (_shift_target == 0.0 and absf(_shift) < 0.3) or _passing != null:
		return INF  # (wyprzedzanie jadącego auta - normalna jazda lewym pasem)
	var off: float = absf(_lat_left + _shift)
	var vt: float = INF
	if off > 0.6:
		vt = lerpf(2.2, 3.4, aggr)
	var f: Vector3 = forward()
	for o: Array in manager.obstacles:
		if o[4] == self or o[3] == TrafficManager.OBS_PED or (o[2] as Vector3).length() > 0.5:
			continue
		var rel: Vector3 = (o[0] as Vector3) - global_position
		var ahead: float = rel.dot(f)
		var side: float = absf(rel.dot(f.cross(Vector3.UP)))
		if ahead > 0.0 and ahead < half_l + float(o[1]) + 2.5 and side < half_w + float(o[1]) + 0.1:
			var room: float = ahead - half_l - float(o[1])
			if room < 0.9 and _backoff_t <= 0.0 and absf(speed()) < 0.4 and _free_behind(2.0):
				_backoff_t = 1.2
			vt = minf(vt, _stop_speed(room - 0.4, brake_comfort))
	return vt


## Czy stojąca przeszkoda jest "trwała": van, gracz, rozbite auto - albo auto, które samo stoi
## za taką przeszkodą. Zwykła kolejka do skrzyżowania nie jest.
func _is_stuck(o: Array) -> bool:
	if o[3] != TrafficManager.OBS_CAR:
		return true
	if not is_instance_valid(o[4]):
		return true
	var other: TrafficCar = o[4]
	return other.state != DRIVE or other.stuck_flag


## Wyprzedzanie jadącego auta: cały lewy pas, szybciej niż ono, z naprzeciwka pusto na całą
## długość manewru (plus to, co w tym czasie przejedzie auto z naprzeciwka).
func _try_pass_moving(lead_car: TrafficCar, gap: float, lead: float) -> void:
	var v_pass: float = maxf(_cruise_now() * lerpf(1.1, 1.3, aggr), lead + 3.0)
	var v_avg: float = (absf(speed()) + v_pass) * 0.5  # trzeba się jeszcze rozpędzić
	var rel: float = gap + lead_car.half_l * 2.0 + half_l + lerpf(8.0, 4.0, aggr)
	var t: float = rel / maxf(v_avg - lead, 1.0)
	var travel: float = v_avg * t
	if travel > lerpf(55.0, 85.0, aggr):
		return
	_passing = lead_car  # (wyprzedzanego nie liczymy jako przeszkody na lewym pasie)
	if not _can_overtake(travel - half_l, 12.0 * t, false):
		_passing = null
		return
	_shift_target = -TrafficManager.LANE * 2.0
	_shift_until = _odo + travel


## W trakcie wyprzedzania: jeśli z naprzeciwka nagle coś jedzie, a jeszcze nie minęliśmy
## wyprzedzanego - rezygnujemy i wracamy za niego.
func _update_pass(_dt: float) -> void:
	if _passing == null:
		return
	if not is_instance_valid(_passing) or _shift_target == 0.0:
		_passing = null
		return
	var f: Vector3 = forward()
	var behind_it: bool = (_passing.global_position - global_position).dot(f) > -half_l
	if not behind_it:
		return
	var left: Vector3 = -f.cross(Vector3.UP)
	for car: TrafficCar in manager.cars.values():
		if car == self or car == _passing:
			continue
		var rel: Vector3 = car.global_position - global_position
		var ahead: float = rel.dot(f)
		var side: float = rel.dot(left)
		if car.forward().dot(f) < -0.5 and side > 1.0 and side < 4.5 and ahead > 0.0 \
				and ahead < (absf(speed()) + car.linear_velocity.length()) * 3.0 + 10.0:
			_end_pass()
			return


## Czy na naszym pasie (obok nas, gdy jedziemy lewym) jest pusto - można wrócić.
func _lane_clear_alongside() -> bool:
	var f: Vector3 = forward()
	var right: Vector3 = f.cross(Vector3.UP)
	for o: Array in manager.obstacles:
		if o[4] == self:
			continue
		var rel: Vector3 = (o[0] as Vector3) - global_position
		var ahead: float = rel.dot(f)
		var side: float = rel.dot(right)
		if ahead > -(half_l + 1.5) and ahead < half_l + 3.0 + float(o[1]) \
				and absf(side - absf(_shift)) < half_w + float(o[1]) + 0.2:
			return false
	return true


func _free_behind(dist: float) -> bool:
	var f: Vector3 = forward()
	for o: Array in manager.obstacles:
		if o[4] == self:
			continue
		var rel: Vector3 = (o[0] as Vector3) - global_position
		var back: float = -rel.dot(f)
		if back > 0.0 and back < half_l + dist + o[1] and absf(rel.dot(f.cross(Vector3.UP))) < half_w + o[1] + 0.3:
			return false
	return true


## Ciąg stojących przeszkód na naszym pasie (auta, vany, gracze, między którymi jest < 8 m
## przerwy): x = gdzie się kończy (od środka auta, wzdłuż drogi), y = o ile zjechać w lewo,
## z = o ile w prawo, żeby je minąć z zapasem PASS_MARGIN.
func _blocked_span() -> Vector3:
	var f: Vector3 = forward()
	var left: Vector3 = -f.cross(Vector3.UP)
	var spans: Array = []  # [początek, koniec, bok (w lewo +), promień]
	for o: Array in manager.obstacles:
		if o[4] == self or (o[2] as Vector3).length() > 0.5:
			continue
		var rel: Vector3 = (o[0] as Vector3) - global_position
		var ahead: float = rel.dot(f)
		var lat: float = rel.dot(left) + _lat_left  # względem osi naszego pasa, nie auta
		if ahead < 0.0 or ahead > 60.0 or absf(lat) > half_w + float(o[1]) + 0.4:
			continue
		spans.append([ahead - float(o[1]), ahead + float(o[1]), lat, float(o[1])])
	spans.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var end: float = half_l + 2.0
	var need_left: float = 0.4
	var need_right: float = 0.0
	for sp: Array in spans:
		if sp[0] > end + 8.0:
			break
		end = maxf(end, sp[1])
		need_left = maxf(need_left, sp[2] + sp[3] + half_w + PASS_MARGIN)
		need_right = maxf(need_right, sp[3] + half_w + PASS_MARGIN - sp[2])
	# W lewo najwyżej trochę za oś przeciwnego pasa (krawężniki są niskie - można nimi zahaczyć).
	return Vector3(end, need_left, need_right)


## Lewy pas wolny na długości manewru (`clear_at` - do końca przeszkód, od środka auta) i żaden
## skręt, zanim wrócimy na pas. Spokojny kierowca nie wyprzedza przez skrzyżowanie i bierze
## duży zapas na auta z naprzeciwka, agresywny - przez skrzyżowanie na wprost i "na styk".
## extra_oncoming: dodatkowy zapas na to, co auto z naprzeciwka przejedzie w czasie manewru.
## through_junction = false: nigdy przez skrzyżowanie (wyprzedzanie jadącego - tam się zwalnia).
func _can_overtake(clear_at: float, extra_oncoming: float = 0.0, through_junction: bool = true) -> bool:
	var need: float = clear_at + half_l + lerpf(10.0, 4.0, aggr)
	var dist: float = -leg_s
	for leg: Dictionary in legs:
		if dist > need:
			break
		if leg["din"] != leg["dout"]:
			return false  # zakręt
		if leg["junction"] and (aggr < 0.6 or not through_junction):
			return false
		dist += leg["len"]
	var f: Vector3 = forward()
	var left: Vector3 = -f.cross(Vector3.UP)
	var reach_oncoming: float = need + lerpf(50.0, 22.0, aggr) + extra_oncoming
	for o: Array in manager.obstacles:
		if o[4] == self or o[4] == _passing:
			continue
		var rel: Vector3 = (o[0] as Vector3) - global_position
		var ahead: float = rel.dot(f)
		var side: float = rel.dot(left)
		if side < 1.0 or side > 4.8 or ahead < -6.0:
			continue
		var ov: Vector3 = o[2]
		if ov.length() < 0.5 and ahead <= clear_at + 0.5:
			continue  # to właśnie omijamy (o ile zjechać w bok - patrz _blocked_span)
		var oncoming: bool = ov.dot(f) < -1.0
		if ahead < (reach_oncoming if oncoming else need + 3.0):
			return false
	return true


## Powrót na pas po wypadnięciu: najbliższa droga, powoli w stronę toru, w razie potrzeby cofanie.
func _recover(_dt: float) -> void:
	if _lat_err > 10.0 or legs.is_empty():
		_reroute()
		_project()
	var target: Vector3 = _point_at(leg_s + 7.0)[0]
	var to: Vector3 = target - global_position
	to.y = 0.0
	var f: Vector3 = forward()
	var alpha: float = atan2(f.cross(to).y, f.dot(to))
	if absf(alpha) > 1.9 and _state_t > 0.5:
		state = REVERSE  # tor jest za nami - cofamy skręcając, żeby obrócić przód
		_state_t = 0.0
		_rev_curv = -signf(alpha) * 0.3
		return
	_curv = 2.0 * sin(alpha) / maxf(to.length(), 1.0)
	_speed_cmd = minf(3.5, _obstacle_speed(speed(), 0.1))
	if _speed_cmd > 1.0 and absf(speed()) < 0.3:  # zaczepił o coś (latarnia, budynek) - do tyłu
		_stuck_t += 0.1
		if _stuck_t > 2.5:
			_stuck_t = 0.0
			state = REVERSE
			_state_t = 0.0
			_rev_curv = -signf(alpha) * 0.3
			return
	else:
		_stuck_t = 0.0
	if absf(_lat_left + _shift) < 0.8 and _head_err < 0.35:  # na torze (także przesuniętym przy omijaniu)
		state = DRIVE
		_state_t = 0.0
	elif _state_t > 20.0:
		_reroute()
		_state_t = 0.0


func _reroute() -> void:
	release_all()
	var m: Vector2i = manager.nearest_road(global_position)
	if not manager.has_road(m):
		return
	var f: Vector3 = forward()
	var best: int = 0
	var best_dot: float = -INF
	var mask: int = manager._mask[m]
	for d: int in WorldGenerator.DIRS:
		if mask & d and TrafficManager.dir3(d).dot(f) > best_dot:
			best_dot = TrafficManager.dir3(d).dot(f)
			best = d
	legs = [manager.make_leg(m, best, manager.pick_exit(m, best))]
	leg_s = 0.0
	_plan()


## Potrącenie pieszego (host): z prędkością > KNOCK_SPEED gracz się przewraca i odlatuje.
func _knock_pedestrians() -> void:
	var v: Vector3 = linear_velocity
	if v.length() < KNOCK_SPEED:
		return
	var inv: Transform3D = global_transform.affine_inverse()
	for pid: int in Net.players:
		var p := Net.players[pid] as Player
		if p == null or not is_instance_valid(p) or p.global_position.distance_squared_to(global_position) > 36.0:
			continue
		var local: Vector3 = inv * p.global_position
		if absf(local.x) < half_w + 0.35 and absf(local.z - _center_z) < half_l + 0.35 and local.y > -0.6 and local.y < 2.0:
			if not p._find_my_seat().is_empty():
				continue
			var away: Vector3 = p.global_position - global_position
			away.y = 0.0
			var push: Vector3 = v * 0.85 + away.normalized() * 1.5 + Vector3.UP * (2.0 + v.length() * 0.15)
			p.request_knockdown(push, 3.0)
			if state == DRIVE:
				_enter_shock(randf_range(2.0, 3.0))
				if _honk_cd <= 0.0:
					_honk_cd = 4.0
					manager.honk(self)


# --- Klient ------------------------------------------------------------------------------------

func push_state(t: float, p: Vector3, q: Quaternion, spd: float, st: float) -> void:
	if not _buf.is_empty() and t <= _buf[-1][0]:
		return
	_buf.append([t, p, q, spd, st])
	if _buf.size() > 6:
		_buf.pop_front()


func client_update(render_t: float, delta: float) -> void:
	if _buf.is_empty():
		return
	var a: Array = _buf[0]
	var b: Array = _buf[0]
	for i in _buf.size():
		if _buf[i][0] <= render_t:
			a = _buf[i]
			b = _buf[mini(i + 1, _buf.size() - 1)]
	var p: Vector3
	var q: Quaternion
	if b[0] > a[0]:
		var t: float = clampf((render_t - a[0]) / (b[0] - a[0]), 0.0, 1.0)
		p = (a[1] as Vector3).lerp(b[1], t)
		q = (a[2] as Quaternion).slerp(b[2], t)
		_net_speed = lerpf(a[3], b[3], t)
		steer = lerpf(a[4], b[4], t)
	else:
		# Brak nowszego stanu - krótko przewidujemy ruch do przodu.
		q = a[2]
		_net_speed = a[3]
		steer = a[4]
		var ahead: float = clampf(render_t - a[0], 0.0, 0.25)
		p = (a[1] as Vector3) + (Basis(q).z * Vector3(1, 0, 1)).normalized() * _net_speed * ahead
	global_transform = Transform3D(Basis(q), p)
	_update_wheels(delta, _net_speed)


# --- Wygląd i dźwięk -----------------------------------------------------------------------------

func _update_wheels(delta: float, spd: float) -> void:
	_spin = wrapf(_spin + spd / maxf(wheel_r, 0.1) * delta, -PI, PI)
	for w: Array in _wheels:
		(w[0] as Node3D).rotation = Vector3(_spin, steer if w[1] else 0.0, 0.0)
	if _engine != null:
		_engine.pitch_scale = 0.7 + clampf(absf(spd) / 13.0, 0.0, 1.0) * 0.6


func set_engine_audible(on: bool) -> void:
	if on and _engine == null and manager.engine_stream != null:
		_engine = AudioStreamPlayer3D.new()
		_engine.stream = manager.engine_stream
		_engine.volume_db = -15.0
		_engine.unit_size = 3.0
		_engine.max_distance = 36.0
		_engine.position = Vector3(0, 0.5, _center_z + half_l * 0.6)
		add_child(_engine)
		_engine.play(randf() * 2.0)
	elif not on and _engine != null:
		_engine.queue_free()
		_engine = null


func play_horn() -> void:
	if _horn != null and not _horn.playing:
		_horn.pitch_scale = 0.9 + (id % 5) * 0.05
		_horn.play()
