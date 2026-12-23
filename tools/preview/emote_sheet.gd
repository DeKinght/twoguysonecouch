extends Node3D
## Emotka klatka po klatce, z rekwizytami, w prawdziwym czasie gry (cząstki też).
## godot --path . --resolution 480x480 --fixed-fps 30 res://tools/preview/emote_sheet.tscn -- <katalog> <id> [liczba klatek]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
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
	sun.shadow_enabled = true
	add_child(sun)
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	ground.add_child(cs)
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	mi.mesh = plane
	ground.add_child(mi)
	add_child(ground)
	var body := CharacterBody3D.new()
	add_child(body)
	body.rotation.y = PI + 0.45
	var m := CharacterModel.new()
	body.add_child(m)
	m.setup(CharacterModel.MAIN_VARIANT)
	m.update_state(0.0, 0.0, true, false, false, false)
	var cam := Camera3D.new()
	cam.fov = 34
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.15, 3.3), Vector3(0, 0.68, 0))
	for i in 20:
		await get_tree().process_frame
	var fx: EmoteFx = null
	for e: Dictionary in Emotes.LIST:
		if e["id"] == args[1]:
			fx = Emotes.fx_script(e["fx"]).new()
	fx.model = m
	add_child(fx)
	fx.begin()
	m.play_emote(args[1])
	var n: int = int(args[2]) if args.size() > 2 else 15
	var t: float = 0.0
	var next: int = 0
	while next < n:
		# Rysowanie jest powolne: włączone tylko chwilę przed zdjęciem (tyle, ile potrzebują cząstki).
		RenderingServer.render_loop_enabled = t > fx.length * (next + 0.5) / n - 0.2
		await get_tree().process_frame
		m.update_state(0.0, 0.0, true, false, false, false)
		var prev: float = t
		t += 1.0 / 30.0
		fx.update(prev, t)
		if t >= fx.length * (next + 0.5) / n:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(args[0].path_join("%s_%02d.png" % [args[1], next]))
			next += 1
	print("KONIEC ", args[1])
	get_tree().quit()
