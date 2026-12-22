extends Node3D
## Czy rzeczy w domu ze zlecenia stoją spokojnie: ustawia wszystkie sloty i liczy, co się samo przesunęło po 10 s.
## godot --headless --path . res://tools/preview/house_items_check.tscn -- <scena domu>

func _ready() -> void:
	var g := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(60, 0.2, 60)
	cs.shape = b
	cs.position.y = -0.1
	g.add_child(cs)
	add_child(g)
	var house: JobHouse = (load(OS.get_cmdline_user_args()[0]) as PackedScene).instantiate()
	house.use_layout(0)
	add_child(house)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var list: Array = []
	for s: ItemSlot in JobHouse.slots_in(house.layout):
		var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
		it["slot"] = house.slot_path(s)
		it["node"] = String(s.name)
		list.append(it)
	house.spawn_items({"items": list})
	for i in 5:
		await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	for it: Grabbable in house.items:          # rzeczy wbite w siebie albo w ściany
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = it.size - Vector3.ONE * 0.012
		q.shape = box
		q.transform = it.global_transform
		q.exclude = [it.get_rid()]
		q.collision_mask = 5
		for hit: Dictionary in space.intersect_shape(q, 4):
			var pair: Array = [String(it.name), String(hit["collider"].name)]
			if pair[0].begins_with("Stos") and pair[1].left(5) == pair[0].left(5):
				continue
			print("KOLIZJA %s <-> %s" % [it.name, hit["collider"].name])
	for s: ItemSlot in JobHouse.slots_in(house.layout):     # odstęp rzeczy od podpory
		if s.support_slot() != null:
			var a: Grabbable = house.get_node("Items/" + String(s.name))
			var u: Grabbable = house.get_node("Items/" + String(s.support_slot().name))
			var gap: float = a.global_position.y - a.size.y / 2.0 - u.global_position.y - u.size.y / 2.0
			if absf(gap) > 0.008:
				print("ODSTĘP %s: %.3f m" % [a.name, gap])
	var start: Dictionary = {}
	for it: Node3D in house.items:
		start[it] = it.global_transform
	for i in 600:
		await get_tree().physics_frame
	var bad: int = 0
	for it: Node3D in house.items:
		var a: Transform3D = start[it]
		var d: float = a.origin.distance_to(it.global_position)
		var tilt: float = rad_to_deg(a.basis.y.angle_to(it.global_basis.y))
		if d > 0.08 or tilt > 4.0:
			bad += 1
			print("RUCH %s: %.2f m, przechył %.0f st., teraz %s" % [it.name, d, tilt, it.global_position])
	var awake: Array = house.items.filter(func(it: RigidBody3D) -> bool: return not it.sleeping and not it.freeze)
	print("RZECZY: %d, ruszyło się %d, nie zasnęło %d %s" % [house.items.size(), bad, awake.size(),
			awake.map(func(it: RigidBody3D) -> String: return "%s %.3f m/s" % [it.name, it.linear_velocity.length()])])
	var floating: int = 0          # po wyjęciu podpory rzecz z góry ma spaść
	for s: ItemSlot in JobHouse.slots_in(house.layout):
		var sup: ItemSlot = s.support_slot()
		if sup == null or sup.support_slot() != null:
			continue
		var low: RigidBody3D = house.get_node("Items/" + String(sup.name))
		var top: RigidBody3D = house.get_node("Items/" + String(s.name))
		var y: float = top.global_position.y
		low.sleeping = false
		for i in 90:
			low.linear_velocity = Vector3(0, 0, -1.0 if low.global_position.z > 0 else 1.0)
			await get_tree().physics_frame
			if i == 45:
				low.collision_layer = 0
				low.collision_mask = 0
		if top.global_position.y > y - 0.05:
			floating += 1
			print("WISI %s" % top.name)
	print("PO WYJĘCIU PODPORY: wisi %d" % floating)
	get_tree().quit()
