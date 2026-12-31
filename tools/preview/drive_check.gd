extends Node3D
## Atrakcje na trasie: seria za styl, pasażer w oknie (ulotki, łapanie), chodzenie po jadącej pace.
## godot --headless --path . --fixed-fps 60 res://tools/preview/drive_check.tscn -- [ziarno]

var bad: int = 0
var gen: WorldGenerator
var drive: DriveStyle
var van: Van
var seen: Array[String] = []
var road: RoadEvents
var calls: JobCalls


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var want: int = int(args[0]) if args.size() > 0 else 7
	var job: Dictionary = {}
	for w in range(want, want + 60):
		for offer: Dictionary in JobBoard.generate(w):
			if job.is_empty() and not offer["scrap"] and not offer["contraband"]:
				job = JobCatalog.for_crew(offer, 2)
	gen = WorldGenerator.new()
	gen.name = "World"
	gen.job = job
	add_child(gen)
	gen.generate(want)
	var items: Array[Grabbable] = []
	for it: Grabbable in gen.target_items:
		if it.required:
			items.append(it)
	var session := JobSession.new()
	session.name = "Job"
	session.setup(job, gen.destination_house, items)
	drive = DriveStyle.new()
	drive.name = "Drive"
	session.add_child(drive)
	road = RoadEvents.new()
	road.name = "Road"
	session.add_child(road)
	calls = JobCalls.new()
	calls.name = "Calls"
	session.add_child(calls)
	gen.add_child(session)
	road._wait = 1e9
	calls._wait = 1e9
	drive.scored.connect(func(e: Dictionary) -> void:
		seen.append(e["id"])
		print("   %s +%d" % [e["text"], e["points"]]))
	AwardTracker.reset()
	van = (load("res://scenes/vehicles/van.tscn") as PackedScene).instantiate() as Van
	gen.add_child(van)
	if not "zdarzenia" in args:
		await _score()
		await _window()
		await _bed()
		await _extra()
	await _events()
	print("WYNIK: %s" % ("OK" if bad == 0 else "BŁĘDY: %d" % bad))
	get_tree().quit(bad)


func _score() -> void:
	var road: Array = _straight()
	_place(road[0], road[1])
	await _drive_for(0.5, 0.0)
	# Auto z naprzeciwka: przejeżdża pół metra od blachy.
	van.linear_velocity = van.global_basis.z * 14.0
	var side: Vector3 = van.global_basis.x
	var car: TrafficCar = _dummy_car(van.global_position + van.global_basis.z * 26.0 + side * (1.25 + 1.1 + 0.5), -van.global_basis.z)
	for k in 150:
		car.global_position -= van.global_basis.z * 0.13
		await _drive_for(1.0 / 60.0, 1.0)
	_ok("muśnięcie auta z naprzeciwka liczy się (%s)" % ", ".join(seen), "oncoming" in seen or "near" in seen)
	car.free()
	(gen.get_node("Traffic") as TrafficManager).cars.erase(-7)
	var before: int = drive.points
	drive.add("near")
	_ok("mnożnik rośnie: x%.2f, %d pkt" % [drive.mult(), drive.points], drive.points > before and drive.mult() > 1.0)
	await _drive_for(DriveStyle.HOLD + 0.5, 0.0)
	_ok("po chwili spokoju seria zamienia się w pieniądze: %d zł, najlepsza %d pkt" % [drive.earned, drive.record["chain"]], drive.earned > 0 and drive.hits == 0)
	drive.add("near")
	drive.on_van_crash(6.0)
	_ok("dzwon kasuje serię", drive.hits == 0 and drive.points == 0)
	var ways: Array = gen.passages.list
	var w: Dictionary = ways[0]
	var dir: Vector3 = ((w["to"] as Vector3) - (w["from"] as Vector3)).normalized()
	seen.clear()
	_place((w["from"] as Vector3) - dir * 6.0, dir)
	van.linear_velocity = dir * 12.0
	for k in 60 * 7:
		await _drive_for(1.0 / 60.0, 1.0, dir)
		if w["kind"] in seen:
			break
	_ok("skrót „%s” zaliczony" % w["kind"], w["kind"] in seen)
	for k in 400:
		drive.add("air")
		drive._bank()
	var perfect: int = JobCatalog.perfect_pay((drive.get_parent() as JobSession).job)
	_ok("limit premii za jazdę: %d zł z %d zł" % [drive.earned, perfect], drive.earned <= roundi(perfect * DriveStyle.CAP) + 1)


