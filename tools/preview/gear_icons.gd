extends Node3D
## Rysuje ikony sprzętu do kieszeni (assets/ui/sprzet/<id>.png, 192 px, przezroczyste tło).
## xvfb-run ... godot --path . res://tools/preview/gear_icons.tscn [-- id ...]

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ui/sprzet"))
	var vp := SubViewport.new()
	vp.size = Vector2i(384, 384)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.75
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 1.1
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for id: String in GearCatalog.ITEMS:
		if not only.is_empty() and not id in only:
			continue
		var model: String = GearCatalog.info(id)["model"]
		var m: Node3D = GearCatalog.scene(model).instantiate()
		vp.add_child(m)
		var b: AABB = GearCatalog.bounds(model)
		var dir := Vector3(0.45, 0.5, 1.0).normalized()
		cam.global_transform = Transform3D(Basis.looking_at(-dir), b.get_center() + dir * 5.0)
		var side: float = 0.0
		for i in 8:
			var p: Vector3 = cam.global_transform.affine_inverse() * b.get_endpoint(i)
			side = maxf(side, maxf(absf(p.x), absf(p.y)) * 2.0)
		cam.size = side * 1.02
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for i in 4:
			await get_tree().process_frame
		var img: Image = vp.get_texture().get_image()
		var used: Rect2i = img.get_used_rect()
		var s: int = maxi(used.size.x, used.size.y)
		var out := Image.create(s, s, false, img.get_format())
		out.blit_rect(img, used, (Vector2i(s, s) - used.size) / 2)
		out.resize(192, 192, Image.INTERPOLATE_LANCZOS)
		out.save_png("res://assets/ui/sprzet/%s.png" % id)
		m.free()
	get_tree().quit()
