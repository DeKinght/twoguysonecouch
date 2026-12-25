class_name HouseGuest
extends FrozenWorker
## Postać, która została w domu po właścicielach (willa i następne): kto z listy `kinds` - z numeru zlecenia, animacje na zmianę z `clips`.
## Przód = -Z, stopy w (0, 0, 0). Bez kolizji; rusza się tylko, gdy ktoś jest blisko. Rozmowa to zabawka (HouseToy) obok.

const FAR: float = 26.0

@export var kinds: PackedInt32Array = [0]           ## numery z Pedestrian.VARIANTS
@export var clips: PackedStringArray = ["Idle_3"]
@export var hold: float = 4.0                        ## tyle trwa jeden gest [s]
@export var pace: float = 1.0

var _anim: AnimationPlayer
var _left: float = 0.0
var _step: int = 0


func pick(value: int) -> void:
	key = value
	if not is_inside_tree():
		return
	for child in get_children():
		child.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, String(name)])
	_passerby(kinds[rng.randi() % kinds.size()], rng.randi() % 1000, "Idle_3", 1.0)
	_anim = get_child(get_child_count() - 1).find_children("*", "AnimationPlayer", true, false)[0]
	_left = 0.0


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
	if clips.size() > 1:
		_step = (_step + 1 + randi() % (clips.size() - 1)) % clips.size()
	var clip: String = clips[_step]
	if not _anim.has_animation(clip):
		clip = "Idle_3"
	_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_anim.play(clip, 0.25, pace)
	_left = hold * randf_range(0.7, 1.4) if clips.size() > 1 else INF
