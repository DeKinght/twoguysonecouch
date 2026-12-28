extends Node3D
## Zdjęcia nocnego włamania z całym miastem (programowy renderer: kilka minut).
## godot --path . --resolution 1200x750 res://tools/preview/heist_shots.tscn -- <katalog> <dom> [nazwa=x,y,z,tx,ty,tz,fov ... w układzie domu]

func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	var which: String = args.pop_front()
	DirAccess.make_dir_recursive_absolute(out)
	var day: bool = "dzien" in args                    # sama ulica w dzień: bez włamania
	args.erase("dzien")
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
	var gear := GearWorld.new()
	gear.name = "Gear"
	add_child(gear)
	var job: Dictionary = {}
	for j: Dictionary in HeistCatalog.contracts(77):
		if j["target"] == which:
			job = j
	var gen := WorldGenerator.new()
	gen.name = "World"
	gen.job = job
	add_child(gen)
	gen.generate(7)
	if day:
		await _day(out, gen, args)
		return
	Night.begin(self, gen)
	var heist := HeistSession.new()
	heist.name = "Job"
	heist.setup(job, gen.pickup_house)
	var loot := LootTracker.new()
	loot.name = "Loot"
	loot.setup(gen.pickup_house.loot)
	heist.add_child(loot)
	gen.add_child(heist)
	print("miasto gotowe ", Time.get_ticks_msec())
	var cam := Camera3D.new()
	cam.far = 260.0
	add_child(cam)
	cam.make_current()
	var house: Node3D = gen.pickup_house
	cam.global_transform = Transform3D(Basis(), house.global_position + Vector3(0, 60, 0))
	var o: HomeOwner = heist.owners[0]
	RenderingServer.render_loop_enabled = false
	for i in 4000:
		await get_tree().physics_frame
		if o.ped() != null and o.state != HomeOwner.WAIT:
			break
	RenderingServer.render_loop_enabled = true
	print("domownik ", o.state, " ", Time.get_ticks_msec())
	var torch: SpotLight3D = Night.make_torch(0.8)
	cam.add_child(torch)
	torch.position = Vector3(0.22, -0.22, 0)
	for a: String in args:
		var shot: String = a.get_slice("=", 0)
		if shot == "sejf":
			heist.safe()._rpc_open()
		elif shot == "policja":
			heist.police._rpc_called(3.0)
			Engine.max_physics_steps_per_frame = 120        # klatka trwa tu sekundy, inaczej minuty
			for i in 420:
				await get_tree().physics_frame
			Engine.max_physics_steps_per_frame = 8
			print("  radiowóz %s, policjanci %s" % [house.to_local(heist.police._car.global_position), heist.police._ids.map(func(i: int) -> Vector3: return house.to_local(heist.police._cop(i).global_position))])
		elif shot == "szuka":
			o._where = o.bed.global_position
			o._wake(o.ped())
			for i in 40:
				await get_tree().physics_frame
			o.ped().global_position = house.to_global(Vector3(-0.1, 0.2, -1.5))
			o._walk.stop(o.ped())
			o.set_physics_process(false)
		elif shot == "swiadek":        # przechodzień, który się gapi (w kadrze: chodnik przed domem)
			var pm := PedestrianManager.instance
			var ped: Pedestrian = pm._spawn(pm.graph.nearest(house.global_transform * Vector3(0, 0, float(house.get_meta("street_z", -8.0)))))
			heist.street._mark(ped.id, HeistStreet.STARE)
			pm.social._hold(ped, house.global_position)
			ped.rotation.y = atan2(-(house.global_position.x - ped.global_position.x), -(house.global_position.z - ped.global_position.z))
			ped.busy = true
			ped.pause_t = 99.0
			for i in 20:
				await get_tree().physics_frame
			print("  świadek ", house.to_local(ped.global_position))
		elif shot == "swit":
			Night.dawn(1.0)
		elif shot == "goni":
			o._rpc_state(HomeOwner.CHASE, o.ped_id, 0.0, 0)
		var v: PackedFloat64Array = a.get_slice("=", 1).split_floats(",")
		cam.fov = v[6]
		cam.global_position = house.to_global(Vector3(v[0], v[1], v[2]))
		cam.look_at(house.to_global(Vector3(v[3], v[4], v[5])))
		torch.visible = v.size() < 8
		for k in 6:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out.path_join(shot + ".png"))
		print(shot, " ", Time.get_ticks_msec())
	get_tree().quit()


func _day(out: String, gen: WorldGenerator, args: Array) -> void:
	var cam := Camera3D.new()
	cam.far = 260.0
	add_child(cam)
	cam.make_current()
	var house: Node3D = gen.pickup_house
	for a: String in args:
		var v: PackedFloat64Array = a.get_slice("=", 1).split_floats(",")
		cam.fov = v[6]
		cam.global_position = house.to_global(Vector3(v[0], v[1], v[2]))
		cam.look_at(house.to_global(Vector3(v[3], v[4], v[5])))
		for k in 5:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out.path_join(a.get_slice("=", 0) + ".png"))
	print("dom ", house.global_transform)
	get_tree().quit()
