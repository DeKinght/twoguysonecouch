extends Node3D
## Robotnik w kominiarce z bliska: przód, bok, tył, z czołówką i sama goła głowa. -- <plik.png>  (okno 1500x1000)

func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.66, 0.72)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.93, 1.0)
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 0.6, 0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.shadow_enabled = true
	add_child(sun)
	var views: Array = [[["balaclava"], PI], [["balaclava"], PI + 0.7], [["balaclava"], PI * 0.5], [["balaclava"], 0.3], [["balaclava", "headlamp", "gloves"], PI - 0.5], [[], PI]]
	for i in views.size():
		var pl: Player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
		pl.name = str(20 + i)
		pl.set_multiplayer_authority(20 + i)
		add_child(pl)
		pl.set_physics_process(false)
		pl.global_position = Vector3(i % 3 * 0.85, -(i / 3) * 1.7, 0)
		pl.rotation.y = views[i][1]
		pl.gear.body = views[i][0]
		pl.gear._refresh()
		if views[i][0].is_empty():
			pl.get_model().set_helmet(false)
		for l: Node in pl.find_children("*", "Label3D", true, false):
			(l as Label3D).visible = false
	var cam := Camera3D.new()
	cam.fov = 6.2
	add_child(cam)
	cam.position = Vector3(0.85, 0.72, 8)
	cam.make_current()
	for i in 8:
		await get_tree().process_frame
	var out := Image.create_empty(1500, 1000, false, Image.FORMAT_RGB8)
	for row in 2:
		cam.position.y = 1.10 - row * 1.7
		cam.fov = 12.4
		for i in 3:
			await get_tree().process_frame
		var im: Image = get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		out.blit_rect(im, Rect2i(0, 230, 1500, 500), Vector2i(0, row * 500))
	out.save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
