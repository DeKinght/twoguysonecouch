extends Node3D
## Test budynków w mieście (bez okna): czy nie nachodzą na siebie, na ulice, chodniki i domy ze
## zlecenia oraz czy to samo ziarno daje identyczne miasto (gra sieciowa).
## godot --headless --path . res://tools/preview/city_check.tscn -- <ziarno> [ziarno ...]

## Generator, który zapamiętuje postawione budynki (bez okna MultiMesh nie oddaje położeń).
class Recorder extends WorldGenerator:
	var placed: Array = []

	func _add_building(path: String, t: Transform3D, look: Color) -> void:
		placed.append([path.get_file().get_basename(), t, look])
		super(path, t, look)


func _ready() -> void:
	var bad: int = 0
	for a: String in OS.get_cmdline_user_args():
		var first: Array = await _city(int(a))
		var second: Array = await _city(int(a))
		var same: bool = str(first) == str(second)
		bad += _report(int(a), first, same)
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(0 if bad == 0 else 1)


## Zwraca [[nazwa, obrys (4 punkty), środek], ...] budynków w mieście (bez tych za granicą mapy).
func _city(world_seed: int) -> Array:
	var gen := Recorder.new()
	var jobs: Array = JobBoard.generate(world_seed)
	gen.job = JobCatalog.for_crew(jobs[world_seed % jobs.size()], 1)
	add_child(gen)
	var t: int = Time.get_ticks_msec()
	gen.generate(world_seed)
	t = Time.get_ticks_msec() - t
	var out: Array = []
	for b: Array in gen.placed:
		var tr: Transform3D = b[1]
		if not gen.city_rect().has_point(Vector2(tr.origin.x, tr.origin.z)):
			continue
		var f: Array = BuildingCatalog.DATA[b[0]]["foot"]
		var pts := PackedVector2Array()
		for c: Vector2 in [Vector2(f[0], f[2]), Vector2(f[1], f[2]), Vector2(f[1], f[3]), Vector2(f[0], f[3])]:
			var p: Vector3 = tr * Vector3(c.x, 0, c.y)
			pts.append(Vector2(p.x, p.z))
		out.append([b[0], pts, b[2]])
	var problems: PackedStringArray = []
	for i in out.size():
		for j in range(i + 1, out.size()):
			if out[i][1][0].distance_to(out[j][1][0]) > 45.0:
				continue
			var area: float = 0.0
			for poly: PackedVector2Array in Geometry2D.intersect_polygons(out[i][1], out[j][1]):
				area += _area(poly)
			if area > 0.3:
				problems.append("%s nachodzi na %s (%.1f m2) %s" % [out[i][0], out[j][0], area, out[i][1][0]])
		for m: Vector2i in gen._road_mask:
			var r: Rect2 = gen._module_rect(m).grow(0.0 if BuildingCatalog.DATA[out[i][0]]["kind"] in ["shed", "gate"] else 1.2)
			if r.get_center().distance_to(out[i][1][0]) > 30.0:
				continue
			var area: float = 0.0
			for poly: PackedVector2Array in Geometry2D.intersect_polygons(out[i][1], PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])):
				area += _area(poly)
			if area > 0.3:
				problems.append("%s wchodzi na ulicę / chodnik (%.1f m2) %s" % [out[i][0], area, out[i][1][0]])
		for h: JobHouse in [gen.pickup_house, gen.destination_house]:
			if h != null and Geometry2D.is_point_in_polygon(Vector2(h.global_position.x, h.global_position.z), out[i][1]):
				problems.append("%s stoi na domu ze zlecenia" % out[i][0])
	# Działki zakładów bez hali
	var empty: int = 0
	for plot: Dictionary in gen._plots:
		var has: bool = false
		for b: Array in out:
			var c: Vector2 = (b[1][0] + b[1][2]) * 0.5
			has = has or (BuildingCatalog.DATA[b[0]]["kind"] == "ind" and gen._module_at(Vector3(c.x, 0, c.y)) in plot["mods"])
		empty += 0 if has else 1
	set_meta("info", "%d ms, zakłady bez hali %d/%d" % [t, empty, gen._plots.size()])
	set_meta("problems", problems)
	gen.free()
	await get_tree().process_frame
	return out


func _area(p: PackedVector2Array) -> float:
	var s: float = 0.0
	for i in p.size():
		s += p[i].cross(p[(i + 1) % p.size()])
	return absf(s) * 0.5


func _report(world_seed: int, items: Array, same: bool) -> int:
	var kinds: Dictionary = {}
	var names: Dictionary = {}
	for b: Array in items:
		var k: String = BuildingCatalog.DATA[b[0]]["kind"]
		kinds[k] = int(kinds.get(k, 0)) + 1
		names[b[0]] = true
	var problems: PackedStringArray = get_meta("problems")
	print("ziarno %d: %d budynków %s, %d różnych modeli, %s, powtarzalne: %s, problemy: %d" % [world_seed, items.size(), kinds,
			names.size(), get_meta("info"), same, problems.size()])
	problems.sort()
	for p: String in problems.slice(0, 12):
		print("   - ", p)
	return problems.size() + (0 if same else 1)
