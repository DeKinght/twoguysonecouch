class_name GymGuest
extends FrozenWorker
## Stali bywalcy siłowni: biegacz na bieżni (kto - z numeru zlecenia), trenerka Wanda w ringu i pan w saunie, który wszedł we wtorek.
## Przód = -Z, stopy w (0, 0, 0). Bez kolizji, ruszają się tylko, gdy ktoś jest blisko.

const FAR: float = 24.0
const CLIPS_OF: Dictionary = {
	"biegacz": ["Running"],
	"trenerka": ["Talk_Passionately", "Angry_Stomp", "Stand_Talking_Angry", "Talk_with_Hands_Open", "Listening_Gesture"],
	"sauna": ["Idle_3", "Listening_Gesture"]}
const HOLD: float = 3.4
const MOOD_OF: Dictionary = {"biegacz": Vector3(-0.6, 0.55, 0.35), "sauna": Vector3(0.25, 0.3, 0.0)}   ## zasapany i błogi
const RUNNERS: Array = [0, 1, 3, 4, 5, 6, 7]   ## wszyscy poza babcią - ona trenuje

@export_enum("biegacz", "trenerka", "sauna") var role: String = "biegacz"

var _anim: AnimationPlayer
var _model: Node3D
var _left: float = 0.0
var _step: int = 0


func pick(value: int) -> void:
	key = value
	if not is_inside_tree():
		return
	for child in get_children():
		child.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, role])
	var kind: int = {"trenerka": 2, "sauna": 3}.get(role, RUNNERS[rng.randi() % RUNNERS.size()])
	if role == "trenerka":
		kind = HouseGuest.granny(self, key)
	_passerby(kind, rng.randi() % 1000, "Idle_3", 1.0)
	_model = get_child(get_child_count() - 1)
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	_left = 0.0
	var face := GuestFace.join(self, _model, _anim, CLIPS_OF[role])
	if role != "trenerka":
		face.base = MOOD_OF[role]
	face.heavy = 0.4 if role == "sauna" else 0.0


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


func _next() -> void:
	var clips: Array = CLIPS_OF[role]
	if clips.size() > 1:
		_step = (_step + 1 + randi() % (clips.size() - 1)) % clips.size()
	var clip: String = clips[_step]
	if not _anim.has_animation(clip):
		clip = "Walking" if role == "biegacz" and _anim.has_animation("Walking") else "Idle_3"
	_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_anim.play(clip, 0.25, 0.5 if role == "sauna" else 1.0)
	_left = HOLD * randf_range(0.7, 1.4) if clips.size() > 1 else INF
