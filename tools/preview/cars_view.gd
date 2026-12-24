extends Node3D
## Auta z przodu i z tyłu z bliska. godot --path . --resolution 700x430 res://tools/preview/cars_view.tscn -- <katalog> [nazwa ...]

func _ready() -> void:
	var a: Array = Array(OS.get_cmdline_user_args())
	var out: String = a.pop_front()
	DirAccess.make_dir_recursive_absolute(out)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.60, 0.66, 0.72)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.93, 1.0)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30
	add_child(cam)
	cam.make_current()
	var i: int = 0
	for n: String in (a if not a.is_empty() else NpcCars.names()):
		var car: Node3D = NpcCars.load_scene(n).instantiate()
		add_child(car)
		NpcCars.apply_paint(car, [4, 7, 12, 10, 6][i % 5])
		i += 1
		var box := AABB()
		for mi: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = mi.global_transform * mi.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		var c: Vector3 = box.get_center()
		for side: Array in [["przod", 1.0], ["tyl", -1.0]]:
			cam.global_position = c + Vector3(0.45, 0.22, 1.0 * side[1]).normalized() * (box.size.z * 0.5 + box.size.y * 2.2 + 0.8)
			cam.look_at(c + Vector3(0, -0.05, box.size.z * 0.3 * side[1]))
			for k in 3:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out.path_join("%s_%s.png" % [n, side[0]]))
		car.free()
	get_tree().quit()
