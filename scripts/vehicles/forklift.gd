class_name Forklift
extends Van
## Wózek widłowy przed Siedzibą (model nowe_assety/forklift_yellow.glb).
##
## Dziedziczy po Vanie całą obsługę pojazdu: wsiadanie (E), jazdę liczoną na hoście, wejście
## kierowcy przez RPC, stawianie na koła (B), potrącanie, synchronizację i dźwięk silnika.
## Różnice:
##  - jedno miejsce (kierowca), bez paki, klapy, półki i warsztatu,
##  - skrętne obie osie: tylna skręca przeciwnie do przedniej (bardzo ciasne zawracanie),
##    napęd na przednią oś (przy widłach),
##  - widły jeżdżą góra-dół (strzałki ↑/↓). Mają własną kolizję (ciało kinematyczne), więc
##    podnoszą przedmioty, a końcówki wideł są ścięte jak klin - wsuwają się pod rzecz stojącą
##    na ziemi, gdy widły są opuszczone do samego dołu,
##  - na widły da się też nabrać leżącego (ragdoll gracza albo pieszego): leżący na podniesionych
##    widłach nie wstaje sam (gracz zeskakuje skokiem), a stojący na nich jedzie razem z wózkiem.
##
## Model to jedna bryła - koła (spójne kawałki siatki przy osiach) i karetkę z widłami (trójkąty
## przed masztem) wycinamy z siatki w kodzie. Wymiary niżej są w metrach dla skali 2,9 (tak stoi w Siedzibie); przy innej
## skali (model_scale) przeliczają się proporcjonalnie.

const FORK_MODEL: PackedScene = preload("res://nowe_assety/forklift_yellow.glb")
const BASE_SCALE: float = 2.9

## Skala modelu (ustawia Siedziba z makiety w scenie Layout, zanim wózek trafi do drzewa).
var model_scale: float = BASE_SCALE

# --- Wymiary (m przy skali 2,9). Oś +Z = przód wózka (widły), +Y = góra, 0 = ziemia. ---
## Koła: przybliżone środki (x przód / tył, wysokość, z osi) i promień opony. Dokładne środki
## i promienie bierzemy z samych opon w siatce (_build_model) - te tylko wskazują, gdzie szukać.
const WHEEL_FRONT_X: float = 0.49
const WHEEL_REAR_X: float = 0.535
const WHEEL_FRONT_Z: float = 0.235
const WHEEL_REAR_Z: float = -0.975
const WHEEL_Y: float = 0.325
const WHEEL_R: float = 0.325
## Kawałek siatki należy do koła (opona z felgą albo nakrętka), gdy jego środek jest tak blisko
## środka koła [m: x, y, z] i nie jest większy niż opona.
const WHEEL_PICK: Vector3 = Vector3(0.2, 0.15, 0.2)
const WHEEL_PICK_MAX: float = 0.75
## Zawieszenie: wózek go prawie nie ma - sztywne i mocno tłumione, żeby nie bujał się na
## nierównościach (tłumienie na kg, krytyczne to ok. pierwiastek ze sztywności).
const SUSP_K: float = 140.0
const SUSP_DAMP_COMP: float = 4.5
const SUSP_DAMP_RELAX: float = 5.5
## Karetka z widłami: wszystko przed masztem (z > tego) i poniżej góry oparcia.
const CARRIAGE_Z: float = 0.585
const CARRIAGE_TOP: float = 1.03
## Widły: środki ostrzy (x), połowa szerokości ostrza, spód i wierzch, od-do (z).
const BLADE_X: float = 0.216
const BLADE_HALF_W: float = 0.068
const BLADE_BOTTOM: float = 0.05
const BLADE_TOP: float = 0.10
const BLADE_BACK_Z: float = 0.70
const BLADE_TIP_Z: float = 1.45
## Od tego miejsca ostrze ścina się do czubka (klin pod przedmiot). Sam czubek kolizji sięga
## trochę niżej niż spód ostrza w modelu - przy widłach na ziemi wchodzi pod rzecz, zamiast ją pchać.
const BLADE_WEDGE_Z: float = 1.12
const BLADE_TIP_DROP: float = 0.04
## Zakres podnoszenia wideł [m względem pozycji z modelu]: na dole ostrza leżą na ziemi (czubek
## kolizji jest pod nią - kinematyczne widły przez nią przechodzą, a klin wjeżdża pod rzecz),
## na górze tyle, ile pozwala maszt.
const FORK_MIN: float = -0.05
const FORK_MAX: float = 0.85
const FORK_SPEED: float = 0.32  ## m/s
## Tarcie wideł: zwykle i przy widłach opuszczonych do końca (niżej niż FORK_SLIPPERY nad dołem).
const FORK_GRIP: float = 1.0
const FORK_GRIP_DOWN: float = 0.0
const FORK_SLIPPERY: float = 0.03
## Odchylenie podniesionych wideł do tyłu [rad].
const FORK_TILT: float = 0.07  # ~4°
## Jak mocno widły trzymają leżący ładunek [m/s²] (~0,7 g - jak tarcie).
const LOAD_GRIP_ACC: float = 7.0
## Ragdoll (leżący gracz / pieszy) na widłach: jak mocno ostrza trzymają kawałki ciała [m/s²].
const RAGDOLL_GRIP_ACC: float = 12.0
## Sprężyna trzymająca biodra leżącego na podniesionych widłach, na kg całego ciała (piesi są
## ciężsi od graczy): sztywność [N/m], tłumienie [N·s/m], najwyżej taka siła [N]. Odjechały dalej
## niż RAGDOLL_ANCHOR_BREAK [m] - puszcza.
const RAGDOLL_ANCHOR_K: float = 80.0
const RAGDOLL_ANCHOR_C: float = 4.0
const RAGDOLL_ANCHOR_MAX: float = 20.0
const RAGDOLL_ANCHOR_BREAK: float = 0.45
## Od tej wysokości nad dołem [m] widły uznajemy za podniesione: leżący na nich nie wstaje,
## a stojący na nich jedzie z wózkiem (nie jest potrącany).
const LIFTED_FROM: float = 0.08
## Od tej wysokości wideł nad dołem [m] ich kopia w wózku zderza się ze światem (niżej
## widły szorują po ziemi, więc tylko przez nią przechodzą).
const PROXY_FROM: float = 0.08
## Siedzisko: wierzch i środek (z).
const SEAT_TOP: float = 0.82
const SEAT_Z: float = -0.42
## Tylna oś skręca o tyle (względem przedniej), w przeciwną stronę: w miejscu tyle samo
## (bardzo ciasno), przy pełnej prędkości już tylko trochę - inaczej wózek kładzie się w zakręcie.
const REAR_STEER: float = 1.0
const REAR_STEER_FAST: float = 0.3
## Stabilizator: moment prostujący przechył na boki [na kg masy: N·m/rad, N·m·s/rad], tylko gdy
## koła stoją na ziemi i przechył jest mniejszy niż ANTI_ROLL_UNTIL [rad] (przewrócony zostaje).
const ANTI_ROLL_K: float = 14.0
const ANTI_ROLL_C: float = 3.0
const ANTI_ROLL_UNTIL: float = 0.7
## Odległość, od której klient nie interpoluje, tylko przeskakuje (teleport na parking).
const SNAP_DIST: float = 15.0
## Masa [kg] - jak zwykłe auto z ruchu (ok. 1150 kg), żeby zderzenia z nimi wypadały po równo.
const MASS: float = 1300.0

