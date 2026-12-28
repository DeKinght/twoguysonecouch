@tool
class_name Lift
extends Node3D
## Winda w bloku. Węzeł stoi na środku progu na najniższym przystanku, kabina ciągnie się w stronę +X,
## drzwi szybu są od strony -X. Stan trzyma host, przejazd każdy odtwarza u siebie z tych samych liczb.
##   - przycisk na piętrze woła kabinę, w kabinie wybiera się piętro,
##   - host waży rzeczy i ludzi w kabinie: ponad `limit` winda rusza i staje między piętrami.
##     Wtedy trzeba w nią walnąć (dowolny przycisk) - po kilku razach opadnie piętro niżej,
##   - nie ruszy, gdy coś stoi w drzwiach.

enum Phase { IDLE, CLOSING, RIDE, STUCK, OPENING }

const PLAYER_MASS: float = 80.0
const SPEED: float = 1.1
const CREEP: float = 0.4
const DOOR_TIME: float = 0.9
const DOOR_WIDTH: float = 1.16
const DOOR_HEIGHT: float = 2.14
const CAR: PackedScene = preload("res://assets/models/zlecenia/winda_kabina.glb")
const LEAF: PackedScene = preload("res://assets/models/zlecenia/winda_drzwi.glb")
const SND_DOOR_OPEN: AudioStream = preload("res://assets/audio/doors/metal_open.wav")
const SND_DOOR_CLOSE: AudioStream = preload("res://assets/audio/doors/metal_close.wav")
const SND_RIDE: AudioStream = preload("res://assets/audio/van/lift.wav")
const SND_BUTTON: AudioStream = preload("res://assets/audio/workshop/select.wav")
const SND_DENIED: AudioStream = preload("res://assets/audio/workshop/denied.wav")
const SND_STUCK: AudioStream = preload("res://assets/audio/ambient/pipe_a.wav")
const SND_KICK: AudioStream = preload("res://assets/audio/van/body_bump_a.wav")

## Wysokości przystanków względem węzła, od dołu.
@export var floors: PackedFloat32Array = PackedFloat32Array([0.0, 3.0])
## Wnętrze kabiny: głębokość (X), wysokość (Y), szerokość (Z).
@export var car_size: Vector3 = Vector3(1.86, 2.3, 1.7)
@export var limit: float = 400.0
## Od progu szybu do podłogi kabiny.
@export var sill: float = 0.14

var phase: Phase = Phase.IDLE
var at: int = 0                    ## przystanek, na którym stoi (albo z którego ruszyła)
var car: AnimatableBody3D
var lodger_mass: float = 0.0       ## kto mieszka w kabinie, ten też waży (LiftLodger)

var _doors: Array = []             # na przystanek: [skrzydło lewe, prawe]
var _open: PackedFloat32Array = PackedFloat32Array()
var _signs: Array[Label3D] = []
var _target: int = 0
var _goal_y: float = 0.0
var _speed: float = SPEED
var _stops_short: bool = false
var _timer: float = 0.0
var _kicks: int = 0
var _gate: CollisionShape3D
var _scale_label: Label3D
var _light: OmniLight3D
var _ride_sound: AudioStreamPlayer3D
var _sound: AudioStreamPlayer3D
var _weigh_in: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_build_car()
	_build_landings()
	if Engine.is_editor_hint():
		set_physics_process(false)


# --- Budowa ----------------------------------------------------------------------------------

