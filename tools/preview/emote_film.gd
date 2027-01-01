extends Node3D
## Film z emotki (klatki jpg, 20 na sekundę), z rekwizytami i cząstkami. Złożenie: ffmpeg -framerate 20 -i <katalog>/<id>_%04d.jpg film.mp4
## godot --path . --resolution 64x64 --fixed-fps 20 res://tools/preview/emote_film.tscn -- <katalog> <id ...>

func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	var view := SubViewport.new()
	view.size = Vector2i(400, 450)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.62, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.92, 1.0)
	env.environment.ambient_light_energy = 0.55
	view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	view.add_child(sun)
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	ground.add_child(cs)
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(14, 14)
	mi.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.7, 0.66)
	mi.material_override = mat
	ground.add_child(mi)
	var spot := MeshInstance3D.new()                 # miękka plama zamiast cienia (programowe rysowanie cieni trwa wieki)
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.1, 0.9)
	quad.material = EmoteFx.smoke_material(Color(0.1, 0.1, 0.12, 0.55))
	(quad.material as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	spot.mesh = quad
	spot.position.y = 0.006
	ground.add_child(spot)
	view.add_child(ground)
	var body := CharacterBody3D.new()
	view.add_child(body)
	body.rotation.y = PI + 0.5
	var m := CharacterModel.new()
	body.add_child(m)
	m.setup(CharacterModel.MAIN_VARIANT)
	var cam := Camera3D.new()
	cam.fov = 32
	view.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.15, 3.35), Vector3(0, 0.68, 0))
	cam.current = true
	for i in 12:
		await get_tree().process_frame
	for id: String in args:
		var fx: EmoteFx = null
		for e: Dictionary in Emotes.LIST:
			if e["id"] == id:
				fx = Emotes.fx_script(e["fx"]).new()
		fx.model = m
		view.add_child(fx)
		fx.begin()
		m.play_emote(id)
		var t: float = 0.0
		var n: int = 0
		while t < fx.length + 0.4:
			await get_tree().process_frame
			m.update_state(0.0, 0.0, true, false, false, false)
			t += 1.0 / 20.0
			if t < fx.length:
				fx.update(t - 1.0 / 20.0, t)
			elif is_instance_valid(fx) and m.motion.emote != "":
				fx.finish(false)
				fx.visible = false
				m.stop_emote()
			await RenderingServer.frame_post_draw
			view.get_texture().get_image().save_jpg(out.path_join("%s_%04d.jpg" % [id, n]), 0.9)
			n += 1
		fx.queue_free()
	print("KONIEC")
	get_tree().quit()