## Replikowane z hosta: wysokość wideł [m, przy skali 2,9].
var net_fork: float = 0.0

var _k: float = 1.0  ## model_scale / BASE_SCALE
var _mesh_xf: Transform3D  ## siatka modelu -> układ wózka
var _forks: AnimatableBody3D
var _fork_vis: float = 0.0  ## u klienta: wygładzona wysokość wideł
var _in_fork: float = 0.0
var _in_fork_stamp: float = -100.0
var _snd_hydraulic: AudioStreamPlayer3D
# Dźwięk (u każdego gracza, liczony z replikowanego stanu).
var _snd_idle: AudioStreamPlayer3D
var _snd_drive: AudioStreamPlayer3D
var _snd_start: AudioStreamPlayer3D
var _snd_gear: AudioStreamPlayer3D
var _snd_brake: AudioStreamPlayer3D
var _snd_door: Array[AudioStreamPlayer3D] = []  ## [lewe, prawe, tył]
var _engine_on: bool = false
var _engine_level: float = 0.0  ## 0..1, płynne wyciszanie po zgaszeniu
var _start_timer: float = 0.0
var _rpm: float = 0.0
var _gear: int = 0  ## -1 wsteczny, 0.. biegi do przodu
var _peak_speed: float = 0.0
var _prev_seats: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _prev_door_open: bool = false
var _fork_moving: float = 0.0
var _load_area: Area3D  ## tuż nad ostrzami - co na nich leży
var _forks_prev_xf: Transform3D  ## poza wideł w poprzedniej klatce fizyki (prędkość dla ragdolli)
var _forks_prev_ok: bool = false
## Leżący na podniesionych widłach: Ragdoll -> {"mass": masa ciała, "points": {część: punkt
## w układzie wideł}} (trzymane biodra / tułów).
var _rag_anchor: Dictionary = {}
## Kopia wideł w samym wózku (nieco mniejsza): kinematyczne widły nie zderzają się ze światem,
## więc podniesione wchodziłyby w ściany - ta kopia zatrzymuje na nich wózek. [kształt, poza w widłach]
var _fork_proxy: Array = []
var _wheel_radius: Array[float] = []  ## promień każdego koła (z siatki, w m przy skali 2,9)


func _ready() -> void:
	add_to_group("vehicles")
	process_physics_priority = -1
	_k = model_scale / BASE_SCALE
	obstacle_half = Vector2(0.75, 1.5) * _k
	# Masa jak zwykłego auta: prawdziwy wózek waży 3-4 t, ale wtedy auta odbijały się od niego jak
	# od ciężarówki. Silnik i hamulce w proporcji do masy (przyspiesza i hamuje tak samo).
	vehicle_mass = MASS
	mass = vehicle_mass
	var per_kg: float = vehicle_mass / 2600.0
	engine_force_max = 2600.0 * per_kg
	max_speed_kmh = 16.0
	reverse_speed_kmh = 14.0
	brake_strength = 35.0 * per_kg
	handbrake_strength = 90.0 * per_kg
	engine_braking = 7.0 * per_kg
	drag_coefficient = 1.0
	rolling_resistance = 0.02
	max_steer = 0.55
	high_speed_steer = 0.2
	steer_rate = 1.8
	steer_return_rate = 2.6
	knock_speed = 2.5
	ped_knock_speed = 1.0  # taranuje pieszych już od ~3,5 km/h (wolniej - odpycha)
	engine_volume_db = -8.0
	gear_top_speeds = PackedFloat32Array([8.0, 17.0])
	collision_layer = 1
	collision_mask = 1 | 4
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.22, -0.3) * _k  # nisko i z tyłu (ciężka przeciwwaga przy ziemi)
	can_sleep = false

	_build_model()
	_build_frame_collision()
	_build_fork_collision()
	_build_bump_area()
	_build_audio()
	for p: AudioStreamPlayer3D in [_snd_idle, _snd_drive, _snd_start]:
		p.position = Vector3(0, 0.8, -0.9) * _k
	_snd_gear.position = Vector3(0, 0.5, -0.3) * _k
	_snd_brake.position = Vector3(0, 0.3, 0.0) * _k
	for p: AudioStreamPlayer3D in _snd_door:
		p.position = Vector3(0, 1.0, -0.4) * _k
	_snd_hydraulic = _make_player("engine_idle", Vector3(0, 0.6, 0.5) * _k, true, 6.0)
	_snd_hydraulic.volume_db = -80.0

	net_position = global_position
	net_rotation = global_basis.get_rotation_quaternion()
	_start_transform = global_transform
	_setup_sync()
	_place_forks(0.0)
	LampGate.mark_car.call_deferred(self)

	if multiplayer.is_server():
		Net.peer_left.connect(_server_free_seats_of)
		_set_brakes(engine_braking * 4.0, engine_braking * 4.0)
	else:
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		if global_position.y < FALL_Y:
			_server_reset_position()
		if _parked(delta):
			return
		if _flip_t >= 0.0:
			_server_flip_step(delta)
		else:
			_server_drive(delta)
			_server_rear_steer()
		_server_forks(delta)
		_server_hold_load(delta)
		_server_knock_players(delta)
		if AwardTracker.active:
			_server_track_awards(delta)
		net_position = global_position
		net_rotation = global_basis.get_rotation_quaternion()
		net_speed = linear_velocity.dot(global_basis.z)
		net_steer = steering
		net_throttle = _in_throttle
	else:
		if global_position.distance_to(net_position) > SNAP_DIST:
			global_transform = Transform3D(Basis(net_rotation), net_position)
		else:
			var t: float = 1.0 - exp(-18.0 * delta)
			var turn: Quaternion = global_basis.get_rotation_quaternion()
			if global_position.distance_squared_to(net_position) > 0.000001 or turn.angle_to(net_rotation) > 0.0005:
				global_position = global_position.lerp(net_position, t)
				global_basis = Basis(turn.slerp(net_rotation, t))
		_client_wheel_visuals(delta)
	_place_forks(delta)
	_hold_ragdolls(delta)


func _process(delta: float) -> void:
	_update_audio(delta)
	# Pompa hydrauliki: brzęczy, gdy widły jadą.
	_fork_moving = move_toward(_fork_moving, 0.0, delta * 3.0)
	var on: bool = _fork_moving > 0.01 and _engine_on
	if on and not _snd_hydraulic.playing:
		_snd_hydraulic.play()
	elif not on and _snd_hydraulic.playing:
		_snd_hydraulic.stop()
	if on:
		_snd_hydraulic.pitch_scale = 1.9
		_snd_hydraulic.volume_db = -14.0 + linear_to_db(maxf(0.01, _fork_moving))


