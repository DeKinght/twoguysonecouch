class_name StolenCar
extends Van
## Zaparkowane auto otwarte wytrychem (CarPick): dowolny model z NpcCars, którym da się pojeździć.
##
## Dziedziczy po Vanie całą obsługę: miejsca (E), jazdę liczoną na hoście, wejście kierowcy przez RPC, jazdę bokiem,
## stawianie na koła (B), potrącanie i synchronizację. Bez paki, klapy i warsztatu; osiągi zależą od silnika modelu.
##
## Stawia je i usuwa TrafficManager (steal), u wszystkich pod tą samą nazwą. Radiowozy z ruchu, które zobaczą takie auto
## w ruchu, nabierają podejrzeń - pełny pasek to kontrola i mandat z konta firmy.

## silnik (EngineSound) -> [przyspieszenie na pusto m/s², prędkość maksymalna km/h, przyczepność opon]
const PERF: Dictionary = {
	"i3": [3.4, 85.0, 2.6], "i4": [3.9, 95.0, 2.7], "i4_sport": [5.2, 115.0, 3.0], "boxer4": [3.1, 80.0, 2.4], "misfire": [2.7, 72.0, 2.1],
	"v6": [4.3, 100.0, 2.7], "turbo6": [6.0, 125.0, 3.2], "v8": [5.0, 110.0, 2.7], "v8_muscle": [6.4, 125.0, 2.5], "v12": [7.0, 140.0, 3.4],
	"diesel4": [3.1, 85.0, 2.5], "diesel6": [2.4, 70.0, 2.4],
}
## Te mają tylko dwa fotele.
const TWO_SEATS: Array[String] = ["maluch", "hotrod", "supersport", "coupe"]
## Wysokie pudła - bryła kabiny sięga od przodu do tyłu.
const TALL: Array[String] = ["dostawczak", "kamper", "minivan", "suv", "kombi", "terenowka", "ciezarowka", "foodtruck", "karetka", "straz", "smieciarka", "lodziarnia", "szkolny"]
const REST: float = 0.22                 ## skok zawieszenia [m]
const STIFF: float = 38.0

# --- Policja (host) ---
const SIGHT: float = 24.0
const FILL: float = 0.22                 ## podejrzenia na sekundę tuż przy radiowozie (szybka jazda x2)
const DRAIN: float = 0.07
const FAST: float = 13.0
const FINE: int = 200
const COOLDOWN: float = 40.0
const TICKETS: Array[String] = [
	"TRAFFIC STOP! ID? \"In my other pants\" is not an ID. That's a $%d fine",
	"TRAFFIC STOP! Sir, this car's registered to me. That's a $%d fine",
	"TRAFFIC STOP! Borrowed it from your uncle? Your uncle just called. That's a $%d fine",
	"TRAFFIC STOP! That screwdriver's your key? That's a $%d fine",
]
const HORN_COOLDOWN: float = 0.5
const SOUND: String = "res://assets/audio/van/%s"

var car_id: int = 0
var model_name: String = "sedan"
var paint: int = 0
var traffic: TrafficManager
var suspicion: float = 0.0               ## 0..1 (host)

var _center_z: float = 0.0
var _half := Vector3(1.0, 0.7, 1.9)      ## połowy nadwozia (bez kół) [m]
var _radii: Array[float] = []
var _visual: Node3D
var _engine: EngineSound
var _was_driven: bool = false
var _seats_before: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _hits: Dictionary = {}
var _squeal: AudioStreamPlayer3D
var _horn: AudioStreamPlayer3D
var _horn_wait: float = 0.0
var _look_wait: float = 0.0
var _calm: float = 4.0                   ## tyle spokoju zaraz po kradzieży
var _warned: bool = false


func _ready() -> void:
	add_to_group("vehicles")
	add_to_group("horns")
	process_physics_priority = -1
	collision_layer = 1
	collision_mask = 1 | 4
	can_sleep = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	_measure()
	_tune()
	_mount_wheels()
	_add_body()
	_add_bump_area()
	_build_audio()
	radio = VanRadio.new()
	radio.name = "Radio"
	add_child(radio)

	net_radio = Vector3i(1 + car_id % VanRadio.STATIONS.size(), car_id / VanRadio.STATIONS.size() % 100 * 2, -1)   # każdy właściciel słuchał czego innego
	net_position = global_position
	net_rotation = global_basis.get_rotation_quaternion()
	_start_transform = global_transform
	_setup_sync()
	LampGate.mark_car(self)
	if multiplayer.is_server():
		Net.peer_left.connect(_server_free_seats_of)
		_set_brakes(engine_braking * 4.0, engine_braking * 4.0)
	else:
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		collision_mask = 0  # auto tylko jedzie za hostem: zderzenia liczy on, a gracze i ragdolle same na nie wpadają (ich maska)


