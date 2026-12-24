extends Node3D
## Czy klient dojdzie z ulicy wszędzie w domu ze zlecenia: piecze siatkę HouseNav i liczy trasy z ogródka.
## godot --headless --path . res://tools/preview/house_nav_check.tscn -- <scena domu> [x,y,z ...]   (bez punktów: wszystkie sloty)

func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var g := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(60, 0.2, 60)
	cs.shape = b
	cs.position.y = -0.1
	g.add_child(cs)
	add_child(g)
	var house: JobHouse = (load(args.pop_front()) as PackedScene).instantiate()
	house.use_layout(0)
	add_child(house)
	for i in 5:
		await get_tree().physics_frame
	var nav := HouseNav.new()
	nav.build(house)
	for i in 5:
		await get_tree().physics_frame
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 12000:          # serwer nawigacji liczy mapę w tle, w swoim tempie (nie w klatkach)
		if NavigationServer3D.map_get_path(nav.map, Vector3(0, 0, -7), Vector3(0, 0, -6), true).size() > 0:
			break
		await get_tree().physics_frame
	var pts: Array = []
	for a: String in args:
		var v: PackedFloat64Array = a.split_floats(",")
		pts.append([a, Vector3(v[0], v[1], v[2])])
	if pts.is_empty():
		for s in JobHouse.slots_in(house.layout):
			if s.support.is_empty():
				pts.append([s.name + " (" + s.kind + ")", s.global_position])
	var bad: int = 0
	for p: Array in pts:
		var path: PackedVector3Array = NavigationServer3D.map_get_path(nav.map, Vector3(0, 0, -7), p[1], true)
		var end: Vector3 = path[path.size() - 1] if path.size() > 0 else Vector3(99, 99, 99)
		var d := Vector2(end.x - p[1].x, end.z - p[1].z).length()
		var ok: bool = d < 1.3 and absf(end.y - p[1].y) < 1.2
		bad += 0 if ok else 1
		if not ok or not args.is_empty():
			print("%s %s: trasa kończy się %s (%.2f m od celu)" % ["OK " if ok else "BRAK", p[0], end, d])
	print("NAWIGACJA: %d punktów, %d nieosiągalnych, %d wielokątów" % [pts.size(), bad, nav.polygon_count()])
	nav.free_rids()
	get_tree().quit()
