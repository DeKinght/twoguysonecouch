extends Node
## Granie lokalnie. Sam: menu -> Siedziba bez Steama. We dwóch: wybór padów w menu, prawdziwe drugie okno (osobny proces), jego pad, menu, wyjście.
## godot --headless --path . --audio-driver Dummy res://tools/preview/couch_check.tscn -- [sam|dwoch|wyjscie|pady|obrazki] [katalog na zdjęcia ekranu]
## Zdjęcie całego ekranu (obie połowy): na Windowsie sam Godot, w xvfb / X11 program `import` (ImageMagick).

const P2: int = 4                     ## numer pada drugiego gracza

var bad: int = 0
var part: String = "dwoch"
var dir: String = ""
var menu: Control


func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	part = a[0] if a.size() > 0 else part
	dir = a[1] if a.size() > 1 else ""
	get_tree().change_scene_to_file(Net.MENU_SCENE)
	await _sec(1.2)
	menu = get_tree().current_scene
	menu._show(menu.Page.LOCAL)
	await _sec(0.5)
	_ok(menu._local.is_visible_in_tree() and not menu._local._start.disabled, "strona „Lokalnie”: sam można grać od razu")
	match part:
		"sam":
			await _alone()
		"pady":
			await _pads()
		"obrazki":
			await _pictures()
		_:
			await _pair()
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(mini(bad, 1))


func _ok(fine: bool, text: String) -> void:
	print(("OK   " if fine else "ŹLE  ") + text)
	bad += int(not fine)


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, limit: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await get_tree().process_frame
	return false


func _press(device: int, b: JoyButton, time: float = 0.1) -> void:
	_hold(device, b, true)
	await _sec(time)
	_hold(device, b, false)
	await _sec(0.1)