# --- API dla graczy ---------------------------------------------------------------

func hides_occupants() -> bool:
	return false


func is_company_van() -> bool:
	return false


func _corner_steer(_speed: float) -> float:
	return PI


func _stabilize() -> void:
	pass


## Ręczny w wózku tylko hamuje - bez jazdy bokiem.
func _drift(_delta: float, _speed: float) -> void:
	pass


## Wózek zostaje przy swojej łagodnej krzywej mocy (jeździ powoli po magazynie).
func _pull(speed: float, max_speed: float, engine: float) -> float:
	return engine * _torque_curve(speed / max_speed)


func seat_transform(_seat: int) -> Transform3D:
	var feet_y: float = SEAT_TOP * _k + 0.65 - 0.9
	return global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, feet_y, SEAT_Z * _k))


func exit_points(_seat: int) -> Array[Vector3]:
	var pts: Array[Vector3] = [
		Vector3(1.25, 0.1, SEAT_Z) * _k, Vector3(-1.25, 0.1, SEAT_Z) * _k,
		Vector3(0, 0.1, -2.1) * _k, Vector3(1.25, 0.1, -1.3) * _k, Vector3(-1.25, 0.1, -1.3) * _k,
		Vector3(0, 0.1, 2.3) * _k,
	]
	var out: Array[Vector3] = []
	for p in pts:
		out.append(global_transform * p)
	return out


## Wózek nie ma paki.
func is_in_cargo(_world_point: Vector3) -> bool:
	return false


## Rzecz na widłach (nikt jej nie trzyma) psuje się na konto kierowcy.
func blame_for_item(item: Node3D) -> int:
	if driver_id() == 0 or _forks == null:
		return 0
	var l: Vector3 = _forks.global_transform.affine_inverse() * item.global_position
	if absf(l.x) < 0.7 * _k and l.z > CARRIAGE_Z * _k and l.z < (BLADE_TIP_Z + 0.5) * _k \
			and l.y > -0.2 and l.y < 1.6 * _k:
		return driver_id()
	return 0


## Czy punkt świata leży / stoi na podniesionych widłach (nad ostrzami, między oparciem a czubkami).
func lifts(world_point: Vector3) -> bool:
	if _fork_vis < FORK_MIN + LIFTED_FROM:
		return false
	return over_blades(world_point)


## Punkt leży na widłach (na dowolnej ich wysokości). `tight` - tylko nad samymi ostrzami
## (nie obok ani przed nimi).
func over_blades(world_point: Vector3, tight: bool = false) -> bool:
	if _forks == null:
		return false
	var l: Vector3 = _forks.global_transform.affine_inverse() * world_point
	var half_w: float = BLADE_X + BLADE_HALF_W + 0.12 if tight else 0.9
	var tip: float = BLADE_TIP_Z + (0.05 if tight else 0.35)
	return absf(l.x) < half_w * _k and l.z > (CARRIAGE_Z - 0.05) * _k and l.z < tip * _k \
			and l.y > (BLADE_TOP - 0.06) * _k and l.y < (BLADE_TOP + 0.6) * _k


## Czy któryś wózek widłowy ma ten punkt na podniesionych widłach (leżący nie wstaje sam).
static func lifting(tree: SceneTree, world_point: Vector3) -> bool:
	for node: Node in tree.get_nodes_in_group("vehicles"):
		var fk := node as Forklift
		if fk != null and fk.lifts(world_point):
			return true
	return false


## Pieszy leżący na widłach (podniesionych, albo opuszczonych, gdy ktoś prowadzi wózek - właśnie
## go nabiera) nie wstaje sam. Wstanie, gdy wózek z niego wyjedzie.
static func scooping(tree: SceneTree, world_point: Vector3) -> bool:
	for node: Node in tree.get_nodes_in_group("vehicles"):
		var fk := node as Forklift
		if fk != null and (fk.lifts(world_point) or (fk.driver_id() != 0 and fk.over_blades(world_point, true))):
			return true
	return false


## Stojący na podniesionych widłach jedzie z wózkiem - nie przewracamy go jak przechodnia.
func carries(world_point: Vector3) -> bool:
	return lifts(world_point)


## Wysokość wideł nad ziemią [m] (do podpowiedzi).
func fork_height() -> float:
	return (net_fork - FORK_MIN) * _k


## Kierowca woła co klatkę fizyki (oprócz send_drive_input): -1 w dół, 0 stop, 1 w górę.
func send_fork_input(dir: float) -> void:
	if multiplayer.is_server():
		_server_set_fork(multiplayer.get_unique_id(), dir)
	else:
		rpc_fork_input.rpc_id(1, dir)


## Dopisek do podpowiedzi kierowcy.
func driver_hint() -> String:
	return "%s/%s forks (%d cm)" % [Settings.event_text("fork_up"), Settings.event_text("fork_down"),
			roundi(fork_height() * 100.0)]


@rpc("any_peer", "call_remote", "unreliable")
func rpc_fork_input(dir: float) -> void:
	if multiplayer.is_server():
		_server_set_fork(multiplayer.get_remote_sender_id(), dir)


func _server_set_fork(peer_id: int, dir: float) -> void:
	if peer_id != driver_id():
		return
	_in_fork = clampf(dir, -1.0, 1.0)
	_in_fork_stamp = Time.get_ticks_msec() / 1000.0


## Postawienie na parkingu (koniec zlecenia): widły na dół do pozycji z modelu.
func server_park(xf: Transform3D) -> void:
	super(xf)
	net_fork = 0.0


func _server_interact(peer_id: int, action: String) -> void:
	if action == "exit" or action == "seat%d" % SEAT_DRIVER:
		super(peer_id, action)


# --- Jazda i widły (host) ------------------------------------------------------------

## Tylna oś skręca przeciwnie do przedniej (przednią ustawia VehicleBody3D.steering).
func _server_rear_steer() -> void:
	var rear: float = _rear_steer_factor(linear_velocity.dot(global_basis.z))
	for i in _wheels.size():
		if not _wheel_front[i]:
			_wheels[i].steering = -steering * rear
	_server_anti_roll()


## Ile skręca tylna oś względem przedniej przy danej prędkości [m/s].
func _rear_steer_factor(speed: float) -> float:
	var ratio: float = clampf(absf(speed) / maxf(max_speed_kmh / 3.6, 0.1), 0.0, 1.0)
	return lerpf(REAR_STEER, REAR_STEER_FAST, ratio)


