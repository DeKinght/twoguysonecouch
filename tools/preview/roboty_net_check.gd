extends Node
## Roboty drogowe przez sieć (dwa procesy, prawdziwe zlecenie): te same miejsca i pachołki u obu, także te otwarte, zanim gość miał miasto,
## ekipa z narzędziami, auto z kogutem, gość bierze pachołek, młody zbiera resztę, gość wpada do studzienki, koniec robót.
## godot --headless --path . --audio-driver Dummy res://tools/preview/roboty_net_check.tscn -- host|join <port>

var bad: int = 0
var host: bool
var told: Dictionary = {}
var works: RoadWorks


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "RobotyNet"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	Company.save_path = "user://test_roboty_net_%s.cfg" % a[0]
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()
	Company.career = false
	Company._roll_shop()
	if host:
		Net.host_game(int(a[1]))
		await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 30.0)
		await _sec(0.5)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
	else:
		await _sec(4.0)
		Net.join_game("127.0.0.1", int(a[1]))
	await _until(func() -> bool: return Net.players.size() == 2, 40.0)
	if host:
		var pc: JobComputer = get_tree().current_scene.find_children("*", "JobComputer", true, false)[0]
		await _sec(1.0)
		pc.user_id = 1
		pc.crew_size = 2
		pc._broadcast(1, _offer(), 1, 4242)
	var t: int = Time.get_ticks_msec()
	while works == null and Time.get_ticks_msec() - t < 60000:
		await get_tree().physics_frame
		if Engine.get_physics_frames() % 20 == 0:
			var found: Array = get_tree().root.find_children("RoadWorks", "RoadWorks", true, false)
			works = found[0] if not found.is_empty() else null
	_check("miasto z robotami u obu", works != null)
	if works == null:
		_end()
		return
	await _together(1)
	await _city()
	_end()


func _city() -> void:
	# Miejsca wylosowane, zanim gość miał miasto.
	if host:
		await _until(func() -> bool: return works.sites.size() >= 1, 8.0)
		await _sec(1.5)
		works.auto = false
		await _sec(1.0)
		_tell.rpc("lista", _list())
	else:
		await _until(func() -> bool: return told.has("lista"), 20.0)
		await _sec(0.5)
	_check("te same roboty: %s" % [_list().map(func(r: Array) -> String: return r[1])], _same(_list(), told["lista"]) and not _list().is_empty())
	await _together(2)

	var s: RoadSite = await _site("dziura", 11)
	await _until(func() -> bool: return s._ped(0) != null and s._ped(1) != null and s._ped(1).road_tool != null and s._ped(1).road_tool._shown == "lopata", 15.0)
	_check("szef i młody z łopatą (%s)" % [s.acts], s._ped(0) != null and s._ped(1) != null and s._ped(1).road_tool != null and s._ped(1).road_tool._shown == "lopata"
			and s._ped(0)._v["name"] == "brygadzista" and s._ped(1)._v["name"] == "robotnik")
	var truck: Node3D = works.traffic.cars.get(s.truck_id)
	_check("auto robocze z kogutem", truck != null and truck.has_node("Kogut"))
	if host:
		_tell.rpc("gdzie", [s._ped(0).global_position, s._ped(1).global_position])
	await _until(func() -> bool: return told.has("gdzie"), 10.0)
	_check("stoją tam, gdzie u hosta (%.2f m, %.2f m)" % [s._ped(0).global_position.distance_to(told["gdzie"][0]), s._ped(1).global_position.distance_to(told["gdzie"][1])],
			s._ped(1).global_position.distance_to(told["gdzie"][1]) < 0.5)
	await _together(3)
	# Gość zabiera pachołek, auto rozrzuca trzy następne.
	var cones: Array = []
	for i in s.props.count():
		if "pacholek_drogowy" in s.props._type[i]:
			cones.append(i)
	if not host:
		Net.get_player(multiplayer.get_unique_id()).global_position = s.props._xf[cones[3]].origin + s.frame.basis.x * -0.9 + Vector3.UP * 0.1
		await _sec(0.4)
		s.props.request_take(cones[3])        # jak Grabber: najpierw rzecz staje się przedmiotem, potem zwykły chwyt
		await _until(func() -> bool: return s.props.item_of(cones[3]) != null, 4.0)
		s.props.item_of(cones[3]).request_begin_hold(Vector3.ZERO, s.props.item_of(cones[3]).global_position + Vector3.UP)   # bez okna Grabber puszcza (Settings.input_blocked)
	await _until(func() -> bool: return s.props.item_of(cones[3]) != null and s.props.item_of(cones[3]).holder_count > 0, 6.0)
	_check("gość trzyma pachołek", s.props.item_of(cones[3]) != null and s.props.item_of(cones[3]).holder_count > 0)
	await _together(4)
	if host:
		for k: int in [5, 6, 7]:
			WorldGenerator.tell_crew(s.props, &"_rpc_knock", [cones[k], s._forward() * 3.0 - s.frame.basis.x * 2.0 + Vector3.UP * 2.0, s.props._xf[cones[k]].origin])
			s.props.hit.emit(cones[k], null)
		s._fix_t = 3.0
	await _until(func() -> bool: return s.props.is_knocked(cones[6]), 6.0)
	_check("rozrzucone pachołki u obu", s.props.is_knocked(cones[5]) and s.props.is_knocked(cones[6]))
	var seen: Array = [false]
	await _until(func() -> bool:
		for k: int in [5, 6, 7]:
			seen[0] = seen[0] or s.props.item_of(cones[k]) != null and s.props.item_of(cones[k]).carrier == s._ped(1)
		return seen[0] and not [5, 6, 7].any(func(k: int) -> bool: return s.props.is_knocked(cones[k])), 50.0)
	_check("młody je niósł i poustawiał z powrotem", seen[0] and not [5, 6, 7].any(func(k: int) -> bool: return s.props.is_knocked(cones[k])))
	await _together(5)
	if host:
		works.close(s.n)
	await _until(func() -> bool: return works.sites.is_empty(), 5.0)
	await _sec(0.8)
	_check("koniec robót: puste miejsce", works.sites.is_empty() and works.get_child_count() == 0 and works.peds.peds.values().filter(func(p: Pedestrian) -> bool: return p.id >= RoadSite.IDS and p.id < TrafficStop.IDS).is_empty())
	await _together(6)

	s = await _site("studzienka", 12)
	await _until(func() -> bool: return s.acts[1] == "hatch" and s._ped(1) != null and s.frame.origin.y - s._ped(1).global_position.y > 0.45, 15.0)
	_check("młody siedzi w studzience (%.2f m w ziemi)" % (s.frame.origin.y - s._ped(1).global_position.y if s._ped(1) != null else -1.0), s._ped(1) != null and s.frame.origin.y - s._ped(1).global_position.y > 0.45)
	await _together(7)
	if host:
		s.phase = "break"
		s._phase_t = 30.0
	await _until(func() -> bool: return s.acts[1] in ["smoke", "beer", "both"], 15.0)
	_check("przerwa: młody „%s”" % s.acts[1], s.acts[1] in ["smoke", "beer", "both"])
	var guest: Player = null
	for id: int in Net.players:
		if id != 1:
			guest = Net.players[id]
	await _together(8)
	if not host:
		guest.global_position = s.holes[0][0] + Vector3.UP * 0.1
	await _until(func() -> bool: return guest.is_down(), 6.0)
	_check("gość wpadł do studzienki", guest.is_down())
	await _together(9)


