class_name RiverWater
extends Node3D
## Woda w rzece w ruchu: plusk i bryzgi u każdego gracza, a u hosta opór dla busa, moknący ładunek i nurt,
## który niesie rzeczy.

const SPLASH: AudioStream = preload("res://assets/audio/items/chlust.wav")
const FLOW: AudioStreamWAV = preload("res://assets/audio/items/rzeka.wav")
const FALLS: AudioStreamWAV = preload("res://assets/audio/items/wodospad.wav")
const DRAG: float = 1.15
const SOAK_EVERY: float = 0.8
const SOAK: float = 0.018
const PUSH: float = 1.4              ## [m/s] nurt

var river: CityRiver
var _wet: Dictionary = {}            ## id busa -> był w wodzie
var _soak: float = 0.0
var _scan: float = 0.0
var _afloat: Array = []
var _spray: CPUParticles3D
var _sound: AudioStreamPlayer3D
var _flow: AudioStreamPlayer3D        ## szum nurtu: chodzi za słuchaczem po najbliższym miejscu rzeki
var _near: float = 0.0


func _ready() -> void:
	_spray = CPUParticles3D.new()
	_spray.emitting = false
	_spray.amount = 46
	_spray.lifetime = 0.8
	_spray.local_coords = false
	_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_spray.emission_box_extents = Vector3(1.4, 0.1, 2.4)
	_spray.direction = Vector3.UP
	_spray.spread = 38.0
	_spray.initial_velocity_min = 2.5
	_spray.initial_velocity_max = 6.0
	_spray.scale_amount_min = 0.5
	_spray.scale_amount_max = 1.4
	var drop := SphereMesh.new()
	drop.radius = 0.11
	drop.height = 0.22
	drop.radial_segments = 6
	drop.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("dff3f6")
	drop.material = mat
	_spray.mesh = drop
	add_child(_spray)
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = SPLASH
	_sound.unit_size = 14.0
	_sound.max_distance = 90.0
	_sound.volume_db = 4.0
	add_child(_sound)
	_flow = _loop(FLOW, 5.5, 60.0, -2.0)
	var falls: AudioStreamPlayer3D = _loop(FALLS, 16.0, 150.0, 2.0)
	var p: Vector2 = river._p2(0.0, river.source() - CityRiver.SPRING * river.flow)
	falls.position = Vector3(p.x, 1.0, p.y)


func _loop(stream: AudioStreamWAV, size: float, far: float, db: float) -> AudioStreamPlayer3D:
	var own := stream.duplicate() as AudioStreamWAV
	own.loop_mode = AudioStreamWAV.LOOP_FORWARD
	own.loop_end = roundi(own.get_length() * own.mix_rate)
	var p := AudioStreamPlayer3D.new()
	p.stream = own
	p.unit_size = size
	p.max_distance = far
	p.volume_db = db
	p.autoplay = true
	add_child(p)
	return p


func _process(delta: float) -> void:
	_near -= delta
	if _near > 0.0:
		return
	_near = 0.12
	var best_c: float = INF
	for cam: Camera3D in Couch.eyes():           # na podzielonym ekranie szumi temu, kto jest bliżej rzeki
		var c := Vector2(cam.global_position.x, cam.global_position.z)
		var p: Vector2 = _closest(c)
		if p.distance_to(c) < best_c:
			best_c = p.distance_to(c)
			_flow.global_position = Vector3(p.x, CityRiver.WATER, p.y)


func _closest(c: Vector2) -> Vector2:
	var s: float = river.local(c).y
	var best: Vector2 = Vector2.INF
	for k in range(-6, 7):   # najbliższy punkt nurtu; bliżej brzegu słychać go bardziej z boku niż ze środka
		var at: float = clampf(s + k * 7.0, river.s0, river.s1)
		var u: float = clampf(river.local(c).x if k == 0 else 0.0, -5.0, 5.0)
		var p: Vector2 = river._p2(u, at)
		if p.distance_squared_to(c) < best.distance_squared_to(c):
			best = p
	return best


func _physics_process(delta: float) -> void:
	_soak -= delta
	_scan -= delta
	var spray: bool = false
	for node: Node in get_tree().get_nodes_in_group("vehicles"):
		var van := node as Van
		if van == null:
			continue
		var d: float = river.depth(van.global_position + van.global_basis.y * 0.15)
		if d > 0.0:
			var speed: float = absf(van.net_speed)
			if not _wet.has(van):
				_wet[van] = true
				_sound.global_position = van.global_position
				_sound.pitch_scale = randf_range(0.55, 0.7)
				_sound.play()
				speed = 9.0
			if speed > 2.0:
				spray = true
				_spray.global_position = Vector3(van.global_position.x, CityRiver.WATER, van.global_position.z)
				_spray.global_rotation = Vector3(0, van.global_rotation.y, 0)
			if multiplayer.is_server():
				van.apply_central_force(-van.linear_velocity * van.mass * DRAG * clampf(d, 0.0, 1.0))
		elif _wet.has(van) and river.depth(van.global_position - Vector3.UP * 0.4) <= 0.0:
			_wet.erase(van)
	_spray.emitting = spray
	if not multiplayer.is_server():
		return
	if _scan <= 0.0:
		_scan = 0.4
		_afloat = get_tree().get_nodes_in_group("grabbables").filter(func(n: Node) -> bool: return river.depth((n as Node3D).global_position - Vector3.UP * 0.3) > 0.0)
	var soak: bool = _soak <= 0.0
	if soak:
		_soak = SOAK_EVERY
	var along: Vector3 = river._basis() * Vector3(0, 0, river.flow)
	for raw: Variant in _afloat:
		if not is_instance_valid(raw):
			continue
		var item := raw as Grabbable
		var deep: float = river.depth(item.global_position - Vector3.UP * item.size.y * 0.3)
		if deep <= 0.0 or item.freeze:
			continue
		if soak:
			item.server_soak(SOAK)
		if not item.is_in_cargo():   # pływa i spływa z nurtem
			item.apply_central_force(Vector3.UP * item.mass * 9.8 * clampf(deep / 0.35, 0.0, 1.5) + ((along * PUSH - item.linear_velocity) * item.mass * 1.6))