func _build_car() -> void:
	car = AnimatableBody3D.new()
	car.name = "Kabina"
	car.sync_to_physics = false
	car.collision_layer = 1
	car.collision_mask = 0
	car.position = Vector3(sill, floors[0], 0.0)
	add_child(car)
	var visual: Node3D = CAR.instantiate()
	car.add_child(visual)
	WalkinShell.dress(visual)
	var d: Vector3 = car_size
	_box(car, Vector3(d.x, 0.16, d.z), Vector3(d.x * 0.5, -0.08, 0.0))
	_box(car, Vector3(d.x, 0.1, d.z), Vector3(d.x * 0.5, d.y + 0.05, 0.0))
	_box(car, Vector3(0.08, d.y, d.z), Vector3(d.x + 0.04, d.y * 0.5, 0.0))
	for s: float in [-1.0, 1.0]:
		_box(car, Vector3(d.x, d.y, 0.08), Vector3(d.x * 0.5, d.y * 0.5, s * (d.z * 0.5 + 0.04)))
	# Podczas jazdy nic nie może wystawać za próg.
	_gate = _box(car, Vector3(0.04, d.y, d.z), Vector3(-0.02, d.y * 0.5, 0.0))
	_gate.disabled = true
	for i in floors.size():
		var b := LiftButton.new()
		b.name = "Guzik%d" % i
		b.setup(self, i, true, Vector3(0.10, 0.10, 0.06))
		b.position = button_at(i)
		car.add_child(b)
	_scale_label = _label(car, Vector3(0.42, 1.76, d.z * 0.5 - 0.036), PI, 0.0004)
	_light = OmniLight3D.new()
	_light.position = Vector3(d.x * 0.5, d.y - 0.25, 0.0)
	_light.light_color = Color(1.0, 0.93, 0.78)
	_light.light_energy = 0.9
	_light.omni_range = 2.6
	car.add_child(_light)
	_ride_sound = _player(car, SND_RIDE, -8.0, 14.0)
	_sound = _player(car, null, -2.0, 25.0)


## Guziki pięter w kabinie (układ kabiny): słupek przy wejściu, parter na dole.
func button_at(i: int) -> Vector3:
	return Vector3(0.42, 0.98 + 0.13 * i, car_size.z * 0.5 - 0.05)


func _build_landings() -> void:
	_open.resize(floors.size())
	for i in floors.size():
		var pair: Array[AnimatableBody3D] = []
		for s: int in [-1, 1]:
			var b := AnimatableBody3D.new()
			b.name = "Drzwi%d%s" % [i, "L" if s < 0 else "P"]
			b.sync_to_physics = false
			b.collision_layer = 1
			b.collision_mask = 0
			add_child(b)
			var v: Node3D = LEAF.instantiate()
			v.scale.z = float(s)
			b.add_child(v)
			WalkinShell.dress(v)
			_box(b, Vector3(0.05, DOOR_HEIGHT, DOOR_WIDTH * 0.5), Vector3(0.0, DOOR_HEIGHT * 0.5, s * DOOR_WIDTH * 0.25))
			pair.append(b)
		_doors.append(pair)
		_place_doors(i)
		var call_b := LiftButton.new()
		call_b.name = "Wezwij%d" % i
		call_b.setup(self, i, false, Vector3(0.08, 0.2, 0.14))
		call_b.position = Vector3(-0.03, floors[i] + 1.15, -DOOR_WIDTH * 0.5 - 0.26)
		add_child(call_b)
		var l: Label3D = _label(self, Vector3(-0.056, floors[i] + DOOR_HEIGHT + 0.255, 0.0), -PI * 0.5, 0.0016)
		_signs.append(l)
	_show_floor()


