extends Node3D
## Każde zlecenie od początku do końca, bez chodzenia: miasto, rzeczy na swoje kontury, rozliczenie.
## Wypisuje rzeczy, które na konturze nie chcą stać (przewracają się, wypychają, psują).
## godot --headless --path . --fixed-fps 60 res://tools/preview/mission_check.tscn -- <dom> [ile ofert]

var bad: int = 0


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var want: String = "/" + args[0] + ".tscn"
	var left: int = int(args[1]) if args.size() > 1 else 2
	for w in range(1, 600):
		for offer: Dictionary in JobBoard.generate(w):
			if left > 0 and String(offer["pickup"]["scene"]).ends_with(want) and not offer["scrap"]:
				left -= 1
				await _run(JobCatalog.for_crew(offer, 2), w)
		if left <= 0:
			break
	if left > 0 and bool(((load("res://scenes/houses" + want) as PackedScene).instantiate() as JobHouse).scrapyard):
		print("OK   złomowisko: tylko cel wywozu, nic stąd nie odbieramy")
	elif left > 0:
		print("ŹLE  zabrakło ofert: ", left)
		bad += 1
	print("%s: %s" % [args[0], "OK" if bad == 0 else "BŁĘDY: %d" % bad])
	get_tree().quit(mini(bad, 100))


func _run(job: Dictionary, world_seed: int) -> void:
	Ledger.reset()
	var gen := WorldGenerator.new()
	gen.name = "World"
	gen.job = job
	add_child(gen)
	gen.generate(world_seed)
	var items: Array[Grabbable] = []
	for it: Grabbable in gen.target_items:
		if it.required:
			items.append(it)
	var session := JobSession.new()
	session.name = "Job"
	session.setup(job, gen.destination_house, items, gen.second_house)
	gen.add_child(session)
	await _wait(1.0)
	var homes: Dictionary = {}
	for guide: PlacementGuide in session._guides():
		homes[String(guide.name).trim_prefix("Guide_")] = guide
	# Najpierw to, co stoi na podłodze, potem rzeczy na rzeczach.
	items.sort_custom(func(a: Grabbable, b: Grabbable) -> bool:
		return homes[String(a.name)].global_position.y - a.size.y * 0.5 < homes[String(b.name)].global_position.y - b.size.y * 0.5)
	for it: Grabbable in items:
		it.sleeping = false
		it.linear_velocity = Vector3.ZERO
		it.angular_velocity = Vector3.ZERO
		it.global_transform = homes[String(it.name)].global_transform
	await _wait(3.0)
	var res: Dictionary = session.result()
	print("%s (ziarno %d) -> %s%s: %d / %d na miejscu, szkody %d zł, %d z %d zł" % [job["title"], world_seed, job["dropoff"]["name"],
			" + " + String(job["dropoff2"]["name"]) if job.has("dropoff2") else "", session.placed_count, items.size(),
			Ledger.total_lost(), res["total_pay"], JobCatalog.perfect_pay(job)])
	for guide: PlacementGuide in session._guides():
		if guide.placed_item == null:
			bad += 1
			var nm: String = String(guide.name).trim_prefix("Guide_")
			var it := gen.pickup_house.get_node_or_null("Items/" + nm) as Grabbable
			print("ŹLE  %s na slocie %s: %s" % [nm, _slot(job, nm), "zniszczone" if it == null else "%.2f m od konturu, przechył %.0f°, w strefie: %s" % [
					it.global_position.distance_to(guide.global_position), rad_to_deg(it.global_basis.y.angle_to(Vector3.UP)), session.is_delivered(it)]])
	if int(res["total_pay"]) < JobCatalog.perfect_pay(job):
		print("     rozliczenie: ", res["lines"])
	if Ledger.total_lost() > 0:
		for r: Dictionary in Ledger.records:
			print("     szkoda: ", r["item"], " ", r["loss"])
	gen.free()
	await get_tree().process_frame


func _slot(job: Dictionary, node: String) -> String:
	for it: Dictionary in job["items"]:
		if it["node"] == node:
			return it["dest"]
	return "?"


func _wait(s: float) -> void:
	for i in int(s * 60):
		await get_tree().physics_frame