## Stabilizator: prostuje przechył na boki, dopóki koła są na ziemi (wysoki, wąski wózek bez tego
## kładzie się w ostrzejszym zakręcie albo po stuknięciu w auto). Przewróconego nie podnosi.
func _server_anti_roll() -> void:
	var grounded: int = 0
	for wheel: VehicleWheel3D in _wheels:
		if wheel.is_in_contact():
			grounded += 1
	if grounded < 2:
		return
	var fwd: Vector3 = global_basis.z
	# Przechył (dodatni = obrót wokół osi jazdy): o ile "góra" wózka odchyla się w bok.
	var side: Vector3 = fwd.cross(Vector3.UP)
	if side.length() < 0.3:
		return  # stoi na nosie albo na tyle
	var roll: float = asin(clampf(global_basis.y.dot(side.normalized()), -1.0, 1.0))
	if absf(roll) > ANTI_ROLL_UNTIL:
		return
	var roll_rate: float = angular_velocity.dot(fwd)
	var torque: float = -(roll * ANTI_ROLL_K + roll_rate * ANTI_ROLL_C) * mass
	apply_torque(fwd * torque)


## Człowiek przed masztem dostaje widłami: na ich wysokości (nisko - podcięte nogi, leci na widły).
func _hit_height(feet: Vector3) -> float:
	var local: Vector3 = global_transform.affine_inverse() * feet
	if local.z < (CARRIAGE_Z - 0.1) * _k:
		return super(feet)
	var top: float = (_fork_vis + BLADE_TOP) * _k + global_position.y - feet.y
	return clampf(top, 0.3, 1.4)


func _server_forks(delta: float) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if driver_id() == 0 or now - _in_fork_stamp > input_timeout:
		_in_fork = 0.0
	var before: float = net_fork
	net_fork = clampf(net_fork + _in_fork * FORK_SPEED * delta, FORK_MIN, FORK_MAX)
	if net_fork != before:
		_fork_moving = 1.0


## Widły na wysokość z net_fork (u klienta płynnie). Ciało kinematyczne - przesunięte
## podnosi to, co na nim leży.
func _hold_still(on: bool) -> void:
	_held = on
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = on


## Bus jedzie prosto na zaparkowany wózek: ma się dać go przesunąć.
func _bumper_near() -> bool:
	for node: Node in get_tree().get_nodes_in_group("vehicles"):
		var other := node as Van
		if other != self and other != null and other.linear_velocity.length() > 0.5 and other.global_position.distance_to(global_position) < 9.0:
			return true
	return false


func _place_forks(delta: float) -> void:
	if _forks == null:
		return
	if multiplayer.is_server():
		_fork_vis = net_fork
	else:
		if absf(net_fork - _fork_vis) > 0.002:
			_fork_moving = 1.0
		_fork_vis = net_fork if delta <= 0.0 else lerpf(_fork_vis, net_fork, 1.0 - exp(-15.0 * delta))
	# Podniesione odchylają się lekko do tyłu (jak maszt w prawdziwym wózku) - ładunek nie zsuwa
	# się przy hamowaniu. Obrót wokół dołu karetki.
	var tilt: float = FORK_TILT * clampf((_fork_vis - FORK_MIN - FORK_SLIPPERY) / 0.12, 0.0, 1.0)
	var pivot := Vector3(0.0, BLADE_BOTTOM, CARRIAGE_Z) * _k
	var rot := Basis(Vector3.RIGHT, -tilt)
	var pose := Transform3D(rot, pivot - rot * pivot + Vector3(0.0, _fork_vis * _k, 0.0))
	if delta > 0.0 and pose.is_equal_approx(_forks.transform):
		return   # przesuwanie kształtów w miejscu i tak budzi wózek (Van._parked)
	_forks.transform = pose
	var proxy_on: bool = _fork_vis > FORK_MIN + PROXY_FROM
	for entry: Array in _fork_proxy:
		var cs := entry[0] as CollisionShape3D
		cs.transform = _forks.transform * (entry[1] as Transform3D)
		if cs.disabled == proxy_on:
			cs.disabled = not proxy_on
	# Opuszczone do końca są śliskie: rzecz wjeżdża po klinie na ostrza i dalej pod oparcie,
	# zamiast jechać przed widłami. Podniesione trzymają ładunek tarciem (nie zsuwa się w jeździe).
	var grip := _forks.physics_material_override
	var want: float = FORK_GRIP_DOWN if _fork_vis < FORK_MIN + FORK_SLIPPERY else FORK_GRIP
	if grip != null and grip.friction != want:
		grip.friction = want


func _client_wheel_visuals(delta: float) -> void:
	_wheel_spin += net_speed / (WHEEL_R * _k) * delta
	var rear: float = _rear_steer_factor(net_speed)
	for i in _wheel_meshes.size():
		var steer: float = net_steer if _wheel_front[i] else -net_steer * rear
		var spin: float = _wheel_spin * WHEEL_R / _wheel_radius[i] if i < _wheel_radius.size() else _wheel_spin
		_wheel_meshes[i].rotation = Vector3(spin, steer, 0.0)


# --- Budowa ---------------------------------------------------------------------------

func _interaction_points(peer_id: int, _inside: bool = false) -> Array[Dictionary]:
	var pts: Array[Dictionary] = []
	if seat_of(peer_id) >= 0:
		return pts
	for side: float in [1.0, -1.0]:
		pts.append({"id": "seat%d" % SEAT_DRIVER, "pos": Vector3(0.7 * side, 1.05, SEAT_Z) * _k,
				"radius": 1.0, "text": _seat_text(SEAT_DRIVER)})
	return pts


func _seat_text(seat: int) -> String:
	if net_seats[seat] != 0:
		return "Taken (%s)" % Net.get_player_name(net_seats[seat])
	return "Get on the forklift"


