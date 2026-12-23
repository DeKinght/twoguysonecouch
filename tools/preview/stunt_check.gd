extends Node3D
## Rzut, numery, combo, zakłady szefa i ich miejsce w wypłacie.
## godot --headless --path . --fixed-fps 60 res://tools/preview/stunt_check.tscn

var bad: int = 0
var stunts: StuntWatch
var seen: Array[String] = []


func _ready() -> void:
	# Losowanie: zawsze trzy różne, powtarzalne, bez zakładów na dwóch przy jednym graczu.
	var fine: bool = true
	var used: Dictionary = {}
	for w in range(1, 25):
		for offer: Dictionary in JobBoard.generate(w):
			var one: Array[String] = DareCatalog.pick(offer, 1)
			fine = fine and one == DareCatalog.pick(offer, 1) and one.size() == 3 and not "pass" in one and not "duo" in one
			for id: String in one + DareCatalog.pick(offer, 2):
				used[id] = true
			if offer["scrap"]:
				fine = fine and not "tidy" in one and not "gentle" in one
	_check("zakłady: po 3, powtarzalne, wykonalne; w użyciu %d z %d" % [used.size(), DareCatalog.DARES.size()], fine and used.size() == DareCatalog.DARES.size())

	var job: Dictionary = {}
	var world_seed: int = 0
	for w in range(1, 60):
		for offer: Dictionary in JobBoard.generate(w):
			if job.is_empty() and not offer["scrap"] and not offer["contraband"] and JobCatalog.required_items(offer).size() >= 6:
				job = JobCatalog.for_crew(offer, 2)
				world_seed = w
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
	session.setup(job, gen.destination_house, items)
	stunts = StuntWatch.new()
	stunts.name = "Stunts"
	stunts.setup(job, 2)
	session.add_child(stunts)
	gen.add_child(session)
	stunts.dares.assign(["far", "duo", "pass"])
	stunts.stunt.connect(func(e: Dictionary) -> void:
		seen.append(e["id"])
		print("   %s +%d zł (x%.1f)" % [e["text"], e["pay"], e["mult"]]))
	Ledger.reset()
	AwardTracker.reset()
	await _wait(1.0)

	# Poligon nad miastem: płaska płyta.
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	cs.shape = box
	floor_body.add_child(cs)
	add_child(floor_body)
	floor_body.global_position = Vector3(0, 60, 0)

	var a: Grabbable = _box(items[0])
	await _throw(a, Vector3(0, 0.45, -1), [1])
	var dist: float = Vector2(a.global_position.x, a.global_position.z).length()
	_check("rzut 12 kg: %.1f m, numer: %s, zakład: %s, strata %d zł" % [dist, "throw" in seen, stunts.done.has("far"), Ledger.total_lost()],
			dist > 6.0 and "throw" in seen)
	var b: Grabbable = _box(items[1], 60.0)
	await _throw(b, Vector3(0, 0.45, -1), [1])
	var solo: float = Vector2(b.global_position.x, b.global_position.z).length()
	b = _box(items[1], 60.0)
	await _throw(b, Vector3(0, 0.45, -1), [1, 2])
	var duo: float = Vector2(b.global_position.x, b.global_position.z).length()
	_check("60 kg: sam %.1f m, we dwóch %.1f m, liczone razem: %d" % [solo, duo, stunts.counts.get("duo", 0)], duo > solo * 1.8 and stunts.counts.get("duo", 0) == 1)
	# Drugi nie puścił: po chwili leci sam rzut pierwszego, drugi dalej trzyma.
	var c: Grabbable = _box(items[2])
	c.holders = {1: _hold(c), 2: _hold(c)}
	c._server_throw(1, Vector3(0, 0.4, -1), 1.0)
	_check("rzut czeka na kumpla", c.holders.size() == 2)
	c._throw_by = 0
	c.holders[1]["throw_at"] = -5.0
	c._server_launch()
	_check("bez kumpla: rzuca jeden, drugi trzyma", c.holders.size() == 1 and c.holders.has(2))
	c.holders.clear()
	# Podanie.
	var d: Grabbable = _box(items[3])
	d.holders = {1: _hold(d)}
	d._server_throw(1, Vector3(0, 0.5, -1), 1.0)
	await _wait(0.5)
	d._server_begin_hold(2, Vector3.ZERO, d.global_position)
	_check("podanie złapane", "pass" in seen)
	d.holders.clear()
	# Zrzut z wysokości.
	var e: Grabbable = _box(items[4])
	e.global_position.y += 3.0
	await _throw(e, Vector3(0.05, 0.1, -0.3), [1], 0.4)
	_check("zrzut z góry: %s" % ("drop" in seen), "drop" in seen)
	_check("combo rośnie: x%.1f, premia %d zł" % [stunts.mult(), stunts.total], stunts.best_mult > 1.5 and stunts.total > 0)
	Ledger.record(1, "Wazon", stunts.break_loss() - 1)
	_check("mała szkoda (poniżej %d zł) nie kasuje combo" % stunts.break_loss(), stunts.combo > 0)
	Ledger.record(1, "Wazon", stunts.break_loss())
	_check("większa szkoda kasuje combo", stunts.combo == 0)
	var perfect: int = JobCatalog.perfect_pay(job)
	for k in 200:
		stunts._done_with.clear()
		stunts._trick("throw", 1, items[5], 5.0)
	_check("limit premii: %d zł z %d zł" % [stunts.total, perfect], stunts.total <= roundi(perfect * StuntWatch.STYLE_CAP))
	var with: Dictionary = JobCatalog.compute_result(job, {"delivered": 1, "placed": 1, "total": 1, "delivered_value": 1.0, "placed_value": 1.0, "stunts": {"style": 100, "stunts": 4, "best": 2.0, "dares": 3, "of": 3}}, 0, 10.0)
	for l: Array in with["lines"]:
		print("   ", l)
	_check("wchodzi do rozliczenia", with["lines"].size() >= 4)
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(bad)


func _box(item: Grabbable, kg: float = 12.0) -> Grabbable:
	item.freeze = false
	item.mass = kg
	item.durability = 100.0       # tu sprawdzamy numery, nie kruchość wylosowanej rzeczy
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	item.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 60.5 + item.size.y * 0.5 + 1.0, 0))
	item.sleeping = false
	return item


func _hold(item: Grabbable) -> Dictionary:
	return {"point": Vector3.ZERO, "target": item.global_position, "stamp": 1e9, "from": item.global_position, "max_n": 1}


func _throw(item: Grabbable, dir: Vector3, peers: Array, power: float = 1.0) -> void:
	item.holders = {}
	for p: int in peers:
		item.holders[p] = _hold(item)
	for p: int in peers:
		item._server_throw(p, dir, power)
	await _wait(5.0)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print(("OK   " if ok else "ŹLE  ") + text)
	if not ok:
		bad += 1
