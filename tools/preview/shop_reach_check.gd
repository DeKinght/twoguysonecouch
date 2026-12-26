extends Node
## Czy w sklepie da się dojść i sięgnąć wszędzie: dla każdej półki, haka i miejsca na podłodze szuka punktu, do którego gracz
## dojdzie od drzwi i z którego promień chwytania dosięga rzeczy (nic po drodze nie zasłania). Uruchomienie:
##   godot --headless --path . res://tools/preview/shop_reach_check.tscn

const STEP: float = 0.1
const EYE: float = 1.12
const REACH: float = 2.6             ## trochę mniej niż Grabber.reach
const AREA := Rect2(9.9, 5.6, 3.7, 6.4)


func _ready() -> void:
	Company.save_path = "user://test_reach.cfg"
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()  # w pamięci jest jeszcze slot gracza
	Company.career = false  # bez rang: sprawdzamy zasady, nie progresję (ta ma progress_check)
	Company._roll_shop()
	add_child((load("res://scenes/levels/hq.tscn") as PackedScene).instantiate())
	for i in 30:
		await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = Net.get_player(1).get_world_3d().direct_space_state
	for g: Grabbable in get_tree().get_nodes_in_group("grabbables"):
		g.collision_layer = 0  # towar zasłania najwyżej sam siebie
	Net.get_player(1).collision_layer = 0
	await get_tree().physics_frame
	var body := CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.3
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = 1
	var free: Dictionary = {}
	for ix in int(AREA.size.x / STEP):
		for iz in int(AREA.size.y / STEP):
			q.transform.origin = Vector3(AREA.position.x + ix * STEP, 0.75, AREA.position.y + iz * STEP)
			if space.intersect_shape(q, 1).is_empty():
				free[Vector2i(ix, iz)] = true
	# dojście od wycieraczki przy drzwiach
	var start := Vector2i(roundi((10.6 - AREA.position.x) / STEP), roundi((9.6 - AREA.position.y) / STEP))
	var seen: Dictionary = {}
	var todo: Array[Vector2i] = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if seen.has(c) or not free.has(c):
			continue
		seen[c] = true
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			todo.append(c + d)
	print("wolne pola: %d, dostępne od drzwi: %d" % [free.size(), seen.size()])
	for iz in range(0, int(AREA.size.y / STEP), 2):
		var line: String = ""
		for ix in int(AREA.size.x / STEP):
			line += "." if seen.has(Vector2i(ix, iz)) else ("o" if free.has(Vector2i(ix, iz)) else "#")
		print("z %5.2f %s" % [AREA.position.y + iz * STEP, line])
	var bad: int = 0
	var spots: Array = []
	for i in GearRack.shelves().size():
		var s: Dictionary = GearRack.shelves()[i]
		for x: float in [-0.3, 0.3]:
			spots.append(["półka %d" % i, s["xf"] * Vector3(s["w"] * x, 0.08, 0.05)])
	for i in GearRack.hooks().size():
		spots.append(["hak %d" % i, GearRack.hooks()[i]["xf"] * Vector3(0, -0.12, 0.08)])
	for i in GearRack.floors().size():
		spots.append(["podłoga %d" % i, GearRack.floors()[i]["xf"] * Vector3(0, 0.3, 0.3)])
	for s: Array in spots:
		var from: int = 0
		for c: Vector2i in seen:
			var eye := Vector3(AREA.position.x + c.x * STEP, EYE, AREA.position.y + c.y * STEP)
			if eye.distance_to(s[1]) <= REACH and space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, s[1], 1)).is_empty():
				from += 1
		if from < 5:
			bad += 1
		print("%s %s: z %d miejsc" % ["OK  " if from >= 5 else "ŹLE ", s[0], from])
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit()