func _box(body: Node3D, size: Vector3, pos: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = pos
	body.add_child(c)
	return c


func _label(parent: Node3D, pos: Vector3, yaw: float, pixel: float) -> Label3D:
	var l := Label3D.new()
	l.position = pos
	l.rotation.y = yaw
	l.pixel_size = pixel
	l.font_size = 96
	l.outline_size = 0
	l.modulate = Color(1.0, 0.62, 0.2)
	l.visibility_range_end = 25.0
	parent.add_child(l)
	return l


func _player(parent: Node3D, stream: AudioStream, db: float, reach: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = db
	p.max_distance = reach
	p.position = Vector3(car_size.x * 0.5, 1.4, 0.0)
	parent.add_child(p)
	return p


# --- Przyciski ---------------------------------------------------------------------------------

func button_text(index: int, inside: bool) -> String:
	if phase == Phase.STUCK:
		return "Smack the panel" if inside else "The elevator's stuck. Smack a button"
	var where: String = "ground floor" if index == 0 else "floor %d" % index
	if phase != Phase.IDLE:
		return "Elevator's moving"
	if inside:
		return "Open the door" if index == at else "Go to: %s" % where
	return "The elevator's right here" if index == at and _open[at] > 0.5 else "Call the elevator"


func press(index: int) -> void:
	if multiplayer.is_server():
		_server_press(index)
	else:
		_rpc_press.rpc_id(1, index)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_press(index: int) -> void:
	if multiplayer.is_server():
		_server_press(index)


func _server_press(index: int) -> void:
	if index < 0 or index >= floors.size():
		return
	if phase == Phase.STUCK:
		_kicks -= 1
		_send(_rpc_kick)
		if _kicks <= 0:
			var below: int = _floor_below(car.position.y)
			_send(_rpc_ride.bind(car.position.y, below, floors[below], CREEP, false))
		return
	if phase != Phase.IDLE:
		return
	if index == at:
		_send(_rpc_open)
		return
	if _doorway_blocked():
		_send(_rpc_denied)
		return
	var goal: float = floors[index]
	var short: bool = load_mass() > limit
	if short:
		_kicks = _rng.randi_range(2, 4)
		goal = _halfway(index)
	_send(_rpc_ride.bind(car.position.y, index, goal, SPEED, short))


func _send(call: Callable) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		call.call()
		return
	var args: Array = call.get_bound_arguments()
	var method: StringName = call.get_method()
	Callable(self, method).rpc.callv(args)


## Punkt między przystankami, w którym staje przeciążona winda.
func _halfway(index: int) -> float:
	var step: int = signi(index - at)
	var k: int = _rng.randi_range(0, absi(index - at) - 1)
	return lerpf(floors[at + step * k], floors[at + step * (k + 1)], _rng.randf_range(0.4, 0.6))


func _floor_below(y: float) -> int:
	var best: int = 0
	for i in floors.size():
		if floors[i] < y - 0.05:
			best = i
	return best


@rpc("authority", "call_local", "reliable")
func _rpc_ride(from_y: float, index: int, goal: float, speed: float, short: bool) -> void:
	car.position.y = from_y
	_target = index
	_goal_y = goal
	_speed = speed
	_stops_short = short
	_timer = 0.0
	_gate.disabled = false
	if _open[at] > 0.0:
		phase = Phase.CLOSING
		_play(SND_DOOR_CLOSE, 0.0)
	else:
		_start_ride()
	_play(SND_BUTTON, -4.0)


@rpc("authority", "call_local", "reliable")
func _rpc_open() -> void:
	if phase == Phase.IDLE and _open[at] < 1.0:
		phase = Phase.OPENING
		_play(SND_DOOR_OPEN, 0.0)


@rpc("authority", "call_local", "reliable")
func _rpc_kick() -> void:
	_play(SND_KICK, 2.0)
	_timer = 0.0


@rpc("authority", "call_local", "reliable")
func _rpc_denied() -> void:
	_play(SND_DENIED, 0.0)


# --- Ruch --------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_timer += delta
	match phase:
		Phase.CLOSING:
			_slide_doors(-delta)
			if _open[at] <= 0.0:
				_start_ride()
		Phase.OPENING:
			_slide_doors(delta)
			if _open[at] >= 1.0:
				phase = Phase.IDLE
		Phase.RIDE:
			_ride(delta)
		Phase.STUCK:
			_light.light_energy = 0.9 if fmod(_timer * 1.7, 1.0) > 0.22 else 0.15
	_weigh_in -= delta
	if _weigh_in <= 0.0:
		_weigh_in = 0.3
		_show_load()


func _start_ride() -> void:
	phase = Phase.RIDE
	_light.light_energy = 0.9
	_ride_sound.play()


func _ride(delta: float) -> void:
	# Łagodny start i hamowanie; przeciążona staje nagle.
	var left: float = absf(_goal_y - car.position.y)
	var v: float = _speed
	if not _stops_short:
		v = minf(v, 0.12 + left * 1.6)
	v = minf(v, 0.15 + _timer * 1.2) if _open[at] <= 0.0 and _timer < 3.0 else v
	car.position.y = move_toward(car.position.y, _goal_y, v * delta)
	if multiplayer.is_server():
		for body in _bodies():
			if body is RigidBody3D:
				(body as RigidBody3D).sleeping = false
	_show_floor()
	if not _ride_sound.playing:
		_ride_sound.play()
	if not is_equal_approx(car.position.y, _goal_y):
		return
	_ride_sound.stop()
	_timer = 0.0
	if _stops_short:
		phase = Phase.STUCK
		_play(SND_STUCK, 3.0)
		return
	at = _target
	_gate.disabled = true
	phase = Phase.OPENING
	_play(SND_DOOR_OPEN, 0.0)


func _slide_doors(step: float) -> void:
	_open[at] = clampf(_open[at] + step / DOOR_TIME, 0.0, 1.0)
	_place_doors(at)


func _place_doors(i: int) -> void:
	var k: float = smoothstep(0.0, 1.0, _open[i]) * (DOOR_WIDTH * 0.5 - 0.03)
	for n in 2:
		(_doors[i][n] as Node3D).position = Vector3(0.07, floors[i], (-k if n == 0 else k))


# --- Waga --------------------------------------------------------------------------------------

func _query(size: Vector3, center: Vector3) -> Array:
	var shape := BoxShape3D.new()
	shape.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(global_basis, to_global(center))
	q.collision_mask = 4 | Player.PLAYERS_LAYER
	var out: Array = []
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 32):
		var c: Object = hit["collider"]
		if (c is Grabbable or c is Player) and not out.has(c):
			out.append(c)
	# Leżący gracz nie ma kolizji, a swoje waży.
	var box := AABB(center - size * 0.5, size).grow(0.05)
	for p: Node in get_tree().get_nodes_in_group("players"):
		if p is Player and not out.has(p) and box.has_point(to_local((p as Player).global_position + Vector3.UP * 0.4)):
			out.append(p)
	return out


func _bodies() -> Array:
	return _query(car_size - Vector3(0.04, 0.02, 0.02), car.position + Vector3(car_size.x * 0.5, car_size.y * 0.5, 0.0))


## Ile waży to, co stoi w kabinie [kg].
func load_mass() -> float:
	var sum: float = lodger_mass
	for b in _bodies():
		sum += (b as Grabbable).mass if b is Grabbable else PLAYER_MASS
	return sum


func is_open() -> bool:
	return _open[at] > 0.5


func _doorway_blocked() -> bool:
	return _open[at] > 0.0 and not _query(Vector3(sill + 0.05, 2.0, DOOR_WIDTH), Vector3(sill * 0.5, floors[at] + 1.05, 0.0)).is_empty()


func _show_load() -> void:
	var kg: float = load_mass()
	_scale_label.text = "%d / %d kg" % [roundi(kg), roundi(limit)]
	_scale_label.modulate = Color(1.0, 0.25, 0.18) if kg > limit else Color(1.0, 0.62, 0.2)


func _show_floor() -> void:
	var near: int = 0
	for i in floors.size():
		if absf(floors[i] - car.position.y) < absf(floors[near] - car.position.y):
			near = i
	for l in _signs:
		l.text = "P" if near == 0 else str(near)


func _play(stream: AudioStream, db: float) -> void:
	_sound.stream = stream
	_sound.volume_db = db
	_sound.play()
