extends Node3D
## Zdjęcia zabawek w domach ze zleceń, w trakcie działania, z metra siedemdziesięciu.
## xvfb-run godot --path . --windowed --resolution 480x360 res://tools/preview/toy_view.tscn -- <katalog> <dom>:<rodzaj>[,<rodzaj>] ...

func _ready() -> void:
	TestCompany.open()
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	DirAccess.make_dir_recursive_absolute(out)
	var hq: SceneState = (load("res://scenes/levels/hq.tscn") as PackedScene).get_state()
	var env := WorldEnvironment.new()
	for i in hq.get_node_count():
		if hq.get_node_name(i) == &"WorldEnvironment":
			env.environment = hq.get_node_property_value(i, 0)
	add_child(env)
	RenderTuning.apply_mood(self)
	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.05
	add_child(cam)
	cam.make_current()
	for a: String in args:
		var house := (load("res://scenes/houses/%s.tscn" % a.get_slice(":", 0)) as PackedScene).instantiate() as JobHouse
		add_child(house)
		var want: PackedStringArray = a.get_slice(":", 1).split(",")
		for t: HouseToy in house.find_children("*", "HouseToy", true, false):
			if not t.kind in want:
				continue
			want.remove_at(want.find(t.kind))
			var at: Vector3 = (t.get_child(0) as Node3D).global_position
			cam.global_position = at + t.global_basis.z * 1.6 + t.global_basis.x * 0.45 + Vector3.UP * 0.25
			cam.look_at(at)
			for i in 6:
				await get_tree().process_frame
			t.interact()
			await get_tree().create_timer(0.22).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, a.get_slice(":", 0), t.kind])
		house.free()
	get_tree().quit()
