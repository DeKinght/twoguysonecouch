class_name FrozenWorker
extends Node3D
## Ktoś zamrożony w bryle lodu (chłodnia): robotnik albo przechodzień, zatrzymany w pół ruchu. Przód = -Z, stopy w (0, 0, 0).
## Kto i w jakiej pozie - losuje się z numeru zlecenia (JobHouse.spawn_items -> pick), więc wszyscy gracze widzą to samo.

const SELF_CHANCE: float = 0.25          ## robotnik zamiast przechodnia
## Emotki robotnika: [nazwa, chwila zamarznięcia s].
const EMOTES: Array = [["wave", 1.2], ["dance", 2.3], ["nose", 1.6], ["boss", 1.5], ["pee", 1.8], ["cash", 1.6]]
## Gesty przechodniów: [animacja, od, do s].
const CLIPS: Array = [["Phone_Conversation", 0.8, 3.0], ["Angry_Stomp", 0.4, 1.4], ["Talk_Passionately", 0.6, 3.0], ["Talk_with_Right_Hand_Open", 0.6, 2.0],
	["Stand_Talking_Angry", 0.6, 2.5], ["Listening_Gesture", 0.6, 2.0], ["Talk_with_Left_Hand_on_Hip", 0.6, 2.0], ["Running", 0.1, 0.5]]

var key: int = 0
var who: String = ""                     ## nazwa modelu (podgląd, test)


func _ready() -> void:
	pick(key)


## Losuje postać i pozę z ziarna.
func pick(value: int) -> void:
	key = value
	if not is_inside_tree():
		return
	for child in get_children():
		child.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, "lod"])
	if rng.randf() < SELF_CHANCE:
		var pose: Array = EMOTES[rng.randi() % EMOTES.size()]
		_worker(pose[0], pose[1])
	else:
		var clip: Array = CLIPS[rng.randi() % CLIPS.size()]
		var kind: int = rng.randi() % Pedestrian.VARIANTS.size()
		_passerby(kind, rng.randi() % 1000, clip[0], rng.randf_range(clip[1], clip[2]))
		if clip[0] == SelfiePhone.CALL:
			GuestHands.attach(get_child(get_child_count() - 1), kind)


func _worker(emote: String, moment: float) -> void:
	who = "robotnik"
	var man := CharacterModel.new()
	add_child(man)
	man.setup(0)
	LampGate.mark(self)
	man.update_state(0.0, 0.0, true, false, false, false)
	man.play_emote(emote)
	for i in int(moment / 0.05):
		man.motion.advance(0.05)
	for i in 3:                          # pozę nakłada szkielet dopiero w klatce
		await get_tree().process_frame
		if not is_instance_valid(man) or man.is_queued_for_deletion() or not is_inside_tree():
			return
		man.motion.seek_emote(moment)
	man.process_mode = Node.PROCESS_MODE_DISABLED


func _passerby(kind: int, look: int, clip: String, moment: float) -> void:
	var info: Dictionary = Pedestrian.VARIANTS[kind]
	who = info["name"]
	var model: Node3D = (load(info["scene"]) as PackedScene).instantiate()
	add_child(model)
	model.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * Pedestrian.SCALE), Vector3.ZERO)
	PedLook.apply(model, kind, look)
	LampGate.mark(self)
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	if not player.has_animation(clip):
		clip = "Idle_3"
	player.play(clip)
	player.seek(moment, true)
	player.pause()
