class_name PeekCoffin
extends Area3D
## Stojąca trumna z salonu: w środku ktoś jest. Gdy nikt nie patrzy, wieko się uchyla, a przyłapane zatrzaskuje się z hukiem.
## [użyj] otwiera je u wszystkich naraz. Podglądanie liczy każdy u siebie (każdy ma swoje "ja widziałem!").
## Przód = +Z, spód w (0, 0, 0); zawias wieka po lewej (-X). Kto w środku - z numeru zlecenia.

const PEEK: float = 0.42                  ## uchylenie [rad]
const OPEN: float = 1.95
const SHOW: float = 4.0
const NEAR: float = 7.0
const SAY: Array = ["\"Occupied!\"", "\"I'm only trying it on. Since Tuesday.\"", "\"Keep it down. My wife thinks I'm at work.\"", "\"I work here. I'm a display.\"", "\"Have you got a sandwich?\"", "\"Close that, there's a draft. In my condition…\""]

@export var hinge: Vector3 = Vector3(-0.49, 0.0, 0.21)
@export var kinds: PackedInt32Array = [0, 4, 7, 8]

var angle: float = 0.0
var slams: int = 0

var _lid: Node3D
var _guest: HouseGuest
var _show: float = 0.0
var _hidden: float = 0.0
var _calm: float = 3.0


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.02, 1.80, 0.60)
	cs.shape = box
	cs.position = Vector3(0, 0.92, 0.02)
	add_child(cs)
	_lid = (load("res://assets/models/zlecenia/zab_wieko.glb") as PackedScene).instantiate()
	add_child(_lid)
	WalkinShell.dress(_lid)
	_lid.position = hinge
	for mi: MeshInstance3D in _lid.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 40.0


func interact_text() -> String:
	return "" if _show > 0.0 else "Lift the lid"


func interact() -> void:
	if _show > 0.0:
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_open(randi() & 0xFFFF)
	else:
		_rpc_open.rpc(randi() & 0xFFFF)


@rpc("any_peer", "call_local", "reliable")
func _rpc_open(roll: int) -> void:
	if _show > 0.0:
		return
	_show = SHOW
	_sound("items/wieko_skrzyp", 2.0)
	HeistSession.noise(global_position, 0.12, "coffin lid")
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < NEAR:
		await get_tree().create_timer(0.7).timeout
		get_tree().call_group("hud", "show_alert", SAY[roll % SAY.size()], "CartoonPanel")


func _process(delta: float) -> void:
	_show = maxf(_show - delta, 0.0)         # także z daleka: host liczy hałas każdego otwarcia
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > 24.0:
		return
	var target: float = 0.0
	var pull: float = 3.0
	if _show > 0.0:
		target = OPEN if _show > 0.7 else 0.0
		pull = 5.0 if _show > 0.7 else 9.0
		_calm = 4.0
	else:
		_calm = maxf(_calm - delta, 0.0)
		var seen: bool = cam.is_position_in_frustum(global_position + Vector3.UP * 1.0) or cam.is_position_in_frustum(global_position + Vector3.UP * 1.5)
		_hidden = 0.0 if seen else _hidden + delta
		var close: bool = cam.global_position.distance_to(global_position) < NEAR
		if not seen and close and _calm <= 0.0 and _hidden > 0.9:
			target = PEEK + 0.05 * sin(_hidden * 3.0)
			pull = 2.0
		elif seen and angle > 0.15:           # przyłapana
			angle = 0.0
			slams += 1
			_calm = randf_range(4.0, 9.0)
			_sound("items/wieko_trzask", 4.0)
	angle = lerpf(angle, target, clampf(delta * pull, 0.0, 1.0))
	_lid.rotation.y = -angle


func _sound(file: String, db: float) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/%s.wav" % file)
	a.volume_db = db
	a.max_distance = 18.0
	a.bus = &"Effects"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