func _hold(device: int, b: JoyButton, on: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = device
	ev.button_index = b
	ev.pressed = on
	Input.parse_input_event(ev)


func _axis(device: int, x: JoyAxis, v: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = device
	ev.axis = x
	ev.axis_value = v
	Input.parse_input_event(ev)


func _shot(shot_name: String) -> void:
	if dir != "" and DisplayServer.get_name() == "Windows":
		if shot_name != "schowane":                    # tylko prostokąt gry, nie cudzy pulpit
			var all := Rect2i(get_window().position, get_window().size)
			if Couch.role == Couch.HOST:
				all = Couch._halves()[0].merge(Couch._halves()[1])
			get_window().grab_focus()
			await _sec(0.2)
			if not get_window().has_focus():
				print("   bez zdjęcia %s: gra nie jest na wierzchu" % shot_name)
				return
			DisplayServer.screen_get_image_rect(all).save_png("%s/%s.png" % [dir, shot_name])
	elif dir != "":
		OS.execute("import", ["-window", "root", "%s/%s.png" % [dir, shot_name]])


func _alone() -> void:
	menu._local._start.pressed.emit()
	await _sec(0.4)
	_ok(menu._current == menu.Page.SLOTS, "przycisk prowadzi do wyboru firmy")
	menu._go_back()
	_ok(menu._current == menu.Page.LOCAL, "powrót z firm wraca do „Lokalnie”")
	menu._way = menu.Way.SOLO
	menu._on_local_host()
	var there: bool = await _until(func() -> bool: return Net.get_player(1) != null and not LoadingScreen.busy(), 40.0)
	_ok(there and Couch.role == Couch.SOLO and not Couch.split(), "gram sam w Siedzibie bez Steama")
	Net.leave()
	await _sec(0.3)
	_ok(Couch.role == Couch.NONE, "wyjście kończy granie lokalne")


func _pictures() -> void:
	Lang.use("pl")
	menu._show(menu.Page.MAIN)
	await _sec(3.0)
	await _shot("1_glowna")
	menu._show(menu.Page.LOCAL)
	await _sec(2.0)
	await _shot("2_sam")
	menu._local._pick(true)
	await _sec(1.5)
	await _shot("3_klawiatura")
	menu._local._mode(true)
	await _press(2, JOY_BUTTON_A)
	await _sec(2.0)
	await _shot("4_dwa_pady")
	await _press(P2, JOY_BUTTON_B)
	await _sec(2.0)
	await _shot("5_gotowi")


## Kto czym gra: klawiatura i pad, dwa pady, jeden pad widziany podwójnie, odłączenie.
func _pads() -> void:
	menu._local._pick(true)
	_ok(not Couch.two_pads and menu._local._start.disabled, "klawiatura + pad: bez pada nie ruszymy")
	await _press(P2, JOY_BUTTON_A)
	_ok(Couch.guest_pad == P2 and Couch.ready_to_play() and not menu._local._start.disabled and not Pad.active, "wciśnięty pad należy do drugiego gracza, pierwszy dalej na klawiaturze")
	await _press(7, JOY_BUTTON_B)
	_ok(Couch.guest_pad == P2 and not Pad.active and menu._current == menu.Page.LOCAL, "trzeci pad nic nie robi")
	menu._local._mode(true)
	_ok(not Couch.ready_to_play(), "dwa pady: wybieramy od nowa")
	_hold(2, JOY_BUTTON_Y, true)
	await get_tree().process_frame
	_hold(3, JOY_BUTTON_Y, true)
	await _sec(0.1)
	_hold(2, JOY_BUTTON_Y, false)
	_hold(3, JOY_BUTTON_Y, false)
	_ok(Couch.host_pad == 2 and Couch.guest_pad == -1, "jeden pad widziany podwójnie to dalej jeden gracz")
	await _sec(0.3)
	await _press(P2, JOY_BUTTON_Y)
	_ok(Couch.guest_pad == P2 and Couch.ready_to_play(), "drugi pad to drugi gracz")
	Input.joy_connection_changed.emit(P2, false)
	_ok(Couch.guest_pad == -1 and menu._local._start.disabled, "odłączony pad: znowu czekamy")
	menu._show(menu.Page.MAIN)
	await _sec(0.2)
	_ok(not Couch.picking and not Couch.takes(InputEventJoypadButton.new()), "poza tą stroną każdy pad steruje menu")


func _pair() -> void:
	if dir != "":                     # odpalona z konsoli gra nie jest na wierzchu, a u gracza jest: schować i wrócić
		var full: Window.Mode = get_window().mode
		get_window().mode = Window.MODE_MINIMIZED
		await _sec(0.7)
		get_window().mode = full
		await _sec(1.0)
	Couch.swapped = part == "zamiana"
	menu._local._pick(true)
	await _press(P2, JOY_BUTTON_A)
	await _shot("menu")
	menu._way = menu.Way.SPLIT
	menu._on_local_host()
	_ok(Couch.role == Couch.HOST and Couch._pid > 0, "drugie okno się otwiera")
	await _sec(0.3)
	await _shot("start")
	_ok(await _until(LoadingScreen.busy, 40.0) and not Couch._halved, "od razu jeden ekran wczytywania na całej szerokości")
	var two: bool = await _until(func() -> bool: return Net.names.size() == 2, 50.0)
	_ok(two and Net.names.values().has("Player 2"), "drugi gracz dołączył po %.1f s: %s" % [Couch._age, Net.names])
	if not two:
		return
	await _shot("czeka")
	var guest: int = multiplayer.get_peers()[0]
	var there: bool = await _until(func() -> bool: return Net.get_player(1) != null and Net.get_player(guest) != null and not LoadingScreen.busy() and guest in Net.ready_peers, 90.0)
	_ok(there, "obaj stoją w Siedzibie")
	_ok(Couch.mate_loaded(), "podział dopiero, gdy drugi też wczytał")
	await _sec(0.5)
	_ok(Couch._halved, "ekran podzielony")
	_ok(DisplayServer.get_name() == "headless" or Couch.mate_size == Couch._halves()[0 if Couch.swapped else 1].size, "druga połowa ma pełną wysokość (%s)" % Couch.mate_size)
	_ok(Net.look_of(guest).get("hat") != Net.look_of(1).get("hat"), "drugi gracz ma inny strój")
	await _sec(8.0)
	await _shot("gra")
	var mate: Player = Net.get_player(guest)
	var me: Player = Net.get_player(1)
	var at: Vector3 = mate.global_position
	var mine: Vector3 = me.global_position
	var far: float = 0.0
	for turn in 4:                    # któryś kierunek jest wolny
		_axis(P2, JOY_AXIS_LEFT_X if turn % 2 == 1 else JOY_AXIS_LEFT_Y, -1.0 if turn < 2 else 1.0)
		await _sec(1.0)
		_axis(P2, JOY_AXIS_LEFT_X if turn % 2 == 1 else JOY_AXIS_LEFT_Y, 0.0)
		await _sec(0.3)
		far = maxf(far, mate.global_position.distance_to(at))
	_ok(far > 0.8, "pad drugiego gracza rusza jego postacią w drugim oknie (%.1f m)" % far)
	_ok(me.global_position.distance_to(mine) < 0.3 and not Pad.active, "pierwszy stoi i dalej gra na klawiaturze (%.2f m, pad %s, pady %s, gospodarz %d, gość %d)" % [me.global_position.distance_to(mine), Pad.active, Input.get_connected_joypads(), Couch.host_pad, Couch.guest_pad])
	await _press(P2, JOY_BUTTON_START)
	await _sec(1.0)
	_ok(not Settings.menu_open, "Options drugiego otwiera menu tylko u niego")
	if dir != "":
		await _press(P2, JOY_BUTTON_DPAD_DOWN, 0.4)          # Ustawienia, nie wyjście
		await _sec(1.5)
		await _shot("menu_drugiego")
		await _press(P2, JOY_BUTTON_A, 0.5)
		await _sec(3.0)
		await _shot("klik_drugiego")
		await _press(P2, JOY_BUTTON_B, 0.4)
	await _press(P2, JOY_BUTTON_B)
	if dir != "":
		_ok(Couch.role == Couch.HOST and OS.is_process_running(Couch._pid), "drugi gracz dalej w grze")
		print("   klawiatura przy pierwszym oknie: ", get_window().has_focus())
		var was: Window.Mode = get_window().mode
		get_window().mode = Window.MODE_MINIMIZED
		await _sec(1.0)
		await _shot("schowane")
		get_window().mode = was
		get_window().grab_focus()
		await _sec(1.5)
		await _shot("wrocilo")
		_ok(Couch.role == Couch.HOST and OS.is_process_running(Couch._pid), "po schowaniu i powrocie grają obaj")
	await _mouse_menu()
	await _job()
	if part == "wyjscie":
		OS.kill(Couch._pid)           # drugie okno padło
		var gone: bool = await _until(func() -> bool: return Couch.role == Couch.SOLO, 10.0)
		_ok(gone and Net.game_started and Net.get_player(1) != null, "drugi zniknął: pierwszy gra dalej na całym ekranie")
		return
	var pid: int = Couch._pid
	Net.leave()
	get_tree().change_scene_to_file(Net.MENU_SCENE)
	_ok(await _until(func() -> bool: return not OS.is_process_running(pid), 8.0), "wyjście pierwszego zamyka drugie okno")
	_ok(Couch.role == Couch.NONE, "okno wraca do zwykłego grania")
	await _sec(1.0)
	await _shot("koniec")


## Mysz pierwszego gracza w menu na połowie ekranu: kursor jedzie za myszą i klika to, na czym stoi.
func _mouse_menu() -> void:
	var pause: PauseMenu = get_tree().root.find_children("*", "PauseMenu", true, false)[0]
	pause.open()
	await _sec(0.8)
	var b: BaseButton = null
	for c: BaseButton in pause.find_children("*", "BaseButton", true, false):
		if c.is_visible_in_tree() and not c.disabled and c.pressed.is_connected(pause._show_settings):
			b = c
	if b == null:
		_ok(false, "w menu jest przycisk ustawień")
		return
	var to: Vector2 = (b.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, b.size)).get_center()
	var k: Transform2D = get_tree().root.get_final_transform()
	for i in 10:
		Couch._glide(k.basis_xform((to - Pad.pointer()) / (10 - i)))
		await _sec(0.03)
	_ok(Pad.pointer().distance_to(to) < 3.0 and get_tree().root.gui_get_hovered_control() == b, "kursor pierwszego gracza stoi na przycisku (kursor %s, cel %s, pod nim %s)" % [Pad.pointer(), to, get_tree().root.gui_get_hovered_control()])
	await _shot("menu_pierwszego")
	for on: bool in [true, false]:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = on
		Input.parse_input_event(tap)
		await _sec(0.1)
	await _sec(0.5)
	_ok(not pause.find_children("*", "SettingsPanel", true, false).filter(func(c: Control) -> bool: return c.is_visible_in_tree()).is_empty(), "kliknięcie myszą otwiera ustawienia")
	pause.close()
	await _sec(0.5)
	_ok(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or dir == "", "po menu mysz wraca do gry")


## Wczytywanie zlecenia: też jeden ekran, a podział dopiero, gdy miasto stoi u obu.
func _job() -> void:
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	var hq: Node = get_tree().current_scene
	pc._broadcast(0, JobBoard.test_id(1, "winda"), 1, 4242)
	_ok(await _until(func() -> bool: return LoadingScreen.busy(), 10.0), "zlecenie pokazuje wczytywanie")
	await _sec(0.3)
	_ok(not Couch._halved, "wczytywanie zlecenia na całej szerokości")
	await _shot("wczytuje_zlecenie")
	var at: int = Time.get_ticks_msec()
	_ok(await _until(func() -> bool: return not LoadingScreen.busy(), 90.0) and hq.world != null and Couch.mate_loaded(), "zlecenie gotowe u obu (%.1f s)" % ((Time.get_ticks_msec() - at) / 1000.0))
	await _sec(2.0)
	_ok(Couch._halved, "na mapie zlecenia znowu dwie połowy")
	_ok(DisplayServer.get_name() == "headless" or Couch.mate_size == Couch._halves()[0 if Couch.swapped else 1].size, "druga połowa ma pełną wysokość (%s)" % Couch.mate_size)
	await _shot("zlecenie")
