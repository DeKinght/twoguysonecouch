class_name TrafficCar
extends RigidBody3D
## Auto z ruchu ulicznego (model i lakier z NpcCars, skrętne koła).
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
## PRZESZKODY to prostokąty (auta, vany) i koła (piesi). Auto sprawdza, czy jego obrys
## przesuwany wzdłuż toru na coś trafi, a przy omijaniu - ile dokładnie trzeba zjechać w bok
## (przy vanie stojącym przy krawężniku często wystarczy kawałek, bez zajmowania lewego pasa).
##
## KOLEJKA: auto stojące za trwałą przeszkodą (zaparkowany van, gracz stojący na jezdni,
## rozbite auto) ma `stuck_flag`; auta za nim wiedzą, że to nie zwykła kolejka do
## skrzyżowania, i też mogą omijać. Van gracza, który dopiero stanął, to zwykłe auto w korku.
## Wyprzedza jedno auto naraz (narwani czasem jadą "na zderzaku" za wyprzedzającym).
##
## BEZPIECZEŃSTWO: w trakcie manewru auto pilnuje aut z naprzeciwka - jeśli jeszcze nie minęło
## przeszkody, wraca na swój pas. Auto, na które ktoś jedzie jego pasem, hamuje i zjeżdża do
## krawężnika. Pierwszeństwo ma auto na swoim pasie - to na cudzym cofa za przeszkodę.
##
## ZAKLESZCZENIA: po SQUEEZE_TIME stania przeciska się poboczem lub chodnikiem, po TURN_TIME
## zawraca, po VANISH_TIME znika (tylko gdy żaden gracz go nie widzi - TrafficManager).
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
const STOP_BEHIND_ITEM: float = 7.0   ## mebel stoi zwykle na środku pasa: trzeba zjechać dalej w bok niż przy vanie
const PASS_MARGIN: float = 0.45   ## odstęp w bok od mijanej przeszkody [m]
const MAX_RIGHT_NUDGE: float = 1.0  ## najwyżej tyle w prawo (w stronę krawężnika) przy omijaniu
const QUICK_NUDGE: float = 1.8    ## do tylu metrów w bok omija w biegu, bez zatrzymania
## Najdalej w lewo przy omijaniu (oś przeciwnego pasa to 2,9 m) - dalej już się nie zmieści.
const MAX_LEFT_SHIFT: float = TrafficManager.LANE * 2.0 + 0.9
## Ostateczność (zakleszczenie): tyle w prawo poboczem / chodnikiem i w lewo aż za przeciwny pas.
const SHOULDER_RIGHT: float = 1.9
const SHOULDER_LEFT: float = MAX_LEFT_SHIFT + 0.9
## Van stojący dłużej niż to [s] (średnio - zależy od cierpliwości) to zaparkowana przeszkoda.
const VAN_PARKED_TIME: float = 6.0
## Ile [s] auto czeka przed graczem stojącym na jezdni, zanim go objedzie (spokojny, narwany).
const PED_PATIENCE := Vector2(7.0, 2.5)
## Zakleszczenie: po tylu sekundach stania - przeciskanie, zawracanie, zniknięcie (poza wzrokiem).
const CLINCH_TIME: float = 3.0     ## tyle dwa auta czekają na siebie nawzajem, zanim jedno się cofnie
const SQUEEZE_TIME: float = 5.0
const TURN_TIME: float = 10.0
const VANISH_TIME: float = 15.0
const WHEEL_NAMES: Array[String] = ["wheel-front-left", "wheel-front-right", "wheel-back-left", "wheel-back-right"]

var id: int = 0
var manager: TrafficManager
var model_scene: PackedScene
var paint: int = 0                 ## lakier: indeks NpcCars.PALETTE (losuje host)
var half_w: float = 1.1
var half_l: float = 1.9
var wheelbase: float = 2.4
var wheel_r: float = 0.45
var steer: float = 0.0
var unseen: float = 0.0
## Ciężkie auto (ciężarówka, śmieciarka, dostawczak) - wolniejsze. Ustawia TrafficManager.
var heavy: bool = false
## Zaparkowane (TrafficManager): bez kierowcy - stoi na hamulcu, da się je przepchnąć,
## dla innych aut to trwała przeszkoda (omijają je). Numer miejsca parkingowego (-1 = brak).
var parked: bool = false
var parked_spot: int = -1
var occupied: bool = false         ## stoi, ale ktoś w nim siedzi (TrafficStop) - nie da się go ukraść
var _rest_t: float = 0.0
const SNAPS_ASLEEP: int = 3
var snap_left: int = SNAPS_ASLEEP   ## host: tyle razy wyślemy jeszcze klientom stan po zaśnięciu
var model_index: int = 0       ## numer modelu w TrafficManager (idzie do klientów)
## Nie znika samo i nie liczy się do limitu ruchu (bus konkurencji - pilnuje go RivalCrew).
var keep: bool = false
## Tyle metrów za zderzakiem też jest zajęte (rampa stojącego busa) - inne auta stają dalej.
var tail: float = 0.0
var _rude: bool = false        ## nie zważa na ludzi przed maską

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
var hunt: Callable                ## kto steruje zamiast zwykłej jazdy (auto, 0,1 s)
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
var _zebra_yield: Dictionary = {} ## moduły z pasami, przed którymi stajemy (ktoś czeka / idzie)
var _zebra_go: Dictionary = {}    ## ...i te, przez które jedziemy mimo to (za blisko, by spokojnie stanąć)
var _ped_alert_at: float = -1.0
var _ped_last: float = -10.0
var _honk_cd: float = 0.0
var _stuck_t: float = 0.0
var _blocked_t: float = 0.0
var _shift: float = 0.0           ## przesunięcie toru w bok (ujemne = lewy pas, omijanie)
var _shift_target: float = 0.0
var _shift_until: float = 0.0
var _backs: int = 0               ## ile razy cofał przy tym omijaniu
var _backoff_t: float = 0.0       ## cofa kawałek, żeby zrobić miejsce na wyjazd w bok
var _passing: TrafficCar = null   ## wyprzedzane jadące auto
var _follow_slow_t: float = 0.0   ## jak długo wlecze się za wolnym autem
var _commit_odo: float = 0.0      ## przebieg, od którego manewru nie przerywamy (jesteśmy obok przeszkody)
var _abort_cd: float = 0.0        ## po przerwanym manewrze chwilę nie próbujemy od nowa
var _squeezing: bool = false      ## jedzie poboczem / chodnikiem (powoli)
var _yielding: bool = false       ## zjechał do krawężnika, bo ktoś jedzie na nas naszym pasem
var _jam_t: float = 0.0           ## jak długo stoi w zakleszczeniu
var _jam_reason: bool = false
var _waits_for: TrafficCar = null  ## stojące auto, za którym my stoimy (do wykrycia, że czekają na siebie nawzajem)
var _junc_wait_t: float = 0.0      ## jak długo stoi przed skrzyżowaniem
var _squeeze_tried: bool = false
var _turned: bool = false
var _trk_dir: Vector3 = Vector3.FORWARD  ## kierunek toru w miejscu auta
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
var engine_type: String = "i4"    ## EngineSound.TYPES (ustawia TrafficManager)
var _engine: EngineSound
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
	LampGate.mark_car(self)
	var rng := RandomNumberGenerator.new()
	rng.seed = id * 7919 + 13
	aggr = clampf(rng.randfn(0.58, 0.25), 0.0, 1.0)  # gra jest chaotyczna - sporo narwanych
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
		collision_mask = 0  # auto tylko jedzie za hostem: zderzenia liczy on, a gracze i ragdolle same na nie wpadają (ich maska)


