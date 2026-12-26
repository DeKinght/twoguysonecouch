extends Node3D
## Sklep zoologiczny: ryby uciekają i gapią się po zapukaniu, chomiki biegną trasą i przyspieszają po kawie, koty milkną, gdy się na nie patrzy,
## krokodyl się wynurza, żółwie dojeżdżają do mety, a słój ze smakołykami zwołuje uciekiniera z klatki.
## godot --headless --path . --fixed-fps 60 res://tools/preview/zoo_check.tscn

var bad: int = 0


func _ready() -> void:
	seed(4)
	var house := (load("res://scenes/houses/sklep_zoologiczny.tscn") as PackedScene).instantiate() as JobHouse
	house.use_layout(0)
	add_child(house)
	var items: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for s: ItemSlot in JobHouse.slots_in(house.layout):
		if String(s.name) == "ChomikA":
			var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
			it["slot"] = house.slot_path(s)
			it["node"] = String(s.name)
			items.append(it)
	house.spawn_items({"id": "test", "items": items})
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	var shell := house.get_node("Shell")
	cam.global_position = Vector3(-1.0, 1.6, 1.5)
	cam.look_at(Vector3(-1.0, 1.4, 4.0))
	await _wait(1.0)

	var tank := shell.get_node("Akwarium1") as FishTank
	var spread: float = _spread(tank)
	tank.interact()
	await _wait(1.0)
	_ok(tank._speed > 3.0, "ryby w popłochu (tempo %.1f)" % tank._speed)
	await _wait(3.4)
	_ok(tank._fish.all(func(f: Node3D) -> bool: return f.position.z > tank.room.z * 0.3) and tank._speed < 0.2, "i wszystkie przy szybie (rozrzut %.2f -> %.2f)" % [spread, _spread(tank)])
	for f: Node3D in tank._fish:
		if absf(f.position.x) > tank.room.x * 0.5 + 0.05 or absf(f.position.y) > tank.room.y * 0.62:
			_ok(false, "ryba poza akwarium %s" % f.position)

	var metro := shell.get_node("Metro") as HamsterMetro
	var at: float = metro._at[0]
	await _wait(1.0)
	var slow: float = fposmod(metro._at[0] - at, 2.0 * metro._long)
	metro.interact()
	await _wait(1.5)
	at = metro._at[0]
	await _wait(1.0)
	var fast: float = fposmod(metro._at[0] - at, 2.0 * metro._long)
	_ok(slow > 0.3 and fast > slow * 2.0, "chomik: %.2f m/s, po kawie %.2f m/s" % [slow, fast])
	var off: float = 0.0
	for r: Node3D in metro._runners:
		var best: float = 9.0
		for i in metro.path.size() - 1:
			best = minf(best, Geometry3D.get_closest_point_to_segment(r.position, metro.path[i], metro.path[i + 1]).distance_to(r.position))
		off = maxf(off, best)
	_ok(off < 0.14, "biegną w tunelu (najdalej %.2f m od osi)" % off)

	var cats := shell.get_node("Narada") as CatMeeting
	cam.global_position = Vector3(6.6, 1.5, -1.6)
	cam.look_at(Vector3(6.6, 1.5, -5.0))
	await _wait(3.5)
	_ok(not cats.caught and cats._label.visible, "koty knują: %s" % cats._label.text)
	cam.look_at(Vector3(6.6, 0.4, 0.9))
	await _wait(2.0)
	_ok(cats.caught and not cats._label.visible, "przyłapane milkną")

	var croc := shell.get_node("Krokodyl") as CrocTub
	cam.global_position = Vector3(7.0, 1.6, 1.8)
	await _wait(2.5)
	var low: float = croc._head.position.y
	croc.interact()
	var open: float = 0.0
	var top: float = low
	for i in 90:
		await get_tree().physics_frame
		open = maxf(open, croc._jaw.rotation.x)
		top = maxf(top, croc._head.position.y)
	_ok(top > low + 0.08 and open > 0.35, "krokodyl wynurza się o %.2f m i rozdziawia (%.2f rad)" % [top - low, open])

	var race := shell.get_node("Wyscig") as TurtleRace
	var before: float = race.run[0]
	await _wait(5.0)
	var crawl: float = race.run[0] - before
	race.run[0] = 0.93
	race.interact()
	await _wait(5.5)
	_ok(crawl > 0.0 and crawl < 0.03 and race.races == 1 and race.run[0] < 0.2, "żółwie: %.3f toru w 5 s, doping -> meta (%d)" % [crawl, race.races])

	# uciekinier i słój
	var cage: Grabbable = house.items[0]
	cage.touched = true
	cage.sleeping = false
	cage.global_position = Vector3(-3.5, 0.6, -0.6)
	cage.rotation.x = 1.6
	await _wait(1.5)
	_ok(cage.is_empty_cage(), "klatka przewrócona: chomik na wolności")
	await _wait(2.0)
	var jar := shell.get_node("Smakolyki") as TreatJar
	var goal: Vector3 = jar.to_global(jar.gather)
	jar.interact()
	var t: float = 0.0
	while t < 12.0 and _runner(cage).distance_to(goal) > 1.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	_ok(_runner(cage).distance_to(goal) <= 1.0, "na smakołyki przybiegł w %.1f s" % t)
	var there: Vector3 = _runner(cage)
	await _wait(1.0)
	_ok(_runner(cage).distance_to(there) < 0.4, "i siedzi pod ladą")
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(bad)


func _runner(cage: Grabbable) -> Vector3:
	return Vector3(cage.odd_state.y, cage.odd_state.z, cage.odd_state.w)


func _spread(tank: FishTank) -> float:
	var lo: float = 9.0
	var hi: float = -9.0
	for f: Node3D in tank._fish:
		lo = minf(lo, f.position.z)
		hi = maxf(hi, f.position.z)
	return hi - lo


func _ok(fine: bool, what: String) -> void:
	print(("OK   " if fine else "ŹLE  ") + what)
	bad += 0 if fine else 1


func _wait(s: float) -> void:
	for i in int(s * 60):
		await get_tree().physics_frame
