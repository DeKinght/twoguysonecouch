extends "res://tools/preview/traffic_jam_check.gd"
## Roboty drogowe: auta omijają zastawiony pas i nie skręcają w zamkniętą drogę, ekipa robi, gada i odpoczywa, van taranuje pachołki,
## a młody zbiera je z powrotem; losowanie pilnuje limitu miejsc.
## godot --headless --path . --fixed-fps 60 res://tools/preview/roboty_check.tscn -- auta|ekipa|spokoj|taran|losy|kradziez [ziarno] [rodzaj…]

var gen: WorldGenerator
var tm: TrafficManager
var works: RoadWorks
var me: Player
var drive: DriveStyle


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	gen = WorldGenerator.new()
	gen.name = "World"
	for offer: Dictionary in JobBoard.generate(1):
		if gen.job.is_empty() and not offer["scrap"]:
			gen.job = JobCatalog.for_crew(offer, 1)
	add_child(gen)
	gen.generate(int(args[1]) if args.size() > 1 else 1)
	var session := JobSession.new()
	session.name = "Job"
	session.setup(gen.job, gen.destination_house, [] as Array[Grabbable])
	drive = DriveStyle.new()
	drive.name = "Drive"
	session.add_child(drive)
	gen.add_child(session)
	me = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	me.name = "1"
	add_child(me)
	me.set_physics_process(false)
	tm = gen.get_node("Traffic")
	works = gen.get_node("RoadWorks")
	works.auto = false
	works.stops.auto = false
	await _wait(0.5)
	tm.set("_spawn_timer", INF)
	await call("_part_" + args[0])
	print("KONIEC, błędów: ", bad)
	get_tree().quit(mini(bad, 1))


func _clear_cars() -> void:
	for car: TrafficCar in tm.cars.values().filter(func(c: TrafficCar) -> bool: return not c.parked):
		tm.despawn(car.id)


func _open(kind: String, k: int = 0) -> RoadSite:
	var full: bool = RoadWorks.FULL.has(kind)
	var found: int = 0
	for m: Vector2i in works._full if full else works._half:
		if full and (works.run_of(m).is_empty() or not works._still_whole(works.run_of(m))) or works.near(gen._center(m), RoadWorks.APART) != null:
			continue
		if found == k:
			var st: Vector2i = works._step(m)
			return works.open(m, TrafficManager.dir_of(Vector3(st.x, 0, st.y)), kind)
		found += 1
	return null


func _drive_through(s: RoadSite, same: bool, back: float) -> TrafficCar:
	var way: Vector3 = s._forward() * (1.0 if same else -1.0)
	var d: int = TrafficManager.dir_of(way)
	var start: Vector2i = s.module
	for q in int(back / 12.0):
		start -= WorldGenerator.DIRS[d]
	var leg: Dictionary = tm.make_leg(start, d, d)
	var car: TrafficCar = tm.spawn_named(NpcCars.names()[0], _at(tm, leg, 0.4), way)
	car.legs = [leg]
	car._plan()
	car._project()
	car.state = TrafficCar.DRIVE
	car.linear_velocity = way * 8.0
	return car


# --- Auta -------------------------------------------------------------------------------------------------

