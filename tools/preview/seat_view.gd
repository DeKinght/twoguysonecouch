extends Node3D
## Siedzenie na kanapie w biurze (HqGadget "kanapa" -> WorkerEmotes._sit): postać na prawdziwej kanapie z czterech stron, w kilku chwilach.
## xvfb-run godot --path . --windowed --resolution 1600x900 --fixed-fps 30 res://tools/preview/seat_view.tscn -- <plik.jpg> [chwila ...]

const VIEWS: Array = [["przód", Vector3(0.0, 0.95, 3.0)], ["bok", Vector3(-2.7, 0.95, 0.9)], ["skos", Vector3(-1.9, 1.35, 2.2)], ["góra", Vector3(0.05, 3.1, 0.9)]]


func _ready() -> void:
	var a: Array = Array(OS.get_cmdline_user_args())
	var out: String = a.pop_front()
	RenderingServer.render_loop_enabled = false
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("9fb3a8")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.95, 0.95, 1.0)
	env.environment.ambient_light_energy = 0.65
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	# to samo ustawienie co w OfficeRoom: kanapa przodem do +Z, gracz siada na lewym miejscu (GADGETS)
	var room := RoomDecor.new()
	add_child(room)
	var sofa: Array = OfficeRoom.DECOR.filter(func(d: Array) -> bool: return d[1] == "sofa_brown")[0]
	var couch: Node3D = room._put(sofa[0] % sofa[1], Vector3.ZERO, 0.0, sofa[4])
	couch.position.y -= GearFx.mesh_bounds(couch).position.y * float(sofa[4])      # tak samo stawia ją RoomDecor.furnish
	var at: float = HqGadget.KINDS["kanapa"]["at"][0]
	var model := CharacterModel.new()
	model.scale = Vector3.ONE * Player.MODEL_SCALE
	var body := CharacterBody3D.new()
	add_child(body)
	body.position = Vector3(-0.48, 0, at)
	body.rotation.y = PI                       # tyłem do kanapy
	body.add_child(model)
	model.setup(CharacterModel.MAIN_VARIANT)
	var cams: Array[SubViewport] = []
	for i in 4:
		var view := SubViewport.new()
		view.size = Vector2i(800, 450)
		view.world_3d = get_world_3d()
		view.msaa_3d = Viewport.MSAA_4X
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(view)
		var cam := Camera3D.new()
		cam.fov = 36
		view.add_child(cam)
		cam.look_at_from_position(VIEWS[i][1] + Vector3(-0.48, 0, 0.1), Vector3(-0.48, 0.72, 0.1))
		cams.append(view)
	get_viewport().disable_3d = true
	for i in 20:
		await get_tree().process_frame
	model.play_emote("siad")
	var t: float = 0.0
	var times: Array = (a if not a.is_empty() else ["0.4", "4.0"]).map(func(x: String) -> float: return float(x))
	var sheet := Image.create(1600, 900 * times.size(), false, Image.FORMAT_RGB8)
	for n in times.size():
		while t < times[n]:
			await get_tree().process_frame
			model.update_state(0.0, 0.0, true, false, false, false)
			t += 1.0 / 30.0
		RenderingServer.render_loop_enabled = true
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for i in 4:
			var im: Image = cams[i].get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, 800, 450), Vector2i(i % 2 * 800, n * 900 + i / 2 * 450))
		RenderingServer.render_loop_enabled = false
	sheet.save_jpg(out, 0.9)
	get_tree().quit()
