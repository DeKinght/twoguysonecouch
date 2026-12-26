extends Node3D
## Zdjęcia mebli do przeprowadzek. godot --path . --resolution 480x360 res://tools/preview/items_preview.tscn -- <katalog> [back] [kat=90] <nazwa z assets/models/meble albo res://...glb> ...

func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	var back: bool = "back" in args
	args.erase("back")
	var turn: float = 0.0        # kat=<stopnie>: z której strony patrzy kamera (rekwizyty domów stoją przodem do pokoju, nie do +Z)
	for a: String in args.duplicate():
		if a.begins_with("kat="):
			turn = deg_to_rad(float(a.trim_prefix("kat=")))
			args.erase(a)
	DirAccess.make_dir_recursive_absolute(out)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.66, 0.68)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.88, 0.95)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment.ssao_enabled = true
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.light_energy = 1.1
	sun.light_color = Color(1, 0.95, 0.87)
	sun.rotation_degrees = Vector3(-42, (35 if not back else 200) + rad_to_deg(turn), 0)
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.55, 0.57, 0.58)
	pm.material = fm
	floor_mesh.mesh = pm
	add_child(floor_mesh)
	var cam := Camera3D.new()
	cam.fov = 32.0
	add_child(cam)
	cam.make_current()
	var view: Vector2 = get_viewport().get_visible_rect().size
	var size_ratio: float = view.y / view.x
	for n: String in args:
		var node: Node3D = (load(n if n.begins_with("res://") else "res://assets/models/meble/%s.glb" % n) as PackedScene).instantiate()
		add_child(node)
		node.position.y = -ItemCatalog.mesh_bounds(node, node).position.y
		n = n.get_file().get_basename()
		var b: AABB = ItemCatalog.mesh_bounds(node, node)
		var c: Vector3 = b.get_center() + node.position
		cam.position = c + Vector3(0.45, 0.34, 1.0 if not back else -1.0).normalized().rotated(Vector3.UP, turn) * b.size.length() * 1.75
		cam.look_at(c)
		for k in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
		node.free()
	get_tree().quit()
