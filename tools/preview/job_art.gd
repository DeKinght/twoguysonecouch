extends Node3D
## Obrazki do aplikacji Zlecenia: budynki (assets/ui/zlecenia/domy/<scena>.webp) i rzeczy (.../rzeczy/<model>.webp, przezroczyste tło).
## xvfb-run ... godot --path . res://tools/preview/job_art.tscn -- domy|rzeczy [część] [z ilu]     (potem --import)

const OUT: String = "res://assets/ui/zlecenia/%s/%s.webp"
const HOUSE_PX := Vector2i(1120, 720)
## Makieta: dom na kawałku działki z chodnikiem i ulicą. Dekoracje (assets/models/decor) wg dzielnicy: [drzewa za domem i z boku, rzeczy przy krawężniku].
const DECOR: Array = [
	[["drzewo_lipa", "drzewo_brzoza", "drzewo_klon", "drzewko_wisnia"], ["skrzynka_pocztowa", "lampa_b", "krzak_kwitnacy"], "krzak_kula"],
	[["drzewo_klon", "drzewko_male", "drzewo_topola", "drzewko_male"], ["kosz_a", "lampa_b", "lawka_a"], "donica_a"],
	[["drzewo_sosna", "beczka_a", "drzewo_swierk", "palety"], ["hydrant", "lampa_b", "pacholek"], "skrzynie"],
]
const MARGIN := Vector2(3.0, 2.4)   ## działka wystaje za dom o tyle metrów na boki i do tyłu
const WALK: float = 2.4
const ROAD: float = 3.0

var part: int = 0
var parts: int = 1


func _ready() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	part = int(a[1]) if a.size() > 1 else 0
	parts = int(a[2]) if a.size() > 2 else 1
	for d: String in ["domy", "rzeczy"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ui/zlecenia/" + d))
	if a[0] == "domy":
		await _houses(a[3] if a.size() > 3 else "")
	else:
		await _items()
	get_tree().quit()


func _viewport(px: Vector2i, clear: bool) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = px
	vp.transparent_bg = clear
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	return vp


func _shoot(vp: SubViewport, frames: int) -> Image:
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return vp.get_texture().get_image()


func _houses(only: String) -> void:
	var vp := _viewport(HOUSE_PX, true)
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
	sun.light_color = Color(1.0, 0.94, 0.82)
	sun.light_energy = 1.25
	sun.directional_shadow_max_distance = 120.0
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 32.0
	vp.add_child(cam)
	cam.current = true
	var paths: Array[String] = JobBoard.house_paths()
	for i in paths.size():
		var name_: String = paths[i].get_file().get_basename()
		if i % parts != part or (only != "" and only != name_):
			continue
		var house := (load(paths[i]) as PackedScene).instantiate() as JobHouse
		if not house.in_jobs:
			house.free()
			continue
		house.use_layout(0)
		vp.add_child(house)
		await get_tree().process_frame
		var b: AABB = ItemCatalog.mesh_bounds(house, house)
		var yaw: float = deg_to_rad(27.0)
		var up: float = deg_to_rad(17.0)
		var front: float = PI  # domy stoją frontem do ulicy w -Z
		var yard := _yard(b, house.district)
		vp.add_child(yard)
		b = b.merge(ItemCatalog.mesh_bounds(yard, yard))
		var dir := Vector3(sin(yaw) * cos(up), sin(up), cos(yaw) * cos(up) * 1.0).rotated(Vector3.UP, front)
		sun.basis = Basis.looking_at(-Vector3(-0.55, 0.75, 0.8).rotated(Vector3.UP, front))
		var basis_ := Basis.looking_at(-dir)
		var tan_v: float = tan(deg_to_rad(cam.fov * 0.5))
		var tan_h: float = tan_v * HOUSE_PX.x / HOUSE_PX.y
		var far: float = 0.0
		for k in 8:
			var p: Vector3 = basis_.inverse() * (b.get_endpoint(k) - b.get_center())
			far = maxf(far, maxf(absf(p.x) / tan_h, absf(p.y) / tan_v) + p.z)
		cam.global_transform = Transform3D(basis_, b.get_center() + dir * far * 0.97)
		print(name_, " ", b, " front ", front)
		var img: Image = await _shoot(vp, 5)
		# Przytnij do makiety i wyśrodkuj ją w obrazku 700 x 450.
		img = img.get_region(img.get_used_rect())
		var k: float = minf(692.0 / img.get_width(), 442.0 / img.get_height())
		img.resize(roundi(img.get_width() * k), roundi(img.get_height() * k), Image.INTERPOLATE_LANCZOS)
		var full := Image.create(700, 450, false, img.get_format())
		full.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), (Vector2i(700, 450) - img.get_size()) / 2)
		img = full
		img.save_webp(OUT % ["domy", name_], true, 0.88)
		house.free()
		yard.free()


