extends "res://tools/preview/job_art.gd"
## Auta firm do aplikacji Ranking (assets/ui/ranking/auto_<id>.webp, przezroczyste tło): model, lakier w kolorze firmy,
## logo na boku i ładunek. xvfb-run ... godot --path . res://tools/preview/rank_art.tscn     (potem --import)

const SIZE := Vector2i(700, 450)
## id -> [auto, logo: [środek, bok kwadratu, tabliczka z nazwą (z, y) albo zero, napis], ładunek: [mebel, miejsce, obrót w stopniach, skala]]
const FLEET: Dictionary = {
	"my": ["", [Vector3(0.752, 1.08, -0.6), 0.7, Vector2.ZERO, ""], []],
	"meblotrans": ["ciezarowka", [Vector3(0.77, 1.05, -0.14), 0.62, Vector2(1.92, 0.76), "Meblo\nTrans"], []],
	"szybki_karton": ["dostawczak", [Vector3(0.79, 1.09, -0.24), 0.5, Vector2(1.3, 0.62), "Szybki\nKarton"], [
		["pudlo_jego", Vector3(0.1, 1.62, -0.1), Vector3(0, 20, 0), 0.62], ["pudlo_jej", Vector3(-0.2, 1.62, -0.75), Vector3(0, -15, 0), 0.62],
		["pudlo_jej", Vector3(0.02, 1.93, -0.3), Vector3(0, 48, 0), 0.5]]],
	"dzwigacze": ["pickup", [Vector3(0.75, 0.76, 0.12), 0.26, Vector2.ZERO, ""], [
		["lodowka_retro", Vector3(-0.2, 0.55, -0.62), Vector3(0, 90, 0), 0.62], ["fotel_uszak", Vector3(0.1, 0.55, -1.12), Vector3(0, 140, 0), 0.62],
		["regal_ksiazki", Vector3(0.28, 0.55, -0.62), Vector3(0, 90, 0), 0.5], ["lampa_stojaca", Vector3(-0.35, 0.55, -1.15), Vector3(0, 0, 14), 0.6]]],
	"tragarze24": ["gruz", [Vector3(0.745, 0.7, 0.05), 0.24, Vector2.ZERO, ""], [
		["kanapa_dla_psa", Vector3(0, 1.3, -0.2), Vector3(0, 0, 0), 0.6], ["beczka_piwa", Vector3(0, 1.5, -0.2), Vector3(0, 0, 0), 0.5]]],
}


func _ready() -> void:
	var vp := _viewport(Vector2i(1400, 900), true)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.86, 0.9, 1.0)
	env.environment.ambient_light_energy = 0.62
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.light_energy = 1.35
	sun.directional_shadow_max_distance = 40.0
	vp.add_child(sun)
	sun.basis = Basis.looking_at(-Vector3(0.75, 1.0, 0.55))
	var cam := Camera3D.new()
	cam.fov = 24.0
	vp.add_child(cam)
	cam.current = true
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for id: String in FLEET:
		if not only.is_empty() and not id in only:
			continue
		var car: Node3D = await _car(vp, id)
		var b: AABB = ItemCatalog.mesh_bounds(car, car)
		print(id, " ", b)
		var base := Node3D.new()
		vp.add_child(base)
		var r := Rect2(-1.25, -2.1, 2.75, 4.2)
		_slab(base, _rounded(r, 0.7), -0.3, -0.12, Color(0.45, 0.29, 0.18))
		_slab(base, _rounded(r, 0.7), -0.12, 0.0, Color(0.33, 0.35, 0.39))
		for k in 4:
			_slab(base, _rounded(Rect2(1.12, -1.75 + k * 1.0, 0.1, 0.55), 0.02), 0.0, 0.006, Color(0.97, 0.94, 0.86))
		var dir := Vector3(1.0, 0.5, 0.95).normalized()
		cam.global_transform = Transform3D(Basis.looking_at(-dir), Vector3(0, 0.75, 0) + dir * 14.5)
		var img: Image = await _shoot(vp, 6)
		img = img.get_region(img.get_used_rect())
		var s: float = minf((SIZE.x - 8.0) / img.get_width(), (SIZE.y - 8.0) / img.get_height())
		img.resize(roundi(img.get_width() * s), roundi(img.get_height() * s), Image.INTERPOLATE_LANCZOS)
		var full := Image.create(SIZE.x, SIZE.y, false, img.get_format())
		full.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), (SIZE - img.get_size()) / 2)
		full.save_webp("res://assets/ui/ranking/auto_%s.webp" % id, true, 0.9)
		car.free()
		base.free()
	get_tree().quit()


func _car(vp: SubViewport, id: String) -> Node3D:
	var root := Node3D.new()
	vp.add_child(root)
	var spec: Array = FLEET[id]
	if id == "my":
		var van := (load("res://scenes/vehicles/van.tscn") as PackedScene).instantiate() as RigidBody3D
		van.freeze = true
		root.add_child(van)
		await get_tree().process_frame
		van.global_transform = Transform3D.IDENTITY
		van.scale = Vector3.ONE / Van.S
		_logo(root, id, spec[1])
		return root
	var car: Node3D = NpcCars.load_scene(spec[0]).instantiate()
	root.add_child(car)
	NpcCars.apply_paint(car, 0)
	for mi: MeshInstance3D in car.find_children("*", "MeshInstance3D", true, false):
		if not String(mi.name).begins_with("wheel"):
			mi.set_instance_shader_parameter("paint", RivalCatalog.find(id)["color"])
	for item: Array in spec[2]:
		var m: Node3D = (load(ItemCatalog.model_path(item[0])) as PackedScene).instantiate()
		root.add_child(m)
		m.scale = Vector3.ONE * float(item[3])
		m.rotation_degrees = item[2]
		m.position = item[1]
	_logo(root, id, spec[1])
	return root


## Logo na boku auta, przy tabliczce także nazwa firmy.
func _logo(root: Node3D, id: String, spec: Array) -> void:
	var at: Vector3 = spec[0]
	var side: float = spec[1]
	var logo := Sprite3D.new()
	logo.texture = load("res://assets/ui/ranking/logo_%s.svg" % id)
	logo.pixel_size = side / 256.0
	logo.shaded = true
	logo.rotation_degrees.y = 90
	logo.position = at + Vector3(0.012, 0, 0)
	root.add_child(logo)
	var plate: Vector2 = spec[2]
	if plate == Vector2.ZERO:
		return
	var gap: float = (plate.y - side) * 0.5
	var board := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.012, plate.y, plate.x)
	board.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.98, 0.97, 0.94)
	board.material_override = mat
	board.position = at + Vector3(0, 0, side * 0.5 + gap - plate.x * 0.5)
	root.add_child(board)
	var text := Label3D.new()
	text.text = spec[3]
	text.font = UITheme.app_font(800, 0)
	text.font_size = 128
	text.line_spacing = -50
	text.outline_size = 0
	text.modulate = RivalCatalog.find(id)["color"].darkened(0.25)
	text.pixel_size = side * 0.0031
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.shaded = true
	text.rotation_degrees.y = 90
	text.position = at + Vector3(0.012, 0, -side * 0.5 - gap)
	root.add_child(text)
