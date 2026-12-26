extends Node3D
## Winda w bloku: przejazd z rzeczami i graczem, przeciążenie i uwolnienie, zablokowane drzwi.
## godot --headless --path . --fixed-fps 60 res://tools/preview/lift_check.tscn

var lift: Lift
var house: JobHouse
var bad: int = 0


func _ready() -> void:
	house = load("res://scenes/houses/winda.tscn").instantiate()
	house.use_layout(0)
	add_child(house)
	lift = house.get_node("Shell/Winda")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var list: Array = []
	for s: ItemSlot in JobHouse.slots_in(house.layout):
		var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
		it["slot"] = house.slot_path(s)
		it["node"] = String(s.name)
		list.append(it)
	house.spawn_items({"items": list})
	while Time.get_ticks_msec() < 5000:
		await get_tree().physics_frame
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player.name = "1"
	add_child(player)
	var floor0: Vector3 = lift.to_global(Vector3(1.0, 0.0, 0.0))
	# 1. drzwi, wsiadanie, jazda na czwarte
	lift.press(0)
	await _wait(1.5)
	_check("drzwi na parterze otwarte", lift._open[0] == 1.0 and lift.phase == Lift.Phase.IDLE)
	var zenon := house.get_node("Shell/Zenon") as LiftLodger
	zenon.ask()                              # z prezesem w kabinie fortepian i człowiek to już ponad limit
	zenon.away = 999.0
	_check("prezes Zenon wysiadł, limit cały", lift.load_mass() < 1.0)
	var piano: Grabbable = _put("Fortepian", floor0 + Vector3(0.49, 0.75, 0.0), Vector3(0, 0, 90))
	player.global_position = floor0 + Vector3(-0.55, 0.1, -0.5)
	await _wait(1.5)
	print("gracz: warstwa %d, w dole %s, pozycja %s" % [player.collision_layer, player.net_down, lift.car.to_local(player.global_position)])
	print("fortepian %.0f kg, w kabinie %.0f kg" % [piano.mass, lift.load_mass()])
	lift.press(4)
	await _wait(1.0)
	var worst: float = 0.0
	for i in 60 * 16:
		await get_tree().physics_frame
		worst = maxf(worst, absf(player.global_position.y - lift.car.global_position.y - 0.0))
		if lift.phase == Lift.Phase.IDLE:
			break
	_check("dojechała na 4. piętro", lift.at == 4 and is_equal_approx(lift.car.position.y, lift.floors[4]))
	_check("gracz jedzie razem z podłogą (odchyłka %.2f)" % worst, worst < 0.35)
	_check("fortepian stoi w kabinie", piano.global_position.y - lift.car.global_position.y > 0.2 and lift._bodies().has(piano))
	# 2. przeciążenie w dół
	_put("Frania", lift.car.global_position + Vector3(0.55, 0.05, 0.48), Vector3.ZERO)
	player.global_position = lift.car.to_global(Vector3(0.52, 0.05, -0.45))   # fortepian przy osiadaniu spycha go na próg
	lift.limit = 300.0
	await _wait(1.5)
	print("w kabinie %.0f kg" % lift.load_mass())
	print("w drzwiach: ", lift._doorway_blocked())
	lift.press(0)
	await _wait(14.0)
	_check("przeciążona stoi między piętrami (y %.2f)" % lift.car.position.y, lift.phase == Lift.Phase.STUCK)
	var kicks: int = 0
	while lift.phase == Lift.Phase.STUCK and kicks < 9:
		lift.press(2)
		kicks += 1
		await _wait(0.3)
	await _wait(8.0)
	_check("po %d uderzeniach otworzyła się na piętrze %d" % [kicks, lift.at], lift.phase == Lift.Phase.IDLE and lift._open[lift.at] == 1.0)
	# 3. coś w drzwiach
	var box: Grabbable = _put("KartonDziecka", lift.to_global(Vector3(0.08, lift.floors[lift.at] + 0.05, 0.0)), Vector3.ZERO)
	await _wait(0.6)
	var was: int = lift.at
	lift.press(0 if was != 0 else 1)
	await _wait(0.4)
	_check("z kartonem w drzwiach nie rusza", lift.phase == Lift.Phase.IDLE and lift.at == was)
	box.global_position += Vector3(-1.5, 0.3, 0.0)
	print("BŁĘDY: %d" % bad)
	get_tree().quit()


func _put(n: String, at: Vector3, deg: Vector3) -> Grabbable:
	var it: Grabbable = house.get_node("Items/" + n)
	it.global_rotation_degrees = deg
	it.global_position = at + Vector3(0, it.size.y * 0.5 if deg == Vector3.ZERO else 0.0, 0)
	it.sleeping = false
	return it


func _wait(sec: float) -> void:
	for i in roundi(sec * 60.0):
		await get_tree().physics_frame


func _check(what: String, ok: bool) -> void:
	print(("OK  " if ok else "ŹLE ") + what)
	bad += 0 if ok else 1
