extends Node3D
## Złomowisko: magnes zabiera rzeczy z żółtego koła na taśmę i zgniatarka je zalicza, puste koło = wrak ze stosu, gracz w kole leci i może się odpiąć,
## szef liczy combo i cieszy klienta.
## godot --headless --path . --fixed-fps 60 res://tools/preview/scrap_check.tscn     (PRZES=<liczba> przesuwa stertę o 1,1 cm na jednostkę: inny układ)

var bad: int = 0


func _ready() -> void:
	seed(4)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	add_child(ground)
	var yard := (load("res://scenes/houses/zlomowisko.tscn") as PackedScene).instantiate() as JobHouse
	yard.use_layout(0)
	add_child(yard)
	var shell := yard.get_node("Shell")
	var other := (load("res://scenes/houses/babcia.tscn") as PackedScene).instantiate() as JobHouse
	other.use_layout(0)
	other.position = Vector3(60, 0, 0)
	add_child(other)
	var items: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for s: ItemSlot in JobHouse.slots_in(other.layout):
		if String(s.name) in ["Kanapa", "Skrzynia", "Gramofon", "Fotel"]:
			var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
			it["slot"] = other.slot_path(s)
			it["node"] = String(s.name)
			it["required"] = true
			items.append(it)
	other.spawn_items({"id": "test", "items": items})
	var me: Player = load("res://scenes/player/player.tscn").instantiate()
	me.name = "1"
	add_child(me)
	me.global_position = Vector3(-1.0, 0.1, -9.0)
	var crane := shell.get_node("Zuraw") as MagnetCrane
	var judge := shell.get_node("Szef") as CubeJudge
	await _wait(1.0)

	_ok(crane.load_in_zone().is_empty() and crane.text().ends_with("a car"), "puste koło: %s" % crane.text())
	var three: Array[Grabbable] = []
	for i in 3:
		var it: Grabbable = other.items[i]
		it.sleeping = false
		it.global_transform = Transform3D(Basis.IDENTITY, crane.zone + Vector3(0.011 * float(OS.get_environment("PRZES")), 0.35 + it.size.y * 0.5 + 0.9 * i, 0.0))
		it.linear_velocity = Vector3.ZERO
		three.append(it)
		await _wait(1.2)
	var n: int = crane.load_in_zone().size()
	_ok(n >= 1, "w kole %d rzeczy: %s" % [n, crane.text()])
	var mine: Array[Grabbable] = crane.load_in_zone()
	crane.ask()
	_ok(crane.busy > 3.0 and crane.text() == "", "pracuje %.1f s, nie da się drugi raz" % crane.busy)
	await _wait(2.4)
	var up: int = 0
	for it in mine:
		up += int(it.global_position.y > 1.2 and it.carrier != null)
	_ok(up == mine.size(), "w górze: %d z %d" % [up, mine.size()])
	var t: float = 0.0
	while t < 30.0 and mine.any(func(x: Variant) -> bool: return is_instance_valid(x) and not (x as Grabbable).is_queued_for_deletion()):
		await get_tree().physics_frame
		t += 1.0 / 60.0
	_ok(t < 30.0, "wszystko w kostce po %.0f s od zdjęcia" % t)
	_ok(judge.best == mine.size() and judge.last > 0, "combo szefa x%d, ostatnia nota %d" % [judge.best, judge.last])

	await _wait(3.0)
	var cars: int = crane._left
	crane.ask()
	await _wait(3.2)
	_ok(crane._left == cars - 1 and crane._car != null and crane._car.global_position.y > 1.5, "magnes trzyma wrak")
	var presses: int = judge.combo
	await _wait(9.0)
	_ok(judge.combo > presses or judge.best > 1, "wrak zgnieciony (combo x%d)" % judge.combo)

	while crane.busy > 0.0:
		await get_tree().physics_frame
	me.global_position = crane.zone + Vector3(0.2, 0.05, 0.1)
	me.velocity = Vector3.ZERO
	await _wait(0.4)
	crane.ask()
	await _wait(2.6)
	_ok(crane._car == null and crane._passenger == me and me.global_position.y > 0.6, "gracz wisi pod magnesem na %.1f m" % me.global_position.y)
	await _wait(6.0)
	_ok(crane._passenger == null, "i spada na taśmę")
	await _wait(3.0)
	_ok(crane.busy <= 0.0 or crane._t < 0.0, "żuraw wrócił nad koło")
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(bad)


func _ok(good: bool, text: String) -> void:
	bad += int(not good)
	print(("  OK   " if good else "  ŹLE  ") + text)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame
