extends SceneTree
## Podgląd emotki bez gry: renderuje klatki animacji (z rekwizytami) do plików PNG.
## godot --path . -s tools/emote_preview.gd -- <emotka> <katalog_wyjściowy> [czasy...] [--side|--back]
## Bez --headless (potrzebny renderer); okno: --windowed --resolution 640x720 przed -s.

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var emote: String = args[0] if args.size() > 0 else "smoke"
	var out: String = args[1] if args.size() > 1 else "user://emote_preview"
	var view: String = "front"
	var no_fx: bool = "--nofx" in args
	var times: Array[float] = []
	for i in range(2, args.size()):
		if args[i] == "--nofx" or args[i].begins_with("--hide="):
			continue
		if args[i].begins_with("--"):
			view = args[i].substr(2)
		else:
			times.append(float(args[i]))
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame

	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.environment.sky = sky
	env.environment.background_mode = Environment.BG_SKY
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.environment.ambient_light_energy = 0.6
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	world.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(6, 6)
	floor_mesh.mesh = plane
	world.add_child(floor_mesh)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	world.add_child(floor_body)

	var holder := CharacterBody3D.new()
	world.add_child(holder)
	var model := CharacterModel.new()
	holder.add_child(model)
	model.setup(0)
	# Klasa efektów: "smoke" -> EmoteSmoke (bez odwołań do Emotes - ten wymaga autoloadów).
	var fx_script: Script = null
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if c["class"] == "Emote" + emote.capitalize():
			fx_script = load(c["path"])
	var fx: EmoteFx = fx_script.new()
	fx.model = model
	world.add_child(fx)
	fx.begin()
	model.update_state(0.0, 0.0, true, false, false, false)
	model.play_emote(emote)
	for _i in 20:
		await process_frame  # przejście z idle (blend) musi się skończyć
	model.anim.speed_scale = 0.0  # czas stoi - klatka pokazuje dokładnie pozę z seek()

	var cam := Camera3D.new()
	world.add_child(cam)
	cam.fov = 35
	var target := Vector3(0, 0.85, 0)
	match view:
		"side": cam.position = Vector3(2.6, 1.0, -0.3)
		"back": cam.position = Vector3(0.8, 1.2, 2.4)
		"hand": cam.position = Vector3(1.0, 0.95, -0.9); target = Vector3(0.25, 0.7, -0.1)
		"rside": cam.position = Vector3(1.1, 0.9, -0.35); target = Vector3(0.25, 0.75, -0.15)
		"top": cam.position = Vector3(0.6, 2.6, -0.9); target = Vector3(0.05, 0.7, 0)
		"face": cam.position = Vector3(0.5, 1.0, -1.3); target = Vector3(0.1, 0.95, 0)
		_: cam.position = Vector3(1.1, 1.1, -2.4)
	cam.look_at(target)
	cam.make_current()

	if times.is_empty():
		times = [0.0, 0.7, 1.3, 2.6, 3.1, 4.8, 6.2, 7.6, 8.5, 8.7]
	var prev: float = -1.0
	for t: float in times:
		if model.motion != null and WorkerEmotes.has(emote):
			model.motion.seek_emote(t)  # poza liczona na żywo
		else:
			model.anim.seek(t, true)
		await process_frame  # poza szkieletu musi się przeliczyć, zanim ustawimy rekwizyty
		fx.update(prev, t)
		fx.visible = not no_fx
		for a in args:
			if a.begins_with("--hide="):
				for nm in a.substr(7).split(","):
					var node = fx.get(nm)
					if node != null:
						node.visible = false
		prev = t
		for _i in 3:
			await process_frame
		var img: Image = root.get_texture().get_image()
		img.save_png(out.path_join("%s_%s_%05.2f.png" % [emote, view, t]))
	quit()
