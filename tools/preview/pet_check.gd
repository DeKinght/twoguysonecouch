extends Node3D
## Zwierzyniec: klatka puszcza od uderzenia, lokator ucieka i daje się złapać, akwarium się wylewa.
## godot --headless --path . --fixed-fps 60 res://tools/preview/pet_check.tscn [-- zdjecie.png]

const ROOM := 8.0  # połowa pokoju testowego

var player: Player
var bad: int = 0
var photo: String = ""


func _ready() -> void:
	seed(4)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	photo = args[0] if args.size() > 0 else ""
	_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	for s: float in [-1.0, 1.0]:
		_box(Vector3(s * ROOM, 1, 0), Vector3(0.3, 2, ROOM * 2.0))
		_box(Vector3(0, 1, s * ROOM), Vector3(ROOM * 2.0, 2, 0.3))
	player = load("res://scenes/player/player.tscn").instantiate()
	player.name = "1"
	add_child(player)
	if photo != "":
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, 30, 0)
		sun.shadow_enabled = true
		add_child(sun)
	for kind: String in ["m_chomik", "m_papuga", "m_waz"]:
		await _cage(kind)
	for kind: String in ["m_akwarium_xl", "m_kula"]:
		await _tank(kind)
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY %d" % bad)
	get_tree().quit(bad)


func _cage(kind: String) -> void:
	player.global_position = Vector3(5, 0.05, 5)
	var item: Grabbable = _spawn(kind)
	await _wait(2.0)
	var price: float = item.value
	_check("%s: nietknięta stoi zamknięta" % kind, not item.is_empty_cage())
	item.touched = true
	for i in 60:  # niesiona spokojnie
		item.linear_velocity = Vector3(sin(i * 0.05) * 1.5, 0.3 if i < 30 else -0.2, 0)
		await get_tree().physics_frame
	_check("spokojne niesienie nie otwiera", not item.is_empty_cage())
	item.global_position.y = 1.6
	item.linear_velocity = Vector3(0, -3.0, 0)
	await _wait(1.0)
	_check("upadek z 1,6 m otwiera, koszt %.0f z %.0f" % [price - item.value, price], item.is_empty_cage() and item.value < price)
	await _wait(2.0)
	var from: Vector3 = item.global_position
	var where := Vector3(item.odd_state.y, item.odd_state.z, item.odd_state.w)
	_check("uciekinier jest %.1f m od klatki, na podłodze (y %.2f)" % [where.distance_to(from), where.y], where.distance_to(from) > 0.4 and absf(where.y) < 0.05)
	await _shot(kind, where + Vector3(0.7, 0.55, 1.1), where + Vector3(0, 0.25, 0))
	var time: float = 0.0
	var out: bool = false
	while item.is_empty_cage() and time < 60.0:
		where = Vector3(item.odd_state.y, item.odd_state.z, item.odd_state.w)
		out = out or absf(where.x) > ROOM or absf(where.z) > ROOM
		var step: Vector3 = where - player.global_position
		step.y = 0.0
		player.global_position += step.limit_length(5.8 / 60.0)
		player.global_position.y = 0.05  # przestawiany gracz wspinałby się po ścianie
		time += 1.0 / 60.0
		await get_tree().physics_frame
	_check("biegnący gracz łapie po %.1f s" % time, time > 0.3 and time < 40.0)
	_check("ściany trzymają", not out)
	await _wait(1.0)
	_check("wrócił do klatki", not item.is_empty_cage() and (item.get_node("Model") as Node3D).visible)
	item.queue_free()
	await _wait(0.2)


func _tank(kind: String) -> void:
	player.global_position = Vector3(5, 0.05, 5)
	var item: Grabbable = _spawn(kind)
	await _wait(1.5)
	var price: float = item.value
	item.freeze = true
	item.rotation_degrees.x = 10.0
	await _wait(2.0)
	_check("%s: 10 stopni nic nie wylewa" % kind, item.odd_state.x == 0.0)
	item.rotation_degrees.x = 40.0
	await _wait(3.0)
	var gone: float = item.odd_state.x
	_check("40 stopni przez 3 s: ubyło %.0f%% wody, %.0f z %.0f zł" % [gone * 100.0, price - item.value, price], gone > 0.3 and gone < 0.8 and item.value < price)
	item.rotation_degrees.x = 0.0
	await _wait(0.5)
	await _shot(kind, item.global_position + Vector3(0.7, 0.5, 1.5), item.global_position)
	item.rotation_degrees.x = 80.0
	await _wait(6.0)
	_check("wywrócone: puste, zostało %.0f zł" % item.value, item.odd_state.x > 0.99 and item.value > price * 0.45 and item.value < price * 0.55)
	item.queue_free()
	await _wait(0.2)


func _spawn(kind: String) -> Grabbable:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var roll: Dictionary = ItemCatalog.roll_item(kind, rng)
	var item := Grabbable.new()
	item.model = load(ItemCatalog.model_path(roll["model"]))
	item.model_scale = ItemCatalog.model_scale(roll["model"])
	item.mass = roll["mass"]
	item.value = roll["value"]
	item.durability = 100000.0
	item.syncs_odd = true
	add_child(item)
	var odd := ItemQuirk.new()
	odd.kind = ItemCatalog.quirk(kind)
	item.add_child(odd)
	item.global_position = Vector3(0, item.size.y * 0.5 + 0.02, 0)
	return item


func _shot(tag: String, eye: Vector3, look: Vector3) -> void:
	if photo == "":
		return
	var cam := Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(eye, look)
	cam.make_current()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(photo.replace(".png", "_%s.png" % tag))
	cam.queue_free()


func _box(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	if photo != "":
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		mi.mesh = mesh
		body.add_child(mi)
	add_child(body)
	body.global_position = at


func _wait(time: float) -> void:
	for i in int(time * 60.0):
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print("%s  %s" % ["ok " if ok else "ZLE", text])
	if not ok:
		bad += 1
