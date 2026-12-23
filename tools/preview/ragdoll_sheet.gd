extends "res://tools/preview/ragdoll_dump.gd"
## Klatki upadków. godot --path . --resolution 420x360 --fixed-fps 60 res://tools/preview/ragdoll_sheet.tscn -- <katalog> <nazwa ...>

const TIMES: Array[int] = [8, 20, 36, 60, 120, 200]
var _dir: String


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	_dir = args.pop_front()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.6, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.9, 0.92, 1.0)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 25, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(80, 80)
	add_child(floor_mesh)
	_box(Vector3(0, -0.5, 0), Vector3(80, 1, 80), self)
	seed(5)
	RenderingServer.render_loop_enabled = false
	for n: String in args:
		await _show(n)
	print("KONIEC")
	get_tree().quit()


func _show(n: String) -> void:
	var d: Array = FALLS[n]
	var p: Player = load("res://scenes/player/player.tscn").instantiate()
	p.name = "1"
	add_child(p)
	p.global_position = Vector3(0, float(d[3]) + 0.05, 0)
	for hud: Node in p.find_children("*", "CanvasLayer", true, false):
		(hud as CanvasLayer).visible = false
	for i in 20:
		p.velocity = d[0]
		await get_tree().physics_frame
		p.global_position = Vector3(0, float(d[3]) + 0.05, 0)
	p.velocity = d[0]
	p.get_model().set_render_layers(1)
	p.knock_down(d[1], 3.5, d[2])
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	var frame: int = 0
	for i in range(1, TIMES[-1] + 1):
		await get_tree().process_frame
		if i == TIMES[frame]:
			var at: Vector3 = p.get_model().ragdoll.pelvis_position()
			cam.look_at_from_position(at + Vector3(1.4, 1.5, 1.7), at + Vector3(0, 0.05, 0))
			cam.make_current()
			RenderingServer.render_loop_enabled = true
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_dir.path_join("%s_%d.png" % [n, frame]))
			RenderingServer.render_loop_enabled = false
			frame += 1
			if frame >= TIMES.size():
				break
	cam.free()
	p.free()
	await get_tree().physics_frame
