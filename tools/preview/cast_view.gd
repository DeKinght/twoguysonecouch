extends Node3D
## Portrety wszystkich postaci (robotnik + przechodnie w kolorach z modelu), po jednym pliku -> <katalog>/NN_nazwa.png. Potrzebuje okna:
## godot --path . --windowed --resolution 900x1200 res://tools/preview/cast_view.tscn -- <katalog>

func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.56, 0.68, 0.72)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.92, 1.0)
	env.environment.ambient_light_energy = 0.5
	add_child(env)
	for l: Array in [[Vector3(-38, 150, 0), 0.9, true], [Vector3(-15, 215, 0), 0.3, false]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = l[0]
		sun.light_energy = l[1]
		sun.shadow_enabled = l[2]
		sun.directional_shadow_max_distance = 12.0
		add_child(sun)
	var ground := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.75
	disc.bottom_radius = 0.80
	disc.height = 0.06
	disc.radial_segments = 96
	ground.mesh = disc
	ground.position.y = -0.03
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.80, 0.66, 0.46)
	ground.material_override = mat
	add_child(ground)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 24
	cam.make_current()
	for i in Pedestrian.VARIANTS.size() + 1:
		var m: Node3D
		var h: float = 1.42
		var label: String = "robotnik"
		if i == 0:
			var man := CharacterModel.new()
			add_child(man)
			man.setup(0)
			man.update_state(0.0, 0.0, true, false, false, false)
			for k in 20:
				man.motion.advance(0.05)
			m = man
		else:
			label = Pedestrian.VARIANTS[i - 1]["name"]
			h = float(Pedestrian.VARIANTS[i - 1]["height"]) * Pedestrian.SCALE
			m = Pedestrian.make_visual(i - 1)
			add_child(m)
			var p: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
			p.play(Pedestrian.CLIP_IDLE)
			p.seek(1.0, true)
			p.pause()
			Pedestrian.fix_pose(m.find_children("*", "Skeleton3D", true, false)[0], 1.0, i - 1)
		m.rotation_degrees.y += 14
		cam.position = Vector3(0, h * 0.5 + 0.35, -3.75)
		cam.look_at(Vector3(0, h * 0.5 - 0.02, 0))
		for k in 8:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/%02d_%s.png" % [i, label])
		m.free()
	get_tree().quit()
