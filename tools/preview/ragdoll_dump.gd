extends Node3D
## Upadki prawdziwego gracza: zapisuje pozy kości (dla mesh_check.py i leg_check.py) i mierzy zgięcia stawów oraz wchodzenie w podłogę.
## godot --headless --path . --audio-driver Dummy --fixed-fps 60 res://tools/preview/ragdoll_dump.tscn -- <plik.json> [nazwa ...]

const RATE: int = 10
## nazwa -> [prędkość przed upadkiem, impuls, wysokość trafienia, wysokość startu, przeszkoda]
const FALLS: Dictionary = {
	"przod": [Vector3.ZERO, Vector3(0, 1, -4.5), 1.0, 0.0, ""],
	"tyl": [Vector3.ZERO, Vector3(0, 1, 4.5), 1.0, 0.0, ""],
	"lewo": [Vector3.ZERO, Vector3(-4.5, 1, 0), 1.0, 0.0, ""],
	"prawo": [Vector3.ZERO, Vector3(4.5, 1, 0), 1.0, 0.0, ""],
	"podciecie": [Vector3(0, 0, -4), Vector3(0, 1, 3.5), 0.15, 0.0, ""],
	"sprint": [Vector3(0, 0, -8), Vector3(0, 1.5, -2), -1.0, 0.0, ""],
	"wir": [Vector3(6, 0, -3), Vector3(-3, 3, 3), 1.2, 0.0, ""],
	"wysokosc": [Vector3(0, 0, -3), Vector3(1, 0, -2), -1.0, 3.0, ""],
	"schody": [Vector3(0, 0, -4), Vector3(0, 1, -3), 1.0, 2.1, "schody"],
	"sciana": [Vector3(0, 0, -7), Vector3(0, 1, -4), 1.0, 0.0, "sciana"],
	"ciagniety": [Vector3.ZERO, Vector3(0, 1, 3), 1.0, 0.0, "reka"],
	"za_noge": [Vector3.ZERO, Vector3(2, 1, 3), 1.0, 0.0, "noga"],
}

var _out: Dictionary = {"bones": [], "poses": {}, "floor": {}}
var _props: Node3D
var _row: PackedFloat32Array = []
var _model: CharacterModel


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var file: String = args.pop_front()
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80), self)
	seed(5)
	for n: String in (args if not args.is_empty() else FALLS.keys()):
		await _fall(n)
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(JSON.stringify(_out))
	f.close()
	print("KONIEC")
	get_tree().quit()


func _box(at: Vector3, size: Vector3, parent: Node) -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = size
	b.add_child(c)
	parent.add_child(b)
	b.position = at


func _fall(n: String) -> void:
	var d: Array = FALLS[n]
	_props = Node3D.new()
	add_child(_props)
	if d[4] == "schody":
		for i in 12:
			_box(Vector3(0, 2.1 - 0.175 * i - 1.0, -0.5 - 0.28 * i), Vector3(3, 2.0, 0.28), _props)
		_box(Vector3(0, 1.1, 1.0), Vector3(3, 2.0, 2.74), _props)
	elif d[4] == "sciana":
		_box(Vector3(0, 1.5, -1.6), Vector3(6, 3, 0.4), _props)
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.name = "1"
	add_child(p)
	p.global_position = Vector3(0, float(d[3]) + 0.05, 0)
	_model = p.get_model()
	_model.skeleton.skeleton_updated.connect(_grab)
	for i in 20:
		p.velocity = d[0]
		await get_tree().physics_frame
		p.global_position = Vector3(0, float(d[3]) + 0.05, 0)
	p.velocity = d[0]
	p.knock_down(d[1], 3.5, d[2])
	if _out["bones"].is_empty():
		for b in _model.skeleton.get_bone_count():
			_out["bones"].append(_model.skeleton.get_bone_name(b))
	var poses: Array = []
	var ground: Array = []
	for i in 270:   # 3,5 s leżenia i wstawanie
		await get_tree().physics_frame
		var rag: Ragdoll = _model.ragdoll
		if d[4] in ["reka", "noga"] and i > 60 and i < 200 and rag.is_simulating():
			var part: String = "lower_arm_r" if d[4] == "reka" else "lower_leg_l"
			rag.apply_hold(part, Vector3(0, 0.1, 0), Vector3(0.03 * (i - 60), 0.9, 1.0), 900.0, 60.0, 700.0)
		if i % (60 / RATE) == 0 and not _row.is_empty():
			poses.append(Array(_row).map(func(x: float) -> float: return snappedf(x, 0.00001)))
			var t: Transform3D = _model.skeleton.global_transform
			ground.append([t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y])
	_out["poses"][n] = poses
	_out["floor"][n] = ground
	p.free()
	_props.free()
	_row = []
	await get_tree().physics_frame


func _grab() -> void:
	_row = []
	for b in _model.skeleton.get_bone_count():
		var t: Transform3D = _model.skeleton.get_bone_global_pose(b)
		for v: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]:
			_row.append_array([v.x, v.y, v.z])