func _build_visual() -> void:
	var s: float = TrafficManager.SCALE
	var visual: Node3D = model_scene.instantiate()
	visual.name = "Model"
	visual.scale = Vector3.ONE * s
	add_child(visual)
	NpcCars.apply_paint(visual, paint, not parked)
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
	legs = [manager.make_leg(m, din, _next_exit(m, din))]
	_plan()
	_project()
	linear_velocity = forward() * cruise * 0.7
	_prev_vel = linear_velocity


## Stało zaparkowane (TrafficStop) i rusza z miejsca, na którym stoi.
func drive_away(m: Vector2i, din: int) -> void:
	start_engine()
	sleeping = false
	can_sleep = false
	state = DRIVE
	stuck_flag = false
	leg_s = 0.0
	legs = [manager.make_leg(m, din, _next_exit(m, din))]
	_plan()
	_project()
	_prev_vel = linear_velocity


func start_engine() -> void:
	parked = false
	occupied = false
	flash(true)


## Którędy z modułu `m`, do którego wjeżdża w kierunku `din` (zwykłe auto błądzi losowo).
func _next_exit(m: Vector2i, din: int) -> int:
	return manager.pick_exit(m, din)


func _plan() -> void:
	var ahead: float = -leg_s
	for leg: Dictionary in legs:
		ahead += leg["len"]
	while ahead < 60.0 and legs.size() < 12:
		var last: Dictionary = legs[-1]
		var nm: Vector2i = last["m"] + WorldGenerator.DIRS[last["dout"]]
		if not manager.has_road(nm):
			break
		var leg: Dictionary = manager.make_leg(nm, last["dout"], _next_exit(nm, last["dout"]))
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
	_trk_dir = best_t
	var f: Vector3 = forward()
	_head_err = absf(atan2(f.cross(best_t).y, f.dot(best_t)))
	_plan()


func _pop_leg() -> void:
	var leg: Dictionary = legs.pop_front()
	_zebra_yield.erase(leg["m"])
	_zebra_go.erase(leg["m"])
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
	if parked and _rest(delta):
		return  # śpi - silnik fizyki go nie liczy, obudzi go uderzenie albo pchnięcie
	_state_t += delta
	_age += delta
	if _age < 0.05 and not parked:
		linear_velocity = forward() * cruise * 0.7  # start w ruchu (ustawione przed 1. krokiem fizyki ginie)
	var v: Vector3 = linear_velocity
	if (v - _prev_vel).length() > 3.5 and state != SHOCK and _age > 0.3:
		_enter_shock(randf_range(1.2, 2.2))  # coś w nas uderzyło
	_prev_vel = v
	_odo += absf(speed()) * delta
	if parked:
		_speed_cmd = 0.0  # hamulec ręczny: opony trzymają, aż ktoś przepchnie mocniej
		_curv = 0.0
		stuck_flag = true
	else:
		_ai_timer -= delta
		if _ai_timer <= 0.0 and manager.may_think():
			_ai_timer = 0.1
			_ai(0.1)
	_drive(delta)
	_knock_pedestrians()
	_update_wheels(delta, speed())


## Zaparkowane auto, które stoi, zasypia (tak jak meble): 30 stojących aut liczonych co
## klatkę z hamulcem ręcznym zjadało kilka ms fizyki. Uderzenie vana czy pchnięcie gracza
## budzi je samo - wtedy znów trzyma hamulec ręczny (_drive), aż się zatrzyma.
func _rest(delta: float) -> bool:
	if sleeping:
		return true
	can_sleep = true
	if _age > 1.0 and _grounded() and linear_velocity.length_squared() < 0.0025 \
			and angular_velocity.length_squared() < 0.0025:
		_rest_t += delta
		if _rest_t > 0.5:
			linear_velocity = Vector3.ZERO
			angular_velocity = Vector3.ZERO
			sleeping = true
			_prev_vel = Vector3.ZERO
			return true
	else:
		_rest_t = 0.0
	return false


## Jazda na wskazany punkt z podaną prędkością (dla `hunt`).
func aim_at(target: Vector3, kmps: float) -> void:
	_steer_to(target)
	_speed_cmd = kmps


func _enter_shock(duration: float) -> void:
	if hunt.is_valid():   # konkurencja szybko się zbiera
		duration = 0.5
		get_tree().call_group("road_events", "on_car_hit", self)
	state = SHOCK
	_state_t = 0.0
	_shock_time = duration
	_shift_target = 0.0


func _grounded() -> bool:
	return global_basis.y.y > 0.75 and _above_ground() < 0.8


func _above_ground() -> float:
	return global_position.y - manager.gen.ground_y(global_position)


## Koła zablokowane hamulcem: opony trzymają pełną siłą także przy powolnym spychaniu.
func _locked_wheels() -> bool:
	return false


