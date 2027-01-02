extends "res://tools/preview/traffic_jam_check.gd"
## Kontrola drogowa i gliniarz na patrolu.
## scena - cały przebieg: podchodzi, gada, bierze w łapę, oba auta odjeżdżają; auta - ruch mija kontrolę z obu stron;
## ucieczka - gliniarz leży, kierowca korzysta z okazji; radiowoz - ktoś kradnie radiowóz; losy - losowanie miejsc;
## patrol - zwykły gliniarz: czepia się, mandat, łapówka, przeprosiny, obelga i od razu pałka.
## godot --headless --path . --audio-driver Dummy --fixed-fps 60 res://tools/preview/kontrola_check.tscn -- <część> [ziarno] [scena…]

var gen: WorldGenerator
var tm: TrafficManager
var pm: PedestrianManager
var stops: TrafficStops
var me: Player


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	Company.save_path = "user://test_kontrola_%s.cfg" % args[0]
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()
	Company.career = false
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
	gen.add_child(session)
	me = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	me.name = "1"
	add_child(me)
	Net.players[1] = me
	me.set_physics_process(false)
	tm = gen.get_node("Traffic")
	pm = gen.get_node("Pedestrians")
	stops = gen.get_node("TrafficStops")
	stops.auto = false
	(gen.get_node("RoadWorks") as RoadWorks).auto = false
	await _wait(0.5)
	tm.set("_spawn_timer", INF)
	await call("_part_" + args[0])
	print("KONIEC, błędów: ", bad)
	get_tree().quit(mini(bad, 1))


func _clear() -> void:
	for car: TrafficCar in tm.cars.values().filter(func(c: TrafficCar) -> bool: return not c.parked):
		tm.despawn(car.id)


func _open(scene: String, k: int = 0) -> TrafficStop:
	var found: int = 0
	for m: Vector2i in stops.works._half:
		for s: float in [1.0, -1.0]:
			var st: Vector2i = stops.works._step(m)
			var head: int = TrafficManager.dir_of(Vector3(st.x, 0, st.y) * s)
			if stops.near(gen._center(m), 60.0) != null or not stops.room(m, head):
				continue
			if found == k:
				return stops.open(m, head, scene)
			found += 1
	return null


func _said(s: TrafficStop) -> String:
	var b: ClientBubble = pm.social._bubbles.get(s.cop_id)
	return b._text.text if b != null and not b.is_done() else ""


func _stand(p: Vector3) -> void:
	me.global_position = p + Vector3.UP * 0.1
	me.velocity = Vector3.ZERO


# --- Cały przebieg ------------------------------------------------------------------------------------------

func _part_scena() -> void:
	var only: PackedStringArray = OS.get_cmdline_user_args().slice(2)
	var free: int = tm._kept_count
	for scene: String in StopLines.STOPS.keys() if only.is_empty() else Array(only):
		_clear()
		var s: TrafficStop = _open(scene)
		_stand(s.at(7.0, 3.0))
		await _wait(1.2)
		var patrol: TrafficCar = tm.cars.get(s.patrol_id)
		var civil: TrafficCar = tm.cars.get(s.civil_id)
		var cop: Pedestrian = s._cop()
		_check("%s: radiowóz na światłach, zatrzymane auto i gliniarz" % scene, patrol != null and NpcCars.is_police(patrol.model_scene) and patrol.has_node("Swiatla")
				and civil != null and cop != null and cop.cop != null)
		var local: Vector3 = s.frame.affine_inverse() * patrol.global_position
		var tilt: float = rad_to_deg(patrol.global_basis.y.angle_to(Vector3.UP))
		_check("%s: radiowóz stoi w połowie na chodniku (oś %.2f m od środka jezdni, przechył %.1f°)" % [scene, local.x, tilt], absf(local.x - TrafficStop.PATROL.x) < 0.35 and tilt < 8.0)
		_check("%s: zatrzymanego auta nie da się ukraść" % scene, civil.occupied and not patrol.occupied)
		var lines: Array = []
		var gests: Dictionary = {}
		var t: float = 0.0
		var window: float = 99.0
		var civil_from: Vector3 = civil.global_position
		while s.phase != "done" and t < 150.0:
			await _wait(0.1)
			t += 0.1
			if is_instance_valid(cop):
				gests[cop.gesture] = true
				if s.phase == "talk" and s._there and s._path.size() == 1:
					window = minf(window, TrafficStop._flat(cop.global_position, civil.global_position))
			var now: String = _said(s)
			if now != "" and (lines.is_empty() or lines[-1] != now):
				lines.append(now)
		var say: int = (StopLines.STOPS[scene]["say"] as Array).filter(func(x: Array) -> bool: return x.size() == 3).size()
		_check("%s: cała rozmowa w %.0f s, kwestii %d z %d, przy oknie %.2f m od osi auta" % [scene, t, lines.size(), say + 2, window], t < 150.0 and lines.size() >= say + 2 and window < 1.5)
		_check("%s: wziął w łapę, gesty: %s" % [scene, gests.keys()], gests.has("take"))
		await _wait(7.0)
		_check("%s: oba auta odjechały (%s, %s)" % [scene, _gone(civil, civil_from), _gone(patrol, s._spot(TrafficStop.PATROL))], _gone(civil, civil_from) != "stoi" and _gone(patrol, s._spot(TrafficStop.PATROL)) != "stoi")
		_check("%s: nic nie zostało (przeszkody %d, auta pod opieką %d)" % [scene, tm.blocks.size(), tm._kept_count - free], tm.blocks.is_empty() and tm._kept_count == free and s.life <= 0.0 and stops._may_end(s))
		stops.close(s.n)


