extends Node
## Pad PS4 na prawdziwych zdarzeniach: chodzenie, kamera, sprint, kucanie, emotki, menu z kursorem, jazda, minigierki, podpowiedzi, odłączenie.
## Potrzebne okno (kursor myszy), więc bez --headless. Podany katalog = zdjęcia.
## xvfb-run godot --path . --audio-driver Dummy --fixed-fps 60 res://tools/preview/pad_check.tscn -- [pieszo|gry|ekrany] [katalog]
##
## Obraz liczymy tylko do zdjęć (RenderingServer.render_loop_enabled): bez karty graficznej reszta klatek to czysta strata czasu. Wymaga --fixed-fps;
## wyrzucić, gdyby gra zaczęła używać cząsteczek na karcie.

var bad: int = 0
var me: Player
var part: String = "pieszo"
var dir: String = ""


func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	RenderingServer.render_loop_enabled = false
	var a: PackedStringArray = OS.get_cmdline_user_args()
	part = a[0] if a.size() > 0 else part
	dir = a[1] if a.size() > 1 else ""
	if part == "ekrany":
		await _title()
	get_tree().change_scene_to_file("res://scenes/levels/hq.tscn")
	for i in 1500:
		await get_tree().process_frame
		me = Net.get_player(1)
		if me != null and not Settings.input_blocked() and i > 90:
			break
	_ok(me != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "gracz stoi w Siedzibie, mysz przechwycona")
	if part == "gry":
		await _games()
	elif part == "ekrany":
		await _computer()
		await _creative()
	else:
		await _walk()
		await _menu()
		await _drive()
	print("KONIEC, błędów: %d" % bad)
	RenderingServer.render_loop_enabled = true
	get_tree().quit(mini(bad, 1))


func _ok(fine: bool, text: String) -> void:
	print(("OK   " if fine else "ŹLE  ") + text)
	bad += int(not fine)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _down(b: JoyButton, on: bool = true, device: int = 0) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = device
	ev.button_index = b
	ev.pressed = on
	Input.parse_input_event(ev)


func _tap(b: JoyButton, device: int = 0) -> void:
	_down(b, true, device)
	await _frames(4)
	_down(b, false, device)
	await _frames(4)


func _axis(x: JoyAxis, v: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = x
	ev.axis_value = v
	Input.parse_input_event(ev)


func _shot(shot_name: String) -> void:
	if dir == "":
		return
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, shot_name], 0.9)
	RenderingServer.render_loop_enabled = false


func _way(frames: int) -> float:
	var from: Vector3 = me.global_position
	await _frames(frames)
	return Vector2(me.global_position.x - from.x, me.global_position.z - from.z).length()


