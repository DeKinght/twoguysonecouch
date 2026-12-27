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
		var decor: String = get_meta("decor")
		var second: Array = await _city(int(a))
		var same: bool = str(first) == str(second) and decor == get_meta("decor")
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
	gen.casino_open = true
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
			if gen.curves.at.has(m):   # łuk: liczy się odległość od osi jezdni, nie cały moduł
				for p: Vector2 in out[i][1]:
					if gen.curves.distance(p) < WorldGenerator.M * 0.5 + 0.9:
						problems.append("%s stoi na łuku ulicy %s" % [out[i][0], p])
						break
				continue
			var area: float = 0.0
			for poly: PackedVector2Array in Geometry2D.intersect_polygons(out[i][1], PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])):
				area += _area(poly)
			if area > 0.3:
				problems.append("%s wchodzi na ulicę / chodnik (%.1f m2) %s" % [out[i][0], area, out[i][1][0]])
		for h: JobHouse in [gen.pickup_house, gen.destination_house, gen.second_house]:
			if h != null and Geometry2D.is_point_in_polygon(Vector2(h.global_position.x, h.global_position.z), out[i][1]):
				problems.append("%s stoi na domu ze zlecenia" % out[i][0])
	_check_decor(gen, out, problems)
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
	set_meta("decor", str(gen.decor.placed))
	gen.free()
	await get_tree().process_frame
	return out


## Dekoracje: nie na jezdni, nie na linii marszu pieszych, nie w budynku, latarni, aucie ani w sobie.
func _check_decor(gen: Recorder, buildings: Array, problems: PackedStringArray) -> void:
	var items: Array = []            ## [nazwa, obrys, środek, y]
	var grid: Dictionary = {}
	var counts: Dictionary = {}
	for d: Array in gen.decor.placed:
		var tr: Transform3D = d[1]
		if not gen.city_rect().has_point(Vector2(tr.origin.x, tr.origin.z)):
			continue
		counts[d[0]] = int(counts.get(d[0], 0)) + 1
		var kind: String = CityDecorCatalog.DATA[d[0]]["kind"]
		if kind in ["bush", "grass", "flat"] and d[0] != "krata":
			continue
		var it: Array = [d[0], _foot(CityDecorCatalog.box(d[0], "hit"), tr), Vector2(tr.origin.x, tr.origin.z), tr.origin.y]
		var cell := Vector2i((it[2] / 8.0).floor())
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for o: Array in grid.get(cell + Vector2i(dx, dz), []):
					if "krata" in [d[0], o[0]]:   # drzewko ma stać w kracie
						continue
					if absf(float(o[3]) - float(it[3])) < 1.0 and _overlap(it[1], o[1]) > 0.03:
						problems.append("%s wchodzi w %s %s" % [d[0], o[0], it[2]])
		if not grid.has(cell):
			grid[cell] = []
		grid[cell].append(it)
		items.append(it)
	for it: Array in items:
		var m: Vector2i = gen._module_at(Vector3(it[2].x, 0, it[2].y))
		# Zapory na wylotach z miasta stoją na jezdni celowo.
		var closure: bool = it[0] in ["barierka", "pacholek_drogowy"] and not gen.city_rect().grow(-9.0).has_point(it[2])
		if gen._road_mask.has(m) and not closure:
			var c: Vector3 = gen._center(m)
			var along_x: bool = gen._road_mask[m] == 10
			for q: Vector2 in it[1]:
				var off: float = absf(q.y - c.z) if along_x else absf(q.x - c.x)
				if off < 3.35:   # lico krawężnika = 3,3 m od osi
					problems.append("%s stoi na jezdni %s" % [it[0], it[2]])
					break
		# Linia marszu pieszych biegnie 5,3 m od osi ulicy.
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i.ZERO]:
			var rm: Vector2i = m + d
			if gen._road_mask.get(rm, 0) != (10 if d.y != 0 else 5) and d != Vector2i.ZERO or not gen._road_mask.get(rm, 0) in [5, 10]:
				continue
			var rc: Vector3 = gen._center(rm)
			var ax: bool = gen._road_mask[rm] == 10
			var lo: float = INF
			var hi: float = -INF
			for q: Vector2 in it[1]:
				var o: float = absf(q.y - rc.z) if ax else absf(q.x - rc.x)
				lo = minf(lo, o)
				hi = maxf(hi, o)
			if lo < 5.55 and hi > 5.05:
				problems.append("%s stoi na linii pieszych %s" % [it[0], it[2]])
				break
		for b: Array in buildings:
			if BuildingCatalog.DATA[b[0]]["kind"] != "gate" and it[2].distance_to(b[1][0]) < 45.0 and _overlap(it[1], b[1]) > 0.05:
				problems.append("%s wchodzi w budynek %s %s" % [it[0], b[0], it[2]])
		for l: Array in gen.lamps.lamps:
			if it == items[0] and gen._road_mask.get(gen._module_at(l[0]), 0) in [5, 10]:
				var lc: Vector3 = l[0] - gen._center(gen._module_at(l[0]))
				if absf(lc.z if gen._road_mask[gen._module_at(l[0])] == 10 else lc.x) < 3.4:
					problems.append("latarnia stoi na jezdni %s" % l[0])
			if it[2].distance_to(Vector2(l[0].x, l[0].z)) < 4.0 and _overlap(it[1], _foot(AABB(Vector3(-0.12, 0, -0.12), Vector3(0.24, 1, 0.24)), Transform3D(Basis.IDENTITY, l[0]))) > 0.005:
				problems.append("%s wchodzi w latarnię %s" % [it[0], it[2]])
	for g: Vector3 in gen._gates:
		for it: Array in items:
			if it[2].distance_to(Vector2(g.x, g.z)) < 1.6:
				problems.append("%s stoi w bramie %s" % [it[0], it[2]])
	set_meta("count", "%d dekoracji (%d rodzajów)" % [gen.decor.placed.size(), counts.size()])


func _foot(b: AABB, t: Transform3D) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Vector2 in [Vector2(b.position.x, b.position.z), Vector2(b.end.x, b.position.z), Vector2(b.end.x, b.end.z), Vector2(b.position.x, b.end.z)]:
		var p: Vector3 = t * Vector3(c.x, 0, c.y)
		out.append(Vector2(p.x, p.z))
	return out


func _overlap(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var s: float = 0.0
	for poly: PackedVector2Array in Geometry2D.intersect_polygons(a, b):
		s += _area(poly)
	return s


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
	print(get_meta("count"))
	print("ziarno %d: %d budynków %s, %d różnych modeli, %s, powtarzalne: %s, problemy: %d" % [world_seed, items.size(), kinds,
			names.size(), get_meta("info"), same, problems.size()])
	problems.sort()
	for p: String in problems.slice(0, 16):
		print("   - ", p)
	return problems.size() + (0 if same else 1)
