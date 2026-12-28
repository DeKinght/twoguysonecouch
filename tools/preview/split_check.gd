extends Node3D
## Rozwód: mediator wskazuje właściciela trzymanej rzeczy i liczy resztę, talerze lecą nad chodnikiem i trafiają tylko tego, kto w nie wejdzie,
## rozejm je zatrzymuje, laleczka voodoo też.
## godot --headless --path . --fixed-fps 60 res://tools/preview/split_check.tscn

var bad: int = 0


func _ready() -> void:
	seed(6)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	add_child(ground)
	var house := (load("res://scenes/houses/rozwod.tscn") as PackedScene).instantiate() as JobHouse
	house.use_layout(0)
	add_child(house)
	var items: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for s: ItemSlot in JobHouse.slots_in(house.layout):
		if String(s.name) in ["Hantle", "KartonJej1", "Gitara"]:
			var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
			it["slot"] = house.slot_path(s)
			it["node"] = String(s.name)
			it["required"] = true
			it["side"] = int(String(s.name) in house.his_slots.split(",", false))
			items.append(it)
	house.spawn_items({"id": "test", "items": items})
	var shell := house.get_node("Shell")
	var me: Player = load("res://scenes/player/player.tscn").instantiate()
	me.name = "1"
	add_child(me)
	me.global_position = Vector3(0, 0.1, -10.5)
	await _wait(1.0)

	var med := shell.get_node("Mediator") as Mediator
	med.interact()
	await _wait(0.5)
	_ok(med.side == -1 and med._boards[0].rotation.x > -0.2 and med._boards[1].rotation.x > -0.2, "z pustymi rękami liczy: obie tabliczki w górze")
	var hands: Skeleton3D = shell.get_node("MediatorPostac").find_children("*", "Skeleton3D", true, false)[-1]
	await hands.skeleton_updated
	for i in 2:
		var gap: float = Pedestrian.grip_of(hands, 1 - i, 1.0).origin.distance_to(med.to_global(med.grip(i).origin))
		_ok(gap < 0.03, "tabliczka %s w dłoni, a nie obok (%.0f cm)" % [["jej", "jego"][i], gap * 100.0])
	await _wait(3.5)
	for it: Grabbable in house.items:
		me.grabber.held = it
		med.interact()
		me.grabber.held = null
		await _wait(0.6)
		var want: int = int(String(it.name) != "KartonJej1")
		_ok(med.side == want and med._boards[want].rotation.x > -0.2 and med._boards[1 - want].rotation.x < -0.9, "%s: %s" % [it.name, ["jej", "jego"][med.side]])
		await _wait(3.4)

	var fight := shell.get_node("Klotnia") as PlateFight
	me.global_position = Vector3(0, 0.1, -8.0)
	var t: float = await _until(func() -> bool: return fight.throws >= 2, 40.0)
	await _wait(1.5)
	_ok(fight.throws >= 2 and fight.hits == 0, "dwa rzuty w %.0f s, nikt nie oberwał z daleka" % t)
	var low: float = 9.0
	var high: float = 0.0
	fight._next = 0.0
	await _until(func() -> bool: return not fight._flying.is_empty(), 5.0)
	while not fight._flying.is_empty():
		var p: Vector3 = (fight._flying[0][0] as Node3D).position
		if absf(p.x) < 1.0:
			low = minf(low, p.y)
			high = maxf(high, p.y)
		await get_tree().physics_frame
	_ok(low > 1.4 and high < 2.2, "nad chodnikiem lecą na wysokości %.2f-%.2f m" % [low, high])
	fight._next = 0.0
	for i in 600:
		me.global_position = Vector3(-0.2, 0.17, fight.thrower[0].z + 0.22)
		me.velocity = Vector3.ZERO
		await get_tree().physics_frame
		if fight.hits > 0:
			break
		if fight._flying.is_empty():
			fight._next = minf(fight._next, 0.2)
	_ok(fight.hits == 1, "kto stoi na linii, obrywa")
	me.global_position = Vector3(0, 0.1, -8.0)
	fight.ask_truce(0)
	var n: int = fight.throws
	fight._next = 0.0
	await _wait(8.0)
	_ok(fight.truce > 30.0 and fight.throws == n, "rozejm trzyma")
	fight.truce = 0.0
	(shell.get_node("Laleczka") as VoodooDoll).interact()
	_ok(fight.truce > 5.0 and fight._labels[1].text != "", "laleczka: %s" % fight._labels[1].text)
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(bad)


func _ok(fine: bool, what: String) -> void:
	print(("OK   " if fine else "ŹLE  ") + what)
	bad += 0 if fine else 1


func _until(what: Callable, limit: float) -> float:
	var t: float = 0.0
	while t < limit and not what.call():
		await get_tree().physics_frame
		t += 1.0 / 60.0
	return t


func _wait(s: float) -> void:
	for i in int(s * 60):
		await get_tree().physics_frame