# --- Budowa ---------------------------------------------------------------------------

func _measure() -> void:
	_visual = NpcCars.load_scene(model_name).instantiate()
	_visual.name = "Model"
	_visual.scale = Vector3.ONE * TrafficManager.SCALE
	add_child(_visual)
	NpcCars.apply_paint(_visual, paint, false)
	var s: float = TrafficManager.SCALE
	for mi: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).begins_with("wheel"):
			continue
		var a: AABB = mi.transform * mi.get_aabb()
		_half = Vector3(a.size.x * 0.43, minf(a.size.y, 1.5) * 0.5, a.size.z * 0.5) * s    # x bez lusterek
		_center_z = a.get_center().z * s
	obstacle_half = Vector2(_half.x, _half.z)
	nose = _center_z + _half.z
	cam_scale = clampf(0.34 + _half.z * 0.2, 0.62, 1.0)


func _tune() -> void:
	var p: Array = PERF[NpcCars.CARS[model_name][3]]
	mass = clampf(1150.0 * _half.x * _half.z * 4.0 / 7.0, 750.0, 2600.0)
	vehicle_mass = mass
	engine_force_max = mass * float(p[0]) * 0.5       # dwa koła napędowe
	max_speed_kmh = p[1]
	tire_grip = p[2]
	reverse_speed_kmh = 28.0
	brake_strength = mass * 0.030
	handbrake_strength = mass * 0.016
	engine_braking = mass * 0.0016
	drag_coefficient = 0.9
	max_steer = 0.62
	high_speed_steer = 0.12
	susp_stiffness = STIFF
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM


func _mount_wheels() -> void:
	var s: float = TrafficManager.SCALE
	var sag: float = 9.8 / (2.0 * STIFF)
	for wheel_name: String in TrafficCar.WHEEL_NAMES:
		var mesh := _visual.find_child(wheel_name, true, false) as MeshInstance3D
		var mc: Vector3 = mesh.get_aabb().get_center()
		var center: Vector3 = (mesh.position + mc) * s
		var r: float = mesh.get_aabb().size.y * s * 0.5
		var front: bool = wheel_name.begins_with("wheel-front")
		_wheel_front.append(front)
		_wheel_center_y.append(center.y)
		_radii.append(r)
		if front:
			axle_front = center.z
		else:
			axle_rear = center.z
			wheel_radius = r
			half_track = absf(center.x)
		var holder := Node3D.new()
		holder.name = "Visual" + wheel_name.to_pascal_case()
		mesh.get_parent().remove_child(mesh)
		mesh.owner = null
		holder.add_child(mesh)
		mesh.scale = Vector3.ONE * s
		mesh.position = -mc * s
		_wheel_meshes.append(holder)
		if not multiplayer.is_server():
			holder.position = center
			add_child(holder)
			continue
		var wheel := VehicleWheel3D.new()
		wheel.name = wheel_name.to_pascal_case()
		wheel.use_as_steering = front
		wheel.use_as_traction = not front
		wheel.wheel_radius = r
		wheel.wheel_rest_length = REST
		wheel.suspension_travel = 0.2
		wheel.suspension_stiffness = STIFF
		wheel.suspension_max_force = mass * 9.8 * 3.0
		wheel.damping_compression = 0.5
		wheel.damping_relaxation = 0.65
		wheel.wheel_friction_slip = tire_grip
		wheel.wheel_roll_influence = 0.04
		wheel.position = center + Vector3.UP * (REST - sag)
		add_child(wheel)
		_wheels.append(wheel)
		_wheel_rest_y.append(center.y + REST)
		_wheel_mounts.append(wheel.position)
		_wheel_lift.append(0.0)
		_wheel_grip.append(tire_grip)
		wheel.add_child(holder)
	center_of_mass = Vector3(0, 0.26, (axle_front + axle_rear) * 0.5 + 0.06)


func _add_body() -> void:
	var h: float = _half.y * 2.0
	var bottom: float = wheel_radius * 0.6
	var waist: float = h * 0.56
	_add_box(Vector3(-_half.x, bottom, _center_z - _half.z * 0.98), Vector3(_half.x, waist, _center_z + _half.z * 0.98))
	var tall: bool = model_name in TALL
	var back: float = _center_z - _half.z * (0.95 if tall else 0.62)
	var front: float = _center_z + _half.z * (0.62 if tall else 0.34)
	_add_box(Vector3(-_half.x * 0.84, waist, back), Vector3(_half.x * 0.84, h * 0.94, front))


