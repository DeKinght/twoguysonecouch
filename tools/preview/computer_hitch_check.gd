extends "res://tools/preview/perf_check.gd"
## Czy komputer w Siedzibie otwiera się bez zacięcia: pierwsze i drugie podejście, każda aplikacja, a potem to samo po zmianie dnia.
## Wypisuje najdłuższe klatki każdego etapu [ms]. Potrzebuje okna (bez niego nie ma tekstur ani shaderów na karcie).
## godot --path . --windowed --resolution 1280x720 --audio-driver Dummy res://tools/preview/computer_hitch_check.tscn -- <port> [czekaj=sekundy] [zdjecie=plik.png] [wejscie = tylko pierwsze sekundy gry]

const LIMIT: float = 50.0            ## dłuższa klatka [ms] to widoczne zacięcie

var bad: int = 0


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var wait: float = 6.0
	for a: String in args:
		if a.begins_with("czekaj="):
			wait = float(a.trim_prefix("czekaj="))
	seed(7)
	Net.host_game(int(args[0]) if args.size() > 0 else 24998)
	Net.level_scene = "res://scenes/levels/hq.tscn"
	Net.start_game()
	while get_tree().current_scene == null or get_tree().get_first_node_in_group("job_computer") == null or Net.get_player(1) == null \
			or LoadingScreen.busy():
		await get_tree().process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 60
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	await _watch("wejscie do gry", wait, Callable(), false)
	if "wejscie" in args:
		get_tree().quit()
		return
	for n: String in ["pierwsze", "drugie"]:
		await _watch(n + " podejscie", 1.2, pc.interact)
		await _watch(n + " start systemu", 3.0)
		for app: Dictionary in ComputerScreen.APPS:
			await _watch("  %s: %s" % [n, app["id"]], 0.6, func() -> void: pc._screen_ui.open_app(app["id"]))
		pc._screen_ui.close()
		await _watch(n + " wstanie", 1.0)
	# Nowy dzień i nowe opinie: karty trzeba ułożyć od nowa.
	Company.board = {}
	Company.day += 1
	Company.renoma += 40
	for i in 12:
		Company.reviews.push_front({"stars": 1 + i % 5, "text": "Fine. They dropped my fern, twice, the second time on purpose.", "name": "Gary", "variant": i, "look": 1,
				"title": "Last Call", "pay": 1200, "day": 2, "t": 1000 + i})
		Company.stars_hist[i % 5] += 1
		Company._log("Job: Last Call", 100 + i)
	Company.changed.emit()
	await _watch("nowy dzien: podejscie", 4.0, pc.interact)
	for app: Dictionary in ComputerScreen.APPS:
		await _watch("  nowy dzien: %s" % app["id"], 0.5, func() -> void: pc._screen_ui.open_app(app["id"]))
	for a: String in args:
		if a.begins_with("zdjecie="):
			pc._screen_ui.open_app("reviews")
			await get_tree().create_timer(4.0).timeout
			get_viewport().get_texture().get_image().save_png(a.trim_prefix("zdjecie="))
	print("ZACIECIA: %d" % bad)
	get_tree().quit(1 if bad > 0 else 0)


func _watch(what: String, seconds: float, act: Callable = Callable(), judge: bool = true) -> void:
	await get_tree().process_frame
	var rows: Array[float] = []
	var end: int = Time.get_ticks_usec() + int(seconds * 1e6)
	var last: int = Time.get_ticks_usec()
	var own: float = 0.0
	if act.is_valid():
		act.call()
		own = (Time.get_ticks_usec() - last) / 1000.0
	while Time.get_ticks_usec() < end:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		rows.append((now - last) / 1000.0)
		if not judge and rows[-1] > 100.0:
			print("  %.0f ms w %.1f s od konca wczytywania" % [rows[-1], seconds - (end - now) / 1e6])
		last = now
	var first: float = rows[0]
	rows.sort()
	rows.reverse()
	if judge and rows[0] > LIMIT:
		bad += 1
	print("%-32s najdluzsze %s | pierwsza %5.0f, sam skrypt %5.0f" % [what, ", ".join(rows.slice(0, 4).map(func(r: float) -> String: return "%4.0f" % r)), first, own])
