extends Node3D
## Mrożonki: w komorze nic nie tracą, w cieple topnieją dopiero po chwili, w kupie wolniej.
## godot --headless --path . --fixed-fps 60 res://tools/preview/thaw_check.tscn

const SPEED := 20.0   ## przyspieszenie czasu topnienia w teście

var house: JobHouse
var bad: int = 0


func _ready() -> void:
	house = load("res://scenes/houses/chlodnia.tscn").instantiate()
	house.use_layout(0)
	add_child(house)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var list: Array = []
	for s: ItemSlot in JobHouse.slots_in(house.layout):
		if ItemCatalog.quirk(s.kind) == "thaw" and s.support_slot() == null:
			var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
			it["slot"] = house.slot_path(s)
			it["node"] = String(s.name)
			list.append(it)
	house.spawn_items({"items": list})
	await _wait(2.0)
	var root: Node = house.get_node("Items")
	var alone: Grabbable = root.get_node("Labedz")
	var pair: Array[Grabbable] = [root.get_node("RybyA"), root.get_node("RybyB")]
	var cold: Grabbable = root.get_node("Mamut")
	var full: Dictionary = {}
	for item: Grabbable in [alone, pair[0], pair[1], cold]:
		full[item] = item.value
	_check("w komorze jest zimno", ColdZone.is_cold(self, cold.global_position))
	_check("na rampie ciepło", not ColdZone.is_cold(self, Vector3(-2.5, 0.5, 0.5)))
	alone.global_position = Vector3(-4.2, 0.4, 0.6)
	pair[0].global_position = Vector3(-1.2, 0.4, 0.4)
	pair[1].global_position = Vector3(-1.2, 0.4, 1.3)
	await _thaw(38.0)
	_check("pierwsze pół minuty bez strat", alone.value == full[alone])
	await _thaw(150.0)
	var a: float = 1.0 - alone.value / full[alone]
	var p: float = 1.0 - pair[0].value / full[pair[0]]
	_check("samotny łabędź topnieje (-%d%%)" % roundi(a * 100.0), a > 0.12 and a < 0.30)
	_check("ryby obok siebie wolniej (-%d%%)" % roundi(p * 100.0), p > 0.0 and p < a * 0.6)
	_check("mamut w komorze cały", cold.value == full[cold])
	await _thaw(600.0)
	a = 1.0 - alone.value / full[alone]
	_check("najwyżej połowa z hakiem (-%d%%)" % roundi(a * 100.0), a > 0.5 and a < 0.6)
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY %d" % bad)
	get_tree().quit(bad)


## Przewija topnienie o `time` sekund, nie czekając na fizykę.
func _thaw(time: float) -> void:
	var step: float = SPEED / 60.0
	for i in int(time / step):
		for item: Grabbable in house.items:
			for n in item.get_children():
				if n is ItemQuirk:
					n._wait -= step
					n._thaw(step, 0.0)
		if i % 20 == 0:
			await get_tree().physics_frame


func _wait(time: float) -> void:
	for i in int(time * 60.0):
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print("%s  %s" % ["ok " if ok else "ZLE", text])
	if not ok:
		bad += 1