func _window() -> void:
	seen.clear()
	var boxes: Array = van.crew.boxes()
	print("  skrzynek na listy: %d" % boxes.size())
	_ok("w mieście jest do czego rzucać", boxes.size() >= 40)
	# Przejazd obok skrzynki 40 km/h: rzut z okna w jej stronę, bez trafiania co do stopnia.
	var hit: int = 0
	var tried: int = 0
	for b: Array in boxes:
		var spot: Array = _road_by(b[1])
		if spot.is_empty():
			continue
		tried += 1
		if tried > 6:
			break
		var dir: Vector3 = spot[1]
		_place((spot[0] as Vector3) - dir * 9.0, dir)
		van.linear_velocity = dir * 11.0
		van.net_seats = PackedInt32Array([2, 1, 0, 0])
		van.crew._rpc_lean(true)
		await get_tree().physics_frame
		var from: Vector3 = van.global_transform * (VanCrew.WINDOW * Van.S)
		van.crew._rpc_throw(((b[1] as Vector3) - from).normalized().rotated(Vector3.UP, 0.12))
		for k in 80:
			van.net_seats = PackedInt32Array([2, 1, 0, 0])
			await get_tree().physics_frame
		hit += 1 if van.crew.is_done(b[0]) else 0
	_ok("ulotki w skrzynce: %d z %d rzutów w biegu, punkty: %s" % [hit, mini(tried, 6), "mailbox" in seen], hit >= mini(tried, 6) - 2 and "mailbox" in seen)
	# Łapanie rzeczy z chodnika i rzut nią.
	var got: Grabbable = null
	for i in gen.props.count():
		var spot: Array = _road_by(gen.props._xf[i].origin, 5.2) if gen.props.types[gen.props._type[i]]["kind"] == GardenProps.Kind.KNOCK and float(gen.props.types[gen.props._type[i]]["mass"]) < 60.0 else []
		if spot.is_empty():
			continue
		var dir: Vector3 = spot[1]
		_place((spot[0] as Vector3) - dir * VanCrew.HAND.z * Van.S - dir.cross(Vector3.UP) * -1.6, dir)
		van.net_seats = PackedInt32Array([2, 1, 0, 0])
		van.crew._rpc_lean(true)
		await get_tree().physics_frame
		van.crew._rpc_snatch()
		got = van.crew.held
		if got != null:
			break
	_ok("pasażer złapał z chodnika: %s" % (got.item_name if got != null else "nic"), got != null)
	if got == null:
		return
	await _drive_for(0.4, 0.0)
	_ok("trzyma za oknem", got.global_position.distance_to(van.global_transform * (VanCrew.HAND * Van.S)) < 0.6)
	van.crew._t += 5.0
	van.crew._rpc_throw(-van.global_basis.x)
	var start: Vector3 = got.global_position
	await _drive_for(0.8, 0.0)
	_ok("i cisnął: %.1f m" % start.distance_to(got.global_position), van.crew.held == null and start.distance_to(got.global_position) > 3.0)


func _bed() -> void:
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	gen.add_child(player)
	var road: Array = _straight()
	_place(road[0], road[1])
	await _drive_for(0.5, 0.0)
	van.linear_velocity = van.global_basis.z * 12.0
	van.net_seats = PackedInt32Array([2, 1, 0, 0])
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ok("gracz siedzi jako pasażer", player.vehicle == van and player.seat == 1)
	player.leave_to_bed = true
	van.request_exit()
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	var at: Vector3 = van.to_local(player.global_position)
	_ok("przeszedł na pakę w biegu (%.0f km/h, miejsce %.1v)" % [van.speed_kmh(), at], player.vehicle == null and van.is_in_cargo(player.global_position))
	var worst: float = 0.0
	var top: float = 0.0
	for k in 60 * 5:
		await _drive_for(1.0 / 60.0, 0.6 if k < 200 else 0.0)
		worst = maxf(worst, van.to_local(player.global_position).distance_to(at))
		top = maxf(top, van.speed_kmh())
	_ok("stoi na pace przez 5 s jazdy do %.0f km/h: przesunął się o %.2f m, dalej w pace: %s" % [top, worst, van.is_in_cargo(player.global_position)],
			van.is_in_cargo(player.global_position) and worst < 1.6)
	# Idzie w stronę ściany kabiny w czasie jazdy.
	at = van.to_local(player.global_position)
	player.rotation.y = atan2(van.global_basis.z.x, van.global_basis.z.z)   # twarzą do tyłu busa
	Input.action_press("move_forward")
	await _drive_for(0.5, 0.3)
	Input.action_release("move_forward")
	var moved: Vector3 = van.to_local(player.global_position) - at
	_ok("chodzi po jadącej pace: %.2f m" % moved.length(), moved.length() > 0.6 and moved.length() < 3.0)
	player.free()


