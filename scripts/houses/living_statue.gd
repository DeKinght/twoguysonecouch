class_name LivingStatue
extends FrozenWorker
## „Tourist, Lost” z galerii: hiperrealistyczna rzeźba przechodnia. Kto to - z numeru zlecenia, jak w chłodni. Gdy gracz nie patrzy,
## rzeźba zmienia pozę (każdy widzi swoją - i o to się potem kłócą). Przód = -Z, stopy w (0, 0, 0).

const HOLD: Vector2 = Vector2(4.0, 9.0)   ## tyle co najmniej stoi w jednej pozie [s]
const UNSEEN: float = 0.6
const POSES: Array = [["Idle_3", 0.5, 2.0], ["Phone_Conversation", 0.8, 3.0], ["Listening_Gesture", 0.6, 2.0], ["Talk_with_Left_Hand_on_Hip", 0.6, 2.0],
	["Talk_Passionately", 0.6, 3.0], ["Angry_Stomp", 0.4, 1.4], ["Talk_with_Right_Hand_Open", 0.6, 2.0]]

var _anim: AnimationPlayer
var _wait: float = 5.0
var _hidden: float = 0.0
var _pose: int = 0


func pick(value: int) -> void:
	key = value
	if not is_inside_tree():
		return
	for child in get_children():
		child.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, "posag"])
	var kind: int = rng.randi() % Pedestrian.VARIANTS.size()
	_passerby(kind, rng.randi() % 1000, "Idle_3", 1.0)
	var model: Node3D = get_child(get_child_count() - 1)
	_anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	GuestHands.attach(model, kind)


func _process(delta: float) -> void:
	if _anim == null:
		return
	_wait -= delta
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position) > 16.0:
		return
	_hidden = 0.0 if _seen(cam) else _hidden + delta
	if _wait <= 0.0 and _hidden > UNSEEN:
		_change()


func _seen(cam: Camera3D) -> bool:
	for up: float in [0.1, 0.8, 1.4]:
		if cam.is_position_in_frustum(global_position + Vector3.UP * up):
			return true
	return false


func _change() -> void:
	_wait = randf_range(HOLD.x, HOLD.y)
	_pose = (_pose + 1 + randi() % (POSES.size() - 1)) % POSES.size()
	var p: Array = POSES[_pose]
	if not _anim.has_animation(p[0]):
		return
	_anim.play(p[0])
	_anim.seek(randf_range(p[1], p[2]), true)
	_anim.pause()
	rotation.y += randf_range(-0.35, 0.35)
