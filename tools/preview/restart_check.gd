extends Node
## Nowa gra bez wyłączania programu: wyjście do menu w środku zlecenia (też nocnego) i start od nowa. Nic z poprzedniej gry nie może zostać.
## godot --headless --path . --fixed-fps 60 res://tools/preview/restart_check.tscn -- <port>

const ROUNDS: Array[String] = ["noc_tesciowa", "rozwod", ""]

var bad: int = 0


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
	reparent(get_tree().root)              # przeżywa zmiany scen
	get_tree().current_scene = null
	TestCompany.open()
	var port: int = int(OS.get_cmdline_user_args()[0]) if not OS.get_cmdline_user_args().is_empty() else 27733
	get_tree().change_scene_to_file(Net.MENU_SCENE)
	await _sec(1.0)
	for house: String in ROUNDS:
		await _round(house, port)
	print("KONIEC, błędów: ", bad)
	get_tree().quit(bad)


func _round(house: String, port: int) -> void:
	print("--- gra: ", house if house != "" else "sama Siedziba")
	_check("gra się otworzyła", Net.host_game(port) == OK)
	Net.level_scene = "res://scenes/levels/hq.tscn"
	Net.start_game()
	_check("postać stoi w Siedzibie", await _until(func() -> bool: return Net.get_player(1) != null and not LoadingScreen.busy(), 60.0))
	await _sec(1.0)
	var hq: Node = get_tree().current_scene
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	_check("jest dzień i nie ma starego zlecenia", not Night.active and HeistSession.live == null and hq.world == null and pc.accepted_job == "")
	_check("jedna postać, jeden komputer", hq.get_node("Players").get_child_count() == 1 and get_tree().get_nodes_in_group("job_computer").size() == 1)
	_check("gra przyjmuje klawisze", not Settings.input_blocked() and not Settings.menu_open)
	var sun: DirectionalLight3D = null
	for n: Node in hq.get_children():
		if n is DirectionalLight3D:
			sun = n
	_check("świeci słońce, nie księżyc", sun != null and sun.light_color.is_equal_approx(RenderTuning.SUN_COLOR))
	if house != "":
		var job: String = _find(house)
		_check("jest zlecenie " + house, job != "")
		pc._broadcast(0, job, 1, 4242)
		await _until(func() -> bool: return hq.world != null and (hq.world as Node).has_node("Job") and not LoadingScreen.busy(), 80.0)
		_check("miasto stoi", hq.world != null)
		_check("noc tylko przy włamaniu", Night.active == house.begins_with("noc_"))
		if hq.world != null:
			var me: Player = Net.get_player(1)
			me.global_position = (hq.world as WorldGenerator).destination_house.global_position + Vector3(0, 1.0, 0) if not Night.active else me.global_position
			await _sec(5.0)
			var full: int = (hq.world.get_node("Traffic") as TrafficManager)._car_limit() if hq.world.has_node("Traffic") else -1
			print("     aut na ulicach ma być: ", full, ", ustawione ", Settings.traffic_cars())
			_check("w dzień pełny ruch", Night.active or full == Settings.traffic_cars())
	Net.leave()                              # jak „Wyjdź do menu” w PauseMenu
	get_tree().change_scene_to_file(Net.MENU_SCENE)
	await _sec(3.0)
	_check("po wyjściu nie ma postaci ani miasta", Net.players.is_empty() and get_tree().get_nodes_in_group("job_computer").is_empty() and PedestrianManager.instance == null)
	print("     węzły %d, sieroty %d, pamięć %.0f MB" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])
