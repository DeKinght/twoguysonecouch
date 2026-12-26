extends Node3D
## Teren i zakręty: statystyki, zgodność kolizji z wysokością, ruch uliczny na podjazdach i łukach, zdjęcia z góry.
## godot --headless --path . --fixed-fps 60 res://tools/preview/terrain_check.tscn -- <ziarno> [ziarno ...]
## xvfb-run godot --path . res://tools/preview/terrain_check.tscn -- foto <katalog> <ziarno> [góra|skos|podjazd|luk|es|schody ...]

var bad: int = 0


func _ready() -> void:
	TestCompany.open()
	var args: Array = Array(OS.get_cmdline_user_args())
	if not args.is_empty() and args[0] == "foto":
		await _photos(args[1], int(args[2]), args.slice(3))
	elif not args.is_empty() and args[0] == "bus":
		for a: String in args.slice(1):
			await _bus(_city(int(a)))
		print("WYNIK: %s" % ("OK" if bad == 0 else "BŁĘDY: %d" % bad))
	elif not args.is_empty() and args[0] == "plan":
		for a: String in args.slice(2):
			_plan_image(_city(int(a)), "%s/plan_%s.png" % [args[1], a])
	else:
		for a: String in args:
			await _check_city(int(a))
		print("WYNIK: %s" % ("OK" if bad == 0 else "BŁĘDY: %d" % bad))
	get_tree().quit(bad)


func _city(world_seed: int) -> WorldGenerator:
	var gen := WorldGenerator.new()
	gen.job = JobCatalog.for_crew(JobBoard.generate(world_seed)[0], 1)
	add_child(gen)
	var t: int = Time.get_ticks_msec()
	gen.generate(world_seed)
	print("ziarno %d: %d ms" % [world_seed, Time.get_ticks_msec() - t])
	return gen


func _ok(what: String, ok: bool) -> void:
	print(("OK   " if ok else "ŹLE  ") + what)
	bad += 0 if ok else 1


func _check_city(world_seed: int) -> void:
	var gen: WorldGenerator = _city(world_seed)
	var ter: CityTerrain = gen.terrain
	var kinds: Dictionary = {}
	for m: Vector2i in gen._type:
		kinds[gen._type[m]] = int(kinds.get(gen._type[m], 0)) + 1
	var corner: int = gen.curves.curves.filter(func(c: Dictionary) -> bool: return (c["mods"] as Array).size() != 4).size()
	var top: float = 0.0
	for m: Vector2i in ter._flat:
		top = maxf(top, ter._flat[m])
	var ways: Dictionary = {}
	for w: Dictionary in gen.passages.list:
		ways[w["kind"]] = int(ways.get(w["kind"], 0)) + 1
	print("  przejścia: ", ways, ", place: ", gen.squares.list.map(func(q: Dictionary) -> String: return q["kind"]))
	_ok("są schody i skróty", int(ways.get("schody", 0)) >= 2 and gen.passages.list.size() >= 6)
	print("  łuki %d, esy %d, podjazdy %d, najwyżej %.0f m, działki %d, skarpy %d, zieleńce %d" % [corner, (gen.curves.curves.size() - corner) / 2,
			ter.ramps.size(), top, int(kinds.get(WorldGenerator.BUILDING, 0)), int(kinds.get(WorldGenerator.SLOPE, 0)), int(kinds.get(WorldGenerator.CORNER, 0))])
	_ok("zakrętów co najmniej 8, podjazdów co najmniej 10", corner >= 8 and ter.ramps.size() >= 10)
	_ok("dom klienta i cel stoją", gen.pickup_house != null and gen.destination_house != null)
	var steep: float = 0.0
	for r: Dictionary in ter.ramps:
		for m: Vector2i in r["mods"]:
			for k in 5:
				steep = maxf(steep, ter.gradient(gen._center2(m) + Vector2(WorldGenerator.DIRS[r["d"]]) * (k - 2) * 2.0).length())
	_ok("najbardziej stromy podjazd %.0f%%" % (steep * 100.0), steep < 0.26)
	for i in 3:
		await get_tree().physics_frame
	# Ziemia pod nogami = wysokość z planu (jezdnie, chodniki, skarpy).
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var off: int = 0
	var worst: float = 0.0
	for m: Vector2i in gen._type:
		if not (gen._road_mask.has(m) or gen._type[m] == WorldGenerator.SLOPE):
			continue
		var p: Vector2 = gen._center2(m) + Vector2(1.1, -0.7)
		var y: float = gen.ground_y(Vector3(p.x, 0, p.y))
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 0.5, p.y), Vector3(p.x, y - 1.5, p.y), 1)
		var hit: Dictionary = space.intersect_ray(q)
		var d: float = absf((hit["position"] as Vector3).y - y) if not hit.is_empty() else 9.0
		worst = maxf(worst, d if gen._road_mask.has(m) else 0.0)
		off += 1 if d > 0.05 and gen._road_mask.has(m) else 0
	_ok("ziemia pod jezdnią na swoim miejscu (największa różnica %.3f m, złych %d)" % [worst, off], off == 0)
	# Sieć pasów: każdy moduł łuku łączy się z sąsiadami bez uskoku.
	var tr: TrafficManager = gen.get_node("Traffic")
	var jump: float = 0.0
	for m: Vector2i in gen.curves.at:
		for din: int in [int(gen.curves.at[m][3]), SuburbBuilder.opposite(int(gen.curves.at[m][4]))]:
			var leg: Dictionary = tr.make_leg(m, din, tr.pick_exit(m, din))
			var nm: Vector2i = m + WorldGenerator.DIRS[leg["dout"]]
			var next: Dictionary = tr.make_leg(nm, leg["dout"], tr.pick_exit(nm, leg["dout"]))
			if (leg["pts"] as PackedVector3Array)[-1].distance_to((next["pts"] as PackedVector3Array)[0]) > 0.6:
				print("   uskok: ", m, " -> ", nm, " ", leg["pts"][-1], " ", next["pts"][0], " łuk ", gen.curves.at.has(nm), " maska ", gen._road_mask[nm], " wylot ", leg["dout"])
			jump = maxf(jump, (leg["pts"] as PackedVector3Array)[-1].distance_to((next["pts"] as PackedVector3Array)[0]))
	_ok("tory aut na łukach schodzą się (największy uskok %.2f m)" % jump, jump < 0.6)
	await _drive(gen, tr)
	_spawned(gen, tr)
	gen.free()
	await get_tree().process_frame


