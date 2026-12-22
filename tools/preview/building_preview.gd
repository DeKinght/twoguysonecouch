extends Node3D
## Podgląd budynków tła: ustawia modele z BuildingCatalog w rzędzie i robi zdjęcie każdemu.
## godot --path . --windowed --resolution 960x720 res://tools/preview/building_preview.tscn -- <katalog> [back] [part=0/2] [nazwa ...]

func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	var back: bool = "back" in args
	args.erase("back")
	var part := Vector2i(0, 1)   # część / ile części (kilka okien naraz = szybciej)
	for a: String in args.duplicate():
		if a.begins_with("part="):
			part = Vector2i(int(a.substr(5).get_slice("/", 0)), int(a.get_slice("/", 1)))
			args.erase(a)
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
	sun.rotation_degrees = Vector3(-32, 150 if not back else -30, 0)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(9000, 300)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.42, 0.42, 0.4)
	plane.material = fm
	ground.mesh = plane
	ground.position.x = 4000.0
	add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	cam.make_current()
	var mat: ShaderMaterial = load("res://assets/models/buildings/building_material.tres")
	var i: int = 0
	for n: String in BuildingCatalog.DATA:
		if not args.is_empty() and not n in args:
			continue
		if i % part.y != part.x:
			i += 1
			continue
		var b: Dictionary = BuildingCatalog.DATA[n]
		var node: Node3D = (load(BuildingCatalog.DIR + n + ".glb") as PackedScene).instantiate()
		node.position.x = i * 90.0
		add_child(node)
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = mat
			mi.set_instance_shader_parameter("look", Vector4(b["walls"][i % b["walls"].size()], b["roofs"][i % b["roofs"].size()], i % 8, i))
		var man := MeshInstance3D.new()   # człowiek 1,8 m dla skali
		var cap := CapsuleMesh.new()
		cap.radius = 0.25
		cap.height = 1.8
		man.mesh = cap
		var f: Array = b["foot"]
		man.position = Vector3(i * 90.0 + float(f[1]) + 0.6, 0.9, float(f[2]) - 0.8)
		add_child(man)
		var size := Vector3(f[1] - f[0], b["h"], f[3] - f[2])
		var target := Vector3(i * 90.0, size.y * 0.48, 0)
		var dist: float = maxf(size.y, size.x * 0.8 + size.z * 0.3) * 1.25 + 3.0
		var dir := Vector3(0.55, 0.22, 1.0 if back else -1.0).normalized()
		cam.position = target + dir * dist
		cam.look_at(target)
		for k in 6:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out.path_join("%02d_%s.png" % [i, n]))
		i += 1
	get_tree().quit()
