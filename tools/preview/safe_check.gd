extends Node3D
## Sejf na kółkach: po równym rusza go jedna osoba, zwykła rzecz tej masy stoi, a ze schodów zjeżdża sam.
## godot --headless --path . --fixed-fps 60 res://tools/preview/safe_check.tscn

const ONE_PLAYER := 500.0  # Grabber.max_force

var house: JobHouse
var bad: int = 0


func _ready() -> void:
	house = load("res://scenes/houses/fabryka_postep.tscn").instantiate()
	house.use_layout(0)
	add_child(house)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var list: Array = []
	for s: ItemSlot in JobHouse.slots_in(house.layout):
		if s.kind == "m_sejf":
			var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
			it["slot"] = house.slot_path(s)
			it["node"] = String(s.name)
			list.append(it)
	house.spawn_items({"items": list})
	await _wait(3.0)
	var safe: Grabbable = house.items[0]
	_check("sejf %.0f kg wymaga 3-4 osób do dźwignięcia" % safe.mass,
			safe.mass * 9.8 > 2.0 * ONE_PLAYER and safe.mass * 9.8 < 4.0 * ONE_PLAYER)
	var at: Vector3 = safe.global_position
	await _wait(2.0)
	_check("nietknięty stoi", at.distance_to(safe.global_position) < 0.02)
	var wheels: float = await _push(safe)
	_check("jedna osoba pcha go po równym (%.2f m w 1,5 s)" % wheels, wheels > 0.6)
	safe.physics_material_override = null
	var plain: float = await _push(safe)
	_check("bez kółek ani drgnie (%.2f m)" % plain, plain < 0.1)
	safe.queue_free()
	await _wait(0.2)
	house.items.clear()
	house.spawn_items({"items": list})
	await _wait(1.0)
	safe = house.items[-1]
	# krawędź podestu: dwa kroki w dół i dalej robi to sam
	safe.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 3.5, 2.9))
	safe.linear_velocity = Vector3(0, 0, -0.8)
	var fastest: float = 0.0
	var steps: int = 0
	while steps < 60 * 8 and safe.global_position.y > 0.9:
		await get_tree().physics_frame
		fastest = maxf(fastest, safe.linear_velocity.length())
		steps += 1
	_check("ze schodów zjeżdża sam (%.1f s, %.1f m/s, y %.2f)" % [steps / 60.0, fastest, safe.global_position.y],
			safe.global_position.y < 0.9 and fastest > 2.0)
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY %d" % bad)
	get_tree().quit(bad)


## Pcha jedna osoba przez 1,5 s po posadzce hali; zwraca przebytą drogę.
func _push(item: Grabbable) -> float:
	item.global_transform = Transform3D(Basis.IDENTITY, Vector3(3.0, 0.75, 0.2))
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	item.sleeping = false
	await _wait(1.0)
	var from: Vector3 = item.global_position
	for i in 90:
		item.sleeping = false
		item.apply_force(Vector3(ONE_PLAYER, 0, 0), Vector3(0, 0.1, 0))
		await get_tree().physics_frame
	return from.distance_to(item.global_position)


func _wait(time: float) -> void:
	for i in int(time * 60.0):
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print("%s  %s" % ["ok " if ok else "ZLE", text])
	if not ok:
		bad += 1
