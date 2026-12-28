extends Node3D
## Nawiedzona Okazja: duch odnosi mebel zostawiony bez opieki, puszcza złapany, nie rusza pilnowanego i trzaska drzwiami.
## godot --headless --path . --fixed-fps 60 res://tools/preview/haunt_check.tscn [-- zdjecie.png]

const AT_HOME := Vector3(-5.0, 0.16, 1.2)      # salon
const AWAY := Vector3(5.2, 0.16, 0.9)          # biblioteka, przez dwie ściany

var player: Player
var ghost: Haunting
var bad: int = 0


func _ready() -> void:
	seed(7)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	add_child(ground)
	var house: Node3D = load("res://scenes/houses/stary_dwor.tscn").instantiate()
	add_child(house)
	ghost = house.get_node("Shell/Duch")
	player = load("res://scenes/player/player.tscn").instantiate()
	player.name = "1"
	add_child(player)
	player.global_position = Vector3(0, 0.1, -9)
	for door in house.get_node("Shell").get_children():
		if door is Door:
			door.interact()
	var item := Grabbable.new()
	var model: String = "gargulec"
	item.model = load("res://assets/models/meble/%s.glb" % model)
	item.model_scale = ItemCatalog.model_scale(model)
	item.mass = 60
	item.value = 1000.0
	item.name = "Probny"
	add_child(item)
	item.global_position = AT_HOME + Vector3.UP * (item.size.y * 0.5 + 0.02)
	await _wait(2.0)
	_check("nietknięty mebel ducha nie obchodzi", ghost.trips == 0 and not item.haunted)
	var home: Vector3 = item.global_position

	await _move(item)
	var time: float = await _until(func() -> bool: return item.haunted, 60.0)
	_check("zostawiony bez opieki: duch bierze po %.0f s" % time, item.haunted)
	if args.size() > 0:
		await _shot(item, args[0])
	time = await _until(func() -> bool: return ghost.trips == 1, 30.0)
	await _wait(1.0)
	_check("wrócił po %.0f s, %.2f m od swojego miejsca, wartość %.0f" % [time, item.global_position.distance_to(home), item.value],
		ghost.trips == 1 and item.global_position.distance_to(home) < 0.15 and item.value > 999.0)
	_check("znów zwykły przedmiot", not item.freeze and not item.haunted and item.collision_mask != 0)

	await _move(item)
	player.global_position = AWAY + Vector3(1.2, 0.05, 0)
	await _wait(45.0)
	_check("pilnowanego nie rusza", not item.haunted and item.global_position.distance_to(AWAY) < 1.0)

	player.global_position = Vector3(0, 0.1, -9)
	await _until(func() -> bool: return item.haunted, 60.0)
	await _wait(0.6)
	item.request_begin_hold(Vector3.ZERO, item.global_position)
	for i in 30:
		item.request_update_hold(item.global_position)
		await get_tree().physics_frame
	_check("złapany wraca do gracza", not item.haunted and not item.freeze and ghost.trips == 1 and item.collision_mask != 0)
	item.request_end_hold()
	await _move(item)
	await _wait(60.0)
	_check("po dwóch razach daje spokój", not item.haunted and ghost.trips == 1)
	_check("trzasnął drzwiami %d razy" % ghost.slams, ghost.slams >= 2)
	# Po seansie pomaga, także gdy ktoś stoi obok mebla, ale nie wyrywa go od razu po odstawieniu.
	await _move(item)
	player.global_position = AWAY + Vector3(1.2, 0.05, 0)
	ghost.please()
	item.linear_velocity = Vector3.ZERO
	ghost._left[item] = 0.0
	time = await _until(func() -> bool: return ghost.mode == Haunting.Mode.FETCH, 40.0)
	_check("daje chwilę po odstawieniu (%.1f s)" % time, time > 1.0 and time < 3.0)
	time = await _until(func() -> bool: return ghost.helped == 1, 40.0)
	_check("po seansie wynosi mebel, choć ktoś stoi obok (%.0f s)" % time, ghost.helped == 1)
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY %d" % bad)
	get_tree().quit(bad)


func _move(item: Grabbable) -> void:
	item.touched = true
	item.linear_velocity = Vector3.ZERO
	item.global_position = AWAY + Vector3.UP * (item.size.y * 0.5 + 0.02)
	await _wait(0.5)


func _until(what: Callable, limit: float) -> float:
	var t: float = 0.0
	while t < limit and not what.call():
		await get_tree().physics_frame
		t += 1.0 / 60.0
	return t


func _wait(time: float) -> void:
	for i in int(time * 60.0):
		await get_tree().physics_frame


func _check(what: String, ok: bool) -> void:
	print("  ", "OK  " if ok else "ŹLE ", what)
	if not ok:
		bad += 1


func _shot(item: Grabbable, path: String) -> void:
	await _wait(0.8)
	var cam := Camera3D.new()
	add_child(cam)
	cam.global_position = item.global_position + Vector3(0.4, 0.9, 3.0)
	cam.look_at(item.global_position + Vector3.UP * 0.35)
	cam.current = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	cam.queue_free()
