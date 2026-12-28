extends Node3D
## Szuka w modelach ścianek odwróconych tyłem: gra ich nie rysuje, więc rzecz wygląda z tej strony na przezroczystą.
## Każdy model ogląda z 14 stron (także z góry i z dołu) i liczy, jaka część widocznej powierzchni jest odwrócona. Potrzebuje okna:
##   godot --path . --resolution 160x160 res://tools/preview/face_check.tscn -- <katalog na zdjęcia albo -> [katalog modeli ...]

const DIRS: Array[String] = ["res://assets/models/meble", "res://assets/models/sprzet", "res://assets/models/ekipa",
	"res://assets/models/sklep", "res://nowe_assety"]
const SIZE: int = 128
const LIMIT: float = 0.004          ## tyle odwróconej powierzchni już widać


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front() if not args.is_empty() else "-"
	var view := SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(cam)
	var sides: Array[Vector3] = []
	for v: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		sides.append(v)
	for x: float in [-1.0, 1.0]:
		for y: float in [-0.5, 0.6]:
			for z: float in [-1.0, 1.0]:
				sides.append(Vector3(x, y, z).normalized())
	var bad: int = 0
	for dir: String in (args if not args.is_empty() else DIRS):
		var files: Array = [dir] if dir.ends_with(".glb") else Array(DirAccess.get_files_at(dir)).filter(func(f: String) -> bool: return f.ends_with(".glb")).map(func(f: String) -> String: return dir.path_join(f))
		for path: String in files:
			var node: Node3D = (load(path) as PackedScene).instantiate()
			view.add_child(node)
			var box: AABB = GearFx.mesh_bounds(node)
			for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
				for i in mi.mesh.get_surface_count():
					mi.set_surface_override_material(i, _paint(mi.get_active_material(i)))
			var red: Array[float] = []
			var worst: float = 0.0
			var shot: Image = null
			for d: Vector3 in sides:
				cam.size = box.size.length() * 1.02
				cam.far = box.size.length() * 4.0
				cam.look_at_from_position(box.get_center() + d * box.size.length() * 2.0, box.get_center(), Vector3.UP if absf(d.y) < 0.9 else Vector3.BACK)
				await RenderingServer.frame_post_draw
				var img: Image = view.get_texture().get_image()
				var part: float = _wrong(img)
				red.append(part)
				if part > worst:
					worst = part
					shot = img
			if worst > LIMIT:
				bad += 1
				var top: float = 0.0                    # bez widoków od spodu
				for i in sides.size():
					top = maxf(top, red[i] if sides[i].y >= 0.0 else 0.0)
				print("ODWRÓCONE %s: do %.1f%% (stron: %d), z boku i z góry %.1f%%" % [path.trim_prefix("res://"), worst * 100.0, red.filter(func(r: float) -> bool: return r > LIMIT).size(), top * 100.0])
				if out != "-":
					shot.save_png(out.path_join(path.get_file().get_basename() + ".png"))
			view.remove_child(node)
			node.free()
	print("KONIEC, modeli z dziurami: %d" % bad)
	get_tree().quit()


static var _paints: Dictionary = {}


## Przód zielony, tył czerwony (6 mm dalej, żeby płachta z dwóch ścianek plecami do siebie nie liczyła się jako dziura); materiał
## dwustronny nie ma dziur, przezroczysty - niebieski.
static func _paint(src: Material) -> ShaderMaterial:
	var base := src as BaseMaterial3D
	var kind: String = "tyl"
	if base != null and base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		kind = "szklo"
	elif base != null and base.cull_mode == BaseMaterial3D.CULL_DISABLED:
		kind = "oba"
	if not _paints.has(kind):
		var front := _flat("cull_disabled" if kind != "tyl" else "cull_back", "", "vec3(0.0, 0.0, 1.0)" if kind == "szklo" else "vec3(0.0, 1.0, 0.0)")
		if kind == "tyl":
			front.next_pass = _flat("cull_front", "void vertex() { POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) - vec4(0.0, 0.0, 0.006, 0.0)); }", "vec3(1.0, 0.0, 0.0)")
		_paints[kind] = front
	return _paints[kind]


static func _flat(cull: String, vertex: String, color: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded, %s; %s void fragment() { ALBEDO = %s; }" % [cull, vertex, color]
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


static func _wrong(img: Image) -> float:
	img.convert(Image.FORMAT_RGBA8)
	var data: PackedByteArray = img.get_data()
	var all: int = 0
	var red: int = 0
	for i in range(0, data.size(), 4):
		if data[i + 3] > 128:
			all += 1
			if data[i] > 128 and data[i + 1] < 100:
				red += 1
	return float(red) / maxf(all, 1.0)
