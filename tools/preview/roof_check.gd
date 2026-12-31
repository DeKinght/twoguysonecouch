extends Node3D
## Czy na każdym dachu da się stanąć: promienie z góry w model i w kolizję (domy tła i domy ze zleceń).
## godot --headless --path . res://tools/preview/roof_check.tscn -- [nazwy...]   (bez nazw: wszystko)

const STEP: float = 0.3
const LEDGE: float = 0.5        ## [m] węższe niż dwa kroki (gzymsy, rynny, markizy) pomijamy: sąsiedni promień trafia dużo niżej
const WIDE: int = 3             ## [kroki] pod daszkami, balkonami i gzymsami jest ziemia: dziura liczy się dopiero szersza niż 2 x tyle
const DEEP: float = 0.35        ## [m] tyle wolno się zapaść w dach (gąsiory, płotki śniegowe, falista blacha)
const HIGH: float = 2.2         ## [m] od tej wysokości liczy się jako dach
const SHARE: float = 0.04       ## tyle dachu może nie mieć kolizji (anteny, szyldy, brzegi nadbudówek)
const TRINKET: float = 0.6      ## [m] niższe rzeczy leżące na twardym dachu (rury, klapy) mogą nie mieć kolizji...
const TRINKETS: int = 30        ## ...o ile zajmują najwyżej tyle pól

var _bad: int = 0


func _ready() -> void:
	TestCompany.open()
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for id: String in BuildingCatalog.DATA:
		if only.is_empty() or id in only:
			var prop := BuildingProp.new()
			prop.building = id
			await _check(id, prop)
	for path: String in JobBoard.house_paths() + ["res://scenes/casino/kasyno.tscn"]:
		var id: String = path.get_file().get_basename()
		if only.is_empty() or id in only:
			await _check(id, (load(path) as PackedScene).instantiate() as Node3D)
	print("WYNIK: ", "OK" if _bad == 0 else "ŹLE: %d" % _bad)
	get_tree().quit(mini(_bad, 1))


## Auta na dachu parkingu gra stawia osobno (GarageCars), więc w samym modelu ich nie widać: ich kolizja to nie dziura.
func _car_under(id: String, p: Vector4) -> bool:
	return ((BuildingCatalog.DATA.get(id, {}) as Dictionary).get("cars", []) as Array).any(func(c: Array) -> bool:
		return absf(p.z - float(c[3])) < 0.2 and p.w - p.z < 1.6 and Vector2(p.x, p.y).distance_to(Vector2(c[2], c[4])) < 2.9)


func _open(seen: Dictionary, at: Vector2i) -> bool:
	return seen.has(at) and (seen[at] as Vector4).w < 0.5


func _check(id: String, house: Node3D) -> void:
	add_child(house)
	for k in 3:
		await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var meshes: Array = []
	var box := AABB()
	for mi: MeshInstance3D in house.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.get_parent() is Grabbable:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		if b.end.y < HIGH:
			continue
		meshes.append([mi.mesh.generate_triangle_mesh(), mi.global_transform.affine_inverse(), b])
		box = b if box.size == Vector3.ZERO else box.merge(b)
	var seen: Dictionary = {}       ## Vector2i -> Vector4(x, z, widać, stoi się)
	var i: int = 0
	var x: float = box.position.x + STEP * 0.5
	while x < box.end.x:
		var z: float = box.position.z + STEP * 0.5
		var j: int = 0
		while z < box.end.z:
			var top: float = -INF
			var from := Vector3(x, box.end.y + 1.0, z)
			for m: Array in meshes:
				var b: AABB = m[2]
				if m[0] == null or x < b.position.x or x > b.end.x or z < b.position.z or z > b.end.z or b.end.y < top:
					continue
				var inv: Transform3D = m[1]
				var hit: Dictionary = (m[0] as TriangleMesh).intersect_ray(inv * from, inv.basis * Vector3.DOWN)
				if not hit.is_empty():
					top = maxf(top, (inv.affine_inverse() * (hit["position"] as Vector3)).y)
			if top > HIGH:
				var q := PhysicsRayQueryParameters3D.create(from, Vector3(x, -1.0, z), 1)
				var floor_hit: Dictionary = space.intersect_ray(q)
				var solid: float = (floor_hit["position"] as Vector3).y if not floor_hit.is_empty() else 0.0
				seen[Vector2i(i, j)] = Vector4(x, z, top, solid)
			z += STEP
			j += 1
		x += STEP
		i += 1
	var all: int = 0
	var holes: Array = []
	for at: Vector2i in seen:
		var p: Vector4 = seen[at]
		if [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].any(func(d: Vector2i) -> bool: return not seen.has(at + d) or p.z - (seen[at + d] as Vector4).z > LEDGE):
			continue
		if _car_under(id, p):
			continue
		all += 1
		if absf(p.z - p.w) > DEEP and (p.w > 0.5 or range(-WIDE, WIDE + 1).all(func(k: int) -> bool: return _open(seen, at + Vector2i(k, 0)) and _open(seen, at + Vector2i(0, k)))):
			holes.append(p)
	var share: float = holes.size() / maxf(all, 1.0)
	var worst := Vector4.ZERO
	for h: Vector4 in holes:
		if absf(h.z - h.w) > absf(worst.z - worst.w):
			worst = h
	var ok: bool = share <= SHARE or (holes.size() <= TRINKETS and holes.all(func(h: Vector4) -> bool: return h.w > 0.5 and h.z - h.w < TRINKET))
	if not ok:
		_bad += 1
	print("  %s %-26s dach %4d, bez kolizji %5.1f%%%s" % ["OK  " if ok else "ŹLE ", id, all, share * 100.0,
			"" if holes.is_empty() else ", najgorzej w (%.1f, %.1f): widać %.2f, stoi się na %.2f" % [worst.x, worst.y, worst.z, worst.w]])
	if not ok and OS.has_environment("DZIURY"):
		var sorts: Dictionary = {}
		for h: Vector4 in holes:
			var key: String = "%.1f/%.1f" % [h.z, h.w]
			if not sorts.has(key):
				sorts[key] = [0, h.x, h.x, h.y, h.y]
			var a: Array = sorts[key]
			sorts[key] = [a[0] + 1, minf(a[1], h.x), maxf(a[2], h.x), minf(a[3], h.y), maxf(a[4], h.y)]
		var keys: Array = sorts.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return sorts[a][0] > sorts[b][0])
		for key: String in keys.slice(0, 5):
			print("        widać/stoi %s: %d pól, x %.1f..%.1f, z %.1f..%.1f" % ([key] + sorts[key]))
	house.queue_free()
	await get_tree().process_frame