func _part_auta() -> void:
	for kind: String in RoadWorks.HALF:
		var s: RoadSite = _open(kind)
		me.global_position = s.at(6.5, 0.0, 1.2)
		await _wait(1.0)
		_check("%s: auto robocze i dwóch drogowców na miejscu" % kind, s._truck() != null and s._ped(0) != null and s._ped(1) != null)
		for same: bool in [true, false]:
			_clear_cars()
			var car: TrafficCar = _drive_through(s, same, 24.0)
			var from: Vector3 = car.global_position
			var t: float = 0.0
			while t < 45.0 and is_instance_valid(car) and from.distance_to(car.global_position) < 42.0:
				await _wait(0.25)
				t += 0.25
			_check("%s, pas %s: auto przejechało po %.0f s, staranowane rzeczy: %d" % [kind, "zastawiony" if same else "wolny", t, s.props._knocked.size()],
					t < 45.0 and s.props._knocked.is_empty())
		_check("%s: drogowcy stoją cali" % kind, s._ped(0).is_standing() and s._ped(1).is_standing())
		works.close(s.n)
		_check("%s: po zamknięciu nie ma ludzi, auta i przeszkody" % kind, s._ped(0) == null and s._ped(1) == null and s._truck() == null and tm.blocks.is_empty())
		await _wait(1.0)
	var whole: Dictionary = tm._mask.duplicate()
	var f: RoadSite = _open("mlot")
	var run: Array = tm._closed.keys()
	_check("zamknięta droga zniknęła z siatki ruchu", not tm._mask.has(f.module) and tm._closed.has(f.module))
	var bad_exit: int = 0
	for m: Vector2i in tm._mask:
		for d: int in WorldGenerator.DIRS:
			if int(tm._mask[m]) & d and whole.has(m + WorldGenerator.DIRS[d]) and not tm._mask.has(m + WorldGenerator.DIRS[d]):
				bad_exit += 1
	_check("żaden wyjazd nie prowadzi w zamknięty kawałek (%d modułów drogi)" % run.size(), bad_exit == 0 and whole.size() - tm._mask.size() == run.size())
	# Zwykły ruch przy zamkniętej drodze: nikt tam nie wjeżdża.
	_clear_cars()
	me.global_position = f.at(0.0, 20.0, 3.0)
	tm.set("_spawn_timer", 0.0)
	var inside: int = 0
	var most: int = 0
	for k in 80:
		await _wait(0.25)
		var moving: int = 0
		for car: TrafficCar in tm.cars.values():
			if not car.parked:
				moving += 1
				inside += int(tm._closed.has(Vector2i(roundi(tm.nearest_road(car.global_position).x), tm.nearest_road(car.global_position).y)))
				inside += int(RoadWorks._flat(car.global_position, f.frame.origin) < 8.0)
		most = maxi(most, moving)
	_check("ruch obok trwa (%d aut), w zamkniętą drogę nikt nie wjechał (%d)" % [most, inside], most > 0 and inside == 0)
	works.close(f.n)
	_check("po robotach droga wraca do ruchu, siatka taka jak przedtem", tm._mask == whole and tm._closed.is_empty())


# --- Ekipa ------------------------------------------------------------------------------------------------

func _part_ekipa() -> void:
	_clear_cars()
	var only: PackedStringArray = OS.get_cmdline_user_args().slice(2)
	for kind: String in RoadWorks.HALF + RoadWorks.FULL if only.is_empty() else Array(only):
		var s: RoadSite = _open(kind)
		me.global_position = s.at(5.6, -3.0, 1.0)
		var acts: Dictionary = {}
		var said: Dictionary = {}
		var phases: Dictionary = {}
		var far: float = 0.0
		var off: int = 0
		for k in 70 * 4:
			await _wait(0.25)
			phases[s.phase] = true
			for who in 2:
				var ped: Pedestrian = s._ped(who)
				acts["%d:%s" % [who, s.acts[who]]] = true
				if ped == null:
					off += int(k > 4)          # przychodzą do pół sekundy po graczu
					continue
				if k > 20 and ped.is_standing():
					far = maxf(far, RoadSite._far(ped, s.frame.origin))
			if not s._said.is_empty():
				said[s._said[-1]] = true
		_check("%s: fazy %s, gesty %s" % [kind, phases.keys(), acts.keys()], acts.has("1:" + RoadSite.TOOLS[kind]) and phases.size() >= 2 and acts.keys().any(func(a: String) -> bool: return a.begins_with("0:") and a.length() > 2))
		_check("%s: rozmowy (%d): %s" % [kind, said.size(), said.keys()], said.size() >= 3)
		_check("%s: pilnują budowy (najdalej %.1f m), nikogo nie brakuje (%d)" % [kind, far, off], far < 9.0 and off == 0)
		if kind == "pasy":
			_check("pasy: namalowane %.1f m" % s.fill, s.fill > 1.5)
		works.close(s.n)
		await _wait(0.7)


# --- Staranowanie ------------------------------------------------------------------------------------------