func _walk() -> void:
	_ok(Settings.event_text("jump") == "Space", "na klawiaturze skok to Space")
	var yaw: float = me.rotation.y
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _frames(20)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _frames(3)
	var turned: float = angle_difference(me.rotation.y, yaw)
	_ok(turned > 0.5 and turned < 2.2, "prawa gałka obraca w prawo (%.2f rad w 0,33 s)" % turned)
	_ok(Pad.active and Settings.event_text("jump") == Pad.CROSS and Settings.event_text("interact") == Pad.SQUARE and Settings.event_text("grab") == "R2"
			and Settings.event_text("move_forward") == Pad.STICK_L, "podpowiedzi pokazują przyciski pada")
	var pitch: float = me.head.rotation.x
	_axis(JOY_AXIS_RIGHT_Y, -1.0)
	await _frames(12)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _frames(3)
	_ok(me.head.rotation.x > pitch + 0.1, "gałka w górę = patrzy w górę")
	# Kierunek z wolną drogą.
	var q: Dictionary = {}
	var best: float = 0.0
	for i in 16:
		var d: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0)
		var ray := PhysicsRayQueryParameters3D.create(me.global_position + Vector3.UP * 0.4, me.global_position + Vector3.UP * 0.4 + d * 12.0)
		ray.exclude = [me.get_rid()]
		q = me.get_world_3d().direct_space_state.intersect_ray(ray)
		var free: float = 12.0 if q.is_empty() else me.global_position.distance_to(q["position"])
		if free > best:
			best = free
			me.rotation.y = i * TAU / 16.0
	var start: Vector3 = me.global_position
	_axis(JOY_AXIS_LEFT_Y, -0.5)
	await _frames(20)
	var slow: float = await _way(30)
	me.global_position = start
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _frames(20)
	var walk: float = await _way(30)
	me.global_position = start
	await _tap(JOY_BUTTON_LEFT_STICK)
	await _frames(20)
	var run: float = await _way(20) * 1.5
	_ok(slow > 0.2 and slow < walk * 0.75 and run > walk * 1.2, "pół gałki %.2f m, cała %.2f m, L3 sprint %.2f m (pół sekundy, miejsca %.1f m)" % [slow, walk, run, best])
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _frames(20)
	_ok(not Input.is_action_pressed("sprint") and await _way(10) < 0.1, "puszczona gałka: stoi, sprint wyłączony")
	me.global_position = start
	await _frames(10)
	await _tap(JOY_BUTTON_B)
	await _frames(15)
	_ok(me._crouching, "○ kuca i zostaje w kucaniu")
	await _tap(JOY_BUTTON_A)
	await _frames(20)
	_ok(not me._crouching, "✕ w kucaniu wstaje")
	_down(JOY_BUTTON_A)
	await _frames(6)
	_ok(me.velocity.y > 0.5 or not me.is_on_floor(), "✕ skacze")
	_down(JOY_BUTTON_A, false)
	await _frames(60)
	# Ten sam pad widziany drugi raz nie dubluje wciśnięć.
	_down(JOY_BUTTON_B)
	_down(JOY_BUTTON_B, true, 1)
	await _frames(4)
	_down(JOY_BUTTON_B, false)
	_down(JOY_BUTTON_B, false, 1)
	await _frames(12)
	_ok(me._crouching, "drugi, zdublowany pad jest pomijany")
	await _tap(JOY_BUTTON_B)
	await _frames(20)
	# Koło emotek.
	_down(JOY_BUTTON_LEFT_SHOULDER)
	await _frames(6)
	_ok(me.emotes.wheel_open(), "L1 otwiera koło emotek")
	var at: float = me.rotation.y
	_axis(JOY_AXIS_RIGHT_X, 0.9)
	await _frames(8)
	var first: String = me.emotes._wheel.selected_id()
	_axis(JOY_AXIS_RIGHT_X, -0.9)
	await _frames(8)
	var second: String = me.emotes._wheel.selected_id()
	await _shot("kolo")
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _frames(4)
	_ok(first != "" and second != "" and first != second and me.emotes._wheel.selected_id() == second and absf(me.rotation.y - at) < 0.001, "gałka wybiera emotkę (%s, %s), puszczona zostawia wybór" % [first, second])
	_down(JOY_BUTTON_LEFT_SHOULDER, false)
	await _frames(8)
	_ok(me.emotes.is_playing(), "puszczone L1 odpala emotkę")
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _frames(10)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _frames(30)
	await _grab()
	await _shot("pieszo")
	_down(JOY_BUTTON_RIGHT_STICK)
	await _frames(5)
	_down(JOY_BUTTON_RIGHT_STICK, false)
	_ok(me.is_down(), "R3 pada na ziemię")
	for i in 600:
		await get_tree().physics_frame
		if not me.is_down():
			break
	await _frames(60)