func _drive(delta: float) -> void:
	var target_steer: float = clampf(atan(wheelbase * _curv), -0.8, 0.8)  # ciasny skręt w prawo: R 3,2 m
	steer = move_toward(steer, target_steer, delta * 4.0)
	var v: Vector3 = linear_velocity
	if not _grounded():
		if _above_ground() < 1.6:  # leży na boku albo na dachu - szoruje o jezdnię
			var hv := Vector3(v.x, 0.0, v.z)
			apply_central_force(-hv.limit_length(1.0) * 6.0 * mass)
		return
	var f: Vector3 = forward()
	var lat: Vector3 = f.cross(Vector3.UP)
	var vf: float = v.dot(f)
	var vl: float = v.dot(lat)
	var grip: float = MU * G
	var a_long: float = (_speed_cmd - vf) * 2.5
	if _locked_wheels():
		a_long = clampf(-vf / delta * 0.9, -grip, grip)
	elif _speed_cmd < 0.0 and vf <= 0.5:
		a_long = clampf(a_long, -2.0, BRAKE_MAX)  # cofanie powoli
	else:
		a_long = clampf(a_long, -BRAKE_MAX, accel)
	var a_lat: float = clampf(-vl / delta * 0.5, -grip, grip)
	var acc := Vector2(a_long, a_lat)
	if acc.length() > grip:
		acc = acc.normalized() * grip  # koło tarcia: hamując mocno, słabiej trzymamy tor
	# Na podjeździe opony trzymają auto na zboczu (kolizja jest śliska - bez tego zjeżdżałoby bokiem i w tył).
	var hill: Vector2 = manager.gen.terrain.gradient(Vector2(global_position.x, global_position.z))
	apply_central_force((f * acc.x + lat * acc.y + Vector3(hill.x, 0.0, hill.y) * G / (1.0 + hill.length_squared())) * mass)
	# Obrót: w poślizgu (duża prędkość boczna) kierownica prawie nic nie daje.
	var control: float = clampf(1.0 - (absf(vl) - 1.5) / 4.0, 0.1, 1.0)
	var w_target: float = vf * tan(steer) / wheelbase
	var dw: float = w_target - angular_velocity.y
	apply_torque(Vector3.UP * clampf(dw * 10.0, -6.0, 6.0) * inertia.y * control)


func _ai(dt: float) -> void:
	_honk_cd -= dt
	_abort_cd -= dt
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
	if hunt.is_valid():   # pościg (RoadEvents): kieruje kto inny
		state = DRIVE
		hunt.call(self, dt)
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
		_update_jam(dt, absf(speed()))
		return
	var v: float = speed()
	if _backoff_t > 0.0:
		# Kawałek do tyłu, prosto: żeby zrobić miejsce na wyjazd w bok albo zjechać z cudzego pasa.
		_backoff_t -= dt
		_speed_cmd = -2.0
		_curv = 0.0
		if _shift_target != 0.0:
			# W trakcie omijania prostuje się przy cofaniu: po tej samej skośnej linii tam i z powrotem auto w kółko podjeżdżało
			# i cofało przed tym samym meblem.
			_curv = clampf(atan2(_trk_dir.cross(forward()).y, _trk_dir.dot(forward())) * 0.6, -0.3, 0.3)
		if not _free_behind(0.6):
			_backoff_t = 0.0
		return
	var ld: float = clampf(2.5 + absf(v) * 0.45, 3.0, 9.0)
	if _passing == null and absf(_lat_left + _shift) > 0.6:
		ld = 2.0  # wyjazd zza przeszkody: krótko patrzy przed siebie = ostry skręt
	_steer_to((_point_at(leg_s + ld)[0]) as Vector3)
	_speed_cmd = minf(minf(_target_speed(v), _obstacle_speed(v, dt)), _maneuver_speed(v))
	_update_jam(dt, absf(v))
	# Utknął (np. zaczepił o latarnię albo omijaną przeszkodę) - kawałek do tyłu.
	if _speed_cmd > 1.5 and absf(v) < 0.3:
		_stuck_t += dt
		if _stuck_t > 3.0:
			_stuck_t = 0.0
			if _shift_target != 0.0 and _free_behind(2.0):
				_backoff_t = 1.3
			else:
				state = REVERSE
				_state_t = 0.0
				_rev_curv = 0.25 if randf() < 0.5 else -0.25
	else:
		_stuck_t = 0.0
	# Przed skrzyżowaniem nie zaczynamy / kończymy omijanie, jeśli jeszcze nie minęliśmy przeszkody.
	if _shift_target < 0.0 and _odo < _commit_odo and _dist_to_junction() < half_l + 4.0:
		_end_pass()
	if _shift_target != 0.0 and not _yielding and _odo > _shift_until:
		if _shift_target < 0.0 and not _lane_clear_alongside():
			_shift_until = _odo + 2.0  # obok nas na naszym pasie jeszcze ktoś jest - jedziemy dalej
		else:
			_end_pass()


func _end_pass() -> void:
	_shift_target = 0.0
	_passing = null
	_squeezing = false
	_yielding = false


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
	if absf(v) > 1.0:
		_junc_wait_t = 0.0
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
					# Nie wjeżdżamy, jeśli za skrzyżowaniem nie ma gdzie stanąć (stoi tam kolejka) -
					# inaczej stalibyśmy w środku i blokowali wszystkich.
					if not _exit_blocked(leg) and manager.request_junction(self, leg):
						_reserved[leg["m"]] = true
					else:
						vt = minf(vt, _stop_speed(stop, brake_comfort * 1.3))
						if absf(v) < 0.5:
							_junc_wait_t += 0.1
				break
		dist += leg["len"]
		if dist > 60.0:
			break
	if manager.peds != null:
		vt = _zebra_speed(vt, v)
	return vt


## Pasy: ktoś czeka przy krawężniku albo idzie - stajemy przed zebrą, jeśli da się spokojnie
## wyhamować (inaczej przejeżdżamy, a pieszy poczeka na następne auto).
func _zebra_speed(vt: float, v: float) -> float:
	var dist: float = -leg_s
	for leg: Dictionary in legs:
		if dist > 60.0:
			break
		var m: Vector2i = leg["m"]
		if manager.peds.zebra_busy(m):
			var gap: float = dist + float(leg["len"]) * 0.5 - PedestrianManager.ZEBRA_HALF - (_center_z + half_l)
			if gap > -0.5 and not _zebra_go.has(m):
				var stop: float = gap - 1.2
				if _zebra_yield.has(m) or stop >= v * v / (2.0 * brake_comfort * 2.0):
					_zebra_yield[m] = true
					vt = minf(vt, _stop_speed(stop, brake_comfort * 2.0))
				else:
					_zebra_go[m] = true
		else:
			_zebra_yield.erase(m)
		dist += leg["len"]
	return vt


