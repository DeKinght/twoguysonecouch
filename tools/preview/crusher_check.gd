extends Node3D
## Złomowisko: oferty na złom, taśma wciąga rzeczy, zgniatarka je zalicza, a szkody się nie liczą.
## godot --headless --path . --fixed-fps 60 res://tools/preview/crusher_check.tscn

const YARD := "res://scenes/houses/zlomowisko.tscn"

var bad: int = 0


func _ready() -> void:
	var offer: Dictionary = {}
	var count: int = 0
	var all: int = 0
	var wrong: int = 0
	for i in 400:
		for o: Dictionary in JobBoard.generate(5000 + i):
			all += 1
			if (o["dropoff"]["scene"] == YARD) != bool(o["scrap"]):
				wrong += 1
			if not o["scrap"]:
				continue
			count += 1
			if o["pickup"]["scene"] == YARD or not String(o["title"]).ends_with("Wszystko Na Złom") or o["required_count"] < 5:
				wrong += 1
			if offer.is_empty() and o["required_count"] >= 6:
				offer = o
	_check("oferty na złom: %d z %d" % [count, all], count > 10 and wrong == 0)

	var yard: JobHouse = load(YARD).instantiate()
	yard.use_layout(0)
	add_child(yard)
	var other: JobHouse = load(offer["pickup"]["scene"]).instantiate()
	other.use_layout(int(offer["pickup"]["layout"]))
	other.position = Vector3(60, 0, 0)
	add_child(other)
	other.spawn_items(offer)
	var cargo: Array[Grabbable] = []
	for item: Grabbable in other.items:
		if item.required:
			cargo.append(item)
	cargo.sort_custom(func(a: Grabbable, b: Grabbable) -> bool: return a.mass > b.mass)
	var session := JobSession.new()
	session.setup(offer, yard, cargo)
	add_child(session)
	Ledger.reset()
	await _wait(1.0)
	_check("na początku nic nie zgniecione", session.delivered_count == 0)
	var before: float = cargo[0].value
	cargo[0]._apply_damage(30.0, 1000.0)
	_check("rozbita rzecz traci wygląd, nie pieniądze", cargo[0].value < before and Ledger.total_lost() == 0)
	var names: PackedStringArray = []
	for item: Grabbable in cargo.slice(0, 5):
		names.append("%s %.0f kg" % [item.item_name, item.mass])
		var turned := Basis(Vector3.UP, PI * 0.5)  # węższym bokiem w paszczę
		item.sleeping = false
		item.global_transform = Transform3D(turned, Vector3(2.7, 1.5, 2.15))
		item.linear_velocity = Vector3.ZERO
		var steps: int = 0
		while is_instance_valid(item) and not item.is_queued_for_deletion() and steps < 60 * 12:
			await get_tree().physics_frame
			steps += 1
		if is_instance_valid(item) and not item.is_queued_for_deletion():
			print("   utknęło: %s %s" % [item.item_name, item.global_position])
	await _wait(1.5)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():  # zdjęcie zgniatania: -- plik.png
		await _photo(args[0], cargo[5] if cargo.size() > 5 else null)
	_check("zgniecione: %d z 5 (%s)" % [session.delivered_count, ", ".join(names)], session.delivered_count >= 5)
	_check("szkód brak", Ledger.total_lost() == 0)
	var st: Dictionary = session.result()
	_check("zapłata %d z %d zł" % [st["total_pay"], JobCatalog.perfect_pay(offer)], st["total_pay"] > 0 and st["total_pay"] < JobCatalog.perfect_pay(offer) * 1.2)
	_check("kostki na stosie", yard.find_children("Kostka*", "Node3D", true, false).size() >= 5)
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY %d" % bad)
	get_tree().quit(bad)


func _photo(path: String, item: Grabbable) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.look_at_from_position(Vector3(8.6, 2.9, -0.4), Vector3(7.7, 0.4, 2.0))
	await _wait(0.5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	if item == null:
		return
	item.sleeping = false
	item.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(4.0, 1.7, 2.15))
	cam.look_at_from_position(Vector3(2.4, 2.9, 1.7), Vector3(6.0, 1.9, 2.15))
	for i in 400:
		await get_tree().physics_frame
		if not is_instance_valid(item) or item.is_queued_for_deletion():
			break
		if i % 20 == 0:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(path.replace(".png", "_%02d.png" % (i / 20)))
	await _wait(2.0)


func _wait(time: float) -> void:
	for i in int(time * 60.0):
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print("%s  %s" % ["ok " if ok else "ZLE", text])
	if not ok:
		bad += 1