## Chwyt na R2, bliżej i dalej na krzyżaku, obracanie L2, rzut R1.
func _grab() -> void:
	me.look_at_game(-0.15, me.camera.fov)
	var box := Grabbable.new()
	box.size = Vector3(0.5, 0.5, 0.5)
	box.mass = 6.0
	box.value = 50.0
	get_tree().current_scene.add_child(box)
	box.global_position = me.camera.global_position - me.camera.global_basis.z * 1.1
	await _frames(3)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _frames(25)
	_ok(me.grabber.is_holding(), "R2 chwyta (%s)" % box.name)
	if not me.grabber.is_holding():
		_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		return
	var far: float = me.grabber._hold_distance
	await _tap(JOY_BUTTON_DPAD_UP)
	var pushed: float = me.grabber._hold_distance
	await _tap(JOY_BUTTON_DPAD_DOWN)
	_ok(pushed > far and me.grabber._hold_distance < pushed, "krzyżak odsuwa i przyciąga trzymaną rzecz (%.2f, %.2f, %.2f)" % [far, pushed, me.grabber._hold_distance])
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _frames(3)
	var yaw: float = me.rotation.y
	_axis(JOY_AXIS_RIGHT_X, 0.8)
	await _frames(10)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_ok(me.grabber.is_turning() and absf(me.rotation.y - yaw) < 0.001, "L2 i prawa gałka obracają rzecz, a nie głowę")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _frames(5)
	_down(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(30)
	_down(JOY_BUTTON_RIGHT_SHOULDER, false)
	await _frames(6)
	_ok(not me.grabber.is_holding(), "R1 rzuca")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _frames(10)


func _menu() -> void:
	await _tap(JOY_BUTTON_START)
	await _frames(20)
	_ok(Settings.menu_open and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Options otwiera menu")
	var was: Vector2 = get_viewport().get_mouse_position()
	_axis(JOY_AXIS_LEFT_X, -1.0)
	await _frames(12)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await _frames(4)
	_ok(get_viewport().get_mouse_position().x < was.x - 60.0 and Pad.active, "lewa gałka wodzi kursorem (%.0f px)" % (was.x - get_viewport().get_mouse_position().x))
	get_viewport().warp_mouse(Vector2(5, 5))
	Pad._warped = Time.get_ticks_msec()
	await _frames(3)
	var seen: Dictionary = {}
	for b: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP]:
		await _tap(b)
		var c: Control = get_viewport().gui_get_hovered_control()
		seen[c] = true
		_ok(c != null and Pad._clickable(c) or c != null and c.get_parent() is BaseButton, "krzyżak staje na przycisku (%s)" % (c.name if c != null else "nic"))
	_ok(seen.size() >= 3, "krzyżak chodzi po różnych przyciskach (%d)" % seen.size())
	var menu: Node = get_tree().get_nodes_in_group("pause_menu")[0] if not get_tree().get_nodes_in_group("pause_menu").is_empty() else get_tree().root.find_children("*", "PauseMenu", true, false)[0]
	menu._show_settings()
	await _frames(15)
	var panel: SettingsPanel = menu.find_children("*", "SettingsPanel", true, false)[0]
	var tab: Button = panel._tabs[panel._tabs.size() - 1]
	_point(tab)
	await _frames(3)
	await _tap(JOY_BUTTON_A)
	_ok(panel._pages[panel._pages.size() - 1].visible, "✕ klika zakładkę Pad")
	await _shot("ustawienia")
	Lang.use("pl")
	await _frames(5)
	await _shot("ustawienia_pl")
	Lang.use("en")
	var list: ScrollContainer = panel._pages[panel._pages.size() - 1].find_children("*", "ScrollContainer", true, false)[0]
	_point(list)
	_axis(JOY_AXIS_RIGHT_Y, 1.0)
	await _frames(30)
	_axis(JOY_AXIS_RIGHT_Y, 0.0)
	_ok(list.scroll_vertical > 60, "prawa gałka przewija listę (%d px)" % list.scroll_vertical)
	await _shot("przewiniete")
	var slider: HSlider = panel._pad_speed[0]
	_point(slider)
	await _frames(3)
	var v: float = Settings.pad_speed
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	_ok(Settings.pad_speed > v + 0.05, "krzyżak w prawo na suwaku: szybkość kamery %.2f -> %.2f" % [v, Settings.pad_speed])
	Settings.set_pad(1.0, false, true)
	await _tap(JOY_BUTTON_B)
	await _tap(JOY_BUTTON_B)
	await _frames(10)
	_ok(not Settings.menu_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not me._crouching, "○ cofa, a potem zamyka menu (i nie kuca w grze)")
	# Powrót na klawiaturę.
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(3)
	_ok(not Pad.active and Settings.event_text("jump") == "Space", "klawisz przywraca podpowiedzi klawiatury")
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await _frames(3)
	_ok(not Input.is_action_pressed("move_forward"), "nic nie zostało wciśnięte")


func _point(c: Control) -> void:
	Pad._cursor = get_viewport().get_mouse_position()
	Pad._put_cursor((c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)).get_center())


