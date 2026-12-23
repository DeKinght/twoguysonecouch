extends Node3D
## Czy w domach ze zleceń nie ma progów do przeskakiwania: przy każdych drzwiach mierzy wysokość podłogi co 4 cm po obu
## stronach progu i szuka uskoku, na którym gracz by stanął. Uruchomienie:
##   godot --headless --path . res://tools/preview/house_step_check.tscn [-- <scena domu> ...]   (bez nazw: wszystkie)

const STEP: float = 0.04
const REACH: float = 3.0
const INSIDE: float = 1.2            ## w środku dalej są już meble i schody, więc tylko tyle
const ENTRY: Array[String] = ["Wejscie", "Brama", "DrzwiWejsciowe", "DrzwiTaras", "DrzwiTylne", "DrzwiFrontowe"]
const MAX_JUMP: float = 0.06


func _ready() -> void:
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	cs.shape = box
	ground.position.y = -0.5
	ground.add_child(cs)
	add_child(ground)
	var list: Array = Array(OS.get_cmdline_user_args())
	if list.is_empty():
		for f: String in DirAccess.get_files_at("res://scenes/houses"):
			if f.ends_with(".tscn") and not f.begins_with("_"):
				list.append("res://scenes/houses/" + f)
	var bad: int = 0
	for path: String in list:
		bad += await _house(path)
	print("KONIEC, progów do przeskakiwania: %d" % bad)
	get_tree().quit()


func _house(path: String) -> int:
	var house: Node3D = (load(path) as PackedScene).instantiate()
	add_child(house)
	for i in 3:
		await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var bad: int = 0
	for door: Door in house.find_children("*", "Door", true, false):
		if door.panel == null:
			continue
		var mid: Vector3 = door.panel.global_position
		var bottom: float = mid.y - door.panel_size.y * 0.5
		var axis: Vector3 = door.global_basis.x
		axis.y = 0.0
		axis = axis.normalized()
		for side: float in [-1.0, 1.0]:
			var last: float = INF
			var far: float = REACH if String(door.name) in ENTRY and (axis * side).z * signf(mid.z - 0.8) > 0.0 else INSIDE
			for k in int(far / STEP):
				var p: Vector3 = Vector3(mid.x, bottom + 0.8, mid.z) + axis * side * k * STEP
				var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 3.0, 1, [door.panel.get_rid()]))
				if hit.is_empty():
					break
				var y: float = hit["position"].y
				if absf(y - bottom) > 0.4 and k > 0 and last != INF and absf(last - bottom) > 0.4:
					break  # mebel albo dziura na schody, a nie podłoga
				if last != INF and absf(y - last) > MAX_JUMP and absf(y - last) < 0.5:
					bad += 1
					print("PRÓG %s: %s, %.2f m od drzwi (strona %s): %.2f -> %.2f" % [path.get_file(), door.name, k * STEP, (axis * side).snapped(Vector3.ONE), last, y])
					break
				last = y
	house.free()
	await get_tree().physics_frame
	return bad