func _extra() -> void:
	# Żywy ładunek: pianino i szafa na pace, bus przez skocznię na budowie.
	van.net_seats = PackedInt32Array([2, 0, 0, 0])
	var quirks: Dictionary = {}
	for kind: String in ["m_pianino", "m_szafa"]:
		var item := _loose_item(kind)
		quirks[kind] = item.get_node("Quirk")
	var way: Dictionary = gen.passages.list.filter(func(w: Dictionary) -> bool: return w["kind"] == "budowa")[0]
	var dir: Vector3 = ((way["to"] as Vector3) - (way["from"] as Vector3)).normalized()
	_place((way["from"] as Vector3) - dir * 3.0, dir)
	var at: float = -0.7
	for kind: String in quirks:
		var item: Grabbable = (quirks[kind] as Node).get_parent()
		item.global_transform = van.global_transform * Transform3D(Basis(Vector3.UP, 0.0), Vector3(0, Van.CARGO_FLOOR_U * Van.S + item.size.y * 0.5 + 0.03, at))
		at -= 1.0
	await _drive_for(1.0, 0.0)
	var piano: ItemQuirk = quirks["m_pianino"]
	var quiet: int = piano._voices.size()
	van.linear_velocity = dir * 11.0
	for q: ItemQuirk in quirks.values():
		(q.get_parent() as Grabbable).linear_velocity = dir * 11.0
	await _drive_for(2.6, 1.0, dir)
	_ok("pianino milczy na postoju (%d) i gra na skoczni (%d głosów)" % [quiet, piano._voices.size()], quiet <= 1 and piano._voices.size() >= 1)
	_ok("szafa gubi ubrania: %d" % (quirks["m_szafa"] as ItemQuirk)._clothes, (quirks["m_szafa"] as ItemQuirk)._clothes >= 1)