func _drive() -> void:
	var vans: Array = get_tree().current_scene.find_children("*", "Van", true, false).filter(func(v: Node) -> bool: return not v is Forklift)
	_ok(not vans.is_empty(), "jest bus")
	if vans.is_empty():
		return
	var van: Van = vans[0]
	van.net_seats = PackedInt32Array([1, 0, 0, 0])
	await _frames(20)
	_ok(me.vehicle == van and me.seat == Van.SEAT_DRIVER, "siedzę za kierownicą")
	await _tap(JOY_BUTTON_LEFT_STICK)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _frames(3)
	_ok(Input.get_axis("move_back", "move_forward") > 0.9 and Settings.event_text("move_forward") == "R2", "R2 to gaz")
	_ok(not Input.is_action_pressed("grab"), "R2 w aucie nic nie chwyta")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.5)
	await _frames(3)
	var half: float = Input.get_axis("move_back", "move_forward")
	var bar: String = ""
	for cap: Node in me.get_node("HUD").find_children("*", "KeyCap", true, false):
		if cap.is_visible_in_tree() and cap._shown == "L3":
			bar = (cap.get_parent().get_child(cap.get_index() + 1) as Label).text
	_ok(bar == "horn", "klakson jest na pasku w aucie (L3)")
	var style := van.get_node("Style") as VanStyle
	style._horn_time = 0.0
	_down(JOY_BUTTON_LEFT_STICK)
	await _frames(3)
	_ok(style._horn_time > 0.0 and style._horn.stream != null, "L3 trąbi, bez kupowania części")
	_down(JOY_BUTTON_LEFT_STICK, false)
	_ok(half > 0.3 and half < 0.7, "gaz do połowy (%.2f)" % half)
	_axis(JOY_AXIS_LEFT_X, -1.0)
	await _frames(3)
	_ok(Input.get_axis("move_right", "move_left") > 0.9, "lewa gałka skręca")
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _frames(3)
	_ok(Input.get_axis("move_back", "move_forward") < -0.9, "L2 hamuje i cofa")
	await _shot("auto")
	van.net_seats = PackedInt32Array([0, 0, 0, 0])
	await _frames(20)
	_ok(me.vehicle == null and not Input.is_action_pressed("move_back") and not Input.is_action_pressed("rotate"), "po wyjściu z auta trzymane L2 nic nie robi")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _frames(5)
	# Rozładowany pad.
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _frames(5)
	Input.joy_connection_changed.emit(0, false)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _frames(10)
	_ok(Settings.menu_open and not Input.is_action_pressed("move_forward"), "odłączony pad: gra staje w menu")


func _title() -> void:
	get_tree().change_scene_to_file("res://ui/main_menu.tscn")
	await _frames(90)
	var menu: Node = get_tree().current_scene
	var first: int = menu._current
	await _hops("menu główne")
	await _shot("tytul")
	await _tap(JOY_BUTTON_A)
	await _frames(40)
	_ok(menu._current != first, "menu główne: ✕ wchodzi dalej (strona %d -> %d)" % [first, menu._current])
	await _tap(JOY_BUTTON_B)
	await _frames(40)
	_ok(menu._current == first, "menu główne: ○ wraca")


## Krzyżak we wszystkie strony: ile różnych przycisków odwiedzi.
func _hops(where: String) -> void:
	var seen: Dictionary = {}
	for b: JoyButton in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP]:
		await _tap(b)
		var c: Control = get_viewport().gui_get_hovered_control()
		if c != null and (c.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND or c is BaseButton):
			seen[c] = true
	_ok(seen.size() >= 2, "%s: krzyżak chodzi po przyciskach (%d)" % [where, seen.size()])


func _computer() -> void:
	await _tap(JOY_BUTTON_LEFT_STICK)
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	pc.interact()
	await _frames(150)
	var screen: ComputerScreen = pc._screen_ui
	await _tap(JOY_BUTTON_A)
	for i in 400:
		await _frames(1)
		if not screen._booting():
			break
	await _frames(30)
	_ok(screen.visible and not screen._booting(), "komputer włączony, ✕ pomija start")
	await _hops("pulpit")
	await _shot("pulpit")
	screen.open_app("jobs", false)
	await _frames(40)
	await _hops("zlecenia")
	await _shot("zlecenia")
	await _tap(JOY_BUTTON_B)
	await _frames(30)
	_ok(screen._open_id == "", "○ zamyka aplikację")
	await _tap(JOY_BUTTON_B)
	await _frames(90)
	_ok(not screen.visible and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "○ na pulpicie odchodzi od komputera")


