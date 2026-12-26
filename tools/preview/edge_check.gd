extends Node3D
## Krawędź miasta (CityEdge) bez okna: estakady się nie przecinają, droga za zaporą leży na terenie, a przed niewidzialną
## ścianą na granicy zawsze stoi coś, co widać.
## godot --headless --path . res://tools/preview/edge_check.tscn -- <ziarno> [ziarno ... | od-do]

var bad: int = 0
var tunnels: int = 0


func _ready() -> void:
	var seeds: Array[int] = []
	for a: String in OS.get_cmdline_user_args():
		for k in range(int(a.get_slice("-", 0)), int(a.get_slice("-", a.get_slice_count("-") - 1)) + 1):
			seeds.append(k)
	for k: int in seeds:
		var gen := WorldGenerator.new()
		gen.free_roam = true
		add_child(gen)
		gen.generate(k)
		var wrong: PackedStringArray = []
		_decks(gen._edge, wrong)
		_tracks(gen._edge, wrong)
		_landmarks(gen._edge, wrong)
		await get_tree().physics_frame
		await get_tree().physics_frame
		_rim(gen, wrong)
		tunnels += gen._edge.tunnels.size()
		print("%s ziarno %d: estakad %d, wylotów %d, tuneli %d, widoki: %s%s" % ["OK  " if wrong.is_empty() else "ŹLE ", k, gen._edge._hw_paths.size(), gen._edge.stubs.size(), gen._edge.tunnels.size(), _kinds(gen._edge),
				"" if wrong.is_empty() else " - " + ", ".join(wrong)])
		bad += wrong.size()
		gen.free()
	print("WYNIK: %s, tuneli %d w %d miastach" % ["OK" if bad == 0 else "BŁĘDY: %d" % bad, tunnels, seeds.size()])
	get_tree().quit(0 if bad == 0 else 1)


## Odstęp między trasami i żadna nie wraca na siebie.
func _decks(e: CityEdge, wrong: PackedStringArray) -> void:
	for i in e._hw_paths.size():
		for j in range(i, e._hw_paths.size()):
			if i == j and e._hw_paths[i][0] == e._hw_paths[i][-1]:
				continue   # pętla wokół miasta
			var near: float = INF
			for u in range(e._hw_visible[i].x, e._hw_visible[i].y + 1, 2):
				for v in range(e._hw_visible[j].x if i != j else u + 30, e._hw_visible[j].y + 1, 2):
					near = minf(near, (e._hw_paths[i][u] as Vector3).distance_to(e._hw_paths[j][v]))
			if near < 14.0:
				wrong.append("estakady %d i %d co %.0f m" % [i, j, near])


func _kinds(e: CityEdge) -> String:
	var out: Array = []
	for l: Dictionary in e.landmarks:
		var text: String = {1: "N", 2: "E", 4: "S", 8: "W"}[l["side"]] + " " + l["kind"]
		if not text in out:
			out.append(text)
	return ", ".join(out)


## Punkty orientacyjne: co najmniej dwa, każdy na suchym i równym miejscu, z dala od estakady.
func _landmarks(e: CityEdge, wrong: PackedStringArray) -> void:
	var sides: Dictionary = {}
	for l: Dictionary in e.landmarks:
		sides[l["side"]] = true
		var at: Vector2 = l["at"]
		var lo: float = INF
		var hi: float = -INF
		for k in 8:
			var h: float = e._surface(at + Vector2.from_angle(TAU * k / 8.0) * 3.0)
			lo = minf(lo, h)
			hi = maxf(hi, h)
		if lo < CityEdge.WATER_Y + 1.0 or hi - lo > 2.6 or e._deck_dist(at) < 14.0:
			wrong.append("%s stoi źle: ziemia %.1f do %.1f, do estakady %.0f m" % [l["kind"], lo, hi, e._deck_dist(at)])
	if sides.size() < 2:
		wrong.append("tylko %d stron z punktem orientacyjnym" % sides.size())


## Między wierzchołkami wstęgi teren nie może wyjść ponad drogę.
func _tracks(e: CityEdge, wrong: PackedStringArray) -> void:
	for m: Vector2i in e.stubs:
		if e.types[m] == CityEdge.PORT or e.tunnels.has(m):
			continue
		var path: PackedVector2Array = e._track_path(m)
		var over: float = -INF
		for i in range(1, path.size()):
			if e._surface(path[i]) < CityEdge.WATER_Y + 0.35:
				break
			for off: float in [-1.0, 0.0, 1.0]:
				var along: Vector2 = (path[i] - path[i - 1]).normalized()
				var side: Vector2 = along.orthogonal() * off
				var road: float = (e._ribbon_y(path[i] + side, along) + e._ribbon_y(path[i - 1] + side, along)) * 0.5
				over = maxf(over, e._surface((path[i] + path[i - 1]) * 0.5 + side) - road)
		if over > 0.0:
			wrong.append("droga %s pod ziemią %.2f m" % [m, over])


## Promień z miasta w stronę granicy, co pół metra i na dwóch wysokościach (kolana, pierś): pierwsza ma być zapora, nie ściana z powietrza.
func _rim(gen: WorldGenerator, wrong: PackedStringArray) -> void:
	var e: CityEdge = gen._edge
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var open: Dictionary = {}   # moduł -> najdłuższa szpara (liczba promieni pod rząd)
	for m: Vector2i in e.ring:
		if e.types[m] == CityEdge.PORT:
			continue
		for d: int in e._outward_dirs(m):
			var out: Vector3 = e._dir3(d)
			var gap: int = 0
			for k in 18:
				var p: Vector3 = e._edge_mid(m, d) + out.cross(Vector3.UP) * (k * 0.5 - 4.25) - out * 1.9
				p.y = gen.ground_y(e._edge_mid(m, d) + out.cross(Vector3.UP) * (k * 0.5 - 4.25) - out * 0.4) + 0.6
				var q := PhysicsRayQueryParameters3D.create(p, p + out * 2.2, 1)
				q.hit_from_inside = true
				var hit: Dictionary = space.intersect_ray(q)
				if hit.is_empty() or (hit["collider"] == gen._collision and _is_bound(gen._collision, hit["shape"])):
					gap += 1
					open[m] = maxi(int(open.get(m, 0)), gap)
				else:
					gap = 0
	for m: Vector2i in open:
		if open[m] >= 2:   # pojedyncza szpara jest węższa od gracza
			wrong.append("%s bez zapory na %.1f m (%s)" % [m, open[m] * 0.5, "estakada" if e.types[m] == CityEdge.HIGHWAY else ["dom", "działki", "łąka"][e._hills_plan.get(m, CityEdge.H_MEADOW)]])


func _is_bound(body: CollisionObject3D, shape: int) -> bool:
	var box := (body.shape_owner_get_owner(body.shape_find_owner(shape)) as CollisionShape3D).shape as BoxShape3D
	return box != null and box.size.y > 60.0
