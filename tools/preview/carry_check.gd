extends Node3D
## Czy duże meble da się wynieść: szuka drogi (przesuwanie + obracanie) od miejsca mebla na ulicę, a z piętra
## do schodów i od schodów na ulicę. Dom jest pusty, drzwi otwarte; mebel to jego wypukły obrys, w jednej
## z pozycji: stoi, na boku, na sztorc. Nie sprawdza samych schodów.
## godot --headless --path . res://tools/preview/carry_check.tscn -- <dom> [bez] [model ...]

const LIMIT: int = 250000        ## najwięcej odwiedzonych ustawień na jedną pozycję
const POSES: Array[Vector3] = [Vector3.ZERO, Vector3(PI / 2, 0, 0), Vector3(0, 0, PI / 2)]
const LIFTS: Array[float] = [0.05, 0.2]

var trail := PackedVector3Array()   ## droga pieszego na bieżącym odcinku - podpowiada, gdzie szukać
var ahead: Dictionary = {}         ## pole -> ile jeszcze drogi do celu [pola]
var stuck: String = ""          ## gdzie mebel utknął najbliżej celu
var CELL: float = 0.1
var YAWS: int = 24
var space: PhysicsDirectSpaceState3D
var q := PhysicsShapeQueryParameters3D.new()
var bounds := AABB(Vector3(-11, -1, -8), Vector3(22, 30, 16))


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var house_name: String = args.pop_front()
	var no_leaves: bool = "bez" in args      # próba bez skrzydeł drzwi
	args.erase("bez")
	var house := (load("res://scenes/houses/%s.tscn" % house_name) as PackedScene).instantiate() as JobHouse
	house.use_layout(0)
	add_child(house)
	var ground := StaticBody3D.new()          # najstarsze domki stoją prosto na ziemi z mapy, bez własnej podłogi
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	(slab.shape as BoxShape3D).size = Vector3(60, 1, 60)
	slab.position.y = -0.5
	ground.name = "Ziemia"
	ground.add_child(slab)
	add_child(ground)
	for i in 3:
		await get_tree().physics_frame
	var nav := HouseNav.new()
	nav.build(house)
	for i in 120:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_path(nav.map, Vector3(0, 0, -7), Vector3(0, 0, -6), true).size() > 0:
			break
	for d: Node in house.find_children("*", "", true, false):
		if d is Door and not (d as Door).is_open:
			(d as Door).interact()
	for i in 90:
		await get_tree().physics_frame
	space = get_world_3d().direct_space_state
	q.collision_mask = 1 if no_leaves else 1 | Door.OPEN_LAYER
	var done: Dictionary = {}
	var bad: int = 0
	var n: int = 0
	for slot: ItemSlot in JobHouse.slots_in(house.layout):
		for model: String in ItemCatalog.models_for(slot.kind, slot.only_models):
			var size: Vector3 = ItemCatalog.model_size(model)
			var dims: Array = [size.x, size.y, size.z]
			dims.sort()
			if (args.is_empty() and (dims[2] < 1.0 or dims[1] < 0.55)) or (not args.is_empty() and not model in args):
				continue
			var way: PackedVector3Array = NavigationServer3D.map_get_path(nav.map, slot.global_position, Vector3(0, 0, -7), true)
			if way.size() < 2:
				continue
			var room := Vector3i((slot.global_position * 0.6).round())
			var key: String = "%s %s" % [model, room]
			if done.has(key):
				continue
			done[key] = true
			n += 1
			var shape := ConvexPolygonShape3D.new()
			shape.points = _points(model, size)
			shape.margin = 0.0
			q.shape = shape
			for leg: Array in _legs(way, slot.global_position):
				trail = NavigationServer3D.map_get_path(nav.map, leg[0], leg[1], true)
				trail.append(leg[1])
				var how: String = ""
				for step in 4:       # skrzydła na jedną i drugą stronę, potem to samo dwa razy gęściej
					if how != "":
						break
					var fine: bool = step >= 2
					await _swing_doors(house, 1.0 if step % 2 == 0 else -1.0)
					CELL = 0.05 if fine else 0.1
					YAWS = 48 if fine else 24
					ahead.clear()
					how = _route(leg[0], leg[1])
					if how == "":
						print("  próba %d: %s" % [step, stuck])
				if how == "":
					bad += 1
					print("ŹLE  %s (%s): nie da się z %.1v do %.1v; %s" % [model, slot.name, leg[0], leg[1], stuck])
	print("%s: %d dużych mebli, %s" % [house_name, n, "OK" if bad == 0 else "BŁĘDY: %d" % bad])
	nav.free_rids()
	get_tree().quit(mini(bad, 100))


