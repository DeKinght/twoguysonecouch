extends Node3D
## Klatki schodowe: babcia poi kompotem, nerwus rzuca kapciem w hałaśliwego (kto odejdzie, nie obrywa), kosz za oknem kamienicy zwozi lekkie rzeczy
## gładko, a ciężkie zrzuca; w bloku prezes Zenon waży swoje, a poproszony wysiada i wraca.
## godot --headless --path . --fixed-fps 60 res://tools/preview/stairs_check.tscn

var bad: int = 0
var me: Player


func _ready() -> void:
	seed(4)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	add_child(ground)
	var old := (load("res://scenes/houses/czwarte.tscn") as PackedScene).instantiate() as JobHouse
	old.use_layout(0)
	add_child(old)
	var items: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for s: ItemSlot in JobHouse.slots_in(old.layout):
		if String(s.name) in ["Globus", "Pianino", "Walizka"]:
			var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
			it["slot"] = old.slot_path(s)
			it["node"] = String(s.name)
			it["required"] = true
			items.append(it)
	old.spawn_items({"id": "test", "items": items})
	me = load("res://scenes/player/player.tscn").instantiate()
	me.name = "1"
	add_child(me)
	var shell := old.get_node("Shell")
	var granny := shell.get_node("Sasiad1") as NosyNeighbour
	me.global_position = granny.to_global(Vector3(0, 0.05, 1.1))
	await _wait(1.0)
	var things: Dictionary = {}
	for it: Grabbable in old.items:
		things[String(it.name)] = it

	granny.knock()
	await _wait(0.6)
	_ok(granny.open > 0.0 and me.gear.buff_left() > 0.0 and granny._guest.visible, "kompot na siłę (%.0f s)" % me.gear.buff_left())
	await _wait(5.0)
	_ok(granny.open <= 0.0 and not granny._guest.visible, "drzwi znów zamknięte")

	var grump := shell.get_node("Sasiad3") as NosyNeighbour
	me.global_position = grump.to_global(Vector3(0, 0.05, 1.2))
	me.velocity = Vector3.ZERO
	await _wait(1.0)
	_ok(grump.thrown == 0, "cisza = spokój")
	var globe: Grabbable = things["Globus"]
	globe.sleeping = false
	globe.global_position = grump.to_global(Vector3(0.6, 0.6, 1.4))
	await _wait(0.8)
	globe.value -= 40.0
	await _wait(1.6)
	_ok(grump.thrown == 1 and grump.hits == 1, "obite na jego piętrze: kapeć trafia stojącego")
	grump._calm = 0.0
	await _wait(2.0)
	globe.value -= 40.0
	while grump.thrown < 2:
		await get_tree().physics_frame
	me.global_position = grump.to_global(Vector3(-0.2, 0.05, 3.0))
	await _wait(1.5)
	_ok(grump.hits == 1, "kto odskoczy, nie obrywa (rzutów %d, trafień %d)" % [grump.thrown, grump.hits])

	var hoist := shell.get_node("Kosz") as FreightHoist
	me.global_position = Vector3(-8.0, 0.1, -9.0)
	hoist.ask()
	await _wait(14.0)
	_ok(absf(hoist.y - hoist.top) < 0.01, "pusty kosz na czwartym (%.2f m)" % hoist.y)
	_ok(hoist._wall.disabled, "szlaban w drzwiach podniesiony")
	await _put(hoist, globe)
	_ok(globe.mass < hoist.heavy and hoist.text().contains("w dół"), hoist.text())
	var worth: float = globe.value
	hoist.ask()
	await _wait(5.0)
	_ok(not hoist._wall.disabled and hoist.y > 2.0 and hoist.y < 11.0, "w połowie drogi (%.1f m) okno zamknięte szlabanem" % hoist.y)
	await _wait(9.0)
	_ok(hoist.y < 0.01 and hoist.crashes == 0 and globe.value >= worth - 1.0 and globe.global_position.y < 1.2, "globus na chodniku bez szkód (y %.2f)" % globe.global_position.y)
	globe.global_position = Vector3(-8.0, 0.6, -7.0)
	hoist.ask()
	await _wait(14.0)
	var piano: Grabbable = things["Pianino"]
	await _put(hoist, piano)
	worth = piano.value
	hoist.ask()
	await _wait(5.0)
	_ok(hoist.crashes == 1 and piano.value < worth, "pianino %.0f kg: lina puszcza, %.0f -> %.0f" % [piano.mass, worth, piano.value])

	var block := (load("res://scenes/houses/winda.tscn") as PackedScene).instantiate() as JobHouse
	block.use_layout(0)
	block.position = Vector3(40, 0, 0)
	add_child(block)
	await _wait(0.5)
	var lift := block.get_node("Shell/Winda") as Lift
	var zenon := block.get_node("Shell/Zenon") as LiftLodger
	_ok(is_equal_approx(lift.load_mass(), LiftLodger.MASS), "pusta winda waży %.0f kg Zenona" % lift.load_mass())
	zenon.ask()
	_ok(zenon.away <= 0.0, "przy zamkniętych drzwiach nie wysiada")
	lift.press(0)
	await _wait(1.5)
	zenon.ask()
	await _wait(0.3)
	_ok(zenon.away > 0.0 and lift.load_mass() < 1.0 and zenon._guest.global_position.x < lift.global_position.x, "wysiadł, udźwig wolny")
	zenon.away = 0.2
	await _wait(0.6)
	_ok(zenon.away <= 0.0 and is_equal_approx(lift.load_mass(), LiftLodger.MASS), "i wrócił")
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(bad)


func _put(hoist: FreightHoist, it: Grabbable) -> void:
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