func _gone(car: Variant, from: Vector3) -> String:
	if not is_instance_valid(car):
		return "zniknęło w ruchu"
	var d: float = (car as TrafficCar).global_position.distance_to(from)
	return "%.0f m dalej" % d if d > 8.0 else "stoi"


# --- Ruch uliczny ---------------------------------------------------------------------------------------------

func _part_auta() -> void:
	var s: TrafficStop = _open("speed")
	_stand(s.at(8.0, 0.0))
	await _wait(1.0)
	for same: bool in [true, false, true]:
		_clear()
		var way: Vector3 = s._forward() * (1.0 if same else -1.0)
		var d: int = TrafficManager.dir_of(way)
		var start: Vector2i = s.module
		for q in 2:
			start -= WorldGenerator.DIRS[d]
		var leg: Dictionary = tm.make_leg(start, d, d)
		var car: TrafficCar = tm.spawn_named("sedan", _at(tm, leg, 0.4), way)
		car.legs = [leg]
		car._plan()
		car._project()
		car.linear_velocity = way * 8.0
		var from: Vector3 = car.global_position
		var t: float = 0.0
		while t < 45.0 and is_instance_valid(car) and from.distance_to(car.global_position) < 42.0:
			await _wait(0.25)
			t += 0.25
		_check("auto na pasie %s przejechało obok po %.0f s" % ["kontroli" if same else "wolnym", t], t < 45.0)
		_check("gliniarz stoi cały, auta nietknięte", s._cop() != null and s._cop().is_standing() and s.civil_id != 0 and s.phase in ["wait", "talk"])
	stops.close(s.n)


# --- Wtrącanie się ---------------------------------------------------------------------------------------------

func _part_ucieczka() -> void:
	var s: TrafficStop = _open("belt")
	_stand(s.at(7.0, 3.0))
	await _until_step(s, 3)
	var civil: TrafficCar = tm.cars.get(s.civil_id)
	var from: Vector3 = civil.global_position
	var cop: Pedestrian = s._cop()
	pm.knock(cop, s._forward() * -2.6 + Vector3.UP * 0.8, 1.0, false, "gracz", 1)
	await _wait(0.6)
	_check("gliniarz leży", cop.is_down())
	await _wait(4.0)
	_check("kierowca skorzystał z okazji i odjechał (%s)" % _gone(civil, from), s.civil_id == 0 and _gone(civil, from) != "stoi")
	var t: float = 0.0
	var gone: bool = false
	while s.phase != "done" and t < 60.0:
		await _wait(0.1)
		t += 0.1
		for l: String in StopLines.TALK["gone"]:
			gone = gone or _said(s) == l or _said(s) == Lang.t(l)
	_check("wstał, powiedział, co o tym myśli, i wrócił do radiowozu (%.0f s)" % t, gone and t < 60.0)
	await _wait(6.0)
	_check("radiowóz też odjechał", s.patrol_id == 0 and s.life <= 0.0)
	stops.close(s.n)
	# Obelga w trakcie kontroli: rzuca rozmowę i goni gracza.
	s = _open("pine", 2)
	_stand(s.at(-0.6, 2.4))
	await _until_step(s, 2)
	cop = s._cop()
	pm.social._server_talk(1, cop.id, "insult")
	await _wait(0.3)
	_check("po obeldze od razu rusza z pałką (%s, tryb %d)" % [cop.gesture, pm.social.mind(cop).mode], pm.social.mind(cop).mode == PedSocial.CHASE and cop.gesture in ["baton", "swat"])
	await _wait(1.0)
	_check("kierowca ucieka", s.civil_id == 0)
	stops.close(s.n)


