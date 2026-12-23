extends Node3D
## Trumna: równo - zamknięta, przechylona - wieko się otwiera i kosztuje, potem się zamyka.
## godot --headless --path . --fixed-fps 60 res://tools/preview/coffin_check.tscn [-- plik.png]

var bad: int = 0


func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(20, 1, 20)
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	add_child(floor_body)
	var i: int = 0
	for model: String in ["trumna_debowa", "trumna_turbo"]:
		await _run(model, i)
		i += 1
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY %d" % bad)
	get_tree().quit(bad)


func _run(model: String, index: int) -> void:
	Ledger.reset()
	var item: Grabbable = (load("res://scenes/items/grabbable.tscn") as PackedScene).instantiate()
	item.model = load("res://assets/models/meble/%s.glb" % model)
	item.model_scale = 1.0
	item.item_name = model
	item.mass = 70.0
	item.value = 5000.0
	item.durability = 100.0
	var quirk := ItemQuirk.new()
	quirk.kind = "coffin"
	add_child(item)
	item.add_child(quirk)
	item.freeze = true
	item.position = Vector3(0, 1.0, index * 3.0)
	await _wait(0.5)
	await _tilt(item, 10.0)
	_check("%s: 10 stopni - zamknięta, bez kosztu" % model, not quirk._lid_open and Ledger.total_lost() == 0)
	await _tilt(item, 20.0)
	await _wait(0.3)
	_check("20 stopni - uchyla się (%.0f°)" % quirk._lid_angle, not quirk._lid_open and quirk._lid_angle > 3.0 and Ledger.total_lost() == 0)
	await _tilt(item, 35.0)
	await _wait(1.0)
	_check("35 stopni - otwarta na %.0f°, koszt %d" % [quirk._lid_angle, Ledger.total_lost()], quirk._lid_open and quirk._lid_angle > 100.0 and Ledger.total_lost() == 500)
	await _tilt(item, 0.0)
	await _photo(index)
	await _wait(1.0)
	_check("jeszcze otwarta, koszt raz", quirk._lid_open and Ledger.total_lost() == 500)
	await _wait(3.0)
	_check("postała równo - zamknięta (%.0f°)" % quirk._lid_angle, not quirk._lid_open and quirk._lid_angle < 1.0)
	item.queue_free()
	await _wait(0.2)


func _tilt(item: Grabbable, degrees: float) -> void:
	var from: float = rad_to_deg(item.rotation.x)
	for i in 30:
		item.rotation.x = deg_to_rad(lerpf(from, degrees, (i + 1) / 30.0))
		await get_tree().physics_frame


func _photo(index: int) -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		return
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	add_child(sun)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.look_at_from_position(Vector3(0.7, 2.5, 1.9 + index * 3.0), Vector3(0.05, 0.95, index * 3.0))
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args[0].replace(".png", "%d.png" % index))


func _wait(time: float) -> void:
	for i in int(time * 60.0):
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print("%s  %s" % ["ok " if ok else "ZLE", text])
	if not ok:
		bad += 1
