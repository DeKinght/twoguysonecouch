extends Node
## Wysiadanie tuż przy ścianie, w ciasnym garażu i z przewróconego pojazdu: gracz nie ląduje za ścianą, w ścianie ani pod ziemią.
## godot --headless --path . --audio-driver Dummy --fixed-fps 60 res://tools/preview/exit_check.tscn

const FLOOR_Y: float = 60.0
const PLACES: Dictionary = {"wolne miejsce": "", "ściana od kierowcy": "L", "ściana od pasażera": "R", "ściany po bokach": "LR",
		"dosunięty do ściany": "l", "dosunięty drugą stroną": "r", "ciasny garaż": "lrfb", "na boku": "tL", "na drugim boku": "tR", "na dachu": "tt"}

var _bad: int = 0
var _walls: Array[Node] = []
var _rects: Array[AABB] = []


func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	Net.level_scene = "res://scenes/levels/street.tscn"
	Net.host_game(8231)
	Net.start_game()
	while Net.get_player(1) == null or get_tree().current_scene == null:
		await get_tree().process_frame
	await _sec(1.0)
	var level: Node = get_tree().current_scene
	_box(level, Vector3(0, FLOOR_Y - 0.5, 0), Vector3(300, 1, 300))
	var me: Player = Net.get_player(1)
	var fork: Forklift = Forklift.new()
	fork.name = "Wózek"
	level.add_child(fork, true)
	fork.global_position = Vector3(-120, FLOOR_Y + 1.0, 0)
	var spot: float = -100.0
	for node: Node in get_tree().get_nodes_in_group("vehicles"):
		var car := node as Van
		if car == null:
			continue
		for place: String in PLACES:
			for seat: int in ([0] if car is Forklift else [0, 1]):
				await _try(level, me, car, place, PLACES[place], seat, spot)
				spot += 14.0
				if spot > 120.0:
					spot = -100.0
	print("WYNIK: ", "OK" if _bad == 0 else "BŁĘDY: %d" % _bad)
	get_tree().quit(_bad)


func _try(level: Node, me: Player, car: Van, place: String, how: String, seat: int, x: float) -> void:
	for w: Node in _walls:
		w.free()
	_walls.clear()
	_rects.clear()
	var at := Vector3(x, FLOOR_Y + 0.7, 0)
	me.global_position = at + Vector3(6, 0.5, 0)
	car.server_park(Transform3D(Basis.IDENTITY, at))
	await _sec(1.2)
	car.request_interact("seat%d" % seat)
	await _sec(0.4)
	if me.vehicle != car:
		_check("%s, %s, fotel %d: wsiada" % [car.name, place, seat], false)
		return
	if how.begins_with("t"):
		var turn: float = PI if how == "tt" else (PI * 0.5 if how == "tL" else -PI * 0.5)
		car.server_park(Transform3D(Basis(Vector3.BACK, turn), at + Vector3.UP * 2.4))
		await _sec(2.5)
	else:
		var box: AABB = _bounds(car)
		for c: String in how:
			var side: Vector3 = {"L": Vector3.RIGHT, "R": Vector3.LEFT, "F": Vector3.BACK, "B": Vector3.FORWARD}[c.to_upper()]
			var along: bool = side.x != 0.0
			var off: float = box.get_support(side).dot(side) + (0.2 if c == c.to_upper() else 0.05)
			var size := Vector3(0.2, 4.0, 9.0) if along else Vector3(9.0, 4.0, 0.2)
			var mid: Vector3 = car.global_position * Vector3(1, 0, 1) + side * (off + 0.1) + Vector3.UP * (FLOOR_Y + 2.0)
			_walls.append(_box(level, mid, size))
			_rects.append(AABB(mid - size * 0.5, size))
		await _sec(0.1)
	car.request_interact("exit")
	await _sec(0.1)
	var got: Vector3 = me.global_position
	var from: Vector3 = car.global_position
	var free: bool = me._space_free(got + Vector3.UP * 0.05)
	var through: bool = _rects.any(func(b: AABB) -> bool: return b.intersects_segment(Vector3(from.x, got.y + 1.0, from.z), got + Vector3.UP) != null) \
			and got.y < FLOOR_Y + 3.0
	await _sec(1.0)
	_check("%s, %s, fotel %d: %s" % [car.name, place, seat, (got - from).snapped(Vector3.ONE * 0.1)], me.vehicle == null and free and not through
			and me.global_position.y > FLOOR_Y - 0.1, "" if free else "stoi w czymś", "za ścianą" if through else "")


## Obrys kolizji pojazdu (w jego układzie, bez obrotu).
func _bounds(car: Van) -> AABB:
	var out := AABB()
	for node: Node in car.get_children():
		var cs := node as CollisionShape3D
		if cs == null or cs.shape == null or cs.disabled:
			continue
		var b: AABB = cs.transform * cs.shape.get_debug_mesh().get_aabb()
		out = b if out.size == Vector3.ZERO else out.merge(b)
	return out


func _box(level: Node, at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	b.add_child(cs)
	level.add_child(b)
	b.global_position = at
	return b


func _sec(t: float) -> void:
	for i in ceili(t * 60.0):
		await get_tree().physics_frame


func _check(what: String, ok: bool, a: String = "", b: String = "") -> void:
	print("OK   " if ok else "ŹLE  ", what, "" if ok else "  <- %s %s" % [a, b])
	_bad += 0 if ok else 1
