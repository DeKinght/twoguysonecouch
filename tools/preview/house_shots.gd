extends Node3D
## Zdjęcia miejsc w domu ze zlecenia w świetle z gry (jak interior_tour), także w trakcie działania mechanik.
## xvfb-run godot --path . --fixed-fps 60 --windowed --resolution 960x600 res://tools/preview/house_shots.tscn -- <katalog> <dom> [meble] [postacie] nazwa=x,y,z,tx,ty,tz[,fov] ... [uzyj=<węzeł Shell albo rodzaj zabawki>,<sekundy>] ...
## Argumenty wykonują się po kolei: uzyj= przed zdjęciem uruchamia mechanikę i czeka podany czas gry (bez rysowania).

func _ready() -> void:
	TestCompany.open()
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	var which: String = args.pop_front()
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
	RenderTuning.apply_mood(self)
	if has_node("DynamicResolution"):
		$DynamicResolution.free()
	var lawn := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.30, 0.40, 0.20)
	plane.material = grass
	lawn.mesh = plane
	add_child(lawn)
	var house := (load("res://scenes/houses/%s.tscn" % which) as PackedScene).instantiate() as JobHouse
	house.use_layout(0)
	add_child(house)
	var items: Array = []
	if "meble" in args:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for s: ItemSlot in JobHouse.slots_in(house.layout):
			var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
			it["slot"] = house.slot_path(s)
			it["node"] = String(s.name)
			items.append(it)
	house.spawn_items({"id": "zdjecia", "items": items})
	var cam := Camera3D.new()
	cam.near = 0.05
	add_child(cam)
	cam.make_current()
	await _skip(0.5)
	if "postacie" in args:
		await _people(house, cam, out.path_join(which))
	for a: String in args:
		if not "=" in a:
			continue
		print("%6.1f s  %s" % [Time.get_ticks_msec() / 1000.0, a])
		var key: String = a.get_slice("=", 0)
		if key == "uzyj":
			var p: PackedStringArray = a.get_slice("=", 1).split(",")
			for n in house.get_node("Shell").find_children("*", "", true, false):
				if n.has_method("interact") and ((n is HouseToy and n.kind == p[0]) or String(n.name) == p[0]):
					n.interact()
				elif String(n.name) == p[0] and n.has_method("pull"):
					n.pull()
			await _skip(float(p[1]))
			continue
		var v: PackedFloat64Array = a.get_slice("=", 1).split_floats(",")
		cam.fov = v[6] if v.size() > 6 else 70.0
		cam.position = Vector3(v[0], v[1], v[2])
		cam.look_at(Vector3(v[3], v[4], v[5]), Vector3.UP if absf(v[0] - v[3]) + absf(v[2] - v[5]) > 0.01 else Vector3.FORWARD)
		await _skip(0.6)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join("%s_%s.png" % [which, key]))
		await get_tree().process_frame       # dopiero poza rysowaniem wolno wyłączyć pętlę
	get_tree().quit()


## Każda postać, która mieszka w domu (FrozenWorker), z bliska od przodu - tam, skąd nic jej nie zasłania.
func _people(house: Node3D, cam: Camera3D, prefix: String) -> void:
	cam.fov = 52.0
	for who: Node in house.find_children("*", "FrozenWorker", true, false):
		var p := who as Node3D
		var eye: Vector3 = p.global_position + Vector3.UP * 0.9
		var best := Vector3.ZERO
		for turn: float in [0.35, -0.35, 0.9, -0.9, 1.5, -1.5, 2.6, -2.6]:
			var dir: Vector3 = (-p.global_basis.z.normalized()).rotated(Vector3.UP, turn)
			var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * 2.0 + Vector3.UP * 0.35, 1)
			var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
			var to: Vector3 = q.to if hit.is_empty() else eye.lerp(hit["position"], 0.9)
			if to.distance_to(eye) > best.distance_to(Vector3.ZERO) + 0.25:
				best = to - eye
		cam.position = eye + best
		cam.look_at(eye - Vector3.UP * 0.12)
		await _skip(0.4)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, who.name])
		await get_tree().process_frame


## Czas gry bez rysowania świata (sama pętla renderowania musi chodzić: bez niej każda klatka z animacją czekała sekundę na kartę).
func _skip(time: float) -> void:
	get_viewport().disable_3d = true
	for i in int(time * 60.0):
		await get_tree().process_frame
	get_viewport().disable_3d = false
	await get_tree().process_frame
