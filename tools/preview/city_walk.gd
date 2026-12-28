extends Node3D
## Spacer po mieście do szukania błędów na oko: wiele ujęć z wysokości oczu z losowych miejsc na chodnikach, w przejściach i na placach.
## godot --path . --windowed --resolution 960x540 --fixed-fps 60 res://tools/preview/city_walk.tscn -- <katalog> <ziarno> [ile] [od którego] [z góry: wysokość]


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0]
	var world_seed: int = int(args[1])
	var many: int = int(args[2]) if args.size() > 2 else 12
	var skip: int = int(args[3]) if args.size() > 3 else 0
	var high: float = float(args[4]) if args.size() > 4 else 0.0
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false         # rysujemy tylko klatki ze zdjęciem (programowy renderer)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = Sky.new()
	env.environment.sky.sky_material = ProceduralSkyMaterial.new()
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	RenderTuning.tune_sun(sun)
	RenderTuning.apply_mood(self)
	if has_node("DynamicResolution"):
		$DynamicResolution.free()
	var cam := Camera3D.new()
	add_child(cam)
	cam.far = 300.0
	cam.fov = 72.0
	cam.make_current()
	var gen := WorldGenerator.new()
	gen.free_roam = true
	add_child(gen)
	gen.generate(world_seed)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var mods: Array = gen._type.keys()
	mods.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed * 7 + 1
	for k in skip + many:           # te same miejsca przy tym samym ziarnie
		var m: Vector2i = mods[rng.randi_range(0, mods.size() - 1)]
		while not int(gen._type[m]) in [WorldGenerator.ROAD, WorldGenerator.CORNER, WorldGenerator.PASSAGE, WorldGenerator.SQUARE, WorldGenerator.SLOPE, WorldGenerator.PARK]:
			m = mods[rng.randi_range(0, mods.size() - 1)]
		var at: Vector3 = gen._center(m) + Vector3(rng.randf_range(-3.6, 3.6), 0, rng.randf_range(-3.6, 3.6))
		var yaw: float = rng.randf() * TAU
		if k < skip:
			continue
		at.y = gen.ground_y(at) + 1.7
		var dir := Vector3(sin(yaw), -0.16, cos(yaw))
		if high > 0.0:
			at.y += high
			dir = Vector3(sin(yaw), -2.2, cos(yaw))
		if high <= 0.0 and _inside(at):
			print("%d_%02d pominięte: punkt w środku budynku" % [world_seed, k])
			continue
		cam.look_at_from_position(at, at + dir)
		await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for f in 3:
			await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		get_viewport().get_texture().get_image().save_png(out.path_join("%d_%02d.png" % [world_seed, k]))
		print("%d_%02d moduł %s typ %d, punkt %s, kierunek %.2f" % [world_seed, k, m, gen._type[m], at, yaw])
	get_tree().quit()


## Czy punkt leży wewnątrz bryły (ściany oglądane od środka są niewidoczne i zdjęcie tylko myli).
func _inside(at: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = at
	q.collision_mask = 1
	return not get_world_3d().direct_space_state.intersect_point(q, 1).is_empty()
