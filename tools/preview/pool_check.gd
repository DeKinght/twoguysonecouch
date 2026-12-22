extends Node3D
## Basen: wrzuca kilka rzeczy i sprawdza, co pływa, co tonie i ile traci wartości.
## godot --headless --path . --fixed-fps 60 res://tools/preview/pool_check.tscn

func _ready() -> void:
	var house: JobHouse = load("res://scenes/houses/willa.tscn").instantiate()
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
	await get_tree().create_timer(2.0, true, false, true).timeout
	while Time.get_ticks_msec() < 6000:
		await get_tree().physics_frame
	var spots: Dictionary = {"Sofa": Vector3(5.2, 1.6, 1.3), "Popiersie": Vector3(6.9, 1.8, 1.7), "Paczki1": Vector3(4.6, 1.5, -1.4), "Ubrania1": Vector3(6.6, 1.8, -2.1), "Flaming": Vector3(6.1, 1.4, -0.4)}
	var full: Dictionary = {}
	for n: String in spots:
		var it: Grabbable = house.get_node("Items/" + n)
		full[n] = it.value
		it.global_position = spots[n]
		it.sleeping = false
		it.linear_velocity = Vector3(0, -0.2, 0)
	for sec in [1, 5, 25]:
		for i in (60 if sec == 1 else (240 if sec == 5 else 1200)):
			await get_tree().physics_frame
		for n: String in spots:
			var it := house.get_node_or_null("Items/" + n) as Grabbable
			if it == null:
				print("%ds %s: zniszczone" % [sec, n])
				continue
			print("%ds %s: spód %.2f, przechył %d st., wartość %d%%, prędkość %.2f" % [sec, n, it.global_position.y * 2.0 - it.top_height(),
					roundi(rad_to_deg(it.global_basis.y.angle_to(Vector3.UP))), roundi(it.value / full[n] * 100.0), it.linear_velocity.length()])
	get_tree().quit()
