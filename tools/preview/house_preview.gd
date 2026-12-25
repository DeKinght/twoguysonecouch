extends Node3D
## Podgląd domu ze zlecenia z podanych miejsc kamery.
## godot --path . --windowed --resolution 960x720 res://tools/preview/house_preview.tscn -- <katalog> <scena> nazwa=x,y,z,tx,ty,tz[,fov] ... [open] [bake] [meble]
## "open" - otwarte drzwi, "meble" - rzeczy we wszystkich slotach układu 1. Przed zdjęciem może stać uzyj=<rodzaj zabawki albo węzeł Shell>,<sekundy>.

func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	var scene: String = args.pop_front()
	DirAccess.make_dir_recursive_absolute(out)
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
	$DynamicResolution.free()
	sun.rotation_degrees = Vector3(-38, 150, 0)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(300, 300)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.36, 0.45, 0.25)
	plane.material = fm
	ground.mesh = plane
	add_child(ground)
	var house: Node3D = (load(scene) as PackedScene).instantiate()
	house.use_layout(0)
	add_child(house)
	if "meble" in args and house is JobHouse:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var items: Array = []
		for s in JobHouse.slots_in(house.layout):
			var it: Dictionary = ItemCatalog.roll_item(s.kind, rng, s.only_models)
			it["slot"] = house.slot_path(s)
			it["node"] = s.name
			items.append(it)
		house.spawn_items({"items": items})
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	for k in 4:
		await get_tree().process_frame
	if "open" in args:
		for d in house.find_children("*", "", true, false):
			if d is Door:
				d.rotation += d.open_rotation
				d.position += d.open_offset
	for a: String in args:
		if not "=" in a:
			continue
		if a.begins_with("uzyj="):
			var p: PackedStringArray = a.get_slice("=", 1).split(",")
			for n in house.get_node("Shell").get_children():
				if n.has_method("interact") and ((n is HouseToy and n.kind == p[0]) or String(n.name) == p[0]):
					n.interact()
			await get_tree().create_timer(float(p[1])).timeout
			continue
		var v: PackedFloat64Array = a.get_slice("=", 1).split_floats(",")
		cam.fov = v[6] if v.size() > 6 else 70.0
		cam.position = Vector3(v[0], v[1], v[2])
		cam.look_at(Vector3(v[3], v[4], v[5]), Vector3.UP if absf(v[0] - v[3]) + absf(v[2] - v[5]) > 0.01 else Vector3.FORWARD)
		for k in 5:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out.path_join(a.get_slice("=", 0) + ".png"))
	get_tree().quit()
