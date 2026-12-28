class_name CrocTub
extends Area3D
## „Mała jaszczurka” w wannie psiego fryzjera: z piany wystają oczy i kaczuszka na nosie. Podchodzącego obserwuje, a szorowana
## wynurza się i kłapie paszczą, aż piana leci. Lustro wody w (0, 0, 0), pysk w +Z. Ozdoba: nie gryzie, tylko straszy.

const TIME: float = 3.4
const NEAR: float = 4.5
const SAY: Array = ["SNAP! \"It's a small lizard,\" the salesman said.", "It likes the brush. It ate the brush.", "It's purring. Do crocodiles purr? This one does.", "The rubber ducky didn't flinch. The ducky's seen worse.", "It's asking for scale conditioner.", "Count your fingers. Very slowly."]

@export var head: PackedScene
@export var jaw: PackedScene

var show_: float = 0.0
var _head: Node3D
var _jaw: Node3D
var _t: float = 0.0
var _yaw: float = 0.0
var _up: float = 0.0


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.80, 0.50, 1.10)
	cs.shape = box
	cs.position = Vector3(0, 0.20, 0.1)
	add_child(cs)
	_head = Node3D.new()
	add_child(_head)
	for scene: PackedScene in [head, jaw]:
		var n: Node3D = scene.instantiate()
		_head.add_child(n)
		WalkinShell.dress(n)
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = 20.0
	_jaw = _head.get_child(1)


func interact_text() -> String:
	return "" if show_ > 0.0 else "Scrub its back"


func interact() -> void:
	if show_ > 0.0:
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_scrub(randi() & 0xFFFF)
	else:
		_rpc_scrub.rpc(randi() & 0xFFFF)


@rpc("any_peer", "call_local", "reliable")
func _rpc_scrub(roll: int) -> void:
	show_ = TIME
	_sound("items/chlust", 0.0, 0.9)
	get_tree().call_group("live", "react", "toy")
	await get_tree().create_timer(0.75).timeout
	_sound("items/wieko_trzask", 3.0, 1.3)
	_sound("sprzet/kaczka", 0.0, 1.0)
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 7.0:
		get_tree().call_group("hud", "show_alert", SAY[roll % SAY.size()], "CartoonPanel")


func _process(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > 16.0:
		return
	_t += delta
	show_ = maxf(show_ - delta, 0.0)
	var to: Vector3 = to_local(cam.global_position)
	var close: bool = to.length() < NEAR
	var lift: float = 0.0 if not close else 0.055
	if show_ > 0.0:
		lift = 0.20
	_up = lerpf(_up, lift, clampf(delta * (7.0 if show_ > 0.0 else 1.6), 0.0, 1.0))
	_yaw = lerpf(_yaw, clampf(atan2(to.x, to.z), -0.5, 0.5) if close else 0.25 * sin(_t * 0.4), clampf(delta * 2.0, 0.0, 1.0))
	var age: float = TIME - show_
	var bite: float = 0.0
	if show_ > 0.0:                        # rozdziawia się i kłapie trzy razy
		bite = 0.75 * smoothstep(0.15, 0.6, age) * (1.0 - smoothstep(0.70, 0.76, age))
		for k: float in [1.35, 2.0]:
			bite += 0.5 * smoothstep(k - 0.35, k, age) * (1.0 - smoothstep(k + 0.02, k + 0.08, age))
	_head.position = Vector3(0, -0.075 + _up + 0.008 * sin(_t * 1.4), 0)
	_head.rotation = Vector3(-0.05 - 0.45 * bite - 0.25 * (_up - 0.0) , _yaw, 0.03 * sin(_t * 0.9))
	_jaw.rotation.x = bite * 0.75


func _sound(file: String, db: float, pitch: float) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/%s.wav" % file)
	a.volume_db = db
	a.pitch_scale = pitch
	a.max_distance = 18.0
	a.bus = &"Effects"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
