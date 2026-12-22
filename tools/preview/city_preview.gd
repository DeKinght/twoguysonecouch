extends Node3D
## Podgląd miasta bez gry: buduje miasto z ziarna i zapisuje zdjęcia + pomiar rysowania.
## godot --path . --windowed --resolution 1280x720 res://tools/preview/city_preview.tscn -- <katalog> <ziarno> [liczba ujęć na dzielnicę]
## Ujęcia: z chodnika w śródmieściu / przemyśle / na przedmieściu i z lotu ptaka.

var gen: WorldGenerator
var cam := Camera3D.new()
var out: String


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://city_preview"
	var world_seed: int = int(args[1]) if args.size() > 1 else 7
	var per: int = int(args[2]) if args.size() > 2 else 3
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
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
	add_child(cam)
	cam.far = 700.0
	cam.fov = 70.0
	cam.make_current()
	var t0: int = Time.get_ticks_msec()
	gen = WorldGenerator.new()
	gen.free_roam = true
	add_child(gen)
	gen.generate(world_seed)
	print("GEN ms ", Time.get_ticks_msec() - t0, "  kolizje: ", gen._collision.get_child_count())
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var names: Array = ["przedmiescie", "srodmiescie", "przemysl"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for district: int in [1, 0, 2]:
		var spots: Array = []
		var keys: Array = gen._road_mask.keys()
		keys.sort()
		for m: Vector2i in keys:
			var mask: int = gen._road_mask[m]
			if mask != 5 and mask != 10:
				continue
			var side := Vector2i(1, 0) if mask == 5 else Vector2i(0, 1)
			if gen._district_of(m + side) == district and gen._district_of(m - side) == district:
				spots.append([m, side])
		for k in mini(per, spots.size()):
			var s: Array = spots[rng.randi_range(0, spots.size() - 1)]
			var side: Vector3 = Vector3(s[1].x, 0, s[1].y)
			var along := Vector3(side.z, 0, side.x)
			cam.position = gen._center(s[0]) - side * 2.0 - along * 6.0 + Vector3(0, 1.7, 0)
			cam.look_at(cam.position + along * 1.0 + side * 0.55 + Vector3(0, 0.16, 0))
			await _shot("%s_%d" % [names[district], k])
	var r: Rect2 = gen._city_rect()
	for d: Array in [["lot_centrum", gen._downtown], ["lot_przemysl", gen._industry]]:
		var p: Vector2 = d[1]
		cam.position = Vector3(p.x - 60, 48, p.y - 60)
		cam.look_at(Vector3(p.x, 0, p.y))
		await _shot(d[0])
	var c: Vector2 = r.get_center()
	cam.position = Vector3(r.position.x, 110, r.position.y)
	cam.look_at(Vector3(c.x, 0, c.y))
	await _shot("lot_miasto")
	get_tree().quit()


func _shot(label: String) -> void:
	for k in 25:
		await get_tree().process_frame
	var gpu: float = 0.0
	var cpu: float = 0.0
	var rid: RID = get_viewport().get_viewport_rid()
	for k in 30:
		await get_tree().process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid) / 30.0
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid) / 30.0
	print("%-16s gpu %.2f ms  cpu %.2f ms  wywołania %d  trójkąty %.2fM" % [label, gpu, cpu,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
	get_viewport().get_texture().get_image().save_png(out.path_join(label + ".png"))