## Auta jeżdżą po całym mieście bez graczy: wstawiamy je przed podjazdami i łukami.
func _drive(gen: WorldGenerator, tr: TrafficManager) -> void:
	tr._vis_timer = 1e9
	tr._spawn_timer = 1e9
	var cars: Array = []
	var starts: Array = []
	for r: Dictionary in gen.terrain.ramps.slice(0, 7):
		starts.append([(r["mods"] as Array)[0] - WorldGenerator.DIRS[r["d"]], r["d"]])
	for c: Dictionary in gen.curves.curves.slice(0, 7):
		var first: Vector2i = c["mods"][0]
		starts.append([first - WorldGenerator.DIRS[gen.curves.at[first][3]], gen.curves.at[first][3]])
	for s: Array in starts:
		if not tr.has_road(s[0]) or not (tr._mask[s[0]] & int(s[1])):
			continue
		var pos: Vector3 = gen.on_ground(gen._center(s[0]) + TrafficManager.dir3(s[1]).cross(Vector3.UP) * TrafficManager.LANE)
		var f: Vector3 = TrafficManager.dir3(s[1])
		var car: TrafficCar = tr._create(tr._next_id, 0, 0, Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), pos + Vector3(0, 0.02, 0)))
		tr._next_id += 1
		car.start_route(s[0], s[1])
		cars.append([car, pos, 0.0, 0.0])
	for i in 60 * 14:
		await get_tree().physics_frame
		tr._vis_timer = 1e9
		tr._spawn_timer = 1e9
		for c: Array in cars:
			if is_instance_valid(c[0]):
				c[2] = maxf(c[2], absf((c[0] as TrafficCar)._lat_err) if (c[0] as TrafficCar).state == TrafficCar.DRIVE else 0.0)
				c[3] = maxf(c[3], (c[0] as TrafficCar)._above_ground())
	var moved: int = 0
	var lat: float = 0.0
	var air: float = 0.0
	for c: Array in cars:
		if is_instance_valid(c[0]):
			moved += 1 if (c[0] as TrafficCar).global_position.distance_to(c[1]) > 25.0 else 0
			lat = maxf(lat, c[2])
			air = maxf(air, c[3])
	_ok("auta przejechały podjazdy i łuki: %d z %d, najdalej od toru %.1f m, nad ziemią %.2f m" % [moved, cars.size(), lat, air], moved >= cars.size() - 2 and lat < 2.6)