func _add_bump_area() -> void:
	_bump_area = Area3D.new()
	_bump_area.name = "BumpArea"
	_bump_area.collision_layer = 0
	_bump_area.collision_mask = 2 | Pedestrian.LAYER
	_bump_area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(_half.x * 2.0 + 0.3, 1.9, _half.z * 2.0 + 0.4)
	shape.shape = box
	shape.position = Vector3(0, 0.95, _center_z)
	_bump_area.add_child(shape)
	add_child(_bump_area)


# --- Co ma, a czego nie ma w porównaniu z busem --------------------------------------------------

func is_company_van() -> bool:
	return false


func paint_color() -> Color:
	return NpcCars.PALETTE[posmod(paint, NpcCars.PALETTE.size())]


func apply_upgrades() -> void:
	pass


func _animate_door(_delta: float) -> void:
	pass


func _radius_of(i: int) -> float:
	return _radii[i]


func is_in_cargo(_world_point: Vector3) -> bool:
	return false


func bed_points() -> Array[Vector3]:
	return []


func blame_for_item(_item: Node3D) -> int:
	return 0


func seat_count() -> int:
	return 2 if model_name in TWO_SEATS else SEAT_COUNT


func seat_transform(_seat: int) -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.25, _center_z + 0.1))


func exit_points(seat: int) -> Array[Vector3]:
	var side: float = 1.0 if seat == SEAT_DRIVER else -1.0
	var x: float = _half.x + 0.75
	var out: Array[Vector3] = []
	for p: Vector3 in [Vector3(x * side, 0.1, _center_z + 0.1), Vector3(x * side, 0.1, _center_z - 0.9), Vector3(-x * side, 0.1, _center_z + 0.1),
			Vector3(0, 0.1, _center_z + _half.z + 0.8), Vector3(0, 0.1, _center_z - _half.z - 0.8)]:
		out.append(global_transform * p)
	return out


func _interaction_points(peer_id: int, _inside: bool = false) -> Array[Dictionary]:
	var pts: Array[Dictionary] = []
	if seat_of(peer_id) >= 0:
		return pts
	pts.append({"id": "seat%d" % SEAT_DRIVER, "pos": Vector3(_half.x, 0.85, _center_z + 0.15), "radius": 1.0, "text": _seat_text(SEAT_DRIVER)})
	var free: int = net_seats.find(0, SEAT_PASSENGER)
	var room: bool = free > 0 and free < seat_count()
	pts.append({"id": "seat%d" % (free if room else SEAT_PASSENGER), "pos": Vector3(-_half.x, 0.85, _center_z + 0.15), "radius": 1.0,
			"text": "Get in as a passenger" if room else "Full House"})
	return pts


func _server_interact(peer_id: int, action: String) -> void:
	if action == "door" or (action.begins_with("seat") and int(action.substr(4)) >= seat_count()):
		return
	super(peer_id, action)
	for i in range(seat_count(), SEAT_COUNT):   # van sadza na pierwszym wolnym - także na fotelu, którego tu nie ma
		if net_seats[i] != 0:
			var seats := net_seats.duplicate()
			seats[i] = 0
			net_seats = seats


## Stare auto przepchnięte daleko od graczy: TrafficManager może je zabrać.
func is_empty() -> bool:
	return net_seats.count(0) == SEAT_COUNT


# --- Dźwięk i światła (u każdego) -----------------------------------------------------------------

func _build_audio() -> void:
	var front := Vector3(0, 0.5, nose * 0.7)
	for part: Array in [["engine_start.wav", -9.0, front], ["engine_stop.wav", -11.0, front], ["cab_enter.ogg", -4.0, Vector3(0, 0.8, 0.1)], ["cab_exit.ogg", -4.0, Vector3(0, 0.8, 0.1)],
			["crash_light.wav", -4.0, front], ["crash_hard.wav", -2.0, front], ["body_bump_a.wav", -9.0, Vector3(0, 0.4, 0)]]:
		_hits[part[0]] = _speaker(SOUND % part[0], part[2], part[1])
	_squeal = _speaker("", Vector3(0, 0.1, axle_rear), -80.0)
	var wav: AudioStreamWAV = load(SOUND % "tire_squeal.wav").duplicate()
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
	wav.set_path_cache(SOUND % "tire_squeal.wav")
	_squeal.stream = wav
	_horn = _speaker("", front, 0.0)
	if traffic != null:
		_horn.stream = traffic.horn_stream
	var smoke := VanSmoke.new()
	smoke.name = "Smoke"
	add_child(smoke)
	smoke.setup(self)
	fx = VanFx.new()
	fx.name = "Fx"
	add_child(fx)
	fx.setup(self)


