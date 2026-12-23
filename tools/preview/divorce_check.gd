extends Node3D
## Rozwód Ekspresowy: dwa adresy, każda rzecz ma swój, pomyłka = kara, a pod właściwym adresem wszystko się liczy.
## godot --headless --path . --fixed-fps 60 res://tools/preview/divorce_check.tscn

var bad: int = 0


func _ready() -> void:
	var job: Dictionary = {}
	var world_seed: int = 0
	var seen: int = 0
	var worst: int = 99
	for w in range(1, 250):
		for offer: Dictionary in JobBoard.generate(w):
			if not String(offer["pickup"]["scene"]).ends_with("/rozwod.tscn") or offer["scrap"]:
				continue
			seen += 1
			var n: Array = [0, 0]
			for it: Dictionary in JobCatalog.required_items(offer):
				n[it["side"]] += 1
				if String(it["dest"]).begins_with(JobBoard.SECOND) != (it["side"] == 1):
					_check("rzecz %s jedzie pod zły adres" % it["name"], false)
			worst = mini(worst, mini(n[0], n[1]))
			if job.is_empty() and n[0] > 2 and n[1] > 2:
				job = JobCatalog.for_crew(offer, 1)
				world_seed = w
	_check("ofert z rozwodem: %d, najmniej rzeczy pod jednym adresem: %d" % [seen, worst], seen > 0 and worst >= 1)
	print("   ", job["description"])
	var gen := WorldGenerator.new()
	gen.name = "World"
	gen.job = job
	add_child(gen)
	gen.generate(world_seed)
	_check("są trzy domy", gen.pickup_house != null and gen.destination_house != null and gen.second_house != null)
	var gap: float = gen.destination_house.global_position.distance_to(gen.second_house.global_position)
	_check("nowe domy stoją osobno (%.0f m)" % gap, gap > 18.0)
	var items: Array[Grabbable] = []
	for it: Grabbable in gen.target_items:
		if it.required:
			items.append(it)
	var session := JobSession.new()
	session.name = "Job"
	session.setup(job, gen.destination_house, items, gen.second_house)
	gen.add_child(session)
	_check("konturów tyle, co rzeczy (%d + %d)" % [gen.destination_house.guides.size(), gen.second_house.guides.size()],
			session._guides().size() == items.size())

	await _wait(1.0)   # dom przez chwilę sam układa rzeczy (JobHouse._calm)
	# Wszystko na swoje kontury.
	var homes: Dictionary = {}
	for guide: PlacementGuide in session._guides():
		homes[String(guide.name).trim_prefix("Guide_")] = guide.global_transform
	for it: Grabbable in items:
		it.sleeping = false
		it.global_transform = homes[String(it.name)]
	await _wait(1.2)
	var good: Dictionary = session.result()
	_check("wszystko u właściwych osób: %d / %d na miejscu" % [session.placed_count, items.size()],
			session.placed_count == items.size() and session.delivered_count == items.size() and session.stats()["swapped"] == 0)
	for guide: PlacementGuide in session._guides():
		if guide.placed_item == null:
			var it: Grabbable = gen.pickup_house.get_node("Items/" + String(guide.name).trim_prefix("Guide_"))
			print("   poza konturem: %s, %.2f m, w strefie: %s" % [it.item_name, it.global_position.distance_to(guide.global_position), session.is_delivered(it)])
	# Jedna rzecz pod zły adres.
	var wrong: Grabbable = items[0]
	var other: JobHouse = gen.destination_house if session._his.has(String(wrong.name)) else gen.second_house
	wrong.sleeping = false
	wrong.global_position = other.to_global(other.zone_bounds().get_center())
	await _wait(1.2)
	var res: Dictionary = session.result()
	var fine: int = 0
	for l: Array in res["lines"]:
		if "niewłaściwego" in String(l[0]):
			fine = l[1]
	_check("pomyłka: %s, kara %d zł" % [session.notice(), fine], session.stats()["swapped"] == 1 and fine < 0)
	_check("i nie liczy się jako dowieziona", session.delivered_count == items.size() - 1 and res["total_pay"] < good["total_pay"] + fine)
	print("BŁĘDY: %d" % bad if bad > 0 else "WSZYSTKO OK")
	get_tree().quit(bad)


func _wait(s: float) -> void:
	for i in int(s * 60):
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print(("OK   " if ok else "ŹLE  ") + text)
	bad += 0 if ok else 1