## Drzwi otwierają się od gracza, więc wolno je odchylić na dowolną stronę, na której się mieszczą.
func _swing_doors(house: Node3D, side: float) -> void:
	var moved: bool = false
	for d: Node in house.find_children("*", "", true, false):
		var door := d as Door
		if door != null and door.sound == null and door.is_open and door.swing != side and door.can_swing(side):
			door._rpc_set_open(true, side)
			moved = true
	if moved:
		for i in 40:
			await get_tree().physics_frame


func _points(model: String, size: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for part: Shape3D in ItemShapes.for_model(load(ItemCatalog.model_path(model)), size):
		out.append_array((part as ConvexPolygonShape3D).points)
	if out.is_empty():
		for i in 8:
			out.append(size * (Vector3(i & 1, (i >> 1) & 1, i >> 2) - Vector3.ONE * 0.5))
	return out


## Odcinki po płaskim: od mebla do schodów, od schodów na ulicę.
func _legs(way: PackedVector3Array, from: Vector3) -> Array:
	var out: Array = []
	var dense := PackedVector3Array()
	for i in way.size() - 1:
		var steps: int = maxi(1, ceili(way[i].distance_to(way[i + 1]) / 0.1))
		for k in steps:
			dense.append(way[i].lerp(way[i + 1], float(k) / steps))
	dense.append(way[-1])
	var start: Vector3 = from
	start.y = dense[0].y
	var i: int = 0
	while i < dense.size():
		var level: float = start.y
		while i < dense.size() and absf(dense[i].y - level) < 0.35:
			i += 1
		if i >= dense.size():
			out.append([start, dense[-1]])
			break
		out.append([start, dense[maxi(i - 6, 0)]])
		# koniec schodów: poziom przestaje się zmieniać
		while i + 6 < dense.size() and absf(dense[i + 6].y - dense[i].y) > 0.06:
			i += 1
		if i + 6 >= dense.size():
			break
		start = dense[i + 6]
		i += 6
	return out.filter(func(l: Array) -> bool: return (l[0] as Vector3).distance_to(l[1]) > 0.8)


## Nazwa pozycji, w której się udało, albo "".
func _route(from: Vector3, to: Vector3) -> String:
	stuck = ""
	for lift: float in (LIFTS if YAWS == 24 else [LIFTS[0]]):
		for p in POSES.size():
			stuck += " [%d/%.2f:" % [p, lift]
			if _search(from, to, Basis.from_euler(POSES[p]), lift):
				return "poza %d" % p
	return ""


func _search(from: Vector3, to: Vector3, pose: Basis, lift: float) -> bool:
	var low: float = INF
	var reach: float = 0.5      # wystarczy, że koniec mebla jest już nad schodami / za drzwiami
	for v: Vector3 in (q.shape as ConvexPolygonShape3D).points:
		var w: Vector3 = pose * v
		low = minf(low, w.y)
		reach = maxf(reach, Vector2(w.x, w.z).length())
	reach /= CELL
	var y: float = maxf(from.y, 0.0) + lift - low
	var turned: Array[Basis] = []
	for k in YAWS:
		turned.append(Basis(Vector3.UP, TAU * k / YAWS) * pose)
	var goal := Vector2(to.x, to.z) / CELL
	var buckets: Array = []
	var seen: Dictionary = {}
	var base := Vector2i((Vector2(from.x, from.z) / CELL).round())
	for r in range(0, roundi(1.0 / CELL)):           # najbliższe wolne ustawienie koło miejsca mebla
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var a := Vector3(from.x, y, from.z)
				var b := Vector3((base.x + dx) * CELL, y, (base.y + dz) * CELL)
				if a.distance_to(b) > 0.01 and not space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty():
					continue   # po drugiej stronie ściany
				for k in range(0, YAWS, 2):
					var s := Vector3i(base.x + dx, base.y + dz, k)
					if _free(s, y, turned):
						seen[s] = 0
						_push(buckets, s, 0, goal)
		if not seen.is_empty() and r * CELL >= 0.5:
			break
	var visited: int = 0
	var near: float = INF
	var near_at := Vector3i.ZERO
	var at: int = 0
	while at < buckets.size() and visited < LIMIT:
		if (buckets[at] as Array).is_empty():
			at += 1
			continue
		var s: Vector3i = (buckets[at] as Array).pop_back()
		visited += 1
		var left: float = Vector2(s.x, s.y).distance_to(goal)
		if _ahead(Vector2i(s.x, s.y)) < near:
			near = _ahead(Vector2i(s.x, s.y))
			near_at = s
		if left < reach:
			return true
		var cost: int = seen[s]
		for m: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var t: Vector3i = s + m
			t.z = posmod(t.z, YAWS)
			if seen.has(t):
				continue
			if not _free(t, y, turned):
				seen[t] = -1
				continue
			seen[t] = cost + 1
			at = mini(at, _push(buckets, t, cost + 1, goal))
	stuck += " brak startu]" if visited == 0 else " %.1f,%.1f o %.1f m, %d, %s]" % [near_at.x * CELL, near_at.y * CELL, near * CELL, visited, _blockers(near_at, y, turned)]
	return false


func _push(buckets: Array, s: Vector3i, cost: int, goal: Vector2) -> int:
	var f: int = int(cost * 0.4 + _ahead(Vector2i(s.x, s.y)) * 1.6)
	while buckets.size() <= f:
		buckets.append([])
	(buckets[f] as Array).append(s)
	return f


func _free(s: Vector3i, y: float, turned: Array[Basis]) -> bool:
	var p := Vector3(s.x * CELL, y, s.y * CELL)
	if not bounds.has_point(p):
		return false
	q.transform = Transform3D(turned[s.z], p)
	return space.intersect_shape(q, 1).is_empty()


func _blockers(s: Vector3i, y: float, turned: Array[Basis]) -> String:
	var out: Dictionary = {}
	for m: Vector3i in [Vector3i(2, 0, 0), Vector3i(-2, 0, 0), Vector3i(0, 2, 0), Vector3i(0, -2, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
		q.transform = Transform3D(turned[posmod(s.z + m.z, YAWS)], Vector3((s.x + m.x) * CELL, y, (s.y + m.y) * CELL))
		for hit: Dictionary in space.intersect_shape(q, 6):
			var body := hit["collider"] as Node3D          # stare domki mają ściany z CSG
			var c := body as CollisionObject3D
			var cs: Node3D = body if c == null else c.shape_owner_get_owner(c.shape_find_owner(hit["shape"])) as Node3D
			out["%s@%.1v" % [body.name, cs.global_position]] = true
	return " ".join(out.keys())


func _ahead(c: Vector2i) -> float:
	if not ahead.has(c):
		var p := Vector3(c.x * CELL, 0.0, c.y * CELL)
		var best: float = INF
		var rest: float = 0.0
		for i in range(trail.size() - 1, 0, -1):
			var a := Vector3(trail[i].x, 0.0, trail[i].z)
			var b := Vector3(trail[i - 1].x, 0.0, trail[i - 1].z)
			var q2: Vector3 = Geometry3D.get_closest_point_to_segment(p, a, b)
			best = minf(best, p.distance_to(q2) * 1.5 + a.distance_to(q2) + rest)
			rest += a.distance_to(b)
		ahead[c] = best / CELL
	return ahead[c]
