extends Node3D
## Zdjęcie przechodnia na przezroczystym tle - do kartonowych podobizn (tools/furniture/standee.py). Potrzebuje okna:
## godot --path . --windowed res://tools/preview/standee_shot.tscn -- <plik.png> <postać> <klip> <chwila s> [obrót °]

const SIZE := Vector2i(1024, 2048)
const HIGH: float = 1.5              ## tyle metrów mieści się w pionie, stopy 4 cm nad dolnym brzegiem


func _ready() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var kind: int = 0
	while Pedestrian.VARIANTS[kind]["name"] != a[1]:
		kind += 1
	var view := SubViewport.new()
	view.size = SIZE
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_8X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	for l: Array in [[Vector3(-24, 160, 0), 0.95], [Vector3(-10, 225, 0), 0.35]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = l[0]
		sun.light_energy = l[1]
		view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1.0, 0.96, 0.96)
	env.environment.ambient_light_energy = 0.55
	view.add_child(env)
	var m: Node3D = Pedestrian.make_visual(kind)
	view.add_child(m)
	m.rotation_degrees.y += float(a[4]) if a.size() > 4 else 0.0
	var p: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
	p.play(a[2])
	p.seek(float(a[3]), true)
	p.pause()
	Pedestrian.fix_pose(m.find_children("*", "Skeleton3D", true, false)[0], 1.0, kind)
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = HIGH
	cam.look_at_from_position(Vector3(0, HIGH * 0.5 - 0.04, -4), Vector3(0, HIGH * 0.5 - 0.04, 0))
	cam.make_current()
	for k in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(a[0])
	get_tree().quit()