func _events() -> void:
	var traffic := gen.get_node("Traffic") as TrafficManager
	traffic.process_mode = Node.PROCESS_MODE_INHERIT
	for id: int in traffic.cars.keys():
		traffic._despawn(id)
	seen.clear()
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	gen.add_child(player)
	van.net_seats = PackedInt32Array([2, 1, 0, 0])
	# Materace z auta przed busem.
	var line: Array = _straight()
	_place(line[0], line[1])
	await _drive_for(0.4, 0.0)
	var started: bool = false
	for attempt in 6:   # auto może skręcić albo stanąć na skrzyżowaniu - w grze host też próbuje dalej
		var car: TrafficCar = traffic.spawn_named("kombi", van.global_position + van.global_basis.z * 24.0, line[1])
		car.start_route(gen._module_at(car.global_position), TrafficManager.dir_of(line[1]))
		await _drive_for(0.7, 1.0, line[1])
		started = road.server_start("graty", van)
		if started:
			break
	_ok("materace: zdarzenie rusza", started)
	await _shot("graty")
	await _drive_for(8.0, 0.7, line[1])
	_ok("spadły %d materace, ominięte: %s" % [road._junk.size(), "dodge" in seen], road._junk.size() == 4 and road.active == "")
	# Konkurencja: dogania, spycha, kradnie z otwartej paki i odpuszcza po trafieniach.
	for id: int in traffic.cars.keys():
		traffic._despawn(id)
	_place(line[0], line[1])
	road._trail.clear()
	var item: Grabbable = null
	for it: Grabbable in (road.get_parent() as JobSession).live_items():
		if it.size[it.size.max_axis_index()] < 1.2:
			item = it
			break
	van.net_door_open = true
	if item != null:
		item.freeze = false
		item.global_transform = van.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, Van.CARGO_FLOOR_U * Van.S + item.size.y * 0.5 + 0.05, -1.2))
	await _drive_for(7.0, 1.0, line[1])
	if van.linear_velocity.length() < 2.0:
		var q := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 3.6
		q.shape = ball
		q.transform.origin = van.global_position + Vector3.UP * 3.9
		q.exclude = [van.get_rid()]
		print("  bus stoi: ", get_world_3d().direct_space_state.intersect_shape(q).map(func(h: Dictionary) -> String: return str(h["collider"])), " koła ", van.wheels_down(), " przechył ", van.global_basis.y)
	print("  ślad %d, bus %.1f m/s %.1v" % [road._trail.size(), van.linear_velocity.length(), van.global_position])
	started = road.server_start("rywal", van)
	for attempt in 6:   # gdy za busem akurat ktoś jedzie, host próbuje znowu
		if not started:
			await _drive_for(0.6, 1.0, line[1])
			started = road.server_start("rywal", van)
	_ok("konkurencja: zdarzenie rusza", started)
	var near: float = 99.0
	var stolen: bool = false
	var ride := AABB()                    # którędy łup jeździ względem auta rywala
	for k in 60 * 11:
		await _drive_for(1.0 / 60.0, 0.4 if van.linear_velocity.length() < 8.0 else 0.0, line[1])
		if is_instance_valid(road.car):
			near = minf(near, road.car.global_position.distance_to(van.global_position))
		stolen = stolen or road.loot != null
		if k == 420 and road.active == "rywal" and not stolen:
			road._steal(van)
		elif road.loot != null and is_instance_valid(road.car):
			var spot := AABB(road.car.to_local(road.loot.global_position), Vector3.ONE * 0.001)
			ride = ride.merge(spot) if ride.has_volume() else spot
		if k == 260:
			await _shot("rywal")
	if ride.has_volume():
		_ok("łup leży na dachu rywala, a nie skacze za autem: luz %.2f m" % ride.get_longest_axis_size(), ride.get_longest_axis_size() < 0.8)
	_ok("rywal dogania busa: najbliżej %.1f m, kradzież: %s" % [near, stolen], near < 9.0)
	if road.active == "rywal":
		for k in 3:
			road.on_car_hit(road.car)
		for k in 20:                  # kierowca w szoku po dzwonie odpuszcza dopiero, gdy się ocknie
			await _drive_for(0.4, 0.0)
			if road.active == "":
				break
	_ok("po trafieniach odpuszcza, łup oddany", road.active == "" and road.loot == null and "rival" in seen)
	# Radio: muzyka, potem spiker; dzwon trafia do wiadomości drogowych.
	van.net_seats = PackedInt32Array([2, 1, 0, 0])
	van.radio._wait = 0.0
	drive.record["crashes"] = 9
	drive.record["shortcuts"] = 0
	drive.record["rivals"] = 0
	van.radio.request_next()
	await _drive_for(0.2, 0.0)
	var first: String = van.radio.station()["name"]
	var music: bool = van.radio.line == ""
	van.radio._t = 999.0
	await _drive_for(0.2, 0.0)
	_ok("radio „%s”: muzyka, potem spiker: %s" % [first, van.radio.line], music and van.radio.line in VanRadio.NEWS["crash"])
	await _shot("radio")
	var cab: float = van.radio._voice.volume_db
	van.net_seats = PackedInt32Array([2, 0, 0, 0])      # ja na zewnątrz, kolega dalej słucha
	await _drive_for(0.6, 0.0)
	var street: float = van.radio._voice.volume_db
	var plays: bool = not van.radio._voice.stream_paused
	van.net_seats = PackedInt32Array([2, 1, 0, 0])
	await _drive_for(0.6, 0.0)
	_ok("radio z zewnątrz ciszej: %.0f dB zamiast %.0f, po powrocie %.0f" % [street, cab, van.radio._voice.volume_db], plays and is_equal_approx(street, cab - VanRadio.INSIDE_DB + VanRadio.OUTSIDE_DB) and is_equal_approx(van.radio._voice.volume_db, cab))
	# Babcia na podwózkę.
	calls._wait = 1e9
	_ok("babcia dzwoni", calls.server_ring("podwozka"))
	calls._server_answer(1)
	await _drive_for(0.3, 0.0)
	var m: PedestrianManager = PedestrianManager.instance
	_ok("babcia czeka przy krawężniku", m.peds.has(JobCalls.PASSENGER_ID) and calls.spot != Vector3.INF)
	await _shot("babcia")
	for step in 2:
		var stop: Array = _road_by(calls.spot, 7.0)
		if stop.is_empty():
			stop = [calls.spot, van.global_basis.z]
		_place(stop[0], stop[1])
		await _drive_for(1.6, 0.0)
		if step == 0:
			_ok("wsiadła, cel się przeniósł", calls._aboard and not m.peds.has(JobCalls.PASSENGER_ID))
	print("  stan %d, do celu %.1f m, %.1f m/s, zostało %.0f s" % [calls.state, van.global_position.distance_to(calls._drop), van.linear_velocity.length(), calls.left])
	_ok("dowieziona: +%d zł" % calls.earned, calls.earned > 0 and calls.won == 1)