## Odległość przodu auta od pasów w module `m` po trasie [m]: 0 = auto stoi / jedzie po zebrze,
## INF = pasy nie po drodze albo już minięte.
func zebra_gap(m: Vector2i) -> float:
	var dist: float = -leg_s
	for leg: Dictionary in legs:
		if dist > 80.0:
			break
		if leg["m"] == m:
			var mid: float = dist + float(leg["len"]) * 0.5
			var front: float = _center_z + half_l
			var rear: float = _center_z - half_l
			if mid + PedestrianManager.ZEBRA_HALF < rear:
				return INF  # już za nami
			return maxf(mid - PedestrianManager.ZEBRA_HALF - front, 0.0)
		dist += leg["len"]
	return INF


## Czy stajemy przed pasami w module `m`.
func yields_zebra(m: Vector2i) -> bool:
	return _zebra_yield.has(m)


# --- Przeszkody: obrysy ------------------------------------------------------------------------

## Czy dwa prostokąty (środek, kierunek "przód", połówki: x w bok, y wzdłuż) nachodzą na siebie.
static func _obb_hit(c1: Vector3, d1: Vector3, e1: Vector2, c2: Vector3, d2: Vector3, e2: Vector2) -> bool:
	var t := Vector2(c2.x - c1.x, c2.z - c1.z)
	var f1 := Vector2(d1.x, d1.z).normalized()
	var r1 := Vector2(-f1.y, f1.x)
	var f2 := Vector2(d2.x, d2.z).normalized()
	var r2 := Vector2(-f2.y, f2.x)
	for ax: Vector2 in [r1, f1, r2, f2]:
		var p1: float = e1.x * absf(r1.dot(ax)) + e1.y * absf(f1.dot(ax))
		var p2: float = e2.x * absf(r2.dot(ax)) + e2.y * absf(f2.dot(ax))
		if absf(t.dot(ax)) > p1 + p2:
			return false
	return true


## Obrys przeszkody w układzie naszego pasa: [od, do] wzdłuż drogi (od środka auta) i [od, do]
## w bok od osi pasa (w lewo +).
func _box_of(o: Array) -> Array:
	var dir: Vector3 = _trk_dir
	var left: Vector3 = -dir.cross(Vector3.UP)
	var c: Vector3 = (o[0] as Vector3) - global_position
	var e: Vector2 = o[5]
	var d: Vector3 = o[6]
	var r: Vector3 = d.cross(Vector3.UP)
	var a0: float = INF
	var a1: float = -INF
	var l0: float = INF
	var l1: float = -INF
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var q: Vector3 = c + r * (e.x * sx) + d * (e.y * sz)
			var a: float = q.dot(dir)
			var l: float = q.dot(left) + _lat_left
			a0 = minf(a0, a)
			a1 = maxf(a1, a)
			l0 = minf(l0, l)
			l1 = maxf(l1, l)
	return [a0, a1, l0, l1]


## Pas ruchu o osi `lat_c` (w lewo +, względem osi naszego pasa) wolny między `a_from` a `a_to`.
func _corridor_free(lat_c: float, a_from: float, a_to: float, ignore: Node = null) -> bool:
	var lo: float = lat_c - half_w - 0.15
	var hi: float = lat_c + half_w + 0.15
	for o: Array in manager.obstacles:
		if o[4] == self or o[4] == ignore:
			continue
		var bx: Array = _box_of(o)
		if bx[3] < lo or bx[2] > hi or bx[1] < a_from or bx[0] > a_to:
			continue
		return false
	return true


## Czy miejsce tuż za wyjazdem ze skrzyżowania zajmuje stojące (albo prawie) auto lub van.
func _exit_blocked(leg: Dictionary) -> bool:
	var pts: PackedVector3Array = leg["pts"]
	var d: Vector3 = (pts[-1] - pts[-2]).normalized()
	var probe: Vector3 = pts[-1] + d * (half_l + 1.5)
	for o: Array in manager.obstacles:
		if o[4] == self or o[3] == TrafficManager.OBS_PED or (o[2] as Vector3).length() > 1.5:
			continue
		var c: Vector3 = o[0]
		if Vector2(c.x - probe.x, c.z - probe.z).length() < float(o[1]) * 0.8 + half_l * 0.6:
			return true
	return false


func _dist_to_junction() -> float:
	var dist: float = -leg_s
	for i in legs.size():
		if legs[i]["junction"]:
			return maxf(dist, 0.0) if i > 0 else 0.0
		dist += legs[i]["len"]
	return INF


## Karton albo krzesło: narwany kierowca nawet nie zwolni.
static func _is_trifle(o: Array) -> bool:
	return o[3] == TrafficManager.OBS_ITEM and o[4] is Grabbable and (o[4] as Grabbable).mass < 10.0


## Czy stojąca przeszkoda jest "trwała": zaparkowany van (stoi dłużej), gracz stojący na jezdni
## (po chwili), rozbite / zablokowane auto - albo auto, które samo stoi za taką przeszkodą.
## Zwykła kolejka do skrzyżowania i auto gracza czekające w korku nie są.
func _is_permanent(o: Array) -> bool:
	match o[3]:
		TrafficManager.OBS_VAN:
			return float(o[7]) > lerpf(VAN_PARKED_TIME * 1.4, VAN_PARKED_TIME * 0.6, aggr)
		TrafficManager.OBS_PED:
			return float(o[7]) > lerpf(PED_PATIENCE.x, PED_PATIENCE.y, aggr)
		TrafficManager.OBS_ITEM:
			return float(o[7]) > 0.6  # mebel sam nie odjedzie
	if not is_instance_valid(o[4]):
		return true
	var other: TrafficCar = o[4]
	return other.state != DRIVE or other.stuck_flag or other._jam_t > 2.0


# --- Przeszkody: decyzje ------------------------------------------------------------------------

