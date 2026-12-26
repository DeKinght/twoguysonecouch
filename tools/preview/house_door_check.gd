extends Node3D
## Czy da się wejść przez każde drzwi w domach ze zleceń: w każdym układzie mebli od progu na obie strony musi być droga
## dla gracza (rzeczy ze zlecenia i ściany nie mogą stać w przejściu). Uruchomienie:
##   godot --headless --path . res://tools/preview/house_door_check.tscn [-- <scena domu> ...]   (bez nazw: wszystkie)

const RADIUS: float = 0.36           ## kapsuła gracza z małym zapasem
const STEP: float = 0.1
const CELLS: int = 14                ## jak daleko od progu szukamy [STEP]
const ROOM: int = 6                  ## tyle pól pół metra za progiem = da się wejść


func _ready() -> void:
	var ground := StaticBody3D.new()
	add_child(ground)
	var list: Array = Array(OS.get_cmdline_user_args())
	if list.is_empty():
		for f: String in DirAccess.get_files_at("res://scenes/houses"):
			if f.ends_with(".tscn") and not f.begins_with("_"):
				list.append("res://scenes/houses/" + f)
	var bad: int = 0
	for path: String in list:
		var probe: Node = (load(path) as PackedScene).instantiate()
		var n: int = probe.get_node("Layouts").get_child_count() if probe is JobHouse and probe.has_node("Layouts") else 0
		probe.free()
		for i in n:
			bad += await _house(path, i)
	print("KONIEC, zastawionych przejść: %d" % bad)
	get_tree().quit()


func _house(path: String, index: int) -> int:
	var house: JobHouse = (load(path) as PackedScene).instantiate()
	house.use_layout(index)
	add_child(house)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var items: Array = []
	for s: ItemSlot in JobHouse.slots_in(house.layout):
		var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
		it["slot"] = house.slot_path(s)
		it["node"] = String(s.name)
		items.append(it)
	house.spawn_items({"items": items})
	for h: FreightHoist in house.find_children("*", "FreightHoist", true, false):
		h.y = h.top                          # przejście na kosz jest otwarte, gdy kosz stoi na górze (inaczej szlaban)
		h.goal = h.top
	for i in 4:
		await get_tree().physics_frame
	var bad: int = 0
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for door: Door in house.find_children("*", "Door", true, false):
		if door.panel == null or door.panel_size.y < 1.6 or door.panel_size.y > 3.2:
			continue
		var mid: Vector3 = door.panel.global_position
		mid.y -= door.panel_size.y * 0.5
		var axis: Vector3 = door.global_basis.x.normalized()  # w poprzek skrzydła = kierunek przejścia
		var along: Vector3 = door.global_basis.z.normalized()
		var body := CapsuleShape3D.new()
		body.radius = RADIUS
		body.height = 1.3
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = body
		q.collision_mask = 5
		q.exclude = [door.panel.get_rid()]
		# Spacer po siatce od progu: po każdej stronie gracz musi mieć gdzie stanąć (droga może skręcać).
		var seen: Dictionary = {}
		var hits: Dictionary = {}
		var todo: Array[Vector2i] = []
		for u in range(-CELLS, CELLS + 1):
			todo.append(Vector2i(u, 0))
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			if seen.has(c) or absi(c.x) > CELLS or absi(c.y) > CELLS:
				continue
			q.transform.origin = mid + along * c.x * STEP + axis * c.y * STEP + Vector3.UP * 0.82
			var found: Array[Dictionary] = space.intersect_shape(q, 4)
			seen[c] = found.is_empty()
			for h: Dictionary in found:
				if absf(c.x * STEP) < 0.7:
					hits[String((h["collider"] as Node).name)] = true
			if seen[c]:
				for n: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					todo.append(c + n)
		for side: int in [-1, 1]:
			var room: int = 0
			for c: Vector2i in seen:
				if seen[c] and c.y * side >= 5:
					room += 1
			if room < ROOM:
				bad += 1
				print("ZASTAWIONE %s układ %d: %s, strona %s (%d pól): %s" % [path.get_file(), index + 1, door.name, axis * side, room, hits.keys()])
	house.free()
	for i in 2:
		await get_tree().physics_frame
	return bad
