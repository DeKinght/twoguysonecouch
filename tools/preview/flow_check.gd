extends Node
## Test gry z oknem: host -> mapa -> (Siedziba) zlecenie / wolna jazda, zdjęcia po drodze.
## godot --path . --windowed res://tools/preview/flow_check.tscn -- <katalog> <hq|street> <ziarno> <port>

func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null  # zmiana mapy nie może usunąć testu
	var a: PackedStringArray = OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	print("host: ", Net.host_game(int(a[3])))
	Net.level_scene = "res://scenes/levels/%s.tscn" % a[1]
	Net.start_game()
	await get_tree().create_timer(4.0).timeout
	var level: Node = get_tree().current_scene
	var cam := Camera3D.new()
	cam.fov = 75.0
	level.add_child(cam)
	if a[1] == "street":
		for v: Array in [[Vector3(-20, 1.7, -4.5), Vector3(4, 5, -12)], [Vector3(24, 6, 12), Vector3(-6, 6, -12)]]:
			await _shot(cam, v[0], v[1], a[0].path_join("osiedle_%d.png" % int(v[0].x)))
		var hit: Dictionary = level.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-34, 1.5, -6), Vector3(-34, 1.5, -20)))
		print("kolizja budynku: ", hit.get("collider"), " ", hit.get("position"))
	else:
		var pc: JobComputer = level.find_children("*", "JobComputer", true, false)[0]
		pc._broadcast(0, pc.offers()[0]["id"], 1, int(a[2]))
		var t: int = Time.get_ticks_msec()
		while (level.world == null or not level.world.has_node("Job") or Time.get_ticks_msec() - t < 9000) and Time.get_ticks_msec() - t < 35000:
			await get_tree().process_frame
		var gen: WorldGenerator = level.world
		print("miasto: ", gen != null, "  sesja: ", gen.has_node("Job"), "  dom: ", gen.pickup_house.global_position, " cel: ", gen.destination_position)
		for h: Array in [["odbior", gen.pickup_house.global_position], ["cel", gen.destination_position]]:
			await _shot(cam, h[1] + Vector3(-15, 9, -15), h[1] + Vector3(0, 2, 0), a[0].path_join(h[0] + ".png"))
		var o: Vector3 = gen._center(Vector2i(0, 0))
		await _shot(cam, o + Vector3(0, 1.7, -10), o + Vector3(0, 3, 20), a[0].path_join("przy_siedzibie.png"))
		await _shot(cam, o + Vector3(-30, 25, -30), o + Vector3(10, 0, 12), a[0].path_join("siedziba_z_gory.png"))
	get_tree().quit()


func _shot(cam: Camera3D, from: Vector3, to: Vector3, path: String) -> void:
	cam.look_at_from_position(from, to)
	cam.make_current()
	for i in 20:
		await get_tree().process_frame
	cam.make_current()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
