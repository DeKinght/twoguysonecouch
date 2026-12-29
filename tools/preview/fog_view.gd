extends Node3D
## Daleki plan w mieście: ta sama ulica w kilku ustawieniach mgły.
## xvfb-run godot --path . --windowed --resolution 960x540 --fixed-fps 60 --audio-driver Dummy res://tools/preview/fog_view.tscn -- <katalog> <ziarno> [wariant ...]
## wariant = nazwa:początek:koniec:krzywa:siła, np. "nowa:25:260:1:0.85"; „gra” = to, co ustawia miasto, „noc” = nocna robota, „stara” = bez ucinania widoku (na końcu listy).


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0]
	var many: PackedStringArray = args.slice(2) if args.size() > 2 else PackedStringArray(["gra"])
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false         # rysujemy tylko klatki ze zdjęciem; wymaga --fixed-fps, a bez cząsteczek GPU niczego nie gubi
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
	cam.far = 4000.0
	cam.fov = 75.0
	cam.make_current()
	var gen := WorldGenerator.new()
	gen.free_roam = true
	gen.casino_open = true
	add_child(gen)
	gen.generate(int(args[1]))
	for i in 3:
		await get_tree().physics_frame
	var shots: Array = []
	for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:         # najdłuższa prosta w każdym kierunku
		var best: Vector2i = Vector2i.ZERO
		var most: int = 0
		for m: Vector2i in gen._type:
			var n: int = 0
			while int(gen._type.get(m + d * n, -1)) in [WorldGenerator.ROAD, WorldGenerator.CORNER]:
				n += 1
			if n > most:
				most = n
				best = m
		var at: Vector3 = gen._center(best)
		at.y = gen.ground_y(at) + 1.7
		print("prosta %s: %d m" % [d, most * int(WorldGenerator.M)])
		shots.append(["ulica_%d%d" % [d.x, d.y], at + Vector3(d.x, 0, d.y) * 3.0, Vector3(d.x, 0.02, d.y)])
	shots.append(["z_gory", (shots[0][1] as Vector3) + Vector3.UP * 26.0, Vector3(1, -0.12, 0.35)])
	if gen.casino != null:                              # snopy reflektorów kasyna mają przebijać się przez mgłę
		var in_city: Vector3 = (gen._center(Vector2i.ZERO) - gen.casino.global_position).normalized()
		shots.append(["kasyno", gen.casino.global_position + in_city * 260.0 + Vector3.UP * 18.0, -in_city + Vector3.UP * 0.12])
	for v: String in many:
		var p: PackedStringArray = v.split(":")
		if p[0] == "noc":
			Night.begin(self, gen)
		if p[0] == "stara":                                 # wygląd sprzed CityView, do porównania
			gen.get_node("CityView").free()
			env.environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			env.environment.fog_density = 0.0028
			env.environment.fog_aerial_perspective = 0.55
			env.environment.fog_sun_scatter = 0.25
			cam.far = 4000.0
		if p.size() == 5:
			env.environment.fog_mode = Environment.FOG_MODE_DEPTH
			env.environment.fog_depth_begin = float(p[1])
			env.environment.fog_depth_end = float(p[2])
			env.environment.fog_depth_curve = float(p[3])
			env.environment.fog_density = float(p[4])
			env.environment.fog_aerial_perspective = 0.75
		for s: Array in shots:
			cam.position = s[1]
			cam.look_at(s[1] + s[2])
			for i in 4:
				await get_tree().process_frame
			RenderingServer.render_loop_enabled = true
			for i in 4:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(out.path_join("%s_%s.jpg" % [s[0], p[0]]), 0.92)
			var vp: RID = get_viewport().get_viewport_rid()
			var sees: int = RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
			print("%-10s %-10s obiektów %5d, rysowań %5d, trójkątów %.2f mln" % [s[0], p[0], RenderingServer.viewport_get_render_info(vp, sees, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
					RenderingServer.viewport_get_render_info(vp, sees, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(vp, sees, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6])
			RenderingServer.render_loop_enabled = false
	get_tree().quit()