func _creative() -> void:
	Company.creative = true
	await _frames(5)
	_ok(Settings.event_text("build") == Pad.TRIANGLE and Settings.event_text("build_remove") == Pad.DOWN, "kreatywny: △ lista, krzyżak w dół usuwa")
	await _tap(JOY_BUTTON_Y)
	await _frames(40)
	var lists: Array = get_tree().root.find_children("*", "FurnitureScreen", true, false)
	_ok(lists.size() == 1 and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "△ otwiera listę mebli")
	await _hops("lista mebli")
	await _shot("meble")
	await _tap(JOY_BUTTON_B)
	await _frames(20)
	_ok(get_tree().root.find_children("*", "FurnitureScreen", true, false).is_empty(), "○ zamyka listę mebli")
	for i in 2:
		_down(JOY_BUTTON_A)
		await _frames(3)
		_down(JOY_BUTTON_A, false)
		await _frames(4)
	await _frames(10)
	_ok(me.flying, "2× ✕ lata")
	var h: float = me.global_position.y
	_down(JOY_BUTTON_B)
	await _frames(3)
	_ok(Input.is_action_pressed("crouch"), "○ w locie zniża, dopóki trzymane")
	_down(JOY_BUTTON_B, false)
	await _frames(3)
	_ok(not Input.is_action_pressed("crouch"), "puszczone ○ przestaje zniżać (%.1f m)" % h)


func _play(game_name: String, seat: int = -1) -> MiniGame:
	var g: MiniGame = get_tree().current_scene.find_child(game_name, true, false)
	me.global_position = g.to_global(g.spot(maxi(seat, 0)).origin + Vector3(0, 0.05, 0))
	await _frames(30)
	g._asked = 0.0
	g.join(seat)
	await _frames(40)
	return g


func _bar() -> String:
	await _frames(3)
	var out: String = ""
	for c: Node in me.get_node("HUD").find_children("*", "KeyCap", true, false):
		if c.is_visible_in_tree() and c.get_parent() is KeyText and c.get_parent().get_parent().get_parent() is HudMiniGame:
			out += c._shown + " "
	return out.strip_edges()


func _games() -> void:
	await _tap(JOY_BUTTON_LEFT_STICK)
	var g: MiniGame = await _play("Automat")
	_ok(g.me >= 0, "gram na automacie")
	var bar: String = await _bar()
	_ok(bar == "✕ R2 □", "automat: podpowiedzi %s" % bar)
	var was: int = g.phase
	await _tap(JOY_BUTTON_A)
	await _frames(5)
	_ok(g.phase != was, "✕ zaczyna grę na automacie")
	await _tap(JOY_BUTTON_X)
	await _frames(40)
	_ok(me.minigame == null, "□ kończy grę")
	g = await _play("Rzutki")
	var aim: Vector2 = Vector2(me.rotation.y, me.head.rotation.x)
	_axis(JOY_AXIS_RIGHT_X, 0.6)
	await _frames(10)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_ok(Vector2(me.rotation.y, me.head.rotation.x).distance_to(aim) > 0.02 or g._aim != Vector2.ZERO, "rzutki: gałka celuje")
	_ok((await _bar()).contains("R2") and (await _bar()).contains("Ⓡ"), "rzutki: podpowiedzi %s" % await _bar())
	await _shot("rzutki")
	await _tap(JOY_BUTTON_X)
	await _frames(40)
	g = await _play("Zespol", 1)
	bar = await _bar()
	_ok(bar.begins_with("L2 L1 R1 R2"), "zespół: podpowiedzi %s" % bar)
	await _shot("zespol")
	var pick: int = g.pick
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	_ok(g.pick != pick, "zespół: krzyżak zmienia piosenkę")
	await _tap(JOY_BUTTON_A)
	await _frames(20)
	_ok(g.song >= 0, "zespół: ✕ zaczyna piosenkę")
	_down(JOY_BUTTON_LEFT_SHOULDER)
	await _frames(3)
	_ok(g._keys.get(KEY_S, false), "zespół: L1 gra drugi tor")
	_down(JOY_BUTTON_LEFT_SHOULDER, false)
	await _frames(30)
	await _shot("piosenka")
	await _tap(JOY_BUTTON_B)
	await _frames(20)
	_ok(g.song < 0, "zespół: ○ przerywa piosenkę")
	await _tap(JOY_BUTTON_X)
	await _frames(40)
	_ok(me.minigame == null, "zespół: □ kończy")
	# Spis przycisków: każda minigierka i gra w kasynie ma swój klawisz spod podpowiedzi.
	for id: String in ["weigh", "cross", "slot", "cups", "lift", "coin", "jack", "dice"]:
		var t: CasinoGame = load("res://scripts/casino/games/%s_game.gd" % id).new()
		_ok(Pad._game_button(t, "LMB") == "R2" and Pad._game_button(t, "Space") == Pad.TRIANGLE and Pad._game_button(t, "RMB") == Pad.CIRCLE
				and Pad._game_button(t, str(t.level + 2)) == Pad.RIGHT, "kasyno %s: przyciski" % id)
		t.free()
