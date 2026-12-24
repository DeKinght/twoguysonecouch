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
		gen.grass._at = Vector2i(99999, 0)
		gen.grass.fill_now()
		for i in 3:
			await RenderingServer.frame_post_draw
		print("miejsce %d: rysowań %d, trójkątów %.2f mln" % [k, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
	# Co ile dokłada (ostatnie miejsce): chowa po kolei grupy i patrzy, ile rysowań ubyło.
	var groups: Dictionary = {}
	for n: Node in gen.get_children():
		var key: String = String(n.name).rstrip("0123456789_")
		if n is MultiMeshInstance3D:
			var mmi := n as MultiMeshInstance3D
			key = "multimesh %s%s" % ["cień " if mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else "bez cienia ", roundi(mmi.visibility_range_end / 50.0) * 50]
		elif n is MeshInstance3D and n.name.begins_with("@"):
			key = "siatki"
		if n is Node3D:
			if not groups.has(key):
				groups[key] = []
			groups[key].append(n)
	var all: int = await _calls()
	for key: String in groups:
		for n: Node3D in groups[key]:
			n.visible = false
		var less: int = all - await _calls()
		if less > 15:
			print("  %-28s %5d rysowań (%d węzłów)" % [key, less, groups[key].size()])
		for n: Node3D in groups[key]:
			n.visible = true
	get_tree().quit()


func _calls() -> int:
	for i in 2:
		await RenderingServer.frame_post_draw
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
