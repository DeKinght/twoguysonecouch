extends Node3D
## Jedno auto w świetle z gry: przód 3/4, tył 3/4, bok, wprost, z góry i zbliżenie.
## godot --path . --resolution 1200x760 res://tools/preview/car_studio.tscn -- <katalog> <nazwa> [lakier] [ile widoków]

const VIEWS: Array = [["1_przod", Vector3(0.62, 0.30, 1.0), 1.0, Vector3(0, -0.02, 0.05)], ["2_tyl", Vector3(0.62, 0.32, -1.0), 1.0, Vector3(0, -0.02, -0.05)],
	["3_bok", Vector3(1.0, 0.10, 0.0), 1.0, Vector3.ZERO], ["4_wprost", Vector3(0.0, 0.12, 1.0), 0.86, Vector3.ZERO],
	["5_gora", Vector3(-0.55, 1.0, 0.75), 1.0, Vector3.ZERO], ["6_zblizenie", Vector3(0.85, 0.24, 0.85), 0.52, Vector3(0.1, -0.05, 0.5)]]


func _ready() -> void:
	var a: Array = Array(OS.get_cmdline_user_args())
	var out: String = a.pop_front()
	DirAccess.make_dir_recursive_absolute(out)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = Sky.new()
	env.environment.sky.sky_material = ProceduralSkyMaterial.new()
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	RenderTuning.tune_sun(sun)
	RenderTuning.apply_mood(self)
	$DynamicResolution.free()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	get_viewport().msaa_3d = Viewport.MSAA_4X
	if OS.has_environment("BEZ_LOD"):
		get_viewport().mesh_lod_threshold = 0.0
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.42, 0.42, 0.44)
	fm.roughness = 0.9
	plane.material = fm
	ground.mesh = plane
	add_child(ground)
	var car: Node3D = NpcCars.load_scene(a[0]).instantiate()
	add_child(car)
	NpcCars.apply_paint(car, int(a[1]) if a.size() > 1 else 4)
	var box := AABB()
	for mi: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	var c: Vector3 = box.get_center()
	var cam := Camera3D.new()
	cam.fov = 26
	add_child(cam)
	cam.make_current()
	var r: float = box.size.length()
	for v: Array in VIEWS.slice(0, int(a[2]) if a.size() > 2 else VIEWS.size()):
		var at: Vector3 = c + (v[3] as Vector3) * box.size
		cam.global_position = at + (v[1] as Vector3).normalized() * r * 1.42 * float(v[2])
		cam.look_at(at)
		for k in 4:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out.path_join("%s.png" % v[0]))
	get_tree().quit()