## Host otwiera jedne roboty, obaj gracze stają obok; zwraca je u każdego.
func _site(kind: String, krok: int) -> RoadSite:
	if host:
		for n: int in works.sites.keys():
			works.close(n)
		var m: Vector2i = works._half[2]
		var st: Vector2i = works._step(m)
		works.open(m, TrafficManager.dir_of(Vector3(st.x, 0, st.y)), kind)
	await _until(func() -> bool: return works.sites.size() == 1 and (works.sites.values()[0] as RoadSite).kind == kind, 10.0)
	var s: RoadSite = works.sites.values()[0]
	Net.get_player(multiplayer.get_unique_id()).global_position = s.at(4.6 if host else -1.6, -2.0 if host else -4.0, 1.0)
	await _sec(0.5)
	await _together(krok)
	return s


func _list() -> Array:
	var out: Array = []
	for s: RoadSite in works.sites.values():
		out.append([s.n, s.kind, s.module, s.seed_, s.frame.origin, s.props.count(), s.props._xf[3].origin])
	return out


func _same(a: Array, b: Array) -> bool:
	return str(a) == str(b)


func _offer() -> String:
	for offer: Dictionary in JobBoard.generate(1):
		if not offer["scrap"]:
			return offer["id"]
	return ""


## Obaj czekają na siebie przed następnym krokiem.
func _together(n: int) -> void:
	_tell.rpc("krok%d" % n, true)
	await _until(func() -> bool: return told.has("krok%d" % n) and told.has("drugi%d" % n), 40.0)
	await _sec(0.2)


@rpc("any_peer", "call_local", "reliable")
func _tell(what: String, value: Variant) -> void:
	told[what] = value
	if what.begins_with("krok") and not multiplayer.get_remote_sender_id() in [0, multiplayer.get_unique_id()]:
		told["drugi" + what.substr(4)] = true


func _end() -> void:
	print("KONIEC %s, błędów: %d" % ["host" if host else "gość", bad])
	await _sec(1.0)
	get_tree().quit(mini(bad, 1))


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, limit: float) -> void:
	var t: int = Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t < limit * 1000.0:
		await get_tree().physics_frame


func _check(what: String, ok: bool) -> void:
	print("OK  " if ok else "ŹLE ", "%3d s  " % (Time.get_ticks_msec() / 1000), what)
	bad += int(not ok)