func _until_step(s: TrafficStop, step: int) -> void:
	var t: float = 0.0
	while s.step < step and t < 60.0:
		await _wait(0.1)
		t += 0.1


func _part_radiowoz() -> void:
	var s: TrafficStop = _open("quota")
	_stand(s.at(1.2, -3.0))
	await _until_step(s, 2)
	var id: int = s.patrol_id
	get_tree().call_group("theft_watch", "on_car_theft", tm.cars[id].global_position, 1)      # alarm przy zamku
	await _wait(0.2)
	_check("za majstrowanie przy radiowozie pałka", pm.social.mind(s._cop()).mode == PedSocial.CHASE and s._cop().gesture in ["baton", "swat"])
	pm.social._finish(s._cop(), pm.social.mind(s._cop()))
	await _wait(0.3)
	tm._despawn(id)
	var car: StolenCar = tm._add_stolen(id, NpcCars.names().find("policja"), 0, Transform3D(Basis.IDENTITY, s.at(-1.4, -12.0, 0.2)))
	get_tree().call_group("theft_watch", "on_car_theft", s._spot(TrafficStop.PATROL), 1)
	var heard: bool = false
	for k in 200:
		await _wait(0.1)
		if heard and s.cop_id == 0:
			break
		for l: String in StopLines.TALK["car"]:
			heard = heard or _said(s) == l or _said(s) == Lang.t(l)
	_check("gliniarz drze się o radiowóz", heard)
	_check("światła dalej migają na skradzionym", car.has_node("Swiatla"))
	_check("kierowca odjechał, gliniarz został zwykłym przechodniem", s.civil_id == 0 and s.cop_id == 0)
	await _wait(1.0)
	_check("kontrola zamknięta (koniec %.0f)" % s.life, s.life <= 0.0 and stops._may_end(s))


func _part_losy() -> void:
	_stand(Vector3(0, 60, 0))
	stops._wait = 0.0
	for k in 60:
		if stops.sites.size() < TrafficStops.MAX:
			stops._open_random()
	_check("kontroli naraz: %d" % stops.sites.size(), stops.sites.size() >= 2 and stops.sites.size() <= TrafficStops.MAX)
	var works: RoadWorks = stops.works
	for k in 200:
		if works.sites.size() < RoadWorks.MAX:
			works._open_random()
	var least: float = 999.0
	for s: TrafficStop in stops.sites.values():
		for r: RoadSite in works.sites.values():
			least = minf(least, RoadWorks._flat(s.frame.origin, r.frame.origin))
		for o: TrafficStop in stops.sites.values():
			if o != s:
				least = minf(least, RoadWorks._flat(s.frame.origin, o.frame.origin))
		_check("kontrola %d ma miejsce na chodniku" % s.n, stops.room(s.module, TrafficManager.dir_of(s._forward())))
	_check("robót %d, najbliżej siebie %.0f m" % [works.sites.size(), least], least >= TrafficStops.APART)
	var fit: int = 0
	for m: Vector2i in works._half:
		var st: Vector2i = works._step(m)
		fit += int(stops.room(m, TrafficManager.dir_of(Vector3(st.x, 0, st.y))) or stops.room(m, TrafficManager.dir_of(-Vector3(st.x, 0, st.y))))
	_check("ulic, na których się mieści: %d z %d" % [fit, works._half.size()], fit > works._half.size() * 0.5)
	var seen: Dictionary = {}
	for k in StopLines.STOPS.size():
		seen[stops.pick_scene()] = true
	_check("scenki nie powtarzają się, póki nie było wszystkich (%d)" % seen.size(), seen.size() == StopLines.STOPS.size())


# --- Gliniarz na patrolu ------------------------------------------------------------------------------------------