## Dzieli siatkę modelu na: nadwozie, karetkę z widłami i 4 koła. Koło to całe spójne kawałki
## siatki (opona z felgą i nakrętki) - trójkąty nadwozia leżące tuż przy oponie zostają na nadwoziu.
func _build_model() -> void:
	var inst: Node3D = FORK_MODEL.instantiate()
	var mi: MeshInstance3D = null
	for node: Node in inst.find_children("*", "MeshInstance3D", true, false):
		mi = node as MeshInstance3D
		break
	if mi == null or not (mi.mesh is ArrayMesh):
		inst.free()
		push_warning("Forklift: brak siatki w modelu")
		return
	var to_root := Transform3D.IDENTITY
	var n: Node = mi
	while n != inst:
		to_root = (n as Node3D).transform * to_root
		n = n.get_parent()
	# Model: widły w stronę -X -> obrót o 90° wokół Y (widły w +Z), spód na ziemi.
	var turn := Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * model_scale), Vector3.ZERO) * to_root
	var box: AABB = turn * mi.mesh.get_aabb()
	_mesh_xf = Transform3D(Basis.IDENTITY, Vector3(0, -box.position.y, 0)) * turn
	var src := mi.mesh as ArrayMesh
	var material: Material = mi.get_active_material(0)
	if material == null:
		material = src.surface_get_material(0)
	inst.free()

	var arrays: Array = src.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var inv_k: float = 1.0 / _k
	# Grupy: 0 nadwozie, 1 karetka, 2..5 koła (lewe/prawe przednie, lewe/prawe tylne).
	var wheel_centers: Array[Vector3] = [
		Vector3(WHEEL_FRONT_X, WHEEL_Y, WHEEL_FRONT_Z), Vector3(-WHEEL_FRONT_X, WHEEL_Y, WHEEL_FRONT_Z),
		Vector3(WHEEL_REAR_X, WHEEL_Y, WHEEL_REAR_Z), Vector3(-WHEEL_REAR_X, WHEEL_Y, WHEEL_REAR_Z),
	]
	var guesses: Array[Vector3] = wheel_centers.duplicate()
	_wheel_radius.clear()
	for w in 4:
		_wheel_radius.append(WHEEL_R)
	# Wyspy siatki i ich obrysy (w układzie wózka, m przy skali 2,9).
	var tri_island: PackedInt32Array = _triangle_islands(verts, idx)
	var island_box: Array[AABB] = []
	for t in range(0, idx.size(), 3):
		var i: int = tri_island[t / 3]
		for k in 3:
			var p: Vector3 = _mesh_xf * verts[idx[t + k]] * inv_k
			if i >= island_box.size():
				island_box.resize(i + 1)
				island_box[i] = AABB(p, Vector3.ZERO)
			else:
				island_box[i] = island_box[i].expand(p)
	var island_group := PackedInt32Array()
	island_group.resize(island_box.size())
	island_group.fill(-1)
	var tire_size: Array[float] = [0.0, 0.0, 0.0, 0.0]
	for i in island_box.size():
		var b: AABB = island_box[i]
		if b.size.y > WHEEL_PICK_MAX or b.size.z > WHEEL_PICK_MAX:
			continue
		var c: Vector3 = b.get_center()
		for w in 4:
			var d: Vector3 = (c - guesses[w]).abs()
			if d.x < WHEEL_PICK.x and d.y < WHEEL_PICK.y and d.z < WHEEL_PICK.z:
				island_group[i] = 2 + w
				# Największy kawałek koła to opona: jej środek to oś obrotu, połowa wysokości - promień.
				if b.size.y > tire_size[w]:
					tire_size[w] = b.size.y
					wheel_centers[w] = c
					_wheel_radius[w] = b.size.y * 0.5
				break
	var groups: Array[PackedInt32Array] = []
	for g in 6:
		groups.append(PackedInt32Array())
	for t in range(0, idx.size(), 3):
		var group: int = island_group[tri_island[t / 3]]
		if group < 0:
			var c: Vector3 = _mesh_xf * ((verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0) * inv_k
			group = 1 if c.z > CARRIAGE_Z and c.y < CARRIAGE_TOP else 0
		for k in 3:
			groups[group].append(idx[t + k])

	var body := MeshInstance3D.new()
	body.name = "Model"
	body.mesh = _mesh_part(arrays, groups[0], material)
	body.transform = _mesh_xf
	add_child(body)

	_forks = AnimatableBody3D.new()
	_forks.name = "Forks"
	_forks.collision_layer = 1  # jak świat: przedmioty i gracze na nim stoją
	_forks.collision_mask = 0
	_forks.sync_to_physics = false  # jedzie z wózkiem (jak klapa vana)
	var grip := PhysicsMaterial.new()
	grip.friction = FORK_GRIP
	_forks.physics_material_override = grip
	add_child(_forks)
	add_collision_exception_with(_forks)
	var fork_mesh := MeshInstance3D.new()
	fork_mesh.name = "Carriage"
	fork_mesh.mesh = _mesh_part(arrays, groups[1], material)
	fork_mesh.transform = _mesh_xf
	_forks.add_child(fork_mesh)

	_build_wheels_fk(arrays, groups, material, wheel_centers)


func _mesh_part(arrays: Array, indices: PackedInt32Array, material: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if indices.is_empty():
		return mesh
	var part: Array = arrays.duplicate()
	part[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part)
	mesh.surface_set_material(0, material)
	return mesh


## Dla każdego trójkąta numer spójnego kawałka siatki (wyspy). Wierzchołki zgrzewamy po
## położeniu - szwy UV dzielą je w siatce, choć kawałek jest jeden.
static func _triangle_islands(verts: PackedVector3Array, idx: PackedInt32Array) -> PackedInt32Array:
	var key_of: Dictionary = {}
	var weld := PackedInt32Array()
	weld.resize(verts.size())
	for i in verts.size():
		var key := Vector3i((verts[i] * 10000.0).round())
		var id: int = key_of.get(key, -1)
		if id < 0:
			id = key_of.size()
			key_of[key] = id
		weld[i] = id
	var parent := PackedInt32Array()
	parent.resize(key_of.size())
	for i in parent.size():
		parent[i] = i
	var roots := PackedInt32Array([0, 0, 0])
	for t in range(0, idx.size(), 3):
		for k in 3:
			var v: int = weld[idx[t + k]]
			var r: int = v
			while parent[r] != r:
				r = parent[r]
			parent[v] = r
			roots[k] = r
		for k in [1, 2]:
			var a: int = roots[0]
			while parent[a] != a:
				a = parent[a]
			if roots[k] != a:
				parent[roots[k]] = a
	var number: Dictionary = {}
	var out := PackedInt32Array()
	out.resize(idx.size() / 3)
	for t in range(0, idx.size(), 3):
		var r: int = weld[idx[t]]
		while parent[r] != r:
			r = parent[r]
		var id: int = number.get(r, -1)
		if id < 0:
			id = number.size()
			number[r] = id
		out[t / 3] = id
	return out


## Koła: u hosta fizyczne (VehicleWheel3D z siatką w środku), u klientów same siatki obracane
## ręcznie (jak w Vanie - zamrożony VehicleBody3D liczyłby koła z NaN).
func _build_wheels_fk(arrays: Array, groups: Array[PackedInt32Array], material: Material,
		centers: Array[Vector3]) -> void:
	var rest: float = 0.12
	# Ile osi przypada z ciężaru (środek masy bliżej przedniej osi - ona dźwiga więcej).
	var base: float = centers[0].z - centers[2].z
	var front_share: float = clampf((center_of_mass.z / _k - centers[2].z) / base, 0.2, 0.8) \
			if base > 0.1 else 0.5
	var names: Array[String] = ["WheelFL", "WheelFR", "WheelBL", "WheelBR"]
	for w in 4:
		var center: Vector3 = centers[w] * _k
		var front: bool = w < 2
		_wheel_front.append(front)
		var holder := Node3D.new()
		holder.name = "Visual" + names[w]
		var mesh := MeshInstance3D.new()
		mesh.mesh = _mesh_part(arrays, groups[2 + w], material)
		mesh.transform = Transform3D(Basis.IDENTITY, -center) * _mesh_xf
		holder.add_child(mesh)
		_wheel_meshes.append(holder)
		if not multiplayer.is_server():
			holder.position = center
			add_child(holder)
			continue
		var wheel := VehicleWheel3D.new()
		wheel.name = names[w]
		wheel.use_as_steering = front    # tylną oś skręcamy ręcznie (przeciwnie)
		wheel.use_as_traction = front    # napęd na oś przy widłach
		wheel.wheel_radius = _wheel_radius[w] * _k
		wheel.wheel_rest_length = rest
		wheel.suspension_travel = 0.06
		wheel.suspension_stiffness = SUSP_K
		wheel.suspension_max_force = vehicle_mass * 9.8 * 3.0
		wheel.damping_compression = SUSP_DAMP_COMP
		wheel.damping_relaxation = SUSP_DAMP_RELAX
		wheel.wheel_friction_slip = 2.0
		wheel.wheel_roll_influence = 0.02
		# Ośka wyżej o tyle, ile koło się ugnie pod ciężarem (siła sprężyny liczona na kg masy,
		# oś dźwiga swoją część, po połowie na koło) - wtedy wózek stoi jak w modelu.
		var share: float = front_share if front else 1.0 - front_share
		var sag: float = share * 9.8 / (2.0 * SUSP_K)
		wheel.position = center + Vector3.UP * (rest - sag)
		add_child(wheel)
		_wheels.append(wheel)
		_wheel_rest_y.append(center.y + rest)
		wheel.add_child(holder)


func _build_frame_collision() -> void:
	var boxes: Array = [
		[Vector3(-0.60, 0.20, -1.42), Vector3(0.60, 0.95, 0.56)],    # podwozie z przeciwwagą
		[Vector3(-0.36, 0.15, 0.40), Vector3(0.36, 1.71, 0.60)],     # maszt
		[Vector3(-0.48, 1.62, -0.85), Vector3(0.48, 1.80, 0.59)],    # dach ochronny
		[Vector3(0.40, 0.95, -0.85), Vector3(0.48, 1.62, -0.75)],    # słupki dachu
		[Vector3(-0.48, 0.95, -0.85), Vector3(-0.40, 1.62, -0.75)],
		[Vector3(0.40, 0.95, 0.10), Vector3(0.48, 1.62, 0.25)],
		[Vector3(-0.48, 0.95, 0.10), Vector3(-0.40, 1.62, 0.25)],
	]
	for b: Array in boxes:
		_add_box(b[0] * _k, b[1] * _k)


## Kolizja wideł (w ciele kinematycznym): dwa ostrza z klinem na końcu i oparcie karetki.
func _build_fork_collision() -> void:
	for side: float in [1.0, -1.0]:
		var shape := CollisionShape3D.new()
		shape.name = "Blade%s" % ("L" if side > 0.0 else "R")
		shape.shape = _blade_shape(side * BLADE_X - BLADE_HALF_W, side * BLADE_X + BLADE_HALF_W)
		_forks.add_child(shape)
	# Kopia ostrzy i oparcia w samym wózku - o 2 cm mniejsza, żeby ładunek leżał tylko na
	# kinematycznych widłach, a kopia dotykała jedynie ścian, krawężników i aut.
	var inset: float = 0.02
	for part: Array in [
			[Vector3(BLADE_X - BLADE_HALF_W, BLADE_BOTTOM, BLADE_BACK_Z), Vector3(BLADE_X + BLADE_HALF_W, BLADE_TOP, BLADE_TIP_Z)],
			[Vector3(-BLADE_X - BLADE_HALF_W, BLADE_BOTTOM, BLADE_BACK_Z), Vector3(-BLADE_X + BLADE_HALF_W, BLADE_TOP, BLADE_TIP_Z)],
			[Vector3(-0.48, BLADE_BOTTOM, 0.60), Vector3(0.48, 1.0, 0.71)]]:
		var pmn: Vector3 = (part[0] as Vector3) * _k + Vector3.ONE * inset
		var pmx: Vector3 = (part[1] as Vector3) * _k - Vector3.ONE * inset
		var pbox := BoxShape3D.new()
		pbox.size = (pmx - pmn).max(Vector3.ONE * 0.01)
		var pcs := CollisionShape3D.new()
		pcs.name = "ForkProxy%d" % _fork_proxy.size()
		pcs.shape = pbox
		pcs.disabled = true
		add_child(pcs)
		_fork_proxy.append([pcs, Transform3D(Basis.IDENTITY, (pmn + pmx) * 0.5)])
	# Strefa "co leży na widłach": przedmioty (host) i kawałki ragdolli (każdy u siebie -
	# ragdoll jest liczony u każdego gracza osobno).
	_load_area = Area3D.new()
	_load_area.name = "Load"
	_load_area.collision_layer = 0
	_load_area.collision_mask = 4 | Ragdoll.RAGDOLL_LAYER  # przedmioty, kawałki ciała
	_load_area.monitorable = false
	var area_shape := CollisionShape3D.new()
	var ab := BoxShape3D.new()
	var amn := Vector3(-0.55, BLADE_TOP - 0.03, 0.70) * _k
	var amx := Vector3(0.55, BLADE_TOP + 0.08, BLADE_TIP_Z) * _k
	ab.size = amx - amn
	area_shape.shape = ab
	area_shape.position = (amn + amx) * 0.5
	_load_area.add_child(area_shape)
	_forks.add_child(_load_area)
	var back := CollisionShape3D.new()
	back.name = "Backrest"
	var bb := BoxShape3D.new()
	var mn := Vector3(-0.48, BLADE_BOTTOM, 0.60) * _k
	var mx := Vector3(0.48, 1.0, 0.71) * _k
	bb.size = mx - mn
	back.shape = bb
	back.position = (mn + mx) * 0.5
	_forks.add_child(back)


## Tarcie na ruchomym ciele kinematycznym słabo trzyma ładunek (zsuwa się przy hamowaniu),
## więc rzeczom leżącym na podniesionych widłach dopasowujemy prędkość poziomą (i obrót wokół
## pionu) do wideł - z ograniczeniem jak przy tarciu: mocne szarpnięcie dalej zrzuca ładunek.
func _server_hold_load(delta: float) -> void:
	if _load_area == null or net_fork < FORK_MIN + FORK_SLIPPERY:
		return
	var rid: RID = _forks.get_rid()
	var fv: Vector3 = PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
	var fw: Vector3 = PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY)
	var max_dv: float = LOAD_GRIP_ACC * delta
	for body: Node3D in _load_area.get_overlapping_bodies():
		var item := body as Grabbable
		if item == null or item.freeze or item.holder_count > 0 or item.carrier != null:
			continue
		var want: Vector3 = fv + fw.cross(item.global_position - _forks.global_position)
		var dv: Vector3 = want - item.linear_velocity
		dv.y = 0.0
		if dv.length() > max_dv:
			dv = dv.normalized() * max_dv
		item.apply_central_impulse(dv * item.mass)
		item.shoved(dv)
		var dw: float = clampf(fw.y - item.angular_velocity.y, -max_dv * 2.0, max_dv * 2.0)
		item.angular_velocity.y += dw


## Ostrze (x0..x1 przy skali 2,9): płaskie od oparcia, z klinem na końcu.
func _blade_shape(x0: float, x1: float) -> ConvexPolygonShape3D:
	var pts := PackedVector3Array()
	for x: float in [x0 * _k, x1 * _k]:
		pts.append(Vector3(x, BLADE_BOTTOM * _k, BLADE_BACK_Z * _k))
		pts.append(Vector3(x, BLADE_TOP * _k, BLADE_BACK_Z * _k))
		pts.append(Vector3(x, BLADE_TOP * _k, BLADE_WEDGE_Z * _k))
		pts.append(Vector3(x, BLADE_BOTTOM * _k, BLADE_WEDGE_Z * _k))
		pts.append(Vector3(x, (BLADE_BOTTOM - BLADE_TIP_DROP + 0.004) * _k, BLADE_TIP_Z * _k))
		pts.append(Vector3(x, (BLADE_BOTTOM - BLADE_TIP_DROP) * _k, BLADE_TIP_Z * _k))
	var blade := ConvexPolygonShape3D.new()
	blade.points = pts
	return blade


## Ragdoll na widłach (u każdego gracza - ragdolle są liczone lokalnie):
##  - kawałki ciała na ostrzach dostają prędkość wideł w swoim punkcie (z obrotem wózka), z limitem
##    jak tarcie. Na opuszczonych (śliskich) widłach tylko w poprzek - leżący wjeżdża na ostrza
##    i dalej pod oparcie, ale nie zsuwa się z nich bokiem przy hamowaniu,
##  - na podniesionych widłach biodra (albo tułów) leżące NA ostrzach trzyma sprężyna w miejscu,
##    w którym leżały przy podnoszeniu - ciało przewieszone przez wąskie ostrza nie przeważa na
##    stronę cięższej połowy. Ręce i nogi zwisają swobodnie. Mocne szarpnięcie dalej je zrzuca.
func _hold_ragdolls(delta: float) -> void:
	if _forks == null or _load_area == null or delta <= 0.0:
		return
	var xf: Transform3D = _forks.global_transform
	var prev: Transform3D = _forks_prev_xf
	var had_prev: bool = _forks_prev_ok
	_forks_prev_xf = xf
	_forks_prev_ok = true
	var lifted: bool = _fork_vis >= FORK_MIN + FORK_SLIPPERY
	if not had_prev or prev.origin.distance_to(xf.origin) > 1.0:
		_rag_anchor.clear()
		return  # pierwsza klatka albo teleport (parking, przeskok u klienta) - to nie ruch
	var on: Dictionary = {}  # Ragdoll -> kawałki w strefie
	for body: Node3D in _load_area.get_overlapping_bodies():
		var rb := body as RigidBody3D
		if rb == null or rb.freeze or not rb.has_meta("ragdoll"):
			continue
		var rag := rb.get_meta("ragdoll") as Ragdoll
		if rag == null or not rag.is_simulating():
			continue
		if not on.has(rag):
			on[rag] = []
		(on[rag] as Array).append(rb)
	# Uchwyty ragdolli, które zeszły z wideł (albo widły na dole) - puszczamy.
	for rag: Variant in _rag_anchor.keys():
		if not lifted or not is_instance_valid(rag) or not on.has(rag):
			_rag_anchor.erase(rag)
	if on.is_empty():
		return
	var back: Transform3D = prev.affine_inverse()
	var inv: Transform3D = xf.affine_inverse()
	var side: Vector3 = xf.basis.x.normalized()  # w poprzek wideł
	var max_dv: float = RAGDOLL_GRIP_ACC * delta
	for rag: Ragdoll in on:
		var parts: Array = on[rag]
		for rb: RigidBody3D in parts:
			var pos: Vector3 = rb.global_position
			var dv: Vector3 = (xf * (back * pos) - pos) / delta - rb.linear_velocity
			if lifted:
				dv.y = 0.0
			else:
				dv = side * dv.dot(side)
			rb.linear_velocity += dv.limit_length(max_dv)
		if lifted:
			_anchor_ragdoll(rag, parts, xf, inv, back, delta)


## Sprężyny trzymające biodra i tułów leżącego na podniesionych widłach w miejscu, w którym leżały,
## gdy widły ruszyły w górę (ciężki tułów zwisający za ostrzem nie ściąga wtedy bioder z krawędzi).
## Tylko części leżące na ostrzach: nie obok nich, a leżące na ziemi zostają przy podnoszeniu pod
## wierzchem ostrzy (w układzie wideł opadają), więc się nie łapią.
func _anchor_ragdoll(rag: Ragdoll, parts: Array, xf: Transform3D, inv: Transform3D,
		back: Transform3D, delta: float) -> void:
	if not _rag_anchor.has(rag):
		var mass_sum: float = 0.0
		for p: Array in Ragdoll.PARTS:
			var pb: RigidBody3D = rag.body(p[0])
			if pb != null:
				mass_sum += pb.mass
		_rag_anchor[rag] = {"mass": mass_sum, "points": {}}
	var a: Dictionary = _rag_anchor[rag]
	var points: Dictionary = a["points"]
	for part: String in ["pelvis", "torso"]:
		if points.has(part):
			continue
		var b: RigidBody3D = rag.body(part)
		if b == null or not parts.has(b):
			continue
		var l: Vector3 = inv * b.global_position
		if absf(l.x) < (BLADE_X + BLADE_HALF_W + 0.02) * _k and l.y > (BLADE_TOP + 0.005) * _k \
				and l.z > (BLADE_BACK_Z - 0.12) * _k and l.z < BLADE_TIP_Z * _k:
			points[part] = l
	var m: float = a["mass"]
	for part: String in points.keys():
		var rb: RigidBody3D = rag.body(part)
		if rb == null or rb.freeze:
			points.erase(part)
			continue
		var pos: Vector3 = rb.global_position
		var err: Vector3 = xf * (points[part] as Vector3) - pos
		if err.length() > RAGDOLL_ANCHOR_BREAK * _k:
			points.erase(part)  # wyrwało (zderzenie, ktoś go ściąga) - ta część puszcza
			continue
		var rel_v: Vector3 = (xf * (back * pos) - pos) / delta - rb.linear_velocity
		var force: Vector3 = (err * RAGDOLL_ANCHOR_K + rel_v * RAGDOLL_ANCHOR_C) * m
		rb.apply_central_force(force.limit_length(RAGDOLL_ANCHOR_MAX * m))
	if points.is_empty():
		_rag_anchor.erase(rag)


func _build_bump_area() -> void:
	_bump_area = Area3D.new()
	_bump_area.name = "BumpArea"
	_bump_area.collision_layer = 0
	_bump_area.collision_mask = 2 | Pedestrian.LAYER
	_bump_area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 1.8, 3.2) * _k
	shape.shape = box
	shape.position = Vector3(0, 0.9, 0) * _k
	_bump_area.add_child(shape)
	add_child(_bump_area)


