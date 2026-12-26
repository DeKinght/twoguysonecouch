extends Node3D
## Czy przed domem na działce w mieście jest wolne miejsce tam, gdzie dom stawia ludzi i rzeczy (kłócące się małżeństwo, meble od ducha...):
## bada kapsułą podane punkty i promieniem odcinki między kolejnymi, w układzie domu. Bez renderowania.
## godot --headless --path . res://tools/preview/house_front_check.tscn -- <dom> x,z [x,z ...]

func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var file: String = "/" + args[0] + ".tscn"
	var bad: int = 0
	var shown: int = 0
	for world_seed in range(1, 400):
		var offer: Dictionary = {}
		for o: Dictionary in JobBoard.generate(world_seed):
			if String(o["pickup"]["scene"]).contains(file):
				offer = o
		if offer.is_empty():
			continue
		var gen := WorldGenerator.new()
		gen.job = JobCatalog.for_crew(offer, 1)
		add_child(gen)
		gen.generate(world_seed)
		for i in 4:
			await get_tree().physics_frame
		var t: Transform3D = gen.pickup_house.global_transform
		var space := get_world_3d().direct_space_state
		var last := Vector3.INF
		for a: String in args.slice(1):
			var p := t * Vector3(a.get_slice(",", 0).to_float(), 0.0, a.get_slice(",", 1).to_float())
			var q := PhysicsShapeQueryParameters3D.new()
			var cap := CapsuleShape3D.new()
			cap.radius = 0.3
			cap.height = 1.5
			q.shape = cap
			q.transform = Transform3D(Basis(), p + Vector3.UP * 1.0)
			q.collision_mask = 1 | 4
			var hits: Array = space.intersect_shape(q, 3)
			var down: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 2.0, 1))
			var line: Dictionary = {}
			if last.is_finite():
				line = space.intersect_ray(PhysicsRayQueryParameters3D.create(last + Vector3.UP * 1.3, p + Vector3.UP * 1.3, 1))
			var names: Array = hits.map(func(h: Dictionary) -> String: return _what(h, t))
			print("ziarno %d, %s: ziemia %+.2f m%s%s" % [world_seed, a, (down["position"].y - t.origin.y) if not down.is_empty() else NAN, "  STOI TU " + ", ".join(names) if not hits.is_empty() else "", "  PO DRODZE " + String((line["collider"] as Node).name) if not line.is_empty() else ""])
			bad += int(not hits.is_empty()) + int(not line.is_empty())
			last = p
		gen.free()
		shown += 1
		if shown == 2:
			break
	print("KONIEC, przeszkód: %d" % bad)
	get_tree().quit(bad)


## Nazwa przeszkody i jej pudło w układzie domu.
func _what(hit: Dictionary, house: Transform3D) -> String:
	var body := hit["collider"] as CollisionObject3D
	var id: int = body.shape_find_owner(hit["shape"])
	var cs := body.shape_owner_get_owner(id) as Node3D
	var shape: Shape3D = body.shape_owner_get_shape(id, 0)
	var at: Vector3 = house.affine_inverse() * (cs.global_position if cs != null else body.global_position)
	return "%s/%s %s %s w %s" % [body.get_parent().name, body.name, shape.get_class(), (shape as BoxShape3D).size.snapped(Vector3.ONE * 0.01) if shape is BoxShape3D else "", at.snapped(Vector3.ONE * 0.01)]