## Mapka (bez karty graficznej): ulice, działki, skarpy i cieniowanie wysokości. 3 piksele na metr.
func _plan_image(gen: WorldGenerator, path: String) -> void:
	const PX: float = 2.4
	var r: Rect2 = gen.city_rect()
	var img := Image.create(int(r.size.x * PX), int(r.size.y * PX), false, Image.FORMAT_RGB8)
	var colors: Dictionary = {WorldGenerator.ROAD: Color("4a4d55"), WorldGenerator.HQ: Color("ff8a2a"), WorldGenerator.BUILDING: Color("d9c9a3"),
			WorldGenerator.PARK: Color("8cc36a"), WorldGenerator.BOUNDARY: Color("9aa4ad"), WorldGenerator.TARGET: Color("e0302a"),
			WorldGenerator.CORNER: Color("5fae6f"), WorldGenerator.SLOPE: Color("3f8f4a"), WorldGenerator.SQUARE: Color("c77dff"), WorldGenerator.RIVER: Color("3f8fd0")}
	for x in img.get_width():
		for y in img.get_height():
			var p: Vector2 = r.position + Vector2(x, y) / PX
			var m: Vector2i = gen._module_at(Vector3(p.x, 0, p.y))
			var c: Color = colors.get(gen._type.get(m, 0), Color.BLACK)
			if gen.passages.at.has(m):
				c = Color("f2d13a")
			if gen._road_mask.has(m):
				var on: bool
				if gen.curves.at.has(m):
					on = gen.curves.distance(p) < 3.3
				else:
					var q: Vector2 = p - gen._center2(m)
					var k: int = gen._road_mask[m]
					on = (k & 5 and absf(q.x) < 3.3) or (k & 10 and absf(q.y) < 3.3)
				c = Color("4a4d55") if on else Color("b8b8b2")
			if gen.river != null:   # tafla ciągnie się też pod mostami (widać ją przy chodnikach)
				var along: float = p.y if gen.river.along_z else p.x
				if gen.river.distance(p) < gen.river.water_half(along) and c != Color("4a4d55"):
					img.set_pixel(x, y, Color("3f8fd0"))
					continue
			var g: Vector2 = gen.terrain.gradient(p)
			c = c * (1.0 + 0.10 * gen.terrain.height(p) / 4.0) * clampf(1.0 - (g.x + g.y) * 1.6, 0.45, 1.6)
			c.a = 1.0
			img.set_pixel(x, y, c)
	img.save_png(path)


func _photos(dir: String, world_seed: int, views: Array) -> void:
	var gen: WorldGenerator = _city(world_seed)
	# To samo światło, niebo i mgła co w grze.
	var hq: SceneState = (load("res://scenes/levels/hq.tscn") as PackedScene).get_state()
	var env := WorldEnvironment.new()
	for i in hq.get_node_count():
		if hq.get_node_name(i) == &"WorldEnvironment":
			env.environment = hq.get_node_property_value(i, 0)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	RenderTuning.apply_mood(self)
	gen._apply_atmosphere()
	var cam := Camera3D.new()
	cam.far = 1500.0
	add_child(cam)
	cam.current = true
	cam.set_meta("fov", 55.0)
	for v: String in views:
		var list: Array = _view(gen, v)
		if list.is_empty():
			print("brak: ", v)
			continue
		cam.fov = 55.0
		cam.global_position = list[0]
		if v.begins_with("góra"):
			cam.look_at(list[1], Vector3.FORWARD)
		else:
			cam.look_at(list[1])
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join("%d_%s.png" % [world_seed, v.replace("ó", "o")]))
		print("zdjęcie ", v)