## Prędkość z przeszkód na torze przed nami (auta, vany, piesi) - sprawdzamy, czy nasz obrys
## przesuwany wzdłuż toru na coś trafi. Tu też decyzje: omijanie, wyprzedzanie, ustępowanie.
## Pierwsza z przeszkód `near` na naszej trasie: [przeszkoda albo [], ile metrów przed nami]. Trasę sprawdzamy co metr, ale odcinki,
## na których od najbliższej przeszkody dzieli nas więcej niż ich długość, można przeskoczyć: wynik jest ten sam, a pracy kilka razy mniej.
func _first_hit(near: Array, sense: float) -> Array:
	if near.is_empty():
		return [[], 0.0]
	var my_e := Vector2(half_w + 0.12, half_l)
	var mine: float = my_e.length()
	var slack: float = mine + 2.0 * (absf(_offset()) + absf(_center_z))   # o tyle środek auta może się jeszcze przesunąć na zakręcie
	var s: float = 1.0
	while s <= sense:
		var pd: Array = _point_at(leg_s + s)
		var dir: Vector3 = pd[1]
		var c: Vector3 = (pd[0] as Vector3) + dir * _center_z
		var free: float = INF
		for o: Array in near:
			var at: Vector3 = o[0]
			var gap: float = Vector2(at.x - c.x, at.z - c.z).length() - (o[5] as Vector2).length()
			if gap < mine and _obb_hit(c, dir, my_e, at, o[6], o[5]):
				return [o, s]
			free = minf(free, gap)
		s += maxf(1.0, floorf(free - slack))
	return [[], 0.0]


func _obstacle_speed(v: float, dt: float) -> float:
	var sense: float = clampf(v * v / (2.0 * brake_comfort) + 12.0, 14.0, 42.0)
	var me: Vector3 = global_position
	var f: Vector3 = forward()
	var near: Array = []
	for o: Array in manager.obstacles:
		if o[4] == self or (_rude and (o[3] == TrafficManager.OBS_PED or _is_trifle(o))):
			continue
		var rel: Vector3 = (o[0] as Vector3) - me
		if rel.length_squared() > (sense + 8.0) * (sense + 8.0) or rel.dot(f) < -half_l - float(o[1]):
			continue
		near.append(o)
	var first: Array = _first_hit(near, sense)
	var hit: Array = first[0]
	var hit_s: float = first[1]
	_jam_reason = false
	_waits_for = null
	var vt: float = _merge_courtesy(INF)
	var now: float = manager.time
	if hit.is_empty():
		_blocked_t = 0.0
		_follow_slow_t = 0.0
		stuck_flag = false
		if _yielding:
			_end_pass()
		if now - _ped_last > 1.0:
			_ped_alert_at = -1.0
		return vt
	var gap: float = maxf(hit_s - 0.5, 0.0)  # tyle możemy jeszcze przejechać do styku
	var hv: Vector3 = hit[2]
	var lead: float = maxf(hv.dot(f), 0.0)
	var stationary: bool = hv.length() < 0.5
	var other: TrafficCar = hit[4] as TrafficCar if hit[3] == TrafficManager.OBS_CAR and is_instance_valid(hit[4]) else null
	var head_on: bool = other != null and other.forward().dot(f) < -0.5
	var perm: bool = stationary and _is_permanent(hit)
	if hit[3] == TrafficManager.OBS_PED:
		_ped_last = now
		if _ped_alert_at < 0.0:
			_ped_alert_at = now + reaction  # kierowca jeszcze nie zauważył
		if now >= _ped_alert_at:
			vt = minf(vt, _stop_speed(gap - 3.0, BRAKE_PED))  # staje ~3 m przed człowiekiem
			if absf(v) < 0.5 and _honk_cd <= 0.0 and now - _ped_alert_at > lerpf(2.5, 0.8, aggr):
				_honk_cd = randf_range(3.0, 6.0) * lerpf(1.3, 0.6, aggr)
				manager.honk(self)
		else:
			vt = minf(vt, absf(v) + 0.5)  # jeszcze jedzie jak jechał
	else:
		var keep: float = follow_gap
		# Za stojącym vanem / rozbitym autem staje dalej od razu (zanim uzna je za zaparkowane) -
		# zostaje miejsce na wyjazd w bok.
		if perm or (stationary and (hit[3] == TrafficManager.OBS_VAN or hit[3] == TrafficManager.OBS_ITEM or (other != null and other.state != DRIVE))):
			keep = maxf(follow_gap, (STOP_BEHIND_ITEM if hit[3] == TrafficManager.OBS_ITEM else STOP_BEHIND_OBSTACLE) * lerpf(1.0, 0.75, aggr))
		if head_on:
			keep = maxf(keep, 3.0)
		vt = minf(vt, sqrt(lead * lead + 2.0 * brake_comfort * maxf(gap - keep, 0.0)) if gap > keep else lead * 0.5)
	# Auto przed nami cofa (robi sobie miejsce na wyjazd zza przeszkody) - też cofamy kawałek.
	if other != null and not head_on and other.speed() < -0.3 and gap < 2.5 and _free_behind(1.0):
		return -1.6
	# Ktoś jedzie na nas naszym pasem (wyprzedza z naprzeciwka): hamujemy i zjeżdżamy do krawężnika.
	if head_on and other._lat_left > 1.0 and _lat_left < 1.0:
		vt = minf(vt, _stop_speed(gap - 2.5, BRAKE_MAX * 0.7))
		if not _yielding and _shift_target == 0.0 and gap < 30.0:
			_make_room_right(MAX_RIGHT_NUDGE + 0.4, other)
	elif _yielding and not head_on:
		_end_pass()
	# Przeszkoda tylko trochę wystaje na pas (np. van przy krawężniku) - odbija w bok w biegu.
	if perm and _shift_target == 0.0 and gap < 30.0 and _abort_cd <= 0.0:
		var quick: Array = _blocked_span(false)
		if quick[2] <= QUICK_NUDGE * 0.6 and _corridor_free(-quick[2], 0.0, quick[0] + half_l + 2.0):
			_start_shift(quick[2], quick)
		elif quick[1] <= QUICK_NUDGE and _can_overtake(quick[0], quick[1]):
			_start_shift(-quick[1], quick)
	# Wolne auto przed nami (śmieciarka, spokojny kierowca) - narwany je wyprzedza.
	if not stationary and other != null and not head_on and _shift_target == 0.0 and gap < 20.0 and lead > 1.0 \
			and other.cruise < _cruise_now() - lerpf(3.0, 1.5, aggr) and lead > other.cruise * 0.7:
		_follow_slow_t += dt
		if _follow_slow_t > overtake_wait + 1.5 and aggr > 0.35 and _abort_cd <= 0.0:
			_follow_slow_t = 0.0
			_try_pass_moving(other, gap, lead)
		elif _follow_slow_t > 5.0 and aggr > 0.65 and _honk_cd <= 0.0:
			_honk_cd = randf_range(5.0, 10.0)
			manager.honk(self)
	else:
		_follow_slow_t = 0.0
	if absf(v) < 0.5 and stationary:
		_blocked_t += dt
		_waits_for = other
		var clinch: bool = not perm and not head_on and _in_clinch()
		stuck_flag = perm or head_on
		_jam_reason = perm or head_on or clinch or (other != null and other._jam_t > 1.0)
		if clinch and _blocked_t > CLINCH_TIME and _backoff_t <= 0.0 and _free_behind(1.0):
			_blocked_t = 0.0
			_backoff_t = 1.5
		if (perm or head_on) and _honk_cd <= 0.0 and _blocked_t > lerpf(4.0, 1.0, aggr) \
				and (hit[3] != TrafficManager.OBS_CAR or aggr > 0.5):
			_honk_cd = randf_range(3.0, 7.0) * lerpf(1.4, 0.5, aggr)
			manager.honk(self)
		if head_on and _lat_left > 1.0:
			# Stoimy na cudzym pasie naprzeciw auta, które jest u siebie - to my ustępujemy:
			# rezygnujemy z omijania i cofamy, żeby wrócić za przeszkodę.
			_end_pass()
			_abort_cd = 3.0
			if _backoff_t <= 0.0 and _free_behind(2.0):
				_backoff_t = 1.5
		elif perm and _blocked_t > overtake_wait and _shift_target == 0.0 and _abort_cd <= 0.0:
			if not _plan_avoid(false):
				_blocked_t = overtake_wait * 0.6  # nie da się teraz - spróbuje znowu za chwilę
		elif _blocked_t > overtake_wait + 5.0 and _shift_target != 0.0 and not _yielding:
			_end_pass()  # odbicie w bok nie wystarczyło - ocena od nowa
			_blocked_t = overtake_wait * 0.5
	else:
		_blocked_t = 0.0
		if absf(v) > 1.0:
			stuck_flag = false
	return vt


