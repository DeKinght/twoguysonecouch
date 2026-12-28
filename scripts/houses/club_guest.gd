class_name ClubGuest
extends FrozenWorker
## Niedobitki z klubu: bramkarz przy wejściu, didżej (gra dalej, nawet gdy zabierzecie mu konsolę) i Mark, który tańczy od 1998.
## Przód = -Z, stopy w (0, 0, 0). Bez kolizji - tylko stoją, kiwają się i tańczą w rytm DiscoLights.

const FAR: float = 24.0
const CLIPS_OF: Dictionary = {
	"bramkarz": ["Idle_3", "Idle_3", "Listening_Gesture"],
	"didzej": ["Listening_Gesture", "Talk_with_Hands_Open", "Talk_with_Left_Hand_on_Hip"],
	"mark": ["Angry_Stomp", "Talk_Passionately", "Talk_with_Hands_Open", "Walking", "Angry_Stomp"]}
const HOLD_OF: Dictionary = {"bramkarz": 7.0, "didzej": 5.0, "mark": 2.9}
const MOOD_OF: Dictionary = {"bramkarz": Vector3(-0.5, -0.6, 0.15), "didzej": Vector3(0.6, 0.1, 0.35), "mark": Vector3(1.0, 0.35, 0.4)}
const BOUNCE_OF: Dictionary = {"bramkarz": 0.0, "didzej": 0.03, "mark": 0.075}

@export_enum("bramkarz", "didzej", "mark") var role: String = "mark"

var _anim: AnimationPlayer
var _model: Node3D
var _left: float = 0.0
var _turn: float = 0.0
var _step: int = 0


func pick(value: int) -> void:
	key = value
	if not is_inside_tree():
		return
	for child in get_children():
		child.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, role])
	var kind: int = {"bramkarz": 1, "didzej": 0}.get(role, Pedestrian.housed(rng.randi()))
	_passerby(kind, rng.randi() % 1000, "Idle_3", 1.0)
	_model = get_child(get_child_count() - 1)
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	_left = 0.0
	var face := GuestFace.join(self, _model, _anim, [])
	face.base = MOOD_OF[role]
	face.steady = role != "bramkarz"
	if role == "mark":
		add_to_group("dancers")
	elif role == "didzej":
		_headphones()


func _process(delta: float) -> void:
	if _anim == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var near: bool = cam != null and cam.global_position.distance_to(global_position) < FAR
	_anim.active = near
	if not near:
		return
	_left -= delta
	if _left <= 0.0:
		_next()
	var beat: float = DiscoLights.beat()
	var up: float = BOUNCE_OF[role]
	_model.position.y = up * absf(sin(PI * beat))
	if role == "mark":
		_model.rotation.y = lerp_angle(_model.rotation.y, PI + _turn, clampf(delta * 4.0, 0.0, 1.0))
	elif role == "didzej":
		_model.rotation.z = 0.05 * sin(PI * beat)


func _next() -> void:
	var clips: Array = CLIPS_OF[role]
	_step = (_step + 1 + randi() % (clips.size() - 1)) % clips.size()
	var clip: String = clips[_step]
	if not _anim.has_animation(clip):
		clip = "Idle_3"
	_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_anim.play(clip, 0.25, 1.35 if role == "mark" else 1.0)
	_left = HOLD_OF[role] * randf_range(0.7, 1.4)
	_turn = wrapf(_turn + randf_range(-2.2, 2.2), -PI, PI)


## Słuchawki na głowie: pałąk i dwie muszle.
func _headphones() -> void:
	var sk: Skeleton3D = _model.find_children("*", "Skeleton3D", true, false)[0]
	var bone: int = -1
	for i in sk.get_bone_count():
		if sk.get_bone_name(i).ends_with("Head"):
			bone = i
	if bone < 0:
		return
	var at := BoneAttachment3D.new()
	at.bone_name = sk.get_bone_name(bone)
	sk.add_child(at)
	var set_ := (load("res://assets/models/zlecenia/zab_sluchawki.glb") as PackedScene).instantiate() as Node3D
	at.add_child(set_)
	WalkinShell.dress(set_)
	var k: float = 1.0 / maxf(at.global_basis.get_scale().x, 0.0001)
	set_.scale = Vector3.ONE * k
	set_.position = Vector3(0, 0.17, 0.02) * k