func _part_taran() -> void:
	var van := (load("res://scenes/vehicles/van.tscn") as PackedScene).instantiate() as Van
	gen.add_child(van)
	for kind: String in ["dziura", "studzienka", "rura"]:
		_clear_cars()
		var s: RoadSite = _open(kind)
		me.global_position = s.at(7.5, 2.0, 1.0)
		await _wait(3.0)
		s._cool.clear()
		var before: int = drive.points
		var way: Vector3 = s._forward()
		van.global_transform = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), s.at(1.3, -22.0, 0.9))
		van.net_seats[Van.SEAT_DRIVER] = 2
		var down: int = 0
		var hop: float = 0.0
		for k in 150:
			if k < 100:
				van.linear_velocity = way * 11.0 + Vector3.UP * van.linear_velocity.y
				van.angular_velocity = Vector3.ZERO
			await get_tree().physics_frame
			hop = maxf(hop, van.linear_velocity.y)
			for who in 2:
				if s._ped(who) != null and s._ped(who).is_down():
					down |= 1 << who
		van.net_seats[Van.SEAT_DRIVER] = 0
		van.global_position = s.at(1.3, 60.0, 1.0)
		van.linear_velocity = Vector3.ZERO
		await _wait(1.0)
		var n: int = s.props._knocked.size()
		_check("%s: van rozwalił %d rzeczy, przewrócił %d, podskok %.1f m/s, pkt +%d, rozmowa: %s" % [kind, n, down, hop, drive.points - before, s._said[-1] if not s._said.is_empty() else "-"],
				n >= 4 and drive.points > before and not s._said.is_empty())
		var carried: int = 0
		var t: float = 0.0
		while t < 75.0:
			await _wait(0.25)
			t += 0.25
			carried = maxi(carried, int(s._fix.get("stage", 0)))
			if s.phase != "fix" and t > 15.0 and s._to_fix().is_empty():
				break
		var left: Array = []
		for i: int in s.props._knocked:
			left.append(s.props._name_of(i) if s.props.has_method("_name_of") else i)
		_check("%s: po %.0f s młody pozbierał %d z %d (niósł: %s), zostało %s" % [kind, t, n - left.size(), n, carried == 1, left], carried == 1 and left.size() < n)
		_check("%s: obaj znowu na nogach" % kind, s._ped(0) != null and s._ped(1) != null and s._ped(0).is_standing() and s._ped(1).is_standing())
		works.close(s.n)
		_check("%s: nic nie zostało po robotach" % kind, s.props._knocked.is_empty())
		await _wait(0.7)


# --- Losowanie --------------------------------------------------------------------------------------------

func _part_losy() -> void:
	me.global_position = Vector3(WorldGenerator.HQ_CENTER.x, 2.0, WorldGenerator.HQ_CENTER.y)
	works.auto = true
	print("miejsc: pas %d, cała droga %d, po drodze %d" % [works._half.size(), works._full.size(), works._way.size()])
	var most: int = 0
	var kinds: Dictionary = {}
	var opened: Dictionary = {}
	for k in 160:
		works._t = 0.0
		works._wait = 0.0
		await _wait(0.1)
		most = maxi(most, works.sites.size())
		for s: RoadSite in works.sites.values():
			kinds[s.kind] = true
			opened[s.n] = s.module
			if k % 12 == 11 and s.n == works.sites.keys().min():
				s.life = 0.0
	_check("nigdy więcej niż %d naraz (było %d), otwarto %d, rodzaje %s" % [RoadWorks.MAX, most, opened.size(), kinds.keys()], most <= RoadWorks.MAX and most >= RoadWorks.MAX - 1 and opened.size() > 8 and kinds.size() >= 4)
	var near_house: int = 0
	for m: Vector2i in opened.values():
		for h: Node3D in [gen.pickup_house, gen.destination_house, gen.second_house]:
			near_house += int(h != null and RoadWorks._flat(h.global_position, gen._center(m)) < RoadWorks.FROM_HOUSE)
	_check("z dala od domów ze zlecenia", near_house == 0)
	for n: int in works.sites.keys():
		works.close(n)
	_check("po zamknięciu siatka ruchu cała", tm._closed.is_empty() and tm.blocks.is_empty())


# --- Kradzież auta, noc, koszt ------------------------------------------------------------------------------