## Auta zjechały się pod kątem i każde czeka na drugie (też w kółku kilku aut): cofa to z najniższym numerem, a gdy ma
## kogoś za sobą - następne. Bez tego stały tak do końca, bo żadne nie jest dla drugiego trwałą przeszkodą.
func _in_clinch() -> bool:
	var ring: Array[TrafficCar] = [self]
	var c: TrafficCar = _waits_for
	while c != null and is_instance_valid(c) and not c in ring and ring.size() < 8:
		ring.append(c)
		c = c._waits_for
	if c != self:
		return false
	for o: TrafficCar in ring:
		if o.id < id and o._free_behind(1.0):
			return false
	return true


## Ktoś obok (z naszego kierunku, na lewym pasie) chce wrócić przed nas - spokojny kierowca
## lekko zwalnia i go wpuszcza (narwany nie).
func _merge_courtesy(vt: float) -> float:
	if aggr > 0.8:
		return vt
	var f: Vector3 = forward()
	for car: TrafficCar in manager.cars.values():
		if car == self or car.forward().dot(f) < 0.7 or car._lat_left < 1.2:
			continue
		if car._shift_target < -0.1 and car._odo < car._shift_until:
			continue  # jeszcze nie wraca
		var rel: Vector3 = car.global_position - global_position
		var a: float = rel.dot(f)
		var side: float = rel.dot(-f.cross(Vector3.UP))
		if a > -1.0 and a < half_l * 2.0 + 5.0 and side > 1.2 and side < 4.5:
			vt = minf(vt, maxf(car.speed() - 1.5, 0.0))
	return vt


## Ciąg stojących przeszkód na naszym pasie (między którymi jest < 8 m przerwy):
## [gdzie się kończy, o ile zjechać w lewo, o ile w prawo, gdzie się zaczyna] - od środka auta,
## w bok względem osi pasa. squeeze: ostateczność - mniejszy zapas po bokach.
func _blocked_span(squeeze: bool) -> Array:
	var spans: Array = []
	for o: Array in manager.obstacles:
		if o[4] == self or (o[2] as Vector3).length() > 0.5:
			continue
		var bx: Array = _box_of(o)
		if bx[1] < 0.0 or bx[0] > 60.0 or bx[3] < -half_w - 0.4 or bx[2] > half_w + 0.4:
			continue
		var margin: float = PASS_MARGIN + (0.5 if o[3] == TrafficManager.OBS_PED else 0.0) - (0.2 if squeeze else 0.0)
		spans.append([bx[0], bx[1], bx[2], bx[3], margin])
	spans.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var end: float = half_l + 2.0
	var start: float = INF
	var need_left: float = 0.4
	var need_right: float = 0.0
	for sp: Array in spans:
		if sp[0] > end + 8.0:
			break
		start = minf(start, sp[0])
		end = maxf(end, sp[1])
		need_left = maxf(need_left, sp[3] + half_w + sp[4])
		need_right = maxf(need_right, half_w + sp[4] - sp[2])
	return [end, need_left, need_right, start if start < INF else end]


## Omijanie stojących przeszkód: w prawo (na swoim pasie / poboczem), a jak się nie da - lewym
## pasem. squeeze = ostateczność: wolno poboczem lub chodnikiem, bez kolejki do wyprzedzania.
func _plan_avoid(squeeze: bool) -> bool:
	var info: Array = _blocked_span(squeeze)
	var r_lim: float = SHOULDER_RIGHT if squeeze else MAX_RIGHT_NUDGE
	var l_lim: float = SHOULDER_LEFT if squeeze else MAX_LEFT_SHIFT
	if info[2] <= r_lim and _corridor_free(-info[2], 0.0, info[0] + half_l + 2.0):
		_start_shift(info[2], info)
		_squeezing = info[2] > MAX_RIGHT_NUDGE
		return true
	if info[1] <= l_lim and _can_overtake(info[0], info[1], 0.0, squeeze):
		_start_shift(-info[1], info)
		_squeezing = info[1] > MAX_LEFT_SHIFT
		# Za blisko, żeby wyjechać zza przeszkody jednym łukiem - najpierw kawałek do tyłu
		# (tym dalej, im bardziej trzeba zjechać w bok).
		var gap: float = info[3] - half_l
		var need_gap: float = 2.6 + sqrt(maxf(info[1] * (7.0 - info[1]), 0.0))
		if gap < need_gap - 0.4 and absf(speed()) < 1.0 and _free_behind(1.0):
			_backoff_t = clampf((need_gap - gap) / 2.0, 0.4, 2.0)  # (auta za nami cofną razem z nami)
		return true
	return false


