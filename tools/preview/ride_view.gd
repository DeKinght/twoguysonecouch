extends Node
## Podsumowanie z planszą trasy i napisy jazdy - zdjęcia.
## xvfb-run godot --path . --windowed --resolution 1920x1080 res://tools/preview/ride_view.tscn -- <katalog>

func _ready() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dir)
	var back := ColorRect.new()
	back.color = Color("6f8f6a")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var layer := CanvasLayer.new()
	add_child(layer)
	var world := WorldGenerator.new()
	var session := JobSession.new()
	session.set_physics_process(false)
	var drive := DriveStyle.new()
	drive.set_physics_process(false)
	session.add_child(drive)
	add_child(session)
	var hud := HudDrive.new()
	layer.add_child(hud)
	await get_tree().process_frame
	var van := (load("res://scenes/vehicles/van.tscn") as PackedScene).instantiate() as Van
	van.freeze = true
	add_child(van)
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	van.net_seats = PackedInt32Array([1, 0, 0, 0])
	add_child(player)
	for e: Array in [["near", "BY AN INCH!", 150], ["drift", "DRIFT 2.4 S", 310], ["schody", "STAIRS ARE FASTER!", 520]]:
		drive._rpc_score(e[0], e[1], e[2], drive.points + int(e[2]), drive.hits + 1)
		await get_tree().create_timer(0.25).timeout
	van.net_radio = Vector3i(3, 1, -1)
	await get_tree().create_timer(0.8).timeout
	drive.left = 3.0
	await _shot(dir + "/jazda.png")
	hud.queue_free()
	player.queue_free()
	van.queue_free()
	var s := SummaryScreen.new()
	s.data = {"title": "Grandma Keeps Everything", "delivered": 6, "total": 6, "placed": 5, "total_pay": 2140, "lines": [["Client's payment", 1600], ["Premia za numery (9, najlepsze combo x2.5)", 180], ["Driving with style", 240], ["Fuchy z telefonu (1)", 120]],
			"ride": {"chain": 4380, "drift": 3.2, "air": 1.1, "near": 7, "top": 91.0, "shortcuts": 2, "mail": 5, "whole": 0.94, "new": ["drift", "mail"]}}
	add_child(s)
	await get_tree().create_timer(2.0).timeout
	await _shot(dir + "/meta.png")
	world.free()
	get_tree().quit()


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
