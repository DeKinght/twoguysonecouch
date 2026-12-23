extends "res://tools/preview/mesh_dump.gd"
## Zbliżenia wybranych chwil: godot --path . --resolution 1200x600 res://tools/preview/pose_shots.tscn -- <katalog> nazwa@sekunda[@kąt[@wysokość[@szerokość]]] ...
## Po dwie postacie na zdjęcie: z przodu pod kątem i z drugiej strony.

func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.6, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.92, 1.0)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	add_child(cam)
	for a: String in args:
		var p: PackedStringArray = a.split("@")
		var angle: float = deg_to_rad(float(p[2]) if p.size() > 2 else 25.0)
		var wide: float = float(p[4]) if p.size() > 4 else 1.5
		cam.size = wide
		cam.position = Vector3(0, float(p[3]) if p.size() > 3 else 0.75, 6)
		var both: Array[CharacterModel] = []
		for side in 2:
			var m: CharacterModel = _model(p[0] if STATES.has(p[0]) else "idle")
			m.guided = true
			m.motion._fidget_wait = 999.0
			m.motion.windup = 1.0 if p[0] == "zamach" else 0.0
			for i in 60:
				_pose_step(m, p[0])
			if WorkerMotion.ACTS.has(p[0]):
				m.motion.act(p[0])
			elif WorkerMotion.FIDGETS.has(p[0]):
				m.motion.fidget(p[0])
			elif p[0].begins_with("emote_"):
				m.play_emote(p[0].trim_prefix("emote_"))
			for i in int(float(p[1]) * 60.0):
				_pose_step(m, p[0])
			m.position.x = (side - 0.5) * wide
			m.rotation.y = PI + (angle if side == 0 else -angle)
			both.append(m)
		for i in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(a.replace("@", "_") + ".png"))
		for m in both:
			m.free()
	print("KONIEC")
	get_tree().quit()
