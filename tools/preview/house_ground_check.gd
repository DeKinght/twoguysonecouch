extends Node3D
## Czy pod siatką tras domu jest podłoga: w każdym jej punkcie promień w dół (jak Pedestrian.ground_at) ma trafić tuż przy siatce.
## Dziura albo szczelina = klient zapada się tam w podłogę.
## godot --headless --path . res://tools/preview/house_ground_check.tscn -- [domy...]   (bez nazw: wszystkie)

const STEP: float = 0.1
const DEEP: float = 0.35


func _ready() -> void:
	var which: Array = Array(OS.get_cmdline_user_args())
	var g := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = Vector3(80, 0.2, 80)
	cs.position.y = -0.1
	g.add_child(cs)
	add_child(g)
	var bad: int = 0
	for path: String in JobBoard.house_paths():
		var id: String = path.get_file().get_basename()
		if not which.is_empty() and not id in which:
			continue
		var house := (load(path) as PackedScene).instantiate() as JobHouse
		if not house.layout_nodes().is_empty():
			house.use_layout(0)
		add_child(house)
		for i in 5:
			await get_tree().physics_frame
		var nav := HouseNav.new()
		nav.build(house)
		var spots: Dictionary = {}
		var n: int = 0
		var mesh: NavigationMesh = nav.navmesh
		var v: PackedVector3Array = mesh.get_vertices()
		for p in mesh.get_polygon_count():
			var poly: PackedInt32Array = mesh.get_polygon(p)
			for k in range(1, poly.size() - 1):
				var a: Vector3 = v[poly[0]]
				var b: Vector3 = v[poly[k]]
				var c: Vector3 = v[poly[k + 1]]
				var m: int = clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), a.distance_to(c))) / STEP), 1, 200)
				for i in m + 1:
					for j in m + 1 - i:
						var at: Vector3 = house.global_transform * (a + (b - a) * (float(i) / m) + (c - a) * (float(j) / m))
						n += 1
						var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.9, at + Vector3.DOWN * 2.0, 1)
						var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
						var off: float = (hit["position"] as Vector3).y - at.y if not hit.is_empty() else -9.0
						if absf(off) > DEEP:
							var key := Vector3i((at * 2.0).round())
							if not spots.has(key):
								spots[key] = [at, off, (hit["collider"] as Node).name if not hit.is_empty() else "nic", 0]
							spots[key][3] += 1
		print("%-14s %d punktów, złych miejsc %d" % [id, n, spots.size()])
		for s: Array in spots.values().slice(0, 14):
			print("   (%.2f, %.2f, %.2f) podłoga o %.2f m %s, trafia w %s, punktów %d" % [s[0].x, s[0].y, s[0].z, absf(s[1]), "niżej" if s[1] < 0 else "wyżej", s[2], s[3]])
		bad += spots.size()
		nav.free_rids()
		house.free()
		await get_tree().physics_frame
	print("KONIEC, złych miejsc: %d" % bad)
	get_tree().quit()
