class_name HamsterMetro
extends Area3D
## Chomikowe metro: kurierzy biegają tunelami pod sufitem sklepu zoologicznego. [użyj] na stacji dosypuje kawy i przez chwilę
## pędzą trzy razy szybciej. Trasa `path` w układzie domu; stacja (pole do celowania) = ten węzeł. Ozdoba, każdy liczy u siebie.

const TURBO: float = 7.0
const FAR: float = 24.0
const SAY: Array = ["The hamsters got coffee. Now they have their own hedge fund.", "Line M1, next stop, Food. All the other stops too.", "Hank broke the lap record. Hank doesn't know it's a lap.", "Delay, zero. The national railroad wants an interview.", "A courier delivered some seeds. To himself."]

@export var model: PackedScene
@export var path: PackedVector3Array
@export var count: int = 5
@export var speed: float = 0.55
@export var drop: float = 0.115           ## oś tunelu -> łapki

var turbo: float = 0.0
var _runners: Array[Node3D] = []
var _at: PackedFloat32Array
var _long: float = 0.0
var _legs: PackedFloat32Array             ## długości odcinków narastająco
var _pace: float = 1.0


func _ready() -> void:
	collision_layer = Door.INTERACT_LAYER
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.56, 0.62, 0.56)
	cs.shape = box
	add_child(cs)
	_legs.append(0.0)
	for i in path.size() - 1:
		_long += path[i].distance_to(path[i + 1])
		_legs.append(_long)
	var track := Node3D.new()   # układ domu, w nim jest trasa
	track.transform = transform.affine_inverse()
	add_child(track)
	for i in count:
		var r: Node3D = model.instantiate()
		track.add_child(r)
		WalkinShell.dress(r)
		for mi: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = FAR
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_runners.append(r)
		_at.append(_long * i / count)


func interact_text() -> String:
	return "" if turbo > 0.0 else "Pour the hamsters some coffee"


func interact() -> void:
	if turbo > 0.0:
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_coffee(randi() & 0xFFFF)
	else:
		_rpc_coffee.rpc(randi() & 0xFFFF)


@rpc("any_peer", "call_local", "reliable")
func _rpc_coffee(roll: int) -> void:
	turbo = TURBO
	var a := AudioStreamPlayer3D.new()
	a.stream = load("res://assets/audio/domy/kolowrotek.wav")
	a.pitch_scale = 1.35
	a.max_distance = 20.0
	a.bus = &"Effects"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()
	get_tree().call_group("live", "react", "toy")
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	if me == null or me.global_position.distance_to(global_position) < 9.0:
		await get_tree().create_timer(0.5).timeout
		get_tree().call_group("hud", "show_alert", SAY[roll % SAY.size()], "CartoonPanel")


## Punkt i kierunek na trasie (w obie strony: na końcu zawracają).
func _spot(d: float) -> Array:
	var back: bool = d > _long
	var q: float = 2.0 * _long - d if back else d
	var i: int = 1
	while i < _legs.size() - 1 and _legs[i] < q:
		i += 1
	var dir: Vector3 = (path[i] - path[i - 1]).normalized()
	return [path[i - 1] + dir * (q - _legs[i - 1]), -dir if back else dir]


func _process(delta: float) -> void:
	turbo = maxf(turbo - delta, 0.0)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or _long <= 0.0 or cam.global_position.distance_to(global_position) > FAR:
		return
	_pace = lerpf(_pace, 3.4 if turbo > 0.0 else 1.0, clampf(delta * 3.0, 0.0, 1.0))
	for i in _runners.size():
		_at[i] = fposmod(_at[i] + delta * speed * _pace * (0.85 + 0.09 * i), 2.0 * _long)
		var s: Array = _spot(_at[i])
		var dir: Vector3 = s[1]
		var step: float = _at[i] * 22.0
		var up := Vector3.UP if absf(dir.y) < 0.9 else get_parent_node_3d().global_basis.z
		var want := Basis.looking_at(-dir, up)
		_runners[i].basis = Basis(_runners[i].basis.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), clampf(delta * 10.0, 0.0, 1.0))) * Basis(Vector3.FORWARD, 0.10 * sin(step * 0.5))
		_runners[i].position = (s[0] as Vector3) - _runners[i].basis.y * (drop - 0.012 * absf(sin(step)))