func _part_kradziez() -> void:
	_clear_cars()
	var s: RoadSite = _open("dziura")
	me.global_position = s.at(5.6, -2.0, 1.0)
	await _wait(3.0)
	_check("auto robocze ma koguta", s._truck() != null and s._truck().has_node("Kogut"))
	var car: TrafficCar = s._truck()
	var t: Transform3D = car.global_transform
	var model: int = car.model_index
	var paint: int = car.paint
	tm._despawn(s.truck_id)
	var mine: StolenCar = tm._add_stolen(s.truck_id, model, paint, t)
	get_tree().call_group("theft_watch", "on_car_theft", t.origin, 1)
	await _wait(1.5)
	_check("po kradzieży: kogut jedzie z autem, rozmowa „%s”" % s._said[-1], mine.has_node("Kogut") and s._lost and RoadLines.TALKS["truck_gone"].any(func(c: Array) -> bool: return c[0][1] == s._said[-1]))
	mine.global_position = s.at(40.0, 0.0, 1.0)
	await _wait(1.0)
	_check("drugiego auta nie dostają", s._truck() == null)
	# Koszt: te same pół miasta z ekipą obok i bez niej.
	var with_it: float = await _cost()
	var ids: Array = [s.hands[0].id, s.hands[1].id]
	Night.active = true
	await _wait(1.0)
	_check("w nocy nikt nie pracuje: rozchodzą się jak zwykli przechodnie", s._ped(0) == null and s._ped(1) == null and not (works.peds.peds.has(ids[0]) and works.peds.peds[ids[0]].works))
	Night.active = false
	works.close(s.n)
	for id: int in ids:
		if works.peds.peds.has(id):
			works.peds.despawn(id)
	await _wait(1.0)
	var without: float = await _cost()
	print("koszt robót przy graczu: %.2f ms na klatkę (z %.2f, bez %.2f)" % [with_it - without, with_it, without])


func _cost() -> float:
	var t: int = Time.get_ticks_usec()
	for i in 360:
		await get_tree().physics_frame
	return (Time.get_ticks_usec() - t) / 360000.0


# --- Spokój ------------------------------------------------------------------------------------------------

## Stojąc i gadając, nie telepią się na boki: ani twarzą do siebie na przerwie, ani gdy gracz stoi tuż obok, ani gdy obok jadą auta.
func _part_spokoj() -> void:
	var kinds: Array = OS.get_cmdline_user_args().slice(2)
	for kind: String in kinds if not kinds.is_empty() else ["dziura", "pasy", "studzienka", "rura", "mlot"]:
		_clear_cars()
		var s: RoadSite = _open(kind)
		if s == null:
			print("  - ", kind, ": nie ma miejsca na tym ziarnie")
			continue
		me.global_position = s.at(-9.0, 14.0, 0.2)
		await _wait(12.0)
		for ph: String in ["break", "work"]:
			s.phase = ph
			s._phase_t = INF
			me.global_position = s.at(-9.0, 14.0, 0.2)
			await _wait(6.0)
			await _calm_for(s, "%s, %s, sami" % [kind, ph], -1)
			for who in 2:
				await _calm_for(s, "%s, %s, gracz obok %s" % [kind, ph, ["szefa", "młodego"][who]], who)
			me.global_position = s.at(-9.0, 14.0, 0.2)
			if RoadWorks.HALF.has(kind):
				_drive_through(s, false, 24.0)
				await _calm_for(s, "%s, %s, auto przejeżdża" % [kind, ph], -1)
				_clear_cars()
		works.close(works.sites.find_key(s))
		await _wait(0.5)


func _calm_for(s: RoadSite, what: String, beside: int) -> void:
	if beside >= 0 and s._ped(beside) != null:
		var t: Pedestrian = s._ped(beside)
		me.global_position = t.global_position + t.facing().rotated(Vector3.UP, 0.5) * 1.1 + Vector3.UP * 0.1
		await _wait(1.5)
	var was: Array = [0.0, 0.0]
	var way: Array = [0.0, 0.0]
	var flips: Array = [0, 0]
	var turned: Array = [0.0, 0.0]
	for f in 240:
		await get_tree().physics_frame
		for w in 2:
			var p: Pedestrian = s._ped(w)
			if p == null or not p.is_standing():
				continue
			var d: float = wrapf(p.global_rotation.y - float(was[w]), -PI, PI)
			was[w] = p.global_rotation.y
			if f == 0 or absf(d) < 0.002:
				continue
			turned[w] += absf(d)
			if d * float(way[w]) < 0.0:
				flips[w] += 1
			way[w] = d
	_check("%s: szef obrócił się o %d st. (zmian strony %d), młody o %d st. (%d)" % [what, rad_to_deg(turned[0]), flips[0], rad_to_deg(turned[1]), flips[1]],
			maxi(flips[0], flips[1]) <= 5 and maxf(turned[0], turned[1]) < TAU)