func _setup_sync() -> void:
	var cfg := SceneReplicationConfig.new()
	for prop: String in [":net_position", ":net_rotation", ":net_speed", ":net_steer", ":net_throttle",
			":net_seats", ":net_fork"]:
		var path := NodePath(prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	net_sync = MultiplayerSynchronizer.new()
	net_sync.name = "NetSync"
	net_sync.replication_config = cfg
	net_sync.replication_interval = 1.0 / 30.0
	net_sync.public_visibility = not multiplayer.is_server()
	add_child(net_sync)


# --- Dźwięk --------------------------------------------------------------------------

func _build_audio() -> void:
	_snd_idle = _make_player("engine_idle", Vector3(0, 0.6, 1.3) * S, true, 10.0)
	_snd_drive = _make_player("engine_drive", Vector3(0, 0.6, 1.3) * S, true, 12.0)
	_snd_start = _make_player("", Vector3(0, 0.6, 1.3) * S, false, 10.0)
	_snd_start.stream = load(SOUND_DIR + "engine_start.wav")
	_snd_gear = _make_player("gear_shift", Vector3(0, 0.4, 0.6) * S, false, 5.0)
	_snd_brake = _make_player("brake_hiss", Vector3(0, 0.3, -0.6) * S, false, 7.0)
	_snd_door = [
		_make_player("cab_enter", Vector3(0.76, 0.8, 0.75) * S, false, 5.0),
		_make_player("cab_enter", Vector3(-0.76, 0.8, 0.75) * S, false, 5.0),
		_make_player("door_slam", HINGE_U * S + Vector3(0, 0.5, 0), false, 6.0),
	]
	_snd_idle.volume_db = -80.0
	_snd_drive.volume_db = -80.0


func _make_player(file: String, pos: Vector3, looped: bool, unit_size: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	var path: String = SOUND_DIR + file + ".ogg"
	if ResourceLoader.exists(path):
		var stream := load(path) as AudioStream
		if looped and stream is AudioStreamOggVorbis:
			stream = stream.duplicate()
			(stream as AudioStreamOggVorbis).loop = true
		player.stream = stream
	player.position = pos
	player.unit_size = unit_size
	player.max_distance = 90.0
	add_child(player)
	return player


func _play(player: AudioStreamPlayer3D, stream_file: String = "", pitch: float = 1.0) -> void:
	if stream_file != "":
		var path: String = SOUND_DIR + stream_file + ".ogg"
		if ResourceLoader.exists(path):
			player.stream = load(path)
	if player.stream == null:
		return
	player.pitch_scale = pitch
	player.play()


## Silnik i efekty liczone z replikowanego stanu - brzmi tak samo u wszystkich.
func _update_audio(delta: float) -> void:
	if _snd_idle == null:
		return
	# Wsiadanie / wysiadanie z kabiny i drzwi paki.
	for i in net_seats.size():
		if net_seats[i] != _prev_seats[i]:
			_play(_snd_door[mini(i, SEAT_PASSENGER)], "cab_enter" if net_seats[i] != 0 else "cab_exit")
	if net_door_open != _prev_door_open:
		_play(_snd_door[2], "door_slam", 0.8 if net_door_open else 1.0)
	_prev_door_open = net_door_open

	# Silnik: odpala się, gdy ktoś siądzie za kierownicą, gaśnie, gdy wysiądzie.
	var want_on: bool = net_seats[SEAT_DRIVER] != 0
	if want_on and not _engine_on:
		_engine_on = true
		_start_timer = 0.6 + VanSound.START_TIME  # rozruch, potem równa praca
		_play(_snd_start)
		_rpm = 0.0
	elif not want_on and _engine_on:
		_engine_on = false
	_prev_seats = net_seats.duplicate()

	_start_timer = maxf(0.0, _start_timer - delta)
	var running: bool = _engine_on and _start_timer < 0.6
	_engine_level = move_toward(_engine_level, 1.0 if running else 0.0, delta * (1.5 if running else 0.8))
	if _engine_level <= 0.0:
		if _snd_idle.playing:
			_snd_idle.stop()
			_snd_drive.stop()
		_track_brake_hiss()
		return
	if not _snd_idle.playing:
		_snd_idle.play()
		_snd_drive.play()

	# Obroty z prędkości i biegu (4 biegi + wsteczny); zmiana biegu = stuknięcie skrzyni.
	var kmh: float = absf(net_speed) * 3.6
	var gear: int = _gear
	if net_speed < -0.5:
		gear = -1
	elif gear < 0:
		gear = 0
	else:
		while gear < gear_top_speeds.size() - 1 and kmh > gear_top_speeds[gear] * 0.92:
			gear += 1
		while gear > 0 and kmh < gear_top_speeds[gear - 1] * 0.6:
			gear -= 1
	if gear != _gear:
		if _engine_on and (gear == -1 or _gear == -1 or gear > _gear):
			_play(_snd_gear, "", randf_range(0.95, 1.05))
		if gear > _gear and _gear >= 0:
			_rpm *= 0.55  # po zmianie w górę obroty spadają
		_gear = gear
	var top: float = reverse_speed_kmh if _gear < 0 else gear_top_speeds[_gear]
	var low: float = 0.0 if _gear <= 0 else gear_top_speeds[_gear - 1] * 0.6
	var target_rpm: float = clampf((kmh - low) / maxf(top - low, 1.0), 0.0, 1.0)
	var throttle: float = absf(net_throttle)
	if kmh < 3.0:
		target_rpm = maxf(target_rpm, throttle * 0.45)  # gaz na postoju - silnik wkręca się
	_rpm = move_toward(_rpm, target_rpm, delta * (2.0 if target_rpm > _rpm else 1.2))

	var engine_load: float = clampf(throttle * 0.85 + _rpm * 0.25, 0.0, 1.0)
	_snd_idle.pitch_scale = 0.9 + _rpm * 0.45
	_snd_drive.pitch_scale = (0.8 + _rpm * 0.5) * (1.18 if net_boost else 1.0)
	_snd_idle.volume_db = engine_volume_db + linear_to_db(maxf(0.001, _engine_level * lerpf(1.0, 0.3, engine_load)))
	_snd_drive.volume_db = engine_volume_db + linear_to_db(maxf(0.001, _engine_level * (0.15 + engine_load * 0.85)))
	_track_brake_hiss()


## Syk hamulca pneumatycznego, gdy auto zatrzyma się po jeździe.
func _track_brake_hiss() -> void:
	var speed: float = absf(net_speed)
	_peak_speed = maxf(_peak_speed, speed)
	if speed < 0.4 and _peak_speed > 4.0:
		_peak_speed = 0.0
		_play(_snd_brake, "", randf_range(0.95, 1.05))
