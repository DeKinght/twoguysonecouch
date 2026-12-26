extends Node
## Pokój pracowniczy przez sieć: przejście od schodów do łóżek, drzwi otwierane przez klienta, miejsce przy garderobie.
## godot --headless --path . --audio-driver Dummy res://tools/preview/staff_check.tscn -- host|join <port>

const Y: float = StaffRoom.FLOOR
var bad: int = 0
var host: bool
var _floor: Dictionary = {}


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "StaffCheck"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	Company.save_path = "user://test_staff_%s.cfg" % a[0]
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()  # w pamięci jest jeszcze slot gracza
	Company.career = false  # bez rang: sprawdzamy zasady, nie progresję (ta ma progress_check)
	Company._roll_shop()
	if host:
		Net.host_game(int(a[1]))
		await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 30.0)
		await _sec(0.5)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
	else:
		await _sec(1.5)
		Net.join_game("127.0.0.1", int(a[1]))
	await _until(func() -> bool: return Net.players.size() == 2, 40.0)
	await _sec(1.0)
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	var room: StaffRoom = get_tree().root.find_child("StaffRoom", true, false)
	var door: Door = room.get_node("BedroomDoor")
	var spot: Marker3D = room.get_node("WardrobeSpot")
	_walk(me)
	_check("zamknięte drzwi: szatnia %d pól, sypialnia odcięta" % _floor.size(), _floor.size() > 60 and not _near(Vector3(7.1, Y, 7.0)))
	_check("miejsce przed lustrem jest wolne", _near(spot.global_position))
	_check("schody i kuchnia dostępne", _near(Vector3(5.1, Y, 13.3)) and _near(Vector3(7.2, Y, 13.0)))
	# klient staje w szatni, patrzy na drzwi i otwiera je normalnie
	if not host:
		me.global_position = Vector3(6.9, Y + 0.1, 10.7)
		me.rotation.y = 0.0
		await _sec(1.0)
		_check("stoi na podłodze: y %.2f" % me.global_position.y, absf(me.global_position.y - Y) < 0.1)
		_check("pod E widać: %s" % (me.interactor.looked_at.interact_text() if me.interactor.looked_at != null else "-"), me.interactor.looked_at != null)
		if me.interactor.looked_at != null:
			me.interactor.looked_at.interact()
	await _until(func() -> bool: return door.is_open, 8.0)
	await _sec(1.0)
	_check("drzwi otwarte u obu, obrót %.0f st." % rad_to_deg(door.rotation.y), door.is_open)
	_walk(me)
	# przed pierwszą piętrówką stoi perkusja z wiader (minigierka), do łóżka podchodzi się obok niej
	_check("otwarte: razem %d pól, da się dojść do obu piętrówek, palet i szafki" % _floor.size(), _near(Vector3(8.0, Y, 6.6)) and _near(Vector3(8.0, Y, 7.2)) and _near(Vector3(6.6, Y, 6.8)) and _near(Vector3(6.2, Y, 5.6)))
	if not host:  # przejście pieszo
		Input.action_press("move_forward")
		await _sec(1.6)
		Input.action_release("move_forward")
		_check("przeszedł przez drzwi: z %.2f" % me.global_position.z, me.global_position.z < 8.9)
	await _sec(2.0)
	print("WYNIK: %s" % ("OK" if bad == 0 else "%d ŹLE" % bad))
	get_tree().quit(bad)


func _walk(me: Player) -> void:
	_floor.clear()
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.6
	q.shape = cap
	q.collision_mask = 1 | Door.INTERACT_LAYER
	var skip: Array[RID] = []
	for id: int in Net.players:
		skip.append((Net.players[id] as Player).get_rid())
	q.exclude = skip
	var open: Array[Vector3] = [Vector3(6.9, Y, 11.0)]
	while not open.is_empty():
		var at: Vector3 = open.pop_back()
		var key: Vector3 = at.snapped(Vector3.ONE * 0.1)
		if _floor.has(key) or at.x < 4.8 or at.x > 9.5 or at.z < 4.6 or at.z > 14.2:
			continue
		q.transform.origin = at + Vector3.UP * 0.95
		if not me.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			continue
		_floor[key] = true
		for d: Vector3 in [Vector3(0.1, 0, 0), Vector3(-0.1, 0, 0), Vector3(0, 0, 0.1), Vector3(0, 0, -0.1)]:
			open.append(at + d)


func _near(at: Vector3) -> bool:
	for p: Vector3 in _floor:
		if Vector2(p.x - at.x, p.z - at.z).length() < 0.25:
			return true
	return false


func _check(what: String, ok: bool) -> void:
	print(("OK   " if ok else "ŹLE  ") + what)
	bad += 0 if ok else 1


func _sec(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _until(f: Callable, limit: float) -> void:
	var end: int = Time.get_ticks_msec() + int(limit * 1000.0)
	while not f.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
