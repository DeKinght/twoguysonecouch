extends Node3D
## Fabryka „Postęp”: węgiel uruchamia linię (koła, taśma, prasa), przesada kończy się gwizdkiem, para gasnie sama; podnośnik z parą zwozi sejf gładko,
## bez pary spada z hukiem, lekkie rzeczy da się zwieźć korbą, nad gapiem platforma czeka.
## godot --headless --path . --fixed-fps 60 res://tools/preview/mill_check.tscn

var bad: int = 0
var hoist: FreightHoist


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
	var house := (load("res://scenes/houses/fabryka_postep.tscn") as PackedScene).instantiate() as JobHouse
	house.use_layout(0)
	add_child(house)
	var shell := house.get_node("Shell")
	var items: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for s: ItemSlot in JobHouse.slots_in(house.layout):
		if String(s.name) in ["Sejf", "Globus"]:
			var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
			it["slot"] = house.slot_path(s)
			it["node"] = String(s.name)
			it["required"] = true
			items.append(it)
	house.spawn_items({"id": "test", "items": items})
	var me: Player = load("res://scenes/player/player.tscn").instantiate()
	me.name = "1"
	add_child(me)
	me.global_position = Vector3(4.6, 0.1, -1.4)
	await _wait(1.0)
	var steam := shell.get_node("Helena") as SteamWorks
	hoist = shell.get_node("Podnosnik") as FreightHoist
	var safe: Grabbable
	var globe: Grabbable
	for it: Grabbable in house.items:
		if String(it.name) == "Sejf":
			safe = it
		else:
			globe = it

	_ok(not steam.running() and hoist.text().contains("korbą"), "zimna Helena: %s" % hoist.text())
	# lekka rzecz na korbę: na górę pusto, z góry z globusem
	for i in 8:
		hoist.ask()
		await _wait(0.6)
	_ok(absf(hoist.y - hoist.top) < 0.01, "korbą na górę: %.2f m" % hoist.y)
	await _put(globe)
	var turns: int = 0
	while hoist.y > 0.01 and turns < 14:
		hoist.ask()
		turns += 1
		await _wait(0.6)
	_ok(hoist.y < 0.02 and hoist.crashes == 0 and globe.global_position.y < 1.6, "globus zjechał korbą w %d obrotach (y %.2f)" % [turns, globe.global_position.y])
	globe.global_position = Vector3(4.5, 0.8, -0.5)

	# sejf bez pary
	for i in 8:
		hoist.ask()
		await _wait(0.6)
	await _put(safe)
	var worth: float = safe.value
	hoist.ask()
	await _wait(3.0)
	_ok(hoist.crashes == 1 and hoist.y < 0.01, "sejf %.0f kg bez pary: łubudu" % safe.mass)
	_ok(safe.value < worth, "i kosztuje: %.0f -> %.0f" % [worth, safe.value])
	hoist.ask()
	await _wait(1.0)
	_ok(hoist.y < 0.01, "w górę bez pary nie drgnie")

	# para
	for i in 2:
		steam.shovel()
		await _wait(0.9)
	await _wait(1.5)
	_ok(steam.running() and hoist.powered(), "po dwóch szuflach pracuje, ciśnienie %d%%" % roundi(steam.pressure * 100))
	hoist.ask()
	await _wait(6.0)
	_ok(absf(hoist.y - hoist.top) < 0.01 and safe.global_position.y > 2.6, "para wwozi sejf na piętro (y %.2f)" % safe.global_position.y)
	_ok(steam.stamps >= 3, "prasa wybiła %d trybików" % steam.stamps)
	me.global_position = hoist.to_global(Vector3(0.0, 0.05, 0.2))
	hoist.ask()
	await _wait(3.0)
	_ok(hoist.y > 1.0, "nad gapiem czeka na %.2f m" % hoist.y)
	me.global_position = Vector3(4.6, 0.1, -1.4)
	worth = safe.value
	await _wait(5.0)
	_ok(hoist.y < 0.01 and hoist.crashes == 1 and safe.value >= worth - 1.0, "z parą sejf zjechał bez szkód")

	for i in 3:
		steam.shovel()
		await _wait(0.8)
	_ok(steam.blown >= 1, "za dużo węgla: gwizdek i %d%%" % roundi(steam.pressure * 100))
	me.global_position = steam.ram_at + Vector3(0.0, 0.05, 0.0)
	for i in 300:
		me.global_position = steam.ram_at + Vector3(0.0, 0.02, 0.0)
		await get_tree().physics_frame
		if steam.squashed > 0:
			break
	_ok(steam.squashed == 1, "prasa odrzuca trybik z butami")
	me.global_position = Vector3(4.6, 0.1, -1.4)
	steam.pressure = 0.13
	await _wait(9.0)
	_ok(not steam.running() and steam.speed <= 0.0, "bez węgla staje")
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(bad)


func _put(it: Grabbable) -> void:
	it.sleeping = false
	it.global_transform = Transform3D(Basis.IDENTITY, hoist.to_global(Vector3(0.0, hoist.y + 0.10 + it.size.y * 0.5, 0.0)))
	it.linear_velocity = Vector3.ZERO
	it.angular_velocity = Vector3.ZERO
	await _wait(1.0)


func _ok(good: bool, text: String) -> void:
	bad += int(not good)
	print(("  OK   " if good else "  ŹLE  ") + text)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await get_tree().physics_frame
