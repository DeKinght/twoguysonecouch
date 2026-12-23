extends Node3D
## Dziwne skrzynie: nietknięte śpią spokojnie, ruszone ciekną / tykają / podskakują.
## godot --headless --path . --fixed-fps 60 res://tools/preview/quirk_check.tscn

var house: JobHouse
var bad: int = 0


func _ready() -> void:
	house = load("res://scenes/houses/magazyn.tscn").instantiate()
	house.use_layout(0)
	add_child(house)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var list: Array = []
	for s: ItemSlot in JobHouse.slots_in(house.layout):
		if not ItemCatalog.quirk(s.kind) in ["leak", "tick", "bark"]:
			continue
		var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
		it["slot"] = house.slot_path(s)
		it["node"] = String(s.name)
		list.append(it)
	house.spawn_items({"items": list})
	await _wait(6.0)
	var root: Node = house.get_node("Items")
	var asleep: bool = true
	for item: Grabbable in house.items:
		asleep = asleep and item.sleeping
	_check("nietknięte skrzynie śpią (%d)" % house.items.size(), asleep)
	_check("bez ruszania nie ma plam", _spots(root) == 0)

	var leak: Grabbable = root.get_node("Cieknie")
	await _drag(leak, Vector3(0, 0, -1.4), 4.0)
	_check("niesiona zostawia plamy (%d)" % _spots(root), _spots(root) >= 3)
	var tick: Grabbable = root.get_node("Tyka")
	var odd: ItemQuirk = _quirk(tick)
	await _drag(tick, Vector3(0, 0, -4.0), 0.9)
	_check("trzęsiona dzwoni (trzęsienie %.2f)" % odd._shake, odd._player.stream == ItemQuirk.ALARM)
	var bark: Grabbable = root.get_node("Szczeka")
	var y0: float = bark.global_position.y
	var top: float = 0.0
	var price: float = bark.value
	bark.sleeping = false
	bark.apply_central_impulse(Vector3(0, 0, -1.5) * bark.mass)
	bark.can_sleep = false
	for i in 60 * 14:
		await get_tree().physics_frame
		top = maxf(top, bark.global_position.y - y0)
	_check("ruszona podskakuje (%.2f m)" % top, top > 0.02 and top < 0.4)
	_check("od podskoków nie traci na wartości", is_equal_approx(price, bark.value))
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY %d" % bad)
	get_tree().quit(bad)


func _drag(item: Grabbable, speed: Vector3, time: float) -> void:
	item.sleeping = false
	item.global_position.y += 0.35
	for i in int(time * 60.0):
		item.linear_velocity = speed * (1.0 if (i / 60) % 2 == 0 else -1.0)
		await get_tree().physics_frame


func _spots(root: Node) -> int:
	return root.get_children().filter(func(n: Node) -> bool: return n is SlipZone).size()


func _quirk(item: Node) -> ItemQuirk:
	for n in item.get_children():
		if n is ItemQuirk:
			return n
	return null


func _wait(time: float) -> void:
	for i in int(time * 60.0):
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print("%s  %s" % ["ok " if ok else "ZLE", text])
	if not ok:
		bad += 1
