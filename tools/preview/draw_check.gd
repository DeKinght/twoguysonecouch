extends Node3D
## Liczba rysowań i trójkątów z poziomu ulicy w czterech miejscach miasta.
## xvfb-run godot --path . --windowed --resolution 320x180 res://tools/preview/draw_check.tscn -- <ziarno>

func _ready() -> void:
	var gen := WorldGenerator.new()
	gen.name = "World"
	add_child(gen)
	gen.generate(int(OS.get_cmdline_user_args()[0]))
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.far = 1500.0
	add_child(cam)
	cam.make_current()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 40, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var spots: Array = []
	for m: Vector2i in gen._road_mask:
		if gen._road_mask[m] == 15:
			spots.append(m)
	spots.sort()
	for k in 4:
		var c: Vector3 = gen._center(spots[(spots.size() - 1) * (k + 1) / 5])
		if gen.has_method("ground_y"):
			c.y += gen.call("ground_y", c)
		cam.position = c + Vector3(0, 3.5, 0)
		cam.look_at(cam.position + Vector3(1, -0.05, 0) if k % 2 == 0 else cam.position + Vector3(0, -0.05, 1))
		for i in 3:
			await RenderingServer.frame_post_draw
		print("miejsce %d: rysowań %d, trójkątów %.2f mln" % [k, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
	get_tree().quit()
