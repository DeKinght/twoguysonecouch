extends Node3D
## Co mruga na ulicy: bez aut i ludzi, kamera stoi (potem sunie po 1 cm na klatkę), a my liczymy, które piksele skaczą jasnością tam i z powrotem.
## godot --path . --windowed --resolution 960x540 --audio-driver Dummy res://tools/preview/flicker_check.tscn -- <katalog> [ziarno] [ile ujęć] [dachy] [krawedzie=0..2] [skala=0.7] [ostrosc=0.2] [dom=winda]
## Zapisuje zdjęcie i mapę (czerwone = mruga). Wypisuje, jaka część obrazu mruga, i siatki cieni, które przez pomyłkę widać.

const FRAMES: int = 14


func _ready() -> void:
	TestCompany.open()
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = a[0]
	var world_seed: int = int(a[1]) if a.size() > 1 else 3
	var many: int = int(a[2]) if a.size() > 2 else 6
	DirAccess.make_dir_recursive_absolute(out)
	var hq: SceneState = (load("res://scenes/levels/hq.tscn") as PackedScene).get_state()
	var env := WorldEnvironment.new()
	for i in hq.get_node_count():
		if hq.get_node_name(i) == &"WorldEnvironment":
			env.environment = hq.get_node_property_value(i, 0)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	RenderTuning.tune_sun(sun)
	RenderTuning.apply_mood(self)
	if has_node("DynamicResolution"):
		$DynamicResolution.free()
	var gen := WorldGenerator.new()
	gen.job = JobCatalog.for_crew(JobBoard.generate(world_seed)[0], 1)
	for one: String in a:
		if one.begins_with("dom="):
			gen.job = JobCatalog.for_crew(JobBoard.get_offer(JobBoard.test_id(world_seed, one.get_slice("=", 1))), 1)
	add_child(gen)
	gen.generate(world_seed)
	Settings.apply_quality(self)
	for one: String in a:
		if one.begins_with("krawedzie="):
			Settings.edges = int(one.get_slice("=", 1))
			Settings._apply_edges()
		elif one.begins_with("skala="):      # jak DynamicResolution, tylko na stałe
			get_viewport().scaling_3d_scale = float(one.get_slice("=", 1))
			get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		elif one.begins_with("ostrosc="):
			get_viewport().fsr_sharpness = float(one.get_slice("=", 1))
	var cam := Camera3D.new()
	cam.fov = 40.0 if "dachy" in a else 75.0
	cam.far = 500.0
	add_child(cam)
	cam.make_current()
	for i in 90:
		await get_tree().process_frame
	for n: Node in find_children("*", "", true, false):
		if n is TrafficCar or n is Pedestrian:
			(n as Node3D).visible = false
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).begins_with("Cien") and mi.is_visible_in_tree() and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			print("WIDOCZNA BRYŁA CIENIA: ", get_path_to(mi))
	var home: Transform3D = gen.pickup_house.global_transform
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	for k in many:
		var way: float = [0.35, -0.35, 1.2, -1.2, 0.9, -0.9, 0.1, -0.1][k % 8]
		var p: Vector3 = home * Vector3(-14.0 + 28.0 * rng.randf(), 0.0, -17.0)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 30.0, p + Vector3.DOWN * 10.0, 1)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		p.y = (hit["position"] as Vector3).y + 1.7 if not hit.is_empty() else p.y + 1.7
		var dir: Vector3 = home.basis * Vector3(sin(way), 0.26 if "dachy" in a else 0.06, cos(way))
		for moving: bool in ([true] if "dachy" in a else [false, true]):
			cam.look_at_from_position(p, p + dir)
			for i in 20:
				await get_tree().process_frame
			var shots: Array[PackedByteArray] = []
			var size := Vector2i.ZERO
			var first: Image = null
			for i in FRAMES:
				if moving:
					cam.position += dir * 0.01
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var im: Image = get_viewport().get_texture().get_image()
				if first == null:
					first = im.duplicate()
				im.convert(Image.FORMAT_L8)
				size = im.get_size()
				shots.append(im.get_data())
			var map: Image = first.duplicate()
			map.resize(size.x, size.y)
			map.convert(Image.FORMAT_RGB8)
			var bad: int = 0
			for i in range(0, size.x * size.y, 3):   # co trzeci piksel: wystarcza, a liczy się szybko
				var turns: float = 0.0   ## suma zmian kierunku: ruch w jedną stronę to nie mruganie
				var last: int = 0
				for f in range(1, FRAMES):
					var d: int = shots[f][i] - shots[f - 1][i]
					if d * last < 0:
						turns += minf(absf(d), absf(last))
					if d != 0:
						last = d
				if turns > 24.0:
					bad += 1
					map.fill_rect(Rect2i(i % size.x, i / size.x, 2, 2), Color.RED)
			var name_: String = "%d_%s" % [k, "ruch" if moving else "stoi"]
			first.save_png(out.path_join(name_ + ".png"))
			map.save_png(out.path_join(name_ + "_mapa.png"))
			print("%s: mruga %.2f%% obrazu" % [name_, 300.0 * bad / (size.x * size.y)])
	get_tree().quit()
