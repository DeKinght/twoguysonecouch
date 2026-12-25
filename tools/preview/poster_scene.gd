extends "res://tools/preview/poster_art.gd"
## Pełne sceny na plakaty (całe tło, światło, głębia) -> tools/textures/plakaty/s_<nazwa>.png, _linie.png (kierunki ścianek i głębia do konturów),
## _maska.png (postacie i rzeczy z pierwszego planu - napis może wejść za nie). Obraz robi z tego tools/textures/ink.py, układ: posters.py i mission_posters.py.
## xvfb-run godot --path . res://tools/preview/poster_scene.tscn -- <katalog> [nazwa ...]
##
## Scena (poster_scenes.json): {"cam": [[x,y,z], [cel], fov, przechył], "sun": [[obrót], "kolor", moc], "amb": ["kolor", moc], "fog": ["kolor", gęstość],
##   "lights": [[[x,y,z], "kolor", moc, zasięg], ...], "set": [bryły tła], "things": [[model, [miejsce], [obrót], wysokość, "tło"?], ...]}
## bryła: ["box"|"cyl"|"ball"|"plane", [miejsce], [obrót], [rozmiar], "kolor", świecenie?]

const SIZE := Vector2i(1200, 1800)
const LINES: String = """shader_type spatial; render_mode unshaded, cull_disabled;
varying float depth;
void vertex() { depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z; }
void fragment() { vec3 n = NORMAL * 0.5 + 0.5; ALBEDO = pow(vec3(n.x, n.y, clamp(depth / DEEP, 0.0, 1.0)), vec3(2.2)); }"""


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/preview/poster_scenes.json"))
	for name_: String in (args if not args.is_empty() else all.keys()):
		await _scene(name_, all[name_], out)
	get_tree().quit()


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _scene(name_: String, a: Dictionary, out: String) -> void:
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.positional_shadow_atlas_size = 4096
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	env.environment = e
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(a.get("amb", ["d9e0f2", 0.5])[0])
	e.ambient_light_energy = a.get("amb", ["d9e0f2", 0.5])[1]
	e.ssao_enabled = true
	e.ssao_radius = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	if a.has("fog"):
		e.fog_enabled = true
		e.fog_light_color = Color(a["fog"][0])
		e.fog_density = a["fog"][1]
	vp.add_child(env)
	if a.has("sun"):
		var sun := DirectionalLight3D.new()
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 40.0
		sun.rotation_degrees = _v(a["sun"][0])
		sun.light_color = Color(a["sun"][1])
		sun.light_energy = a["sun"][2]
		vp.add_child(sun)
	for l: Array in a.get("lights", []):
		var o := OmniLight3D.new()
		o.position = _v(l[0])
		o.light_color = Color(l[1])
		o.light_energy = l[2]
		o.omni_range = l[3]
		o.shadow_enabled = true
		vp.add_child(o)
	var back: Array[Node] = []
	for b: Array in a.get("set", []):
		back.append(_block(vp, b))
	var front: Array[Node] = []
	for t: Array in a["things"]:
		var before: int = vp.get_child_count()
		_add(vp, [t[0], _v(t[1]), _v(t[2]), t[3]])
		(back if t.size() > 4 else front).append(vp.get_child(before))
	var cam := Camera3D.new()
	var c: Array = a["cam"]
	cam.fov = c[2]
	vp.add_child(cam)
	cam.position = _v(c[0])
	cam.look_at(_v(c[1]))
	cam.rotate_object_local(Vector3.BACK, deg_to_rad(c[3] if c.size() > 3 else 0.0))
	cam.current = true
	for i in 6:
		await get_tree().process_frame
	vp.get_texture().get_image().save_png(out.path_join("s_%s.png" % name_))
	var shape := ShaderMaterial.new()
	shape.shader = Shader.new()
	shape.shader.code = LINES.replace("DEEP", "%.2f" % (cam.position.distance_to(_v(c[1])) * 3.0))
	for node: Node in vp.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).material_override = shape
	e.ssao_enabled = false
	e.fog_enabled = false
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	for i in 4:
		await get_tree().process_frame
	vp.get_texture().get_image().save_png(out.path_join("s_%s_linie.png" % name_))
	for n: Node in back:
		n.free()
	for i in 3:
		await get_tree().process_frame
	vp.get_texture().get_image().save_png(out.path_join("s_%s_maska.png" % name_))
	vp.free()


func _block(vp: Node, b: Array) -> Node:
	var mi := MeshInstance3D.new()
	var s: Vector3 = _v(b[3])
	match String(b[0]):
		"box":
			var m := BoxMesh.new()
			m.size = s
			mi.mesh = m
		"cyl":
			var m := CylinderMesh.new()
			m.top_radius = s.x
			m.bottom_radius = s.z
			m.height = s.y
			m.radial_segments = 48
			mi.mesh = m
		"ball":
			var m := SphereMesh.new()
			m.radius = s.x
			m.height = s.y * 2.0
			mi.mesh = m
		"plane":
			var m := PlaneMesh.new()
			m.size = Vector2(s.x, s.z)
			mi.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(b[4])
	mat.roughness = 0.85
	if b.size() > 5:
		mat.emission_enabled = true
		mat.emission = Color(b[4])
		mat.emission_energy_multiplier = b[5]
	mi.material_override = mat
	vp.add_child(mi)
	mi.position = _v(b[1])
	mi.rotation_degrees = _v(b[2])
	return mi