func _speaker(path: String, at: Vector3, db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	if path != "" and ResourceLoader.exists(path):
		p.stream = load(path)
	p.position = at
	p.volume_db = db
	p.max_db = maxf(db, -24.0)
	p.unit_size = 11.0
	p.max_distance = 85.0
	add_child(p)
	return p


func _hit(file: String, pitch: float = 1.0) -> void:
	var p: AudioStreamPlayer3D = _hits[file]
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.play()


func _impact_sound(crash: bool, strength: float) -> void:
	if crash:
		_hit("crash_hard.wav" if strength > 5.0 else "crash_light.wav")
	elif strength > 1.6:
		_hit("body_bump_a.wav")


func _process(delta: float) -> void:
	super(delta)
	_horn_wait -= delta
	for i in net_seats.size():
		if net_seats[i] != _seats_before[i]:
			_hit("cab_enter.ogg" if net_seats[i] != 0 else "cab_exit.ogg")
	_seats_before = net_seats.duplicate()
	var driven: bool = driver_id() != 0
	if driven != _was_driven:
		_was_driven = driven
		NpcCars.apply_paint(_visual, paint, driven)
		if driven:
			_hit("engine_start.wav", 1.15)
			_engine = EngineSound.new()
			_engine.position = Vector3(0, 0.5, nose * 0.7)
			add_child(_engine)
			_engine.setup(NpcCars.CARS[model_name][3], 1.0, car_id)
		elif _engine != null:
			_hit("engine_stop.wav")
			_engine.queue_free()
			_engine = null
	if _engine != null:
		_engine.tick(delta, net_speed)
	var skid: float = maxf(net_skid.x, net_skid.y) * (1.0 - net_skid.z)
	_squeal.volume_db = lerpf(-34.0, -4.0, skid)
	if skid > 0.05 and not _squeal.playing:
		_squeal.play()
	elif skid <= 0.05 and _squeal.playing:
		_squeal.stop()


## Drugi gracz na podzielonym ekranie (Couch.play).
func honk_key(event: InputEvent) -> void:
	_unhandled_input(event)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("horn") or Settings.input_blocked() or driver_id() != multiplayer.get_unique_id() or _horn_wait > 0.0:
		return
	_horn_wait = HORN_COOLDOWN
	if multiplayer.is_server():
		_server_horn(multiplayer.get_unique_id())
	else:
		_rpc_ask_horn.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask_horn() -> void:
	if multiplayer.is_server():
		_server_horn(multiplayer.get_remote_sender_id())


func _server_horn(peer_id: int) -> void:
	if peer_id != driver_id():
		return
	get_tree().call_group("horn_watch", "on_horn", self)
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_horn()
	else:
		_rpc_horn.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_horn() -> void:
	_horn.pitch_scale = 0.9 + (car_id % 5) * 0.05
	_horn.play()


# --- Policja (host) --------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	super(delta)
	if not multiplayer.is_server():
		return
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = 0.25
		_server_police(0.25)


func _server_police(dt: float) -> void:
	_calm = maxf(_calm - dt, 0.0)
	var stare: float = _stare() if driver_id() != 0 and _calm <= 0.0 else 0.0
	suspicion = clampf(suspicion + (stare * FILL if stare > 0.0 else -DRAIN) * dt, 0.0, 1.0)
	if suspicion <= 0.0:
		_warned = false
	elif suspicion > 0.25 and not _warned:
		_warned = true
		_tell("A patrol car's eyeing your ride. Turn a corner!", "CartoonYellow")
	if suspicion >= 1.0:
		_ticket()


func _stare() -> float:
	if traffic == null:
		return 0.0
	var speed: float = linear_velocity.length()
	if speed < 0.8:
		return 0.0
	var most: float = 0.0
	for car: TrafficCar in traffic.cars.values():
		if car.parked or not NpcCars.is_police(car.model_scene):
			continue
		var far: float = car.global_position.distance_to(global_position)
		if far < SIGHT and PoliceWatch.sees(car, self):
			most = maxf(most, lerpf(1.0, 0.4, far / SIGHT) * (2.0 if speed > FAST else 1.0))
	return most


func _ticket() -> void:
	suspicion = 0.0
	_warned = false
	_calm = COOLDOWN
	var gear: GearWorld = GearWorld.of(get_tree())
	if gear != null and gear.server_consume_any("paczki") != null:
		_tell("Police: donuts? Then this car must be yours.", "CartoonGreen")
		return
	Company.server_add_money(-FINE, "Fine: somebody else's car")
	_tell(TICKETS[randi() % TICKETS.size()] % FINE, "CartoonRed")


func _tell(text: String, style: String) -> void:
	var gear: GearWorld = GearWorld.of(get_tree())
	if gear != null:
		gear.tell("alert", [0, text, style])