func _yard(b: AABB, district: int) -> Node3D:
	var root := Node3D.new()
	var x0: float = b.position.x - MARGIN.x
	var x1: float = b.end.x + MARGIN.x
	var front: float = b.position.z - 1.2
	var z0: float = front - WALK - ROAD
	var z1: float = b.end.z + MARGIN.y
	var whole: PackedVector2Array = _rounded(Rect2(x0, z0, x1 - x0, z1 - z0), 2.2)
	var ground: Color = [Color(0.47, 0.66, 0.3), Color(0.72, 0.68, 0.61), Color(0.6, 0.6, 0.58)][district]
	_slab(root, whole, -1.5, -0.45, Color(0.5, 0.33, 0.21))
	_slab(root, whole, -0.45, -0.2, Color(0.36, 0.23, 0.15))
	_slab(root, _strip(whole, front, z1), -0.2, 0.0, ground)
	_slab(root, _strip(whole, front - WALK, front), -0.2, 0.03, Color(0.84, 0.8, 0.73))
	_slab(root, _strip(whole, front - WALK - 0.22, front - WALK), -0.2, 0.05, Color(0.95, 0.92, 0.86))
	_slab(root, _strip(whole, z0, front - WALK - 0.22), -0.2, -0.12, Color(0.31, 0.33, 0.37))
	var x: float = x0 + 1.6
	while x < x1 - 2.0:
		_slab(root, PackedVector2Array([Vector2(x, z0 + 0.5), Vector2(x + 1.7, z0 + 0.5), Vector2(x + 1.7, z0 + 0.7), Vector2(x, z0 + 0.7)]), -0.12, -0.11, Color(0.97, 0.94, 0.86))
		x += 3.2
	var set_: Array = DECOR[district]
	var mid: float = (b.position.z + b.end.z) * 0.5
	var trees: Array = set_[0]
	_put(root, trees[0], Vector3(x0 + 1.7, 0, z1 - 1.8), 0.85)
	_put(root, trees[1], Vector3(x1 - 1.5, 0, mid + 1.5), 0.8)
	_put(root, trees[2], Vector3(x1 - 2.6, 0, z1 - 1.7), 0.9)
	_put(root, trees[3], Vector3(x0 + 1.4, 0, mid - 1.0), 0.9)
	_put(root, set_[2], Vector3(x1 - 1.4, 0, front + 1.0), 1.0)
	_put(root, set_[2], Vector3(x0 + 1.4, 0, front + 1.0), 1.0)
	var kerb: float = front - WALK + 0.5
	_put(root, set_[1][0], Vector3(x1 - 2.2, 0.03, kerb), 1.0)
	_put(root, set_[1][1], Vector3(x0 + 2.0, 0.03, kerb), 1.0)
	_put(root, set_[1][2], Vector3(x0 + 4.2, 0.03, kerb), 1.0)
	return root


func _put(root: Node3D, model: String, at: Vector3, size: float) -> void:
	var n := (load("res://assets/models/decor/%s.glb" % model) as PackedScene).instantiate() as Node3D
	root.add_child(n)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = CityDecorCatalog.material("res://assets/models/decor/%s.glb" % model)
	n.position = at
	n.scale = Vector3.ONE * size


static func _rounded(r: Rect2, radius: float) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for c: Array in [[r.end - Vector2(radius, radius), 0.0], [Vector2(r.position.x + radius, r.end.y - radius), PI * 0.5],
			[r.position + Vector2(radius, radius), PI], [Vector2(r.end.x - radius, r.position.y + radius), PI * 1.5]]:
		for i in 9:
			out.append((c[0] as Vector2) + Vector2.from_angle(float(c[1]) + PI * 0.5 * i / 8.0) * radius)
	return out


static func _strip(poly: PackedVector2Array, z0: float, z1: float) -> PackedVector2Array:
	return Geometry2D.intersect_polygons(poly, PackedVector2Array([Vector2(-500, z0), Vector2(500, z0), Vector2(500, z1), Vector2(-500, z1)]))[0]


## Płyta o obrysie `poly` (x, z) od wysokości y0 do y1.
func _slab(root: Node3D, poly: PackedVector2Array, y0: float, y1: float, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i: int in Geometry2D.triangulate_polygon(poly):
		st.add_vertex(Vector3(poly[i].x, y1, poly[i].y))
	for i in poly.size():
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % poly.size()]
		var out: Vector2 = (q - p).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((p + q) * 0.5 + out * 0.01, poly):
			out = -out
		st.set_normal(Vector3(out.x, 0, out.y))
		for v: Vector3 in [Vector3(p.x, y0, p.y), Vector3(q.x, y0, q.y), Vector3(q.x, y1, q.y), Vector3(p.x, y0, p.y), Vector3(q.x, y1, q.y), Vector3(p.x, y1, p.y)]:
			st.add_vertex(v)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mat
	root.add_child(m)


func _items() -> void:
	var vp := _viewport(Vector2i(384, 384), true)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.62
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 0.75
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	var models: Dictionary = {}
	for kind: String in ItemCatalog.KINDS:
		for m: String in ItemCatalog.models_for(kind):
			models[m] = true
	var list: Array = models.keys()
	for i in list.size():
		if i % parts != part or not ResourceLoader.exists(ItemCatalog.model_path(list[i])):
			continue
		var m: Node3D = (load(ItemCatalog.model_path(list[i])) as PackedScene).instantiate()
		vp.add_child(m)
		var b: AABB = ItemCatalog.mesh_bounds(m, m)
		var dir := Vector3(0.55, 0.5, 1.0).normalized()
		cam.global_transform = Transform3D(Basis.looking_at(-dir), b.get_center() + dir * (b.size.length() + 1.0))
		var side: float = 0.0
		for k in 8:
			var p: Vector3 = cam.global_transform.affine_inverse() * b.get_endpoint(k)
			side = maxf(side, maxf(absf(p.x), absf(p.y)) * 2.0)
		cam.size = maxf(side * 1.02, 0.01)
		var img: Image = await _shoot(vp, 3)
		var used: Rect2i = img.get_used_rect()
		var s: int = maxi(maxi(used.size.x, used.size.y), 8)
		var out := Image.create(s, s, false, img.get_format())
		out.blit_rect(img, used, (Vector2i(s, s) - used.size) / 2)
		out.resize(160, 160, Image.INTERPOLATE_LANCZOS)
		out.save_webp(OUT % ["rzeczy", list[i]], true, 0.9)
		m.free()
	print("rzeczy: ", list.size())
