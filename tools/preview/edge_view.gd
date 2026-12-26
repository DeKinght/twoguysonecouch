extends Node3D
## Zdjęcia krawędzi miasta (CityEdge): z ulicy, z góry, na stykach typów, przy wylotach i na narożnikach.
## xvfb-run godot --path . --windowed --resolution 960x540 res://tools/preview/edge_view.tscn -- <katalog> <ziarno> [ujęć na typ] [fragmenty nazw po przecinku]
## "przy" zamiast fragmentów nazw: gracz stoi tuż przy niewidzialnej ścianie na łące, przy domu i pod estakadą.

var only: String = ""   ## tylko ujęcia, których nazwa zawiera któryś z fragmentów (po przecinku)
const NAMES: Array = ["port", "obwodnica", "wzgorza"]


func _ready() -> void:
	TestCompany.open()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var dir: String = args[0]
	var world_seed: int = int(args[1])
	var per: int = int(args[2]) if args.size() > 2 else 2
	only = args[3] if args.size() > 3 else ""
	DirAccess.make_dir_recursive_absolute(dir)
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
	if has_node("DynamicResolution"):
		$DynamicResolution.free()
	var t: int = Time.get_ticks_msec()
	var gen := WorldGenerator.new()
	gen.name = "City"
	gen.free_roam = true
	add_child(gen)
	gen.generate(world_seed)
	print("GEN ms ", Time.get_ticks_msec() - t)
	for n: String in ["Traffic", "Pedestrians"]:
		gen.get_node(n).process_mode = Node.PROCESS_MODE_DISABLED
	var e: CityEdge = gen._edge
	var runs: Array = []
	var ts: Array[int] = []
	for m in e.ring:
		ts.append(e.types[m])
	for r: Array in e._runs(ts):
		runs.append("%s x%d" % [NAMES[r[2]], r[1]])
	print("OBWÓD ", runs, " wyloty ", e.stubs.size(), " rzeka ", gen.river != null)
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(960, 540)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	if only == "przy":   # gracz stoi 0,6 m od niewidzialnej ściany
		only = ""
		var want: Array = [["laka", CityEdge.HILLS, CityEdge.H_MEADOW], ["dom", CityEdge.HILLS, CityEdge.H_HOUSE], ["estakada", CityEdge.HIGHWAY, -1]]
		for w: Array in want:
			var mods: Array = e.ring.filter(func(m: Vector2i) -> bool: return e.types[m] == w[1] and e._outward_dirs(m).size() == 1 and not e.stubs.has(m) \
					and (w[2] == -1 or e._hills_plan.get(m, -1) == w[2]) and (w[1] != CityEdge.HILLS or e._deck_dist(gen._center2(m)) > 40.0))
			for k in per:
				var m: Vector2i = mods[int((k + 0.5) * mods.size() / per)]
				var o: Vector3 = e._dir3(e._outward_dirs(m)[0])
				var sd: Vector3 = o.cross(Vector3.UP)
				var at: Vector3 = e._edge_mid(m, e._outward_dirs(m)[0]) - o * 0.6 + sd * (4.4 if w[2] == CityEdge.H_HOUSE else 1.0) + Vector3(0, 1.7, 0)
				await _shot(cam, dir, "%d_przy_%s_%d_a" % [world_seed, w[0], k], at, at + o * 10.0 + sd * 1.0 - Vector3(0, 1.6, 0))
				await _shot(cam, dir, "%d_przy_%s_%d_b" % [world_seed, w[0], k], at - o * 2.0, at + o * 3.0 + sd * 10.0 - Vector3(0, 1.4, 0))
		get_tree().quit()
		return
	# Wzdłuż każdego typu: z ulicy przy krawędzi na zewnątrz i pod kątem wzdłuż krawędzi.
	for typ in 3:
		var mods: Array = e.ring.filter(func(m: Vector2i) -> bool: return e.types[m] == typ and e._outward_dirs(m).size() == 1)
		for k in mini(per, mods.size()):
			var m: Vector2i = mods[int((k + 0.5) * mods.size() / per)]
			var out: Vector3 = e._dir3(e._outward_dirs(m)[0])
			var side: Vector3 = out.cross(Vector3.UP)
			var c: Vector3 = gen._center(m)
			await _shot(cam, dir, "%d_%s_%d_wprost" % [world_seed, NAMES[typ], k], c - out * 9.0 + Vector3(0, 1.7, 0), c + out * 40.0 + Vector3(0, 5, 0))
			await _shot(cam, dir, "%d_%s_%d_wzdluz" % [world_seed, NAMES[typ], k], c - out * 9.0 + Vector3(0, 1.7, 0), c + out * 12.0 + side * 40.0 + Vector3(0, 3, 0))
			await _shot(cam, dir, "%d_%s_%d_gora" % [world_seed, NAMES[typ], k], c - out * 30.0 + Vector3(0, 26, 0), c + out * 40.0)
	# Styki typów.
	var n: int = 0
	for i in e.ring.size():
		var a: Vector2i = e.ring[i]
		var b: Vector2i = e.ring[(i + 1) % e.ring.size()]
		if e.types[a] != e.types[b] and n < 4 and e._outward_dirs(a).size() == 1:
			var out: Vector3 = e._dir3(e._outward_dirs(a)[0])
			var c: Vector3 = gen._center(a)
			await _shot(cam, dir, "%d_styk_%s_%s_%d" % [world_seed, NAMES[e.types[a]], NAMES[e.types[b]], n], c - out * 26.0 + Vector3(0, 16, 0), c + out * 30.0)
			n += 1
	# Zamknięte wyloty: z jezdni.
	n = 0
	for m: Vector2i in e.stubs:
		if n >= 3:
			break
		var out: Vector3 = e._dir3(e.stubs[m])
		await _shot(cam, dir, "%d_wylot_%s_%d" % [world_seed, NAMES[e.types[m]], n], e._edge_mid(m, e.stubs[m]) - out * 16.0 + Vector3(0, 1.9, 0) + out.cross(Vector3.UP) * 1.5, e._edge_mid(m, e.stubs[m]) + out * 20.0 + Vector3(0, 2, 0))
		n += 1
	n = 0
	for m: Vector2i in e.tunnels:
		var o: Vector3 = e._dir3(e.tunnels[m])
		var at: Vector3 = e._edge_mid(m, e.tunnels[m])
		var sd: Vector3 = o.cross(Vector3.UP)
		await _shot(cam, dir, "%d_tunel_%d_ulica" % [world_seed, n], at - o * 26.0 + sd * 1.6 + Vector3(0, 1.8, 0), at + o * 10.0 + Vector3(0, 4.0, 0))
		await _shot(cam, dir, "%d_tunel_%d_blisko" % [world_seed, n], at - o * 7.5 + sd * 2.6 + Vector3(0, 1.7, 0), at + Vector3(0, 2.9, 0))
		await _shot(cam, dir, "%d_tunel_%d_skos" % [world_seed, n], at - o * 22.0 + sd * 20.0 + Vector3(0, 17, 0), at + o * 10.0 + Vector3(0, 3.0, 0))
		n += 1
	n = 0
	for q: Array in e.rim:   # głazy w poprzek rzeki
		if q[2] != "glazy" or n >= 1:
			continue
		var mid: Vector3 = ((q[0] as Vector3) + (q[1] as Vector3)) * 0.5
		var o: Vector3 = e._dir3(e._outward_dirs(gen._module_at(mid))[0])
		await _shot(cam, dir, "%d_rzeka_%d" % [world_seed, n], mid - o * 13.0 + Vector3(2, 3.0, 0), mid + o * 6.0)
		n += 1
	n = 0
	for l: Dictionary in e.landmarks:   # z ulicy 45 m w głębi miasta i z bliska
		var o := Vector2(l["face"])
		var at := Vector3(l["at"].x, l["y"], l["at"].y)
		var tall: float = 20.0 if l["kind"] == "turbina" else 8.0
		var road: Vector3 = at + Vector3(o.x, 0, o.y) * (e._out_dist(l["at"]) + 45.0)
		await _shot(cam, dir, "%d_widok_%d_%s_ulica" % [world_seed, n, l["kind"]], Vector3(road.x, gen.ground_y(road) + 1.8, road.z), at + Vector3(0, tall, 0))
		await _shot(cam, dir, "%d_widok_%d_%s_blisko" % [world_seed, n, l["kind"]], at + Vector3(o.x, 0, o.y) * (tall * 4.0 + 8.0) + Vector3(o.y, 0, -o.x) * 12.0 + Vector3(0, tall * 1.2, 0), at + Vector3(0, tall * 0.8, 0))
		n += 1
	# Narożnik i całość z góry.
	var r: Rect2 = gen._city_rect()
	var cc := Vector3(r.get_center().x, 0, r.get_center().y)
	for q in 4:
		var corner := Vector3(r.position.x if q % 2 == 0 else r.end.x, 0, r.position.y if q < 2 else r.end.y)
		var o: Vector3 = (corner - cc).normalized()
		await _shot(cam, dir, "%d_naroznik_%d" % [world_seed, q], corner - o * 45.0 + Vector3(0, 30, 0), corner + o * 40.0)
	await _shot(cam, dir, "%d_calosc" % world_seed, cc + Vector3(r.size.x * 0.75, 190, r.size.y * 0.75), cc)
	get_tree().quit()


func _shot(cam: Camera3D, dir: String, label: String, from: Vector3, to: Vector3) -> void:
	if only != "" and not Array(only.split(",")).any(func(f: String) -> bool: return label.contains(f)):
		return
	cam.fov = 75.0
	cam.global_position = from
	cam.look_at(to)
	(get_node("City") as WorldGenerator).grass.fill_now()   # trawa rośnie po kawałku na klatkę
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(label + ".png"))
	print("zdjęcie ", label)
