extends Node3D
## Czy zieleń i ozdoby miasta nie wchodzą do domów ze zleceń. Stawia prawdziwe miasta z prawdziwymi zleceniami, aż każdy dom
## był i domem klienta, i celem, a potem sprawdza każdą roślinę: podłoga domu pod nią i strop nad nią = rośnie w środku.
##   godot --headless --path . res://tools/preview/house_green_check.tscn [-- <pierwsze ziarno> <ile miast>]

class Recorder extends WorldGenerator:
	var seen: Array = []   ## [nazwa, położenie]
	func _add(path: String, t: Transform3D) -> void:
		super(path, t)
		seen.append([path.get_file().get_basename(), on_ground(t.origin), t.basis.get_scale().x])


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var first: int = int(args[0]) if args.size() > 0 else 1
	var count: int = int(args[1]) if args.size() > 1 else 12
	var bad: int = 0
	var covered: Dictionary = {}
	for s in range(first, first + count):
		var offers: Array[Dictionary] = JobBoard.generate(s)
		# zlecenie z najrzadziej sprawdzonym domem
		var pick: Dictionary = offers[0]
		var best: int = 1 << 30
		for o: Dictionary in offers:
			var n: int = int(covered.get("z " + o["pickup"]["scene"], 0)) + int(covered.get("do " + o["dropoff"]["scene"], 0))
			if n < best:
				best = n
				pick = o
		for key: String in ["z " + pick["pickup"]["scene"], "do " + pick["dropoff"]["scene"]]:
			covered[key] = int(covered.get(key, 0)) + 1
		bad += await _city(s, pick)
	var names: Array = covered.keys()
	names.sort()
	print("Sprawdzone: ", ", ".join(names.map(func(n: String) -> String: return n.replace("res://scenes/houses/", "").replace(".tscn", ""))))
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit()


func _city(s: int, offer: Dictionary) -> int:
	var gen := Recorder.new()
	gen.job = offer.duplicate(true)
	add_child(gen)
	gen.generate(s)
	for i in 3:
		await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var plants: Array = gen.seen.duplicate()
	for i in gen.props.count():
		plants.append([gen.props._type[i], (gen.props._xf[i] as Transform3D).origin, (gen.props._xf[i] as Transform3D).basis.get_scale().x])
	var bad: int = 0
	for house: Node3D in [gen.pickup_house, gen.destination_house, gen.second_house]:
		if house == null:
			continue
		var box: AABB = gen.suburb._house_box(house)
		for q: Array in plants:
			var p: Vector3 = q[1]
			var r: float = 0.0
			if CityDecorCatalog.DATA.has(q[0]):
				var b: AABB = CityDecorCatalog.box(q[0], "hit")
				r = minf(b.size.x, b.size.z) * 0.35 * float(q[2])
			if not box.grow(r + 0.5).has_point(Vector3(p.x, box.get_center().y, p.z)):
				continue
			for o: Vector3 in [Vector3.ZERO, Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
				var a: Vector3 = p + o + Vector3.UP * 1.1
				if _hits(space, a, a + Vector3.DOWN * 1.6, house) and _hits(space, a, a + Vector3.UP * 12.0, house):
					bad += 1
					print("  ziarno %d %s: %s w środku, w domu %.1v (świat %.1v), promień %.2f" % [s, house.scene_file_path.get_file().get_basename(), q[0], house.to_local(p), p, r])
					break
	gen.free()
	for i in 2:
		await get_tree().physics_frame
	return bad


## Czy pierwsza przeszkoda na odcinku należy do domu.
func _hits(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, house: Node3D) -> bool:
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	return not hit.is_empty() and house.is_ancestor_of(hit["collider"])
