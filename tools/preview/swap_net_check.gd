extends Node
## Zamiana ról bez wyłączania programu (dwa procesy): host wychodzi do menu w środku nocnego włamania, gość wraca sam do menu, a potem
## to gość zakłada grę i dawny host dołącza na zwykłe zlecenie. Nic ze starej gry nie może się przenieść.
## godot --headless --path . --audio-driver Dummy res://tools/preview/swap_net_check.tscn -- host|join <port>

var bad: int = 0
var who: String


func _ready() -> void:
	_run.call_deferred()


func _check(what: String, ok: bool) -> void:
	print("OK   " if ok else "ŹLE  ", what)
	bad += int(not ok)


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(f: Callable, s: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(s * 1000.0)
	while not f.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	return f.call()


## Pierwsze zlecenie na dany dom ("noc_<dom>" = włamanie).
func _find(house: String) -> String:
	for week: int in range(1, 300):
		if house.begins_with("noc_"):
			for j: Dictionary in HeistCatalog.contracts(week):
				if j["target"] == house.substr(4):
					return j["id"]
		else:
			for o: Dictionary in JobBoard.generate(week):
				if String(o["pickup"].get("scene", "")).contains(house):
					return o["id"]
	return ""


func _run() -> void:
	reparent(get_tree().root)
	name = "SwapCheck"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	who = a[0]
	TestCompany.open()
	get_tree().change_scene_to_file(Net.MENU_SCENE)
	await _sec(1.0)
	await _game(who == "host", int(a[1]), "noc_tesciowa", true)
	await _game(who != "host", int(a[1]) + 1, "rozwod", false)
	print("KONIEC %s, błędów: %d" % [who, bad])
	get_tree().quit(bad)


func _game(host: bool, port: int, house: String, quits: bool) -> void:
	print("--- gra: %s jako %s" % [house, "host" if host else "gość"])
	if host:
		_check("gra się otworzyła", Net.host_game(port) == OK)
		_check("ktoś dołączył", await _until(func() -> bool: return Net.names.size() == 2, 40.0))
		await _sec(0.5)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
	else:
		for i in 20:
			await _sec(1.0)
			Net.join_game("127.0.0.1", port)
			if await _until(func() -> bool: return Net.names.size() == 2, 3.0):
				break
			Net.leave()
	_check("dwie postacie w Siedzibie", await _until(func() -> bool: return Net.players.size() == 2 and not LoadingScreen.busy(), 60.0))
	var hq: Node = get_tree().current_scene
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	_check("start: jest dzień, nie ma zlecenia ani miasta", not Night.active and HeistSession.live == null and hq.world == null and pc.accepted_job == "")
	_check("ja to ja", Net.get_player(multiplayer.get_unique_id()) != null and Net.get_player(multiplayer.get_unique_id()).is_local)
	_check("gra przyjmuje klawisze", not Settings.input_blocked())
	if host:
		await _sec(1.5)
		var job: String = _find(house)
		_check("jest zlecenie " + house, job != "")
		pc._broadcast(0, job, 1, 4242)
	_check("miasto stoi", await _until(func() -> bool: return hq.world != null and (hq.world as Node).has_node("Job") and not LoadingScreen.busy(), 80.0))
	if hq.world == null:
		return
	await _sec(8.0)
	_check("noc tylko przy włamaniu", Night.active == house.begins_with("noc_"))
	var home: JobHouse = (hq.world as WorldGenerator).pickup_house as JobHouse if not Night.active else HeistSession.live.house as JobHouse
	var seen: int = 0
	for it: Variant in home.items:
		seen += int(is_instance_valid(it))
	_check("w domu stoją meble (%d)" % seen, seen > 5)
	_check("są przechodnie i auta", PedestrianManager.instance != null and (hq.world.get_node("Traffic") as TrafficManager).cars.size() > 0)
	print("     aut %d, przechodniów %d" % [(hq.world.get_node("Traffic") as TrafficManager).cars.size(), PedestrianManager.instance.peds.size()])
	if host:
		await _sec(14.0)                         # gość wczytuje dłużej
		if quits:
			Net.leave()                          # „Wyjdź do menu”
			get_tree().change_scene_to_file(Net.MENU_SCENE)
	else:
		_check("gość wraca do menu, gdy host wyjdzie", await _until(func() -> bool: return Net.players.is_empty(), 40.0))
	if not quits and host:
		Net.leave()
		get_tree().change_scene_to_file(Net.MENU_SCENE)
	await _sec(3.0)
	_check("po wyjściu nie ma postaci ani miasta", Net.players.is_empty() and get_tree().get_nodes_in_group("job_computer").is_empty() and PedestrianManager.instance == null)
	_check("menu na ekranie", get_tree().current_scene != null and get_tree().current_scene.scene_file_path == Net.MENU_SCENE)
