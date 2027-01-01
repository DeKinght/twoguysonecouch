extends Node3D
## Emotka w jednym obrazku: wiele postaci obok siebie, każda w innej chwili (szybki podgląd pozy i rekwizytów, bez cząstek).
## godot --path . --resolution 1600x1000 --fixed-fps 60 res://tools/preview/emote_strip.tscn -- <katalog> <id ...> [ile=16] [od=0.0] [do=koniec] [bok=0.45] [chwile=1.2,3.4] [zoom=2 = twarz i ręce]

func _ready() -> void:
	var out: String = ""
	var ids: Array[String] = []
	var n: int = 16
	var from: float = 0.0
	var to: float = -1.0
	var turn: float = 0.45
	var zoom: float = 1.0
	var moments: PackedFloat64Array = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("ile="): n = int(a.substr(4))
		elif a.begins_with("od="): from = float(a.substr(3))
		elif a.begins_with("do="): to = float(a.substr(3))
		elif a.begins_with("chwile="):
			moments = a.substr(7).split_floats(",")
			n = moments.size()
		elif a.begins_with("zoom="): zoom = float(a.substr(5))
		elif a.begins_with("bok="): turn = float(a.substr(4))
		elif out == "": out = a
		else: ids.append(a)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.6, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.92, 1.0)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 25, 0)
	add_child(sun)
	var cols: int = mini(8, n)
	var rows: int = ceili(n / float(cols))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = rows * 1.75 / zoom
	var view := SubViewport.new()
	view.size = Vector2i(1840, 1840 * rows * 175 / (cols * 112))
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	view.add_child(cam)
	cam.current = true
	cam.look_at_from_position(Vector3(0, 2.0, 12.0), Vector3(0, -0.1, 0))
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	RenderingServer.render_loop_enabled = false
	var models: Array[CharacterModel] = []
	for i in n:
		var row: int = i / cols
		var body := CharacterBody3D.new()
		add_child(body)
		body.position = Vector3((i % cols - (cols - 1) * 0.5) * 1.12 / zoom, ((rows - 1) * 0.5 - row) * 1.75 / zoom - (0.72 if zoom == 1.0 else 1.05), 0)
		body.rotation.y = PI + turn
		var disc := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.5
		c.bottom_radius = 0.5
		c.height = 0.01
		disc.mesh = c
		disc.position.y = -0.005
		body.add_child(disc)
		var m := CharacterModel.new()
		body.add_child(m)
		m.setup(CharacterModel.MAIN_VARIANT)
		m.update_state(0.0, 0.0, true, false, false, false)
		models.append(m)
	for i in 30:
		await get_tree().process_frame
	for id: String in ids:
		var end: float = to if to > 0.0 else float(WorkerEmotes.LENGTHS[id])
		var all: Array = []
		for i in n:
			var at: float = moments[i] if not moments.is_empty() else from + (end - from) * (i + 0.5) / n
			var fx: EmoteFx = null
			for e: Dictionary in Emotes.LIST:
				if e["id"] == id:
					fx = Emotes.fx_script(e["fx"]).new()
			fx.model = models[i]
			add_child(fx)
			fx.begin()
			var l := Label3D.new()
			l.text = "%.2f" % at
			l.pixel_size = 0.002
			l.position = models[i].get_parent().position + Vector3(0, 1.5, 0.5)
			add_child(l)
			all.append([fx, l, at])
			models[i].play_emote(id)
		# Sprężyny tułowia potrzebują rozbiegu: ostatnie 0,7 s przed zdjęciem liczone krok po kroku.
		for i in n:
			models[i].motion.seek_emote(maxf(all[i][2] - 0.7, 0.0))
			if all[i][2] < 0.7:
				models[i].motion._emote_w = 0.0
			for q in int(minf(all[i][2], 0.7) * 60.0):
				models[i].motion.advance(1.0 / 60.0)
				models[i].anim.advance(1.0 / 60.0)
			models[i].set_process(false)
		for k in 3:
			for i in n:
				(all[i][0] as EmoteFx).update(all[i][2] - 0.01, all[i][2])
			if k == 1:
				RenderingServer.render_loop_enabled = true
				view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		view.get_texture().get_image().save_jpg(out.path_join(id + ".jpg"), 0.9)
		RenderingServer.render_loop_enabled = false
		for a: Array in all:
			(a[0] as Node).queue_free()
			(a[1] as Node).queue_free()
		for m: CharacterModel in models:
			m.set_process(true)
			m.stop_emote()
		for i in 5:
			await get_tree().process_frame
	print("KONIEC")
	get_tree().quit()
