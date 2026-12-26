extends Node3D
## Stary dwór: schody-zjeżdżalnia zwożą mebel bez szkód i gracza na dół, seans zamienia Hieronima w tragarza, organy każą mu tańczyć,
## obudzona prababcia trzaska drzwiami, regał obraca się i wraca, hrabia patrzy na gracza.
## godot --headless --path . --fixed-fps 60 res://tools/preview/manor_check.tscn

var bad: int = 0
var player: Player


func _ready() -> void:
	seed(3)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	add_child(ground)
	var house := (load("res://scenes/houses/stary_dwor.tscn") as PackedScene).instantiate() as JobHouse
	add_child(house)
	house.spawn_items({"id": "test", "items": []})
	player = load("res://scenes/player/player.tscn").instantiate()
	player.name = "1"
	add_child(player)
	player.global_position = Vector3(0, 0.1, -9)
	var shell := house.get_node("Shell")
	var stairs := shell.get_node("Schody") as SlideStairs
	var ghost := shell.get_node("Duch") as Haunting

	# schody
	var item := _item("fotel_uszak", Vector3(2.08, 3.35, 3.30))
	await _wait(1.0)
	var worth: float = item.value
	item.global_position = Vector3(2.05, 0.16 + 2.9 + item.size.y * 0.5 + 0.1, 0.0) + Vector3(0, 0, 2.2)
	stairs.pull()
	_ok(not stairs.ready_for(), "wajcha działa raz")
	await _wait(1.2)
	_ok(absf(stairs._steps[8].rotation.x) > 0.6, "stopnie leżą (%.2f rad)" % stairs._steps[8].rotation.x)
	await _wait(5.5)
	_ok(item.global_position.y < 1.3 and item.global_position.z < -0.8, "fotel zjechał na dół (y %.2f, z %.2f)" % [item.global_position.y, item.global_position.z])
	_ok(item.value >= worth * 0.98, "bez szkód (%.0f z %.0f)" % [item.value, worth])
	player.global_position = Vector3(2.08, 3.05, 1.9)
	player.velocity = Vector3.ZERO
	await _wait(1.6)
	_ok(stairs.rides >= 1, "gracz pojechał (y %.2f)" % player.global_position.y)
	await _wait(5.0)
	_ok(stairs.ready_for() and absf(stairs._steps[8].rotation.x) < 0.01, "stopnie wróciły")
	player.global_position = Vector3(0, 0.1, -9)

	# seans: ruszony mebel ląduje przed domem
	item.global_position = Vector3(5.6, 0.16 + item.size.y * 0.5 + 0.02, -0.9)
	item.touched = false
	item.linear_velocity = Vector3.ZERO
	await _wait(1.2)
	item.touched = true
	var table := shell.get_node("Seans") as SeanceTable
	table.interact()
	_ok(table.left > 0.0 and ghost.kind > 0.0, "seans trwa, duch uczynny")
	await _wait(1.6)
	_ok(table._top.position.y > 0.3, "stół lewituje (%.2f m)" % table._top.position.y)
	var t: float = await _until(func() -> bool: return ghost.helped >= 1, 30.0)
	await _wait(1.0)
	_ok(ghost.helped == 1 and item.global_position.z < -2.9, "duch wyniósł fotel przed dom po %.0f s (%s)" % [t, item.global_position.snapped(Vector3.ONE * 0.1)])
	_ok(item.value >= worth * 0.98 and not item.haunted and not item.freeze, "fotel cały i zwykły (%.0f)" % item.value)
	await _wait(3.0)
	_ok(absf(table._top.position.y) < 0.02, "stół z powrotem na podłodze")

	# organy
	for toy in shell.get_children():
		if toy is HouseToy and toy.kind == "organy":
			toy.interact()
	await _wait(0.5)
	_ok(ghost.mode == Haunting.Mode.DANCE, "przy organach tańczy")
	await _until(func() -> bool: return ghost.mode != Haunting.Mode.DANCE, 20.0)

	# prababcia
	for d in shell.get_children():
		if d is Door and not d.is_open:
			d.interact()
	await _wait(1.5)
	var before: int = ghost.slams
	var gran := shell.get_node("Prababcia") as SleepyGhost
	player.global_position = Vector3(4.6, 3.4, 0.0)
	await _wait(0.2)
	gran.interact()
	_ok(ghost.kind <= 0.0, "koniec uprzejmości")
	await _wait(0.6)
	_ok(gran._body.rotation.x > 0.5, "prababcia usiadła (%.2f rad)" % gran._body.rotation.x)
	await _wait(7.0)
	_ok(ghost.slams - before >= 3, "Hieronim trzasnął %d razy" % (ghost.slams - before))
	_ok(gran.awake <= 0.0 and absf(gran._body.rotation.x) < 0.01, "i znów śpi")

	# regał i hrabia
	var case := shell.get_node("RegalObrotowy") as PivotCase
	case.interact()
	await _wait(2.0)
	_ok(absf(case._case.rotation.y - PI) < 0.01 and absf(case._case.position.z) < 0.01, "regał pokazał kryjówkę")
	case.interact()
	await _wait(2.0)
	_ok(absf(case._case.rotation.y) < 0.01, "i ją schował")
	var count := shell.get_node("Hrabia") as TurningHead
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	cam.global_position = count.global_position + Vector3(2.0, 0.2, -2.0)
	await _wait(2.0)
	var one: float = count._head.rotation.y
	cam.global_position = count.global_position + Vector3(-2.0, 0.2, -2.0)
	await _wait(2.0)
	_ok(absf(one - count._head.rotation.y) > 1.0, "hrabia wodzi głową (%.2f -> %.2f)" % [one, count._head.rotation.y])
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(bad)


func _item(model: String, at: Vector3) -> Grabbable:
	var item := (load("res://scenes/items/grabbable.tscn") as PackedScene).instantiate() as Grabbable
	item.model = load(ItemCatalog.model_path(model))
	item.model_scale = ItemCatalog.model_scale(model)
	item.mass = 40
	item.value = 1000.0
	item.name = "Probny"
	add_child(item)
	item.global_position = at + Vector3.UP * (item.size.y * 0.5 + 0.02)
	return item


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
