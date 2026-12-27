extends Node3D
## Reflektory nocą (Night._headlights) na busie, wózku, kradzionym aucie i kilku autach z ruchu: czy siedzą na lampach.
## godot --path . --resolution 1600x700 res://tools/preview/headlight_shots.tscn -- <katalog>


func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = Sky.new()
	env.environment.sky.sky_material = ProceduralSkyMaterial.new()
	add_child(env)
	RenderTuning.apply_mood(self)
	$DynamicResolution.free()
	Night._tune_env(env.environment)
	Night.active = true
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(200, 1, 200)
	ground.add_child(shape)
	var plane := MeshInstance3D.new()
	plane.mesh = BoxMesh.new()
	(plane.mesh as BoxMesh).size = Vector3(200, 1, 200)
	var asphalt := StandardMaterial3D.new()
	asphalt.albedo_color = Color(0.16, 0.16, 0.17)
	plane.material_override = asphalt
	ground.add_child(plane)
	ground.position.y = -0.5
	add_child(ground)
	var lights := Night.new()
	var row: Array[Node3D] = []
	row.append((load("res://scenes/vehicles/van.tscn") as PackedScene).instantiate() as Node3D)
	row.append(Forklift.new())
	for m: String in ["sedan", "maluch", "supersport", "ciezarowka", "autobus", "suv"]:
		if NpcCars.names().has(m):
			var car := StolenCar.new()
			car.model_name = m
			row.append(car)
	for i in row.size():
		add_child(row[i])
		row[i].global_position = Vector3(i * 4.2, 0.7, 0)
		(row[i] as RigidBody3D).freeze = true
		lights._headlights(row[i] as Van)
		if row[i] is StolenCar:
			NpcCars.apply_paint((row[i] as StolenCar)._visual, i, true)
	var cam := Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.make_current()
	for i in mini(row.size(), 5):
		for side: float in [1.0, -1.0]:
			var at: Vector3 = row[i].global_position
			cam.look_at_from_position(at + Vector3(2.4, 1.2, 8.0 * side), at + Vector3(0, 0.2, 0))
			for f in 12:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/auto_%d_%s.png" % [out, i, "przod" if side > 0.0 else "tyl"])
	get_tree().quit()
