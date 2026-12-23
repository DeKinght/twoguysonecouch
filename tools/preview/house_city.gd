extends Node3D
## Dom ze zlecenia na swojej działce w mieście: szuka ziarna, w którym jest na zleceniu (skąd albo dokąd), i robi zdjęcia.
## godot --path . --windowed --resolution 1280x720 res://tools/preview/house_city.tscn -- <katalog> <dom, np. willa> [które z kolei]

func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var want: String = args[1]
	var skip: int = int(args[2]) if args.size() > 2 else 0
	DirAccess.make_dir_recursive_absolute(args[0])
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
	cam.far = 500.0
	cam.make_current()
	for world_seed in range(1, 400):
		for offer: Dictionary in JobBoard.generate(world_seed):
			var file: String = "/" + want + ".tscn"
			var is_dest: bool = String(offer["dropoff"]["scene"]).contains(file)
			if not is_dest and not String(offer["pickup"]["scene"]).contains(file):
				continue
			if skip > 0:
				skip -= 1
				break
			var gen := WorldGenerator.new()
			gen.job = JobCatalog.for_crew(offer, 1)
			add_child(gen)
			gen.generate(world_seed)
			var t: Transform3D = (gen.destination_house if is_dest else gen.pickup_house).global_transform
			print("%s: ziarno %d, środek %s" % [want, world_seed, t.origin])
			for v: Array in [["ulica", Vector3(-9, 2.2, -17), Vector3(0, 2.4, 0), 70], ["bok", Vector3(15, 7, -15), Vector3(0, 1.5, 0), 65], ["tyl", Vector3(-13, 9, 17), Vector3(0, 1, 0), 65], ["gora", Vector3(0.1, 34, -2), Vector3(0, 0, 0), 55]]:
				cam.position = t * (v[1] as Vector3)
				cam.fov = v[3]
				cam.look_at(t * (v[2] as Vector3), Vector3.UP if v[0] != "gora" else -t.basis.z * -1.0)
				for k in 5:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(args[0].path_join("%s_%s.png" % [want, v[0]]))
			get_tree().quit()
			return
	print("%s: nie trafia na tablicę" % want)
	get_tree().quit()
