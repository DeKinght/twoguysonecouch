class_name TurningHead
extends Area3D
## Głowa, która wodzi za graczem i kłapie, gdy się ją zagadnie: hrabia przy biurku (dwór), pies na kasie (zoologiczny) i podobni.
## Tułów stoi w domu jako zwykły rekwizyt. Szyja w (0, 0, 0), twarz = +Z. Patrzenie liczy każdy u siebie, rozmowę widzą wszyscy.

@export var head: PackedScene
@export var jaw: PackedScene
@export var jaw_at: Vector3 = Vector3(0, 0.10, 0)
@export var text: String = "Zagadaj"
@export var say: PackedStringArray
@export var sound: String = "items/klapka"
@export var pitch: float = 1.5
@export var box: Vector3 = Vector3(0.52, 0.72, 0.42)
@export var box_at: Vector3 = Vector3(0, -0.10, 0)
@export var near: float = 6.5             ## z tej odległości zauważa gracza [m]
@export var limit: float = 1.15           ## tyle najdalej skręca głowę [rad]
@export var idle: Vector2 = Vector2(0.10, 0.22)   ## gdy nikogo nie ma: kołysanie na boki i pochylenie [rad]
@export var chew: float = 0.32            ## rozwarcie szczęki [rad]
@export var talk_time: float = 2.6

var talk: float = 0.0
var _head: Node3D
var _jaw: Node3D
var _t: float = 0.0
var _look := Vector2.ZERO                 ## (w bok, w dół) [rad]


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box
	cs.shape = shape
	cs.position = box_at
	add_child(cs)
	_t = float(hash(String(name)) % 100)
	_head = _part(head, self)
	if jaw != null:
		_jaw = _part(jaw, _head)
		_jaw.position = jaw_at


func _part(scene: PackedScene, to: Node3D) -> Node3D:
	var n: Node3D = scene.instantiate()
	to.add_child(n)
	WalkinShell.dress(n)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 26.0
	return n


func interact_text() -> String:
	return "" if talk > 0.0 or say.is_empty() else text


func interact() -> void:
	if interact_text() == "":
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_talk(randi() & 0xFFFF)
	else:
		_rpc_talk.rpc(randi() & 0xFFFF)


@rpc("any_peer", "call_local", "reliable")
func _rpc_talk(roll: int) -> void:
	talk = talk_time
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/%s.wav" % sound)
	a.pitch_scale = pitch
	a.max_distance = 16.0
	a.bus = &"Effects"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
	get_tree().call_group("live", "react", "toy")
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 7.0:
		await get_tree().create_timer(0.4).timeout
		get_tree().call_group("hud", "show_alert", say[roll % say.size()], "CartoonPanel")


func _process(delta: float) -> void:
	_t += delta
	talk = maxf(talk - delta, 0.0)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > 18.0:
		return
	var want := Vector2(idle.x * sin(_t * 0.5), idle.y)
	var to: Vector3 = global_basis.inverse() * (cam.global_position - global_position)
	if to.length() < near:
		want = Vector2(clampf(atan2(to.x, to.z), -limit, limit), clampf(-atan2(to.y - 0.1, Vector2(to.x, to.z).length()), -0.35, 0.35))
	_look = _look.lerp(want, clampf(delta * 3.0, 0.0, 1.0))
	var chat: float = minf(talk * 3.0, 1.0)
	_head.rotation = Vector3(_look.y + 0.05 * sin(_t * 9.0) * chat, _look.x, 0.10 * sin(_t * 1.1) + 0.07 * sin(_t * 7.0) * chat)
	if _jaw != null:
		_jaw.rotation.x = chat * chew * absf(sin(_t * 13.0))