## Widok: nazwa z numerem na końcu, np. podjazd2 -> [kamera, cel].
func _view(gen: WorldGenerator, v: String) -> Array:
	var kind: String = v.rstrip("0123456789")
	var n: int = int(v.trim_prefix(kind)) if v != kind else 0
	var r: Rect2 = gen.city_rect()
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	match kind:
		"góra":
			return [c + Vector3(0, r.size.y * 1.02, 0.1), c]
		"skos":
			var a: float = n * PI * 0.5 + 0.6
			return [c + Vector3(sin(a) * 260.0, 120.0, cos(a) * 260.0), c + Vector3(0, 5, 0)]
		"podjazd":
			if n >= gen.terrain.ramps.size():
				return []
			var ramp: Dictionary = gen.terrain.ramps[n]
			var d: Vector3 = TrafficManager.dir3(ramp["d"]) * (1.0 if ramp["to"] > ramp["from"] else -1.0)
			var mid: Vector3 = gen._center((ramp["mods"] as Array)[(ramp["mods"] as Array).size() / 2])
			return [gen.on_ground(mid - d * 30.0) + Vector3(0, 3.2, 0) + d.cross(Vector3.UP) * 1.4, gen.on_ground(mid + d * 6.0) + Vector3(0, 1.0, 0)]
		"luk", "es":
			var all: Array = gen.curves.curves.filter(func(q: Dictionary) -> bool: return ((q["mods"] as Array).size() == 4) == (kind == "es"))
			if n >= all.size():
				return []
			var pts: PackedVector2Array = all[n]["pts"]
			var a := Vector3(pts[0].x, 0, pts[0].y)
			var b := Vector3(pts[pts.size() / 2].x, 0, pts[pts.size() / 2].y)
			var back: Vector3 = (Vector3(pts[0].x, 0, pts[0].y) - Vector3(pts[2].x, 0, pts[2].y)).normalized()
			return [gen.on_ground(a + back * 14.0) + Vector3(0, 6.5, 0), gen.on_ground(b)]
		"schody":
			return gen.passages.view("schody", n)
		"most", "skok", "zrodlo", "ujscie", "rzeka":
			return gen.river.view(kind, n) if gen.river != null else []
		"wejscie":
			var all: Array = gen.terrain.terrace.keys().filter(func(m: Vector2i) -> bool: return gen._district_of(m) == WorldGenerator.SUBURBAN)
			all.sort()
			var m: Vector2i = all[(n * 37 + 11) % all.size()]
			var to: Vector3 = TrafficManager.dir3(gen.terrain.terrace_front[m])
			var at: Vector3 = gen._center(m) + to * 9.5 + to.cross(Vector3.UP) * 4.5
			return [gen.on_ground(at) + Vector3(0, 1.7, 0), Vector3(gen._center(m).x, float(gen.terrain.terrace[m]) + 1.0, gen._center(m).z) + to * 2.0]
		"brzeg":
			var s: float = lerpf(gen.river.points[1].x, gen.river.points[2].x, 0.35 + 0.1 * n)
			return [gen.on_ground(gen.river._ground(10.5, s)) + Vector3(0, 1.6, 0), gen.river._ground(-4.0, s + 16.0) + Vector3(0, -0.4, 0)]
		"plaza":
			for k in gen._edge.ring.size():
				var m: Vector2i = gen._edge.ring[(k + n * 40) % gen._edge.ring.size()]
				var o: Vector2 = gen._edge.rect.get_center() + (gen._center2(m) - gen._edge.rect.get_center()) * 1.09
				var h: float = gen._edge._height(o)
				if gen._edge.types[m] != CityEdge.PORT and h > CityEdge.WATER_Y + 0.2 and h < CityEdge.WATER_Y + 1.6 and gen._edge._weights(o).x > 0.15:
					var c2: Vector2 = gen._center2(m)
					return [Vector3(c2.x, 4.5, c2.y), Vector3(o.x, h, o.y) + (Vector3(o.x, 0, o.y) - Vector3(c2.x, 0, c2.y)) * 0.4]
			return []
		"plac":
			return gen.squares.view(n)
		"budowa", "park", "zaulek":
			return gen.passages.view(kind, n)
	return []