func _patrol(at: Vector3) -> Pedestrian:
	while Pedestrian.variant_for(pm._next_id) != ClientLines.GLINIARZ:
		pm._next_id += 1
	var id: int = pm._next_id
	pm._next_id += 1
	var ped: Pedestrian = pm._create(id, at, 0.0)
	ped._ground_y = ped.ground_at(at + Vector3.UP * 0.5)
	ped.node_b = pm.graph.nearest(at, 60.0)
	ped.node_a = (pm.graph.adj[ped.node_b] as Array)[0]
	ped.node_c = ped.pick_next(-1, ped.node_b)
	ped.speed_base = Pedestrian.WALK_SPEED * ped.pace()
	ped.awaited = true          # nie znika, chociaż nikt nie patrzy
	return ped


func _part_patrol() -> void:
	await _wait(1.0)
	for ped: Pedestrian in pm.peds.values():
		pm._despawn(ped.id)
	pm.set("_spawn_timer", INF)
	var social: PedSocial = pm.social
	var f: Transform3D = stops.frame_of(stops.works._half[3], WorldGenerator.N)
	var at: Vector3 = f * Vector3(3.6, 0.1, 0.0)
	_stand(at + Vector3(0, 0, 3))
	var ped: Pedestrian = _patrol(at)
	await _wait(0.5)
	var m: PedSocial.Mind = social.mind(ped)
	var heard: Array = []
	var line := func() -> String:
		var b: ClientBubble = social._bubbles.get(ped.id)
		return b._text.text if b != null else ""
	var start := func() -> void:
		social._finish(ped, m)
		m.anger = 0.0
		m.rest = 0.0
		social._cop_t = 0.0
		social._cop_paid = 0.0
		ped.global_position = at
		_stand(at + ped.facing() * 1.3)
		social._nitpick(ped, m, 1, "walk", "")
	# Mandat za ignorowanie.
	Company.money = 500
	start.call()
	await _wait(0.5)
	heard.append(line.call())
	_check("czepia się: %s" % heard[0], m.mode == PedSocial.TALK and m.ticket == "walk" and heard[0] != "")
	await _wait(28.0)
	_check("zignorowany wystawia mandat (kasa %d)" % Company.money, Company.money == 500 - PedSocial.FINE)
	# Łapówka.
	Company.money = 500
	start.call()
	await _wait(9.0)
	social._server_talk(1, ped.id, "bribe")
	await _wait(1.6)
	_check("łapówka: kasa %d, gest %s, spokój na %.0f s" % [Company.money, ped.gesture, social._cop_paid], Company.money == 500 - PedSocial.COP_BRIBE and ped.gesture == "bribe" and social._cop_paid > 200.0)
	await _wait(12.0)
	_check("po łapówce mandatu nie ma (kasa %d)" % Company.money, Company.money == 500 - PedSocial.COP_BRIBE)
	# Przeprosiny: czasem działają, czasem nie.
	var let_off: int = 0
	for k in 24:
		start.call()
		await _wait(0.1)
		m.rest = 0.0
		social._mercy(ped, m, 1, "sorry")
		let_off += int(m.ticket == "")
	_check("przeprosiny pomagają czasem (%d z 24)" % let_off, let_off > 1 and let_off < 18)
	# Pusta kasa.
	Company.money = 3
	start.call()
	await _wait(8.0)
	social._server_talk(1, ped.id, "bribe")
	await _wait(0.3)
	_check("pusta kasa: nic nie bierze (%d)" % Company.money, Company.money == 3)
	# Obelga: bez dyskusji.
	Company.money = 500
	start.call()
	social._finish(ped, m)
	m.ticket = ""
	m.rest = 0.0
	me.set_physics_process(true)
	_stand(at + ped.facing() * 2.2)
	social._server_talk(1, ped.id, "insult")
	await _wait(0.2)
	_check("po obeldze od razu goni z pałką (tryb %d, %s)" % [m.mode, ped.gesture], m.mode == PedSocial.CHASE and ped.gesture == "baton")
	var t: float = 0.0
	while not me.is_down() and t < 6.0:
		await _wait(0.05)
		t += 0.05
	_check("gracz leży po %.1f s" % t, me.is_down())
	await _wait(1.0)
	_check("i coś do tego dodaje: %s" % line.call(), line.call() != "")
	# Rozkład gliniarzy na mieście.
	var cops: int = 0
	for id in range(5000, 9000):
		cops += int(Pedestrian.variant_for(id) == ClientLines.GLINIARZ)
	_check("gliniarzy wśród przechodniów: %.1f%%" % (cops / 40.0), cops > 60 and cops < 260)
	_check("nigdy nie jest klientem", float(Pedestrian.VARIANTS[ClientLines.GLINIARZ]["client_share"]) == 0.0)
