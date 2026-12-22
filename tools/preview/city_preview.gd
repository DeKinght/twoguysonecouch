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
	# Z bliska: [nazwa zdjęcia, dekoracja, odległość, wysokość] - pierwsze miejsce, gdzie taka stoi.
	if args.size() > 3:
		if args[3] == "ab":   # koszt materiałów ulic i brył: to samo ujęcie na przemian z gładkim materiałem i z shaderem
			var flat := StandardMaterial3D.new()
			flat.albedo_color = Color(0.36, 0.38, 0.4)
			cam.position = gen._center(gen._road_mask.keys()[gen._road_mask.size() / 2]) + Vector3(0, 1.7, 0)
			for turn in 3:
				cam.rotation = Vector3(-0.25, turn * 2.0, 0)
				for k in 4:
					for mi: Node in gen.get_children():
						if mi is MultiMeshInstance3D and (mi as MultiMeshInstance3D).multimesh.mesh.resource_path.contains("/ulica_"):
							(mi as MultiMeshInstance3D).material_override = flat if k % 2 == 0 else CityDecorCatalog.ROAD_MATERIAL
						elif mi is MeshInstance3D and (mi as MeshInstance3D).mesh is ArrayMesh and (mi as MeshInstance3D).mesh.surface_get_material(0) in [WorldGenerator.SOLID_MATERIAL]:
							(mi as MeshInstance3D).material_override = flat if k % 2 == 0 else null
					await _shot("%s_%d%d" % ["gladki" if k % 2 == 0 else "shader", turn, k])
			get_tree().quit()
			return
		for want: String in args[3].split(","):
			var n: int = 0
			if want == "parking":   # auta zaparkowane przy krawężniku: z góry i wzdłuż chodnika
				for spot: Array in gen.parked_spots:
					var m: Vector2i = gen._module_at(spot[0])
					if not gen._road_mask.has(m) or n >= (int(args[4]) if args.size() > 4 else 1):
						continue
					n += 1
					var off: Vector3 = spot[0] - gen._center(m)
					var side := Vector3(signf(off.x), 0, 0) if absf(off.x) > absf(off.z) else Vector3(0, 0, signf(off.z))
					var fwd: Vector3 = side.cross(Vector3.UP)
					cam.position = gen._center(m) + side * 3.6 - fwd * 9.0 + Vector3(0, 4.5, 0)
					cam.look_at(gen._center(m) + side * 3.6)
					await _shot("parking_%d" % n)
				continue
			if want.begins_with("+"):   # "+statek_a": cokolwiek z _add - szukamy po pliku siatki, odległość z rozmiaru
				var size: Vector3 = CityDecorCatalog.box(want.substr(1)).size
				var far: float = clampf(size.length(), 3.0, 60.0)
				for mmi: Node in gen.get_children():
					if n < (int(args[4]) if args.size() > 4 else 1) and mmi is MultiMeshInstance3D and (mmi as MultiMeshInstance3D).multimesh.mesh.resource_path.contains(want.substr(1) + ".glb"):
						n += 1
						var at: Transform3D = (mmi as MultiMeshInstance3D).multimesh.get_instance_transform(0)
						cam.position = at.origin + at.basis.orthonormalized() * Vector3(0.75, 0.55, 0.9) * far
						if want == "+filar":   # od spodu, z poziomu ulicy
							cam.position = at.origin + at.basis.orthonormalized() * Vector3(11, 0, 9)
							cam.position.y = 1.7
						cam.look_at(at.origin + Vector3(0, size.y * 0.4, 0))
						await _shot("%s_%d" % [want.substr(1), n])
				continue
			for d: Array in gen.decor.placed:
				if d[0] != want or n >= (int(args[4]) if args.size() > 4 else 1):
					continue
				n += 1
				var t: Transform3D = d[1]
				if want == "suwnica":   # z placu, z boku nad wodą i z bliska pod bramą
					for v: Array in [[Vector3(-34, 9, -34), Vector3(0, 19, 4)], [Vector3(-26, 24, 30), Vector3(0, 23, 8)], [Vector3(-9, 1.8, -17), Vector3(-1, 5, -5)], [Vector3(-9, 30, -22), Vector3(0, 27, -8)]]:
						cam.position = t * (v[0] as Vector3)
						cam.look_at(t * (v[1] as Vector3))
						await _shot("suwnica_%d_%d" % [n, absi(int((v[0] as Vector3).z))])
					continue
				cam.position = t.origin + t.basis.orthonormalized() * Vector3(2.5, 3.2, 7.0)
				cam.look_at(t.origin + Vector3(0, 1.0, 0))
				await _shot("%s_%d" % [want, n])
		get_tree().quit()
		return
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
