class_name FishTank
extends Area3D
## Żywe akwarium w ścianie sklepu zoologicznego: rybki krążą każda po swojej ósemce. Zapukane w szybę - uciekają w popłochu,
## a potem wszystkie podpływają do szyby i patrzą. Środek zbiornika w (0, 0, 0), szyba od strony +Z. Ozdoba: każdy liczy u siebie.

const PANIC: float = 2.2
const STARE: float = 4.5
const FAR: float = 20.0

@export var kinds: Array[PackedScene]
@export var count: int = 8
@export var room: Vector3 = Vector3(1.4, 0.8, 0.30)     ## ile miejsca na pływanie
@export var say: PackedStringArray
@export var scale_of: float = 1.0

var _fish: Array[Node3D] = []
var _seed: Array[Vector4] = []
var _t: float = 0.0
var _show: float = 0.0
var _speed: float = 1.0


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(room.x, room.y, 0.12)
	cs.shape = box
	cs.position.z = room.z * 0.5 + 0.10
	add_child(cs)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(name))
	for i in count:
		var f: Node3D = kinds[i % kinds.size()].instantiate()
		add_child(f)
		WalkinShell.dress(f)
		f.scale = Vector3.ONE * scale_of * rng.randf_range(0.75, 1.25)
		for mi: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = FAR
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fish.append(f)
		_seed.append(Vector4(rng.randf_range(0.0, TAU), rng.randf_range(0.35, 0.75), rng.randf_range(-0.42, 0.42), rng.randf_range(0.0, TAU)))


func interact_text() -> String:
	return "" if _show > 0.0 else "Knock on the glass"


func interact() -> void:
	if _show > 0.0:
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_knock(randi() & 0xFFFF)
	else:
		_rpc_knock.rpc(randi() & 0xFFFF)


@rpc("any_peer", "call_local", "reliable")
func _rpc_knock(roll: int) -> void:
	_show = PANIC + STARE
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/domy/pukanie.wav")
	a.pitch_scale = 1.6
	a.max_distance = 14.0
	a.bus = &"Effects"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
	get_tree().call_group("live", "react", "toy")
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 7.0:
		await get_tree().create_timer(PANIC + 0.8).timeout
		if not say.is_empty():
			get_tree().call_group("hud", "show_alert", say[roll % say.size()], "CartoonPanel")


## Miejsce ryby na jej ósemce w chwili t.
func _path(i: int, t: float) -> Vector3:
	var s: Vector4 = _seed[i]
	return Vector3(sin(t * s.y + s.x) * 0.5, s.z + 0.10 * sin(t * s.y * 1.7 + s.w), sin(t * s.y * 2.0 + s.w) * 0.42) * room


func _process(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > FAR:
		return
	_show = maxf(_show - delta, 0.0)
	var panic: bool = _show > STARE
	_speed = lerpf(_speed, 7.0 if panic else (0.0 if _show > 0.0 else 1.0), clampf(delta * 5.0, 0.0, 1.0))
	_t += delta * _speed
	var stare: float = clampf(minf((STARE - _show) * 1.6, _show * 1.6), 0.0, 1.0) if _show > 0.0 and not panic else 0.0
	stare = stare * stare * (3.0 - 2.0 * stare)
	for i in _fish.size():
		var at: Vector3 = _path(i, _t)
		var ahead: Vector3 = _path(i, _t + 0.06) - at
		var yaw: float = atan2(ahead.x, ahead.z)
		if stare > 0.0:                      # ławica u szyby: rządek twarzy
			var row := Vector3((i - (_fish.size() - 1) * 0.5) * room.x * 0.86 / maxf(_fish.size(), 1), 0.10 * sin(i * 2.4) + 0.012 * sin(_t + Time.get_ticks_msec() * 0.002 + i), room.z * 0.40)
			at = at.lerp(row, stare)
			yaw = lerp_angle(yaw, 0.0, stare)
		var f: Node3D = _fish[i]
		var k: Vector3 = f.scale
		f.position = at
		f.rotation = Vector3(-asin(clampf(ahead.normalized().y, -0.5, 0.5)) * (1.0 - stare), yaw + 0.16 * sin((_t * 9.0 if stare <= 0.0 else Time.get_ticks_msec() * 0.004) + i), 0.0)
		f.scale = k