## Zdjęcie zza busa (tylko z oknem i katalogiem w drugim argumencie).
func _shot(what: String) -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2 or DisplayServer.get_name() == "headless":
		return
	var cam := Camera3D.new()
	cam.fov = 70.0
	add_child(cam)
	var at: Vector3 = van.global_position
	if what == "babcia":
		at = calls.spot
	var f: Vector3 = van.global_basis.z
	cam.global_position = at - f * (15.0 if what == "rywal" else 8.0) + van.global_basis.x * (-4.5 if what != "rywal" else 8.0) + Vector3.UP * 4.5
	cam.look_at(at + f * 6.0 + Vector3.UP)
	cam.make_current()
	for k in 3:
		await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(args[1])
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args[1], what])
	cam.queue_free()


func _loose_item(kind: String) -> Grabbable:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var it: Dictionary = ItemCatalog.roll_item(kind, rng, [])
	var item := (load("res://scenes/items/grabbable.tscn") as PackedScene).instantiate() as Grabbable
	item.model = load(ItemCatalog.model_path(it["model"]))
	item.mass = 60.0
	item.value = 1000.0
	item.model_scale = ItemCatalog.model_scale(it["model"])
	var odd := ItemQuirk.new()
	odd.name = "Quirk"
	odd.kind = ItemCatalog.quirk(kind)
	gen.add_child(item)
	item.add_child(odd)
	return item


# --- Pomocnicze -------------------------------------------------------------------------------------------

func _drive_for(t: float, gas: float, keep: Vector3 = Vector3.ZERO) -> void:
	for i in maxi(roundi(t * 60.0), 1):
		van.net_seats[0] = 2
		var steer: float = 0.0
		if keep != Vector3.ZERO:
			steer = clampf(van.global_basis.z.signed_angle_to(keep, Vector3.UP) * 2.0, -1.0, 1.0)
		van._server_set_input(2, gas, steer, gas == 0.0 and van.linear_velocity.length() < 2.0)
		await get_tree().physics_frame


func _place(at: Vector3, dir: Vector3) -> void:
	at.y = 0.0
	var a: Vector3 = gen.on_ground(at - dir * 1.6)
	var f: Vector3 = (gen.on_ground(at + dir * 1.6) - a).normalized()
	var x: Vector3 = Vector3.UP.cross(f).normalized()
	van.global_transform = Transform3D(Basis(x, f.cross(x).normalized(), f), gen.on_ground(at) + Vector3(0, 0.55, 0))
	van.linear_velocity = Vector3.ZERO
	van.angular_velocity = Vector3.ZERO
	van.reset_physics_interpolation()


## Najdłuższa prosta i płaska ulica: [początek, kierunek].
func _straight() -> Array:
	var best: Array = []
	var longest: int = 0
	for m: Vector2i in gen._road_mask:
		var n: int = 0
		while gen._road_mask.has(m + Vector2i(n, 0)) and gen.terrain.is_flat(m + Vector2i(n, 0)) and not gen.curves.at.has(m + Vector2i(n, 0)):
			n += 1
		if n > longest:
			longest = n
			best = [gen._center(m) + Vector3(0, 0, 1.4), Vector3(1, 0, 0)]
	print("  prosta: %d m" % (longest * 9))
	return best


## Punkt na prawym pasie przy `p` i kierunek jazdy, przy którym `p` jest po prawej; [] gdy nie ma takiej ulicy.
func _road_by(p: Vector3, far: float = 9.0) -> Array:
	for d: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var right: Vector3 = d.cross(Vector3.UP)
		for k: float in [3.5, 5.0, 6.5, 8.0]:
			if k > far:
				break
			var at: Vector3 = p - right * k
			var m: Vector2i = Vector2i(roundi((at.x - gen._center(Vector2i.ZERO).x) / 9.0), roundi((at.z - gen._center(Vector2i.ZERO).z) / 9.0))
			var ahead: Vector2i = m + Vector2i(roundi(d.x), roundi(d.z))
			if gen._road_mask.has(m) and gen._road_mask.has(ahead) and gen._road_mask.has(m * 2 - ahead) and gen.terrain.is_flat(m) and not gen.curves.at.has(m) \
					and gen.terrain.is_flat(ahead) and gen.terrain.is_flat(m * 2 - ahead):
				return [at, d]
	return []


func _dummy_car(at: Vector3, dir: Vector3) -> TrafficCar:
	var traffic := gen.get_node("Traffic") as TrafficManager
	for id: int in traffic.cars.keys():
		traffic._despawn(id)
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	traffic._create(-7, 0, 0, Transform3D(Basis.looking_at(-dir, Vector3.UP), at))
	var car: TrafficCar = traffic.cars[-7]
	car.process_mode = Node.PROCESS_MODE_DISABLED
	return car


func _ok(text: String, good: bool) -> void:
	bad += 0 if good else 1
	print("%s %s" % ["OK  " if good else "ŹLE ", text])