## Bus: ruszanie pod górę, postój na zboczu, zjazd i podjazd schodami, skocznia na budowie, zakręt.
func _bus(gen: WorldGenerator) -> void:
	(gen.get_node("Traffic") as TrafficManager).process_mode = Node.PROCESS_MODE_DISABLED
	(gen.get_node("Pedestrians") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	var ramp: Dictionary = gen.terrain.ramps[0]
	var up: float = 1.0 if ramp["to"] > ramp["from"] else -1.0
	var mods: Array = ramp["mods"]
	var d: Vector3 = TrafficManager.dir3(ramp["d"]) * up
	var mid: Vector3 = gen._center(mods[mods.size() / 2])
	var r: Dictionary = await _run(gen, mid, d, 0.0, 0.0, 2.5, true)
	_ok("hamulec ręczny trzyma na zboczu (zsunął się %.2f m)" % r["dist"], r["dist"] < 0.6)
	r = await _run(gen, mid, d, 0.0, 1.0, 4.0)
	_ok("rusza pod górę ze środka podjazdu: %.0f m w 4 s" % r["dist"], r["dist"] > 8.0)
	r = await _run(gen, mid - d * 34.0, d, 16.0, 1.0, 5.0)
	_ok("rozpędzony (58 km/h) przez szczyt: lot %.1f s, przechył %.0f°, na kołach %s" % [r["air"], r["tilt"], r["upright"]], r["upright"])
	for w: Dictionary in gen.passages.list:
		var length: float = (w["to"] as Vector3).distance_to(w["from"])
		if w["kind"] == "schody":
			var hi: float = 1.0 if float(w["y1"]) > float(w["y0"]) else -1.0
			var top: Vector3 = w["to"] if hi > 0.0 else w["from"]
			var low: Vector3 = w["from"] if hi > 0.0 else w["to"]
			var way: Vector3 = (low - top).normalized()
			r = await _run(gen, top - way * 1.0, way, 7.0, 0.6, 5.0)
			_ok("%s w dół: przejechał %.0f z %.0f m, przechył %.0f°" % [w["kind"], r["dist"], length, r["tilt"]], r["dist"] > length * 0.85 and r["upright"])
			r = await _run(gen, low + way * 1.0, -way, 9.0, 1.0, 6.0)
			_ok("%s pod górę: %.0f z %.0f m" % [w["kind"], r["dist"], length], r["dist"] > length * 0.85 and r["upright"])
			break
	for kind: String in ["budowa", "zaulek", "park"]:
		for w: Dictionary in gen.passages.list:
			if w["kind"] == kind:
				var length: float = (w["to"] as Vector3).distance_to(w["from"])
				var way: Vector3 = ((w["to"] as Vector3) - (w["from"] as Vector3)).normalized()
				r = await _run(gen, (w["from"] as Vector3) - way * 2.0, way, 12.0, 1.0, 4.0)
				_ok("%s: %.0f z %.0f m, lot %.1f s, przechył %.0f°" % [kind, r["dist"], length, r["air"], r["tilt"]], r["dist"] > length and r["upright"])
				break
	if gen.river != null:
		await _river(gen)
	gen.free()


## Jedzie `t` sekund od punktu w kierunku; -> droga, czas w powietrzu, największy przechył, czy stoi na kołach.
func _run(gen: WorldGenerator, at: Vector3, dir: Vector3, speed: float, gas: float, t: float, hand: bool = false) -> Dictionary:
	var van := (load("res://scenes/vehicles/van.tscn") as PackedScene).instantiate() as Van
	gen.add_child(van)
	at.y = 0.0
	var a: Vector3 = gen.on_ground(at - dir * 1.6)
	var b: Vector3 = gen.on_ground(at + dir * 1.6)
	var f: Vector3 = (b - a).normalized()
	van.global_transform = Transform3D(Basis(Vector3.UP.cross(f).normalized(), f.cross(Vector3.UP.cross(f)).normalized(), f), gen.on_ground(at) + Vector3(0, 0.55, 0))
	van.reset_physics_interpolation()
	for i in 50:
		van.net_seats = PackedInt32Array([1, 0, 0, 0])
		van._server_set_input(1, 0.0, 0.0, true)
		await get_tree().physics_frame
	van.linear_velocity = f * speed
	var start: Vector3 = van.global_position
	var out: Dictionary = {"air": 0.0, "tilt": 0.0, "low": 99.0}
	var air: float = 0.0
	for i in int(t * 60.0):
		van.net_seats = PackedInt32Array([1, 0, 0, 0])
		# Trzyma się prostej, jak kierowca.
		var off: float = (van.global_position - at).dot(dir.cross(Vector3.UP))
		var yaw: float = van.global_basis.z.signed_angle_to(dir, Vector3.UP)
		van._server_set_input(1, gas, clampf(yaw * 2.0 + off * 0.12, -1.0, 1.0), hand)
		await get_tree().physics_frame
		var down: bool = van._wheels.any(func(w: VehicleWheel3D) -> bool: return w.is_in_contact())
		air = 0.0 if down else air + 1.0 / 60.0
		out["air"] = maxf(out["air"], air)
		if gen.river != null and gen.river.distance(Vector2(van.global_position.x, van.global_position.z)) < 7.0:
			out["low"] = minf(out["low"], van.global_position.y)   # najniżej nad wodą
		out["tilt"] = maxf(out["tilt"], rad_to_deg(van.global_basis.y.angle_to(Vector3.UP)))
	out["end"] = van.global_position
	out["dist"] = (van.global_position - start).dot(dir)
	out["upright"] = van.global_basis.y.y > 0.7 and van.global_position.y > gen.ground_y(van.global_position) - 0.5
	van.free()
	await get_tree().physics_frame
	return out


## Skok przez rzekę z obu brzegów każdego najazdu, za wolny najazd ląduje w wodzie, bród zjazdem i most.
func _river(gen: WorldGenerator) -> void:
	var river: CityRiver = gen.river
	print("  rzeka: szeroka na %.0f m, mosty %d, najazdy %d, zjazdy %d" % [river.half * 2.0, river.bridges.size(), river.jumps.size(), river.slips.size()])
	_ok("jest gdzie skakać", river.jumps.size() >= 2)
	var flown: int = 0
	var worst: float = 0.0
	for j: float in river.jumps:
		for sd: float in [-1.0, 1.0]:
			var lane: float = 2.5 * sd * (1.0 if river.along_z else -1.0)
			var way: Vector3 = river._basis() * Vector3(-sd, 0, 0)
			var r: Dictionary = await _run(gen, river._ground(sd * 26.0, j - lane), way, 18.0, 1.0, 3.2)
			worst = maxf(worst, r["tilt"])
			if r["low"] > CityRiver.WATER + 0.25 and river.side(r["end"]) == -int(sd) or (river.side(r["end"]) == 9 and r["dist"] > 45.0 and r["low"] > CityRiver.WATER + 0.25):
				flown += 1
			else:
				var probe := PhysicsShapeQueryParameters3D.new()
				var ball := SphereShape3D.new()
				ball.radius = 2.4
				probe.shape = ball
				probe.transform.origin = (r["end"] as Vector3) + way * 2.0 + Vector3.UP
				print("    przy busie: ", get_world_3d().direct_space_state.intersect_shape(probe).map(func(h: Dictionary) -> String: return "%s %s" % [h["collider"], gen._collision.shape_owner_get_transform(gen._collision.shape_find_owner(h["shape"])).origin if h["collider"] == gen._collision else ""]))
				print("    nie przeskoczył: s %.0f, brzeg %.0f, %.0f m, lot %.1f s, przechył %.0f, najniżej %.1f, na końcu %s, skos %.2f" % [j, sd, r["dist"], r["air"], r["tilt"], r["low"], river.local(Vector2(r["end"].x, r["end"].z)), river._curve(j).y])
	_ok("przeskoczone przy 65 km/h: %d z %d, największy przechył %.0f°" % [flown, river.jumps.size() * 2, worst], flown == river.jumps.size() * 2)
	var way: Vector3 = river._basis() * Vector3(-1, 0, 0)
	var ford: Dictionary = await _run(gen, river._ground(13.5, river.slips[1]), way, 5.0, 1.0, 12.0)
	_ok("bród po zjazdach: %.0f m, na kołach %s" % [ford["dist"], ford["upright"]], ford["dist"] > 25.0)
	var over: Dictionary = await _run(gen, river._ground(river.half + 3.0, river.bridges[1] + (1.45 if not river.along_z else -1.45)), way, 12.0, 0.6, 4.0)
	_ok("most: %.0f m, przechył %.0f°" % [over["dist"], over["tilt"]], over["dist"] > river.half * 2.0 and over["tilt"] < 20.0)


## Auta z ruchu pojawiają się na jezdni, także na wzgórzu.
func _spawned(gen: WorldGenerator, tr: TrafficManager) -> void:
	var old: Array = tr.cars.keys()
	var hill := Vector3.ZERO
	for m: Vector2i in tr._spawnable:
		if gen.ground_y(gen._center(m)) > gen.ground_y(hill):
			hill = gen._center(m)
	tr._views = [[hill + Vector3(tr.SPAWN_MIN * 1.2, 300.0, 0.0), Vector3.UP, 0.99]]
	for i in 60:
		tr._try_spawn()
	var worst: float = 0.0
	var high: float = 0.0
	var n: int = 0
	for id: int in tr.cars:
		if not id in old:
			var car: TrafficCar = tr.cars[id]
			worst = maxf(worst, absf(car._above_ground()))
			high = maxf(high, gen.ground_y(car.global_position))
			n += 1
	_ok("nowe auta stoją na jezdni: %d, najwyżej na %.1f m, błąd %.2f m" % [n, high, worst], n > 5 and worst < 0.2)
