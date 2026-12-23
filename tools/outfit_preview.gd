extends Node
## Podgląd strojów bez gry: rząd robotników w różnych ubraniach zapisany do PNG.
## godot --windowed --resolution 1800x900 --path . res://tools/outfit_preview.tscn -- <katalog> [stan] [--back|--side|--face]
## stan: animacja z CharacterModel (idle, walk, run, crouch, carry, sit, jump, fall).

const P := WorkerOutfit.Pattern
const LOOKS: Array[Dictionary] = [
	{},
	{"hat": 0, "beard": 0, "stubble": 0.0, "shirt_pattern": P.PLAIN, "shirt_a": Color(0.95, 0.95, 0.93),
		"pants_a": Color(0.2, 0.2, 0.22), "boots_color": Color(0.16, 0.15, 0.15), "belt_color": Color(0.15, 0.13, 0.12)},
	{"hat": 0, "hair_top": 1.0, "hair_color": Color(0.78, 0.38, 0.12), "shirt_pattern": P.HAWAII,
		"shirt_a": Color(0.05, 0.55, 0.62), "shirt_b": Color(1.0, 0.45, 0.55), "shirt_c": Color(1, 0.97, 0.9),
		"pants_a": Color(0.78, 0.66, 0.46), "boots_color": Color(0.92, 0.92, 0.9), "skin_color": Color(0.96, 0.47, 0.38)},
	{"hat_color": Color(0.96, 0.96, 0.96), "shirt_pattern": P.PLAIN, "shirt_a": Color(1.0, 0.45, 0.05),
		"long_sleeves": 1.0, "gloves": 1.0, "gloves_color": Color(0.25, 0.25, 0.27), "pants_pattern": P.HIVIS,
		"pants_a": Color(1.0, 0.45, 0.05), "pants_b": Color(0.85, 1.0, 0.1), "pants_c": Color(0.85, 0.87, 0.9),
		"skin_color": Color(0.5, 0.32, 0.22), "hair_color": Color(0.1, 0.08, 0.08)},
	{"hat_color": Color(0.33, 0.37, 0.22), "shirt_pattern": P.CAMO, "shirt_a": Color(0.42, 0.45, 0.27),
		"shirt_b": Color(0.24, 0.28, 0.16), "shirt_c": Color(0.42, 0.31, 0.2), "long_sleeves": 1.0,
		"pants_pattern": P.CAMO, "pants_a": Color(0.42, 0.45, 0.27), "pants_b": Color(0.24, 0.28, 0.16),
		"pants_c": Color(0.42, 0.31, 0.2), "boots_color": Color(0.14, 0.13, 0.12)},
	{"hat_color": Color(1.0, 0.4, 0.7), "shirt_pattern": P.LEOPARD, "shirt_a": Color(0.93, 0.7, 0.35),
		"shirt_b": Color(0.75, 0.45, 0.17), "shirt_c": Color(0.14, 0.09, 0.07), "pants_a": Color(0.95, 0.72, 0.2),
		"pants_metal": 1.0, "boots_color": Color(0.95, 0.72, 0.2), "boots_metal": 1.0,
		"belt_color": Color(0.95, 0.35, 0.65), "metal_color": Color(1.0, 0.8, 0.3), "hair_color": Color(0.95, 0.85, 0.5)},
	{"hat": 0, "hair_sides": 0.0, "hair_top": 0.0, "stubble": 0.0, "shirt_pattern": P.STRIPES,
		"shirt_a": Color(0.95, 0.95, 0.95), "shirt_b": Color(0.12, 0.18, 0.4), "pants_pattern": P.PAINT,
		"pants_a": Color(0.88, 0.87, 0.82), "pants_b": Color(0.9, 0.25, 0.2), "pants_c": Color(0.2, 0.5, 0.85),
		"skin_color": Color(0.72, 0.8, 0.5)},
]


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://outfit_preview"
	var state: String = "idle"
	var view: String = "front"
	for i in range(1, args.size()):
		if args[i].begins_with("--"):
			view = args[i].substr(2)
		else:
			state = args[i]
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().process_frame

	var world := Node3D.new()
	add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.6, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.88, 0.95)
	env.environment.ambient_light_energy = 0.65
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 150, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 30)
	ground.mesh = plane
	world.add_child(ground)

	var turn: float = {"back": PI, "side": PI / 2.0}.get(view, 0.25)
	var gap: float = 0.62 if view == "face" else 1.15
	for i in LOOKS.size():
		var holder := CharacterBody3D.new()
		world.add_child(holder)
		holder.position.x = -(i - (LOOKS.size() - 1) * 0.5) * gap
		holder.rotation.y = turn
		var model := CharacterModel.new()
		holder.add_child(model)
		model.setup(0)
		model.set_outfit(LOOKS[i])
		model.play_state(state)
		model.anim.advance(0.0)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = gap * LOOKS.size() + 0.1
	cam.position = Vector3(0, 1.12 if view == "face" else 0.75, -8)
	cam.look_at(Vector3(0, 1.1 if view == "face" else 0.68, 0))
	cam.make_current()
	for _i in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out.path_join("outfits_%s_%s.png" % [state, view]))
	get_tree().quit()
