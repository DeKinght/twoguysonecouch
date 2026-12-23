extends Node3D
## Ściana samych okien mieszkań (slot "glass" z shaders/building.gdshaderinc) do oglądania i mierzenia.
## godot --path . --windowed --resolution 1600x900 res://tools/preview/window_wall.tscn -- <plik.png> [ziarno] [odległość m] [x kamery] [y kamery]
## "czas" zamiast pliku: średni czas GPU klatki, gdy okna zajmują cały ekran.

func _ready() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var seed_: int = int(a[1]) if a.size() > 1 else 1
	var dist: float = float(a[2]) if a.size() > 2 else 5.0
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = Sky.new()
	env.environment.sky.sky_material = ProceduralSkyMaterial.new()
	add_child(env)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	RenderTuning.tune_sun(sun)
	RenderTuning.apply_mood(self)
	$DynamicResolution.free()
	sun.rotation_degrees = Vector3(-24, 35, 0)
	var mat: ShaderMaterial = load("res://assets/models/buildings/building_material.tres")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for house in 8:                       # każda kolumna = inny budynek
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var wall := func(x0: float, x1: float, y0: float, y1: float, z: float, slot: int, rnd: float) -> void:
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
				st.set_normal(Vector3.BACK)
				st.set_uv(Vector2((slot + 0.5) / 64.0, rnd))
				st.set_uv2(c)
				st.add_vertex(Vector3(lerpf(x0, x1, c.x), lerpf(y0, y1, c.y), z))
		var w: float = [1.2, 1.5, 1.2, 2.0, 1.2, 1.0, 1.4, 1.2][house]
		for row in 5:
			var y: float = 0.9 + row * 1.75
			var x: float = -w * 0.5
			wall.call(x, x + w, y, y + 1.4, 0.0, 18, rng.randf())
			for f: Array in [[x - .06, x + .05, y - .06, y + 1.46], [x + w - .05, x + w + .06, y - .06, y + 1.46], [x, x + w, y - .06, y + .05], [x, x + w, y + 1.35, y + 1.46], [-.035, .035, y, y + 1.4]]:
				wall.call(f[0], f[1], f[2], f[3], 0.05, 15, 0.0)
		wall.call(-1.25, 1.25, -1.0, 11.0, -0.2, 0, 0.0)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.position.x = (house - 3.5) * 2.05
		add_child(mi)
		mi.set_instance_shader_parameter("look", Vector4(house, 0, 0, rng.randi_range(0, 255)))
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.position = Vector3(float(a[3]) if a.size() > 3 else 0.0, float(a[4]) if a.size() > 4 else 1.7, dist)
	add_child(cam)
	cam.make_current()
	if a[0] == "czas":
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		var sum: float = 0.0
		for k in 40:
			await get_tree().process_frame
			if k >= 10:
				sum += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		print("GPU %.2f ms" % (sum / 30.0))
	else:
		for k in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a[0])
	get_tree().quit()