func _start_shift(target: float, info: Array) -> void:
	_shift_target = target
	_backs = 0
	_shift_until = _odo + float(info[0]) + half_l + 4.0
	_commit_odo = _odo + maxf(float(info[3]) - half_l, 0.0)


## Robimy miejsce autu jadącemu na nas naszym pasem: do krawężnika (albo na pobocze).
func _make_room_right(max_amt: float, other: Node) -> void:
	for amt: float in [max_amt, max_amt * 0.6, 0.5]:
		if _corridor_free(-amt, -half_l, half_l + 6.0, other):
			_shift_target = amt
			_shift_until = _odo + 40.0
			_yielding = true
			_squeezing = amt > MAX_RIGHT_NUDGE
			return


## Wyprzedzanie jadącego auta: cały lewy pas, szybciej niż ono, z naprzeciwka pusto na całą
## długość manewru (plus to, co w tym czasie przejedzie auto z naprzeciwka). Nie przed
## skrzyżowaniem - tam się zwalnia.
func _try_pass_moving(lead_car: TrafficCar, gap: float, lead: float) -> void:
	if _dist_to_junction() < 35.0 or lead_car._dist_to_junction() < 30.0:
		return
	var v_pass: float = maxf(_cruise_now() * lerpf(1.1, 1.3, aggr), lead + 3.0)
	var v_avg: float = (absf(speed()) + v_pass) * 0.5  # trzeba się jeszcze rozpędzić
	var rel: float = gap + lead_car.half_l * 2.0 + half_l + lerpf(8.0, 4.0, aggr)
	var t: float = rel / maxf(v_avg - lead, 1.0)
	var travel: float = v_avg * t
	if travel > lerpf(55.0, 85.0, aggr):
		return
	_passing = lead_car  # (wyprzedzanego nie liczymy jako przeszkody na lewym pasie)
	if not _can_overtake(travel - half_l, TrafficManager.LANE * 2.0, 12.0 * t):
		_passing = null
		return
	_shift_target = -TrafficManager.LANE * 2.0
	_shift_until = _odo + travel
	_commit_odo = _odo + gap + lead_car.half_l


## Ograniczenia w trakcie manewru: powolny wyjazd zza przeszkody (ostry skręt), wolno po poboczu,
## nie wjeżdżamy nadwoziem w to, co omijamy, i pilnujemy aut z naprzeciwka - jeśli coś jedzie,
## a jeszcze nie minęliśmy przeszkody, wracamy na swój pas.
func _maneuver_speed(v: float) -> float:
	if _shift_target == 0.0 and absf(_shift) < 0.3:
		return INF
	var vt: float = INF
	if _passing == null and absf(_lat_left + _shift) > 0.6:
		vt = lerpf(2.2, 3.4, aggr)
	if _squeezing:
		vt = minf(vt, lerpf(2.0, 3.5, aggr))
	if _passing == null:
		var lo: float = _lat_left - half_w
		var hi: float = _lat_left + half_w
		for o: Array in manager.obstacles:
			if o[4] == self or o[3] == TrafficManager.OBS_PED or (o[2] as Vector3).length() > 0.5:
				continue
			var bx: Array = _box_of(o)
			if bx[0] < 0.0 or bx[0] > half_l + 2.5 or bx[3] < lo or bx[2] > hi:
				continue
			var room: float = bx[0] - half_l
			if room < 0.9 and absf(v) < 0.4:
				_jam_reason = true  # maska przy rogu przeszkody - jeśli nie da się cofnąć, to zakleszczenie
				if _backoff_t <= 0.0 and _free_behind(2.0):
					_backoff_t = minf(1.2 + 0.8 * _backs, 4.0)  # za każdym razem kawałek dalej
					_backs += 1
			vt = minf(vt, _stop_speed(room - 0.4, brake_comfort))
	# Auta z naprzeciwka w naszym korytarzu (gdy jesteśmy na lewym pasie).
	var left_amt: float = maxf(-_shift, -_shift_target)
	if left_amt > 0.6:
		var committed: bool = _odo > _commit_odo
		if _passing != null and is_instance_valid(_passing):
			committed = (_passing.global_position - global_position).dot(forward()) < 0.0
		var lo2: float = left_amt - half_w - 0.05
		var hi2: float = left_amt + half_w + 0.05
		for car: TrafficCar in manager.cars.values():
			if car == self or car.forward().dot(_trk_dir) > -0.5:
				continue
			var bx2: Array = _box_of(manager.obstacle_of(car))
			var closing: float = absf(v) + maxf(car.speed(), 0.0)
			if bx2[0] < 0.0 or bx2[0] > closing * 2.5 + 10.0 or bx2[3] < lo2 or bx2[2] > hi2:
				continue
			if not committed and _abort_cd <= 0.0:
				_end_pass()  # nie zdążymy - wracamy na swój pas
				_abort_cd = 2.5
				break
	return vt


## Czy na naszym pasie (obok nas, gdy jedziemy lewym) jest pusto - można wrócić.
func _lane_clear_alongside() -> bool:
	return _corridor_free(0.0, -(half_l + 1.5), half_l + 3.0)


func _free_behind(dist: float) -> bool:
	return _corridor_free(_lat_left, -(half_l + dist), -half_l * 0.5)


