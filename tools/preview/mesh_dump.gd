extends "res://tools/preview/anim_check.gd"
## Zapisuje pozy wszystkich kości w każdej animacji, geście, odruchu i emotce. Odkształcenie siatki liczy z tego mesh_check.py.
## godot --headless --path . res://tools/preview/mesh_dump.tscn -- <plik.json> [nazwa ...]

const RATE: int = 15   ## próbek na sekundę
const MOVES: Dictionary = {"bok": Vector3(3.5, 0, 0), "tyl": Vector3(0, 0, 3.0), "skos": Vector3(-2.9, 0, -2.9), "spad": Vector3(0, -8, -1)}

var _out: Dictionary = {"bones": [], "poses": {}}


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var file: String = args.pop_front()
	var names: Array = STATES.keys() + MOVES.keys() + ["zamach", "sprzet", "karton"] + WorkerMotion.ACTS.keys() + WorkerMotion.FIDGETS.keys()
	for id: String in WorkerEmotes.LENGTHS:
		names.append("emote_" + id)
	for n: String in (args if not args.is_empty() else names):
		_record(n)
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(JSON.stringify(_out))
	f.close()
	print("KONIEC")
	get_tree().quit()


func _record(n: String) -> void:
	var m: CharacterModel = _model(n if STATES.has(n) else "idle")
	var mo: WorkerMotion = m.motion
	m.guided = true
	mo._fidget_wait = 999.0
	if n == "karton":
		var box := Node3D.new()
		m.add_child(box)
		box.position = Vector3(0, 0.75, -0.62)
		mo.item = box
		mo.item_size = Vector3(0.45, 0.4, 0.4)
		mo.load_kg = 12.0
	mo.windup = 1.0 if n == "zamach" else 0.0
	mo.gear_in_hand = n == "sprzet"
	var length: float = 1.4
	for i in 60:
		_pose_step(m, n)
	if WorkerMotion.ACTS.has(n):
		length = WorkerMotion.ACTS[n]
		mo.act(n)
	elif WorkerMotion.FIDGETS.has(n):
		length = WorkerMotion.FIDGETS[n]
		mo.fidget(n)
	elif n.begins_with("emote_"):
		var id: String = n.trim_prefix("emote_")
		length = float(WorkerEmotes.LENGTHS[id]) + 0.3
		m.play_emote(id)
	if _out["bones"].is_empty():
		for b in m.skeleton.get_bone_count():
			_out["bones"].append(m.skeleton.get_bone_name(b))
	var poses: Array = []
	for i in int(length * 60.0):
		_pose_step(m, n)
		if i % (60 / RATE) == 0:
			m.skeleton.force_update_all_bone_transforms()
			var row: PackedFloat32Array = []
			for b in m.skeleton.get_bone_count():
				var t: Transform3D = m.skeleton.get_bone_global_pose(b)
				for v: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
					row.append_array([v.x, v.y, v.z])
			poses.append(Array(row).map(func(x: float) -> float: return snappedf(x, 0.00001)))
	_out["poses"][n] = poses
	m.free()


func _pose_step(m: CharacterModel, n: String) -> void:
	if STATES.has(n):
		_set_state(m, n)
	else:
		var v: Vector3 = MOVES.get(n, Vector3.ZERO)
		m.motion.velocity = v
		m.update_state(v.length() if n != "spad" else 0.0, 0.0, n != "spad", false, n in ["karton", "zamach"], false)
	_step(m, 1.0 / 60.0)
