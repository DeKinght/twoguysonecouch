extends Node3D
## Sprawdzian emotek na prawdziwym graczu: czas trwania, dłonie i stopy nad podłogą, brak szarpnięć, reakcja klienta, przerwanie ruchem.
## godot --headless --path . --audio-driver Dummy --fixed-fps 60 res://tools/preview/emote_check.tscn [-- id ...]

const BONES: Array[String] = ["Foot.L", "Foot.R", "Hand.L", "Hand.R", "Head"]
const MAX_STEP: float = 0.1   ## najdalej na klatkę [m]


class Watch extends Node:
	var got: Array[String] = []

	func on_emote(_player: Player, id: String) -> void:
		got.append(id)


func _ready() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	ground.add_child(shape)
	add_child(ground)
	ground.position.y = -0.5
	var watch := Watch.new()
	watch.add_to_group("emote_watch")
	add_child(watch)
	var player: Player = load("res://scenes/player/player.tscn").instantiate()
	player.name = "1"
	add_child(player)
	player.global_position = Vector3(0, 0.1, 0)
	for i in 60:
		await get_tree().physics_frame
	var m: CharacterModel = player.get_model()
	var ids: PackedStringArray = OS.get_cmdline_user_args()
	var ok: bool = true
	for e: Dictionary in Emotes.LIST:
		var id: String = e["id"]
		if not ids.is_empty() and not id in ids:
			continue
		player.request_emote(id)
		var t: float = 0.0
		var low: float = 9.0
		var step: float = 0.0
		var when: String = ""
		var last: Dictionary = {}
		while player.emotes.is_playing() and t < 15.0:
			await get_tree().process_frame
			t += get_process_delta_time()
			for bone: String in BONES:
				var at: Vector3 = m.global_transform.affine_inverse() * m.bone_transform(m.bone_name(bone), false).origin
				low = minf(low, at.y)
				if last.has(bone):
					var far: float = at.distance_to(last[bone])
					if far > step:
						step = far
						when = "%s w %.2f s" % [bone, t]
				last[bone] = at
		var heard: bool = not watch.got.is_empty() and watch.got.back() == id
		var good: bool = absf(t - float(WorkerEmotes.LENGTHS[id])) < 0.3 and low > 0.03 and step < MAX_STEP and heard
		ok = ok and good
		print("%s %-6s %5.2f s, najniżej %.3f m, największy krok na klatkę %.3f m (%s)" % ["OK  " if good else "ŹLE ", id, t, low, step, when])
		for i in 20:
			await get_tree().process_frame
	player.request_emote("wave")
	for i in 40:
		await get_tree().physics_frame
	Input.action_press("move_forward")
	for i in 40:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	var stopped: bool = not player.emotes.is_playing() and m.motion.emote == ""
	print("OK   ruch przerywa emotkę" if stopped else "ŹLE  ruch nie przerwał emotki")
	for i in 90:
		await get_tree().process_frame
	var flat: bool = true
	for bone: String in ["Spine", "Chest", "Head"]:
		flat = flat and m.skeleton.get_bone_pose_scale(m.skeleton.find_bone(m.bone_name(bone))).distance_to(Vector3.ONE) < 0.005
	print("OK   brzuch i głowa wracają do swoich rozmiarów" if flat else "ŹLE  brzuch albo głowa zostały rozciągnięte")
	print("WYNIK: ", "OK" if ok and stopped and flat else "BŁĄD")
	get_tree().quit()