## Lewy pas wolny na długości manewru (`clear_at` - do końca przeszkód, od środka auta)
## i żaden zakręt ani skrzyżowanie, zanim wrócimy na pas. Sprawdzamy tylko korytarz, który
## faktycznie zajmiemy (`shift_left` w lewo od osi pasa) - jak trzeba zjechać tylko trochę,
## auta z naprzeciwka nie przeszkadzają. Spokojny kierowca bierze duży zapas na auta
## z naprzeciwka, narwany - "na styk". Kto inny już wyprzedza przed nami - czekamy
## (narwani czasem jadą za nim "na zderzaku").
## extra_oncoming: zapas na to, co auto z naprzeciwka przejedzie w czasie manewru.
## squeeze: ostateczność - bez kolejki do wyprzedzania, wolno, przez skrzyżowanie na wprost też.
func _can_overtake(clear_at: float, shift_left: float, extra_oncoming: float = 0.0, squeeze: bool = false) -> bool:
	var need: float = clear_at + half_l + lerpf(8.0, 3.0, aggr)
	var dist: float = -leg_s
	for leg: Dictionary in legs:
		if dist > need:
			break
		if leg["din"] != leg["dout"]:
			return false  # zakręt
		if leg["junction"] and not squeeze:
			return false
		dist += leg["len"]
	var lo: float = shift_left - half_w - 0.1
	var hi: float = shift_left + half_w + 0.1
	var reach: float = need + lerpf(45.0, 16.0, aggr) + extra_oncoming
	if squeeze:
		reach = need + 12.0
	for o: Array in manager.obstacles:
		if o[4] == self or o[4] == _passing:
			continue
		var bx: Array = _box_of(o)
		if bx[3] < lo or bx[2] > hi or bx[1] < -(half_l + 3.0):
			continue
		var ov: Vector3 = o[2]
		if ov.length() < 0.5 and bx[0] <= clear_at + 0.5 and bx[2] < half_w + 0.4:
			continue  # to właśnie omijamy (ile w bok - patrz _blocked_span)
		var oncoming: bool = ov.dot(_trk_dir) < -1.0
		if bx[0] < (reach if oncoming else need + 3.0):
			return false
	if not squeeze:
		for car: TrafficCar in manager.cars.values():
			if car == self or car == _passing or car.forward().dot(_trk_dir) < 0.5:
				continue
			var a: float = (car.global_position - global_position).dot(_trk_dir)
			if a > -10.0 and a < need + 10.0 and (car._shift_target < -0.5 or car._lat_left > 1.2):
				if not (aggr > 0.75 and a > 0.0 and car.speed() > 3.0):
					return false
	return true


# --- Zakleszczenia --------------------------------------------------------------------------------

## Stoi za długo (trwała przeszkoda, ktoś na wprost na naszym pasie, korek za takim autem):
## po SQUEEZE_TIME przeciska się poboczem / chodnikiem, po TURN_TIME zawraca, a po VANISH_TIME
## znika - o ile żaden gracz go nie widzi (to robi TrafficManager).
func _update_jam(dt: float, sp: float) -> void:
	if sp < 0.5 and (_jam_reason or _junc_wait_t > 6.0 or (state == RECOVER and _state_t > 3.0)):
		_jam_t += dt
	elif sp > 1.5:
		_jam_t = maxf(0.0, _jam_t - dt * 2.0)
		if _jam_t == 0.0:
			_squeeze_tried = false
			_turned = false
	if state == RECOVER and _jam_t > TURN_TIME + 6.0:
		# Utknął w trakcie zawracania / powrotu na tor - jednak jedzie dalej w swoją stronę.
		_reroute()
		_jam_t = SQUEEZE_TIME - 1.0
		_squeeze_tried = false
		_turned = false
		return
	if state != DRIVE:
		return
	if _jam_t > SQUEEZE_TIME and not _squeeze_tried:
		_squeeze_tried = true
		if _lat_left > 1.0 and _shift_target < 0.0 and _corridor_free(_lat_left + 0.8, 0.0, half_l + 6.0):
			_shift_target -= 0.8  # utknął maską przy rogu przeszkody - jeszcze bardziej w lewo
			_squeezing = true
		elif _lat_left > 1.0:
			_end_pass()
			if _free_behind(2.0):
				_backoff_t = 1.5
		else:
			_end_pass()
			if not _plan_avoid(true):
				_make_room_right(SHOULDER_RIGHT, null)
	elif _jam_t > TURN_TIME and not _turned:
		_turned = true
		_turn_around()
	elif _jam_t > TURN_TIME + 8.0:
		_jam_t = SQUEEZE_TIME - 1.0  # nadal stoi (ktoś patrzy, więc nie znika) - próbuje od nowa
		_squeeze_tried = false
		_turned = false


## Zawracanie: nowa trasa w przeciwną stronę, obrót robi tryb powrotu na tor (z cofaniem).
func _turn_around() -> void:
	var m: Vector2i = manager.nearest_road(global_position)
	if not manager.has_road(m):
		return
	release_all()
	_end_pass()
	var f: Vector3 = forward()
	var best: int = 0
	var best_dot: float = INF
	var mask: int = manager._mask[m]
	for d: int in WorldGenerator.DIRS:
		if mask & d and TrafficManager.dir3(d).dot(f) < best_dot:
			best_dot = TrafficManager.dir3(d).dot(f)
			best = d
	legs = [manager.make_leg(m, best, _next_exit(m, best))]
	leg_s = 0.0
	_plan()
	state = RECOVER
	_state_t = 0.0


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
	legs = [manager.make_leg(m, best, _next_exit(m, best))]
	leg_s = 0.0
	_plan()


## Potrącenie pieszego (host): z prędkością > KNOCK_SPEED człowiek się przewraca (podcięty maską,
## szybciej - leci, patrz PedestrianManager.vehicle_impulse).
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
			var push: Vector3 = PedestrianManager.vehicle_impulse(v, away, v.length())
			if p.request_knockdown(push, 3.0, 0.6):  # maska auta - podcięte nogi
				AwardTracker.server_add(pid, "run_over")
			_after_hit()
	if manager.peds == null:
		return
	for ped: Pedestrian in manager.peds.peds.values():
		if not ped.is_standing() or ped.global_position.distance_squared_to(global_position) > 36.0:
			continue
		var local: Vector3 = inv * ped.global_position
		if absf(local.x) < half_w + 0.3 and absf(local.z - _center_z) < half_l + 0.3 and local.y > -0.6 and local.y < 2.0:
			var away: Vector3 = ped.global_position - global_position
			away.y = 0.0
			manager.peds.knock(ped, PedestrianManager.vehicle_impulse(v, away, v.length()), 0.6, true, "auto")
			_after_hit()


## Potrącił kogoś: szok kierowcy i klakson.
func _after_hit() -> void:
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
		_engine.tick(delta, spd)


func set_engine_audible(on: bool) -> void:
	if on and _engine == null and not parked:  # zaparkowane mają zgaszony silnik
		_engine = EngineSound.new()
		_engine.position = Vector3(0, 0.5, _center_z + half_l * 0.6)
		add_child(_engine)
		_engine.setup(engine_type, aggr, id)
	elif not on and _engine != null:
		_engine.queue_free()
		_engine = null


## Światła zaparkowanego auta (alarm).
func flash(on: bool) -> void:
	NpcCars.apply_paint(get_node("Model"), paint, on)


func play_horn() -> void:
	if _horn != null and not _horn.playing:
		_horn.pitch_scale = 0.9 + (id % 5) * 0.05
		_horn.play()
