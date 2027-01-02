extends Node
## Granie lokalnie. Sam: menu -> Siedziba bez Steama. We dwóch: wybór padów w menu, podzielony ekran w jednej grze, ruch, rzeczy, menu, zlecenie, wyjście.
## godot --headless --path . --audio-driver Dummy res://tools/preview/couch_check.tscn -- [dwoch|sam|pady|zlecenie|calosc|zabawy|malpa <hq|miasto|kasyno|noc|dom> <ziarno>]

const P2: int = 4                     ## numer pada drugiego gracza

var bad: int = 0
var part: String = "dwoch"
var menu: Control


func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	part = a[0] if a.size() > 0 else part
	if "kasyno" in a:
		Company.career = true
		Company.renoma = ProgressCatalog.need(2)      # dopiero wtedy stoi w mieście
		Company.casino = {}
		Company._save()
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
		_:
			await _pair()
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(mini(bad, 1))


func _ok(fine: bool, text: String) -> void:
	print(("OK   " if fine else "ŹLE  ") + text)
	bad += int(not fine)


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Tyle prawdziwego czasu (podwójny pad i ponowne [E] liczą go z zegara, a test bywa szybszy niż zegar).
func _real(ms: int) -> void:
	var end: int = Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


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
	await _real(300)
	await _press(P2, JOY_BUTTON_Y)
	_ok(Couch.guest_pad == P2 and Couch.ready_to_play(), "drugi pad to drugi gracz")
	Input.joy_connection_changed.emit(P2, false)
	_ok(Couch.guest_pad == -1 and menu._local._start.disabled, "odłączony pad: znowu czekamy")
	menu._show(menu.Page.MAIN)
	await _sec(0.2)
	_ok(not Couch.picking and not Couch.takes(InputEventJoypadButton.new()), "poza tą stroną każdy pad steruje menu")


func _pair() -> void:
	menu._local._pick(true)
	await _press(P2, JOY_BUTTON_A)
	menu._way = menu.Way.SPLIT
	menu._on_local_host()
	_ok(Couch.role == Couch.HOST and Couch.view != null, "podzielony ekran w tej samej grze")
	var at: int = Time.get_ticks_msec()
	var there: bool = await _until(func() -> bool: return Net.get_player(1) != null and Net.get_player(2) != null and not LoadingScreen.busy(), 60.0)
	_ok(there, "obaj stoją w Siedzibie po %.1f s" % ((Time.get_ticks_msec() - at) / 1000.0))
	if not there:
		return
	await _sec(0.5)
	var me: Player = Net.get_player(1)
	var mate: Player = Net.get_player(2)
	var rank: Node = get_tree().get_first_node_in_group("rank_screen")
	if rank != null:
		_ok(not Couch._halved, "kartka o nowej randze na całej szerokości")
		await _press(P2, JOY_BUTTON_B)
		await _sec(0.6)
		_ok(get_tree().get_first_node_in_group("rank_screen") == null and Couch._mouse == [Input.MOUSE_MODE_CAPTURED, Input.MOUSE_MODE_CAPTURED] and not Net.input_locked, "drugi gracz ją zamyka i obaj sterują")
	_ok(Couch._halved and me.is_local and mate.is_local, "ekran podzielony, obaj są „u siebie”")
	_ok(me.get_viewport() == get_tree().root and mate.get_viewport() == Couch.view and mate.get_world_3d() == me.get_world_3d(), "dwa widoki, jeden świat")
	_ok(get_tree().root.get_camera_3d() == me.camera and Couch.view.get_camera_3d() == mate.camera, "każdy patrzy swoimi oczami")
	_ok(Couch.half(0).merge(Couch.half(1)).size == get_window().size and not Couch.half(0).intersects(Couch.half(1)), "połówki wypełniają okno: %s %s" % [Couch.half(0), Couch.half(1)])
	_ok(Net.look_of(2).get("hat") != Net.look_of(1).get("hat"), "drugi gracz ma inny strój")
	await _walk(me, mate)
	match part:
		"zlecenie":
			await _job()
		"calosc":
			await _whole(me, mate)
		"zabawy":
			await _play(me, mate)
		"malpa":
			await _monkey(me, mate)
		_:
			await _things(me, mate)
			await _menus(me, mate)
	Net.leave()
	get_tree().change_scene_to_file(Net.MENU_SCENE)
	await _sec(1.0)
	_ok(Couch.role == Couch.NONE and Couch.view == null and get_tree().get_multiplayer() is SceneMultiplayer, "wyjście wraca do zwykłego grania")
	_ok(get_tree().current_scene != null and get_tree().current_scene.scene_file_path == Net.MENU_SCENE, "jesteśmy w menu")


func _walk(me: Player, mate: Player) -> void:
	var at: Vector3 = mate.global_position
	var mine: Vector3 = me.global_position
	var far: float = 0.0
	for turn in 4:                    # któryś kierunek jest wolny
		_axis(P2, JOY_AXIS_LEFT_X if turn % 2 == 1 else JOY_AXIS_LEFT_Y, -1.0 if turn < 2 else 1.0)
		await _sec(1.0)
		_axis(P2, JOY_AXIS_LEFT_X if turn % 2 == 1 else JOY_AXIS_LEFT_Y, 0.0)
		await _sec(0.3)
		far = maxf(far, mate.global_position.distance_to(at))
	_ok(far > 0.8, "pad drugiego gracza rusza jego postacią (%.1f m)" % far)
	_ok(me.global_position.distance_to(mine) < 0.3 and not Pad.active, "pierwszy stoi i dalej gra na klawiaturze (%.2f m)" % me.global_position.distance_to(mine))
	var head: float = mate.rotation.y
	var my_head: float = me.rotation.y
	_axis(P2, JOY_AXIS_RIGHT_X, 1.0)
	await _sec(0.5)
	_axis(P2, JOY_AXIS_RIGHT_X, 0.0)
	_ok(absf(angle_difference(head, mate.rotation.y)) > 0.3 and is_equal_approx(my_head, me.rotation.y), "prawa gałka obraca tylko drugiego")
	at = mate.global_position
	far = 0.0
	for key: Key in [KEY_W, KEY_A, KEY_S, KEY_D]:
		_key(key, true)
		await _sec(0.8)
		_key(key, false)
		await _sec(0.2)
		far = maxf(far, me.global_position.distance_to(mine))
	_ok(far > 0.8 and mate.global_position.distance_to(at) < 0.3, "klawiatura rusza tylko pierwszym (%.1f m, drugi %.2f m)" % [far, mate.global_position.distance_to(at)])


func _key(key: Key, on: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = on
	Input.parse_input_event(ev)


## Rzecz w ręku, auto: każdy robi swoje i swoim przyciskiem.
func _things(me: Player, mate: Player) -> void:
	var items: Array[Node] = get_tree().get_nodes_in_group("grabbables").filter(func(g: Grabbable) -> bool: return g.mass < 12.0 and g.is_visible_in_tree() and g.size.length() < 1.2 and not g.freeze and g.holders.is_empty())
	_ok(items.size() >= 2, "są rzeczy do noszenia (%d)" % items.size())
	var a: Grabbable = items[0]
	var b: Grabbable = items[1]
	await _face(mate, b)
	_axis(P2, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _sec(0.7)
	_ok(mate.grabber.held == b and me.grabber.held == null and b.holders.keys() == [2], "drugi trzyma %s, pierwszy nic" % b.item_name)
	await _face(me, a)
	_mouse(true)
	await _sec(0.7)
	_ok(me.grabber.held == a and mate.grabber.held == b and a.holders.keys() == [1], "obaj niosą naraz: pierwszy %s" % a.item_name)
	await _sec(2.5)
	_ok(mate.grabber.held == b, "po chwili dalej trzyma (gospodarz go nie rozłącza)")
	_axis(P2, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _sec(0.4)
	_ok(mate.grabber.held == null and me.grabber.held == a, "puszcza tylko ten, kto puścił spust")
	_mouse(false)
	await _sec(0.4)
	_ok(me.grabber.held == null, "pierwszy też puszcza")
	Couch.as_peer(1, mate.request_knockdown.bind(Vector3(0, 1, 2), 1.0))
	await _sec(0.4)
	_ok(mate.is_down() and not me.is_down(), "przewraca się ten, który dostał")
	await _sec(3.0)
	_ok(not mate.is_down(), "i wstaje")
	var van: Van = get_tree().get_nodes_in_group("vehicles").filter(func(v: Van) -> bool: return not v is StolenCar)[0]
	Couch.as_peer(2, van.request_interact.bind("seat%d" % Van.SEAT_DRIVER))
	Couch.as_peer(1, van.request_interact.bind("seat%d" % Van.SEAT_PASSENGER))
	await _sec(1.5)
	_ok(van.driver_id() == 2 and mate.vehicle == van and me.vehicle == van, "drugi kierowcą, pierwszy pasażerem")
	_ok(not Couch.view.get_camera_3d() == get_tree().root.get_camera_3d(), "każdy ma w aucie własną kamerę")
	var at: Vector3 = van.global_position
	_axis(P2, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _sec(2.0)
	_axis(P2, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_ok(van.global_position.distance_to(at) > 1.0, "drugi jedzie busem (%.1f m)" % van.global_position.distance_to(at))
	_axis(P2, JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _sec(1.0)
	_axis(P2, JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _press(P2, JOY_BUTTON_X)
	_key(KEY_E, true)
	await _sec(0.1)
	_key(KEY_E, false)
	await _sec(1.5)
	_ok(mate.vehicle == null and me.vehicle == null, "obaj wysiadają swoim przyciskiem")


## Staje przed rzeczą i patrzy na nią.
func _face(p: Player, g: Grabbable) -> void:
	var from: Vector3 = g.global_position + Vector3(0, 0, 1.3).rotated(Vector3.UP, 0.0)
	for turn in 8:                  # z której strony jest wolne miejsce
		var at: Vector3 = g.global_position + Vector3(0, 0, 1.2).rotated(Vector3.UP, turn * TAU / 8.0)
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, g.global_position)
		q.exclude = [p.get_rid()]
		var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and hit["collider"] == g:
			from = at
			break
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(from.x, maxf(p.global_position.y, 0.05), from.z)
	await get_tree().physics_frame
	var to: Vector3 = g.global_position - p.camera.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	p.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _sec(0.15)


func _mouse(on: bool) -> void:
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.button_mask = MOUSE_BUTTON_MASK_LEFT if on else 0
	tap.pressed = on
	Input.parse_input_event(tap)


## Menu, komputer, warsztat, przebieralnia: otwierają się temu, kto otworzył, a drugi gra dalej.
func _menus(me: Player, mate: Player) -> void:
	await _press(P2, JOY_BUTTON_START)
	await _sec(0.4)
	var his: PauseMenu = mate.get_node("HUD").find_children("*", "PauseMenu", true, false)[0]
	var mine: PauseMenu = me.get_node("HUD").find_children("*", "PauseMenu", true, false)[0]
	_ok(his.visible and not mine.visible and not Settings.menu_open and _open(2), "Options drugiego otwiera menu tylko u niego")
	var at: Vector3 = me.global_position
	var far: float = 0.0
	for key: Key in [KEY_W, KEY_S]:
		_key(key, true)
		await _sec(0.5)
		_key(key, false)
		far = maxf(far, me.global_position.distance_to(at))
	_ok(far > 0.5, "pierwszy chodzi, gdy drugi jest w menu (%.1f m)" % far)
	await _click_his(his, "_show_settings")
	_ok(not his.find_children("*", "SettingsPanel", true, false).filter(func(c: Control) -> bool: return c.is_visible_in_tree()).is_empty(), "drugi klika padem w ustawienia")
	await _press(P2, JOY_BUTTON_B)
	await _press(P2, JOY_BUTTON_B)
	await _sec(0.3)
	_ok(not his.visible and not _open(2), "i wychodzi z menu")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _sec(0.4)
	_ok(mine.visible and not his.visible and Settings.menu_open and not _open(2), "Esc pierwszego otwiera menu tylko u niego")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _sec(0.4)
	_ok(not mine.visible and not Settings.menu_open, "i zamyka")
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	for i: int in [1, 2]:
		var p: Player = Net.get_player(i)
		p.global_position = pc.global_position + Vector3(0, 0, 1.2).rotated(Vector3.UP, pc.global_rotation.y)
		await _sec(0.2)
		Couch.as_peer(i, pc.interact)
		await _sec(2.2)
		var port: Viewport = get_tree().root if i == 1 else Couch.view as Viewport
		_ok(pc.user_id == i and _open(i) and not _open(3 - i) and pc._screen_ui != null and pc._screen_ui.get_viewport() == port and port.get_camera_3d() == pc._screen_ui._camera, "komputer: siedzi gracz %d i widzi go na swojej połowie (użytkownik %d, menu %s %s, ekran %s)" % [i, pc.user_id, _open(1), _open(2), pc._screen_ui])
		_ok(Net.get_player(3 - i).get_viewport().get_camera_3d() == Net.get_player(3 - i).camera, "drugi z nich patrzy dalej swoimi oczami")
		if i == 1:
			_key(KEY_ESCAPE, true)
			_key(KEY_ESCAPE, false)
		else:
			await _press(P2, JOY_BUTTON_B)
		await _sec(1.6)
		_ok(pc.user_id == 0 and not _open(i) and port.get_camera_3d() == p.camera, "gracz %d wstaje od komputera" % i)
	var closet: Node = get_tree().current_scene.find_children("*", "Wardrobe", true, false)[0]
	for i: int in [1, 2]:
		Couch.as_peer(i, closet.interact)
		await _sec(0.5)
		var s: Node = get_tree().root.find_children("*", "OutfitScreen", true, false)[0] if not get_tree().root.find_children("*", "OutfitScreen", true, false).is_empty() else null
		_ok(s != null and s.get_viewport() == (get_tree().root if i == 1 else Couch.view as Viewport) and _open(i) and not _open(3 - i), "szafa otwiera się graczowi %d" % i)
		if s != null:
			Couch.as_peer(i, s.close)
		await _sec(0.4)
		_ok(not _open(i), "i zamyka")
	var bench: Node = get_tree().current_scene.find_children("*", "Workbench", true, false)[0]
	for i: int in [1, 2]:
		Couch.as_peer(i, bench.interact)
		await _sec(1.8)
		var list: Array[Node] = get_tree().root.find_children("*", "ModShopMenu", true, false)
		var port: Viewport = get_tree().root if i == 1 else Couch.view as Viewport
		_ok(list.size() == 1 and list[0].get_viewport() == port and port.get_camera_3d() == list[0]._camera and _open(i) and not _open(3 - i), "warsztat otwiera się graczowi %d" % i)
		if not list.is_empty():
			Couch.as_peer(i, list[0].close)
		await _sec(1.6)
		_ok(not _open(i) and port.get_camera_3d() == Net.get_player(i).camera and bench.user_id == 0, "i zamyka")


## Czy gracz ma otwarte menu.
func _open(i: int) -> bool:
	var was: int = Couch.who
	Couch.who = Couch.TWO if i == 2 else Couch.ONE
	var on: bool = Settings.menu_open
	Couch.who = was
	return on


## Kursor z pada drugiego gracza na przycisk, który woła tę metodę, i ✕.
func _click_his(where: Node, method: StringName) -> void:
	for c: BaseButton in where.find_children("*", "BaseButton", true, false):
		if c.is_visible_in_tree() and not c.disabled and c.pressed.is_connected(Callable(where, method)):
			Couch.second._cursor = (c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)).get_center()
			_axis(P2, JOY_AXIS_LEFT_X, 0.25)
			await _sec(0.08)
			_axis(P2, JOY_AXIS_LEFT_X, 0.0)
			await _sec(0.05)
			await _press(P2, JOY_BUTTON_A)
			await _sec(0.4)
			return
	_ok(false, "w menu nie ma przycisku %s" % method)


## Ekran na całą szerokość: drugi gracz najeżdża swoim padem na przycisk z tym napisem i go wciska.
func _press_button(where: Node, text: String) -> void:
	for b: Button in where.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text == text:
			Couch.who = Couch.TWO
			Couch.second._put_cursor((b.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, b.size)).get_center())
			Couch.who = Couch.ANY
			await _sec(0.1)
			await _press(P2, JOY_BUTTON_A)
			await _sec(0.5)
			return
	_ok(false, "nie ma przycisku %s" % text)


func _job() -> void:
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	var hq: Node = get_tree().current_scene
	pc._broadcast(0, JobBoard.test_id(1, "winda"), 1, 4242)
	_ok(await _until(func() -> bool: return LoadingScreen.busy(), 10.0), "zlecenie pokazuje wczytywanie")
	for i in 3:
		await get_tree().process_frame
	_ok(not Couch._halved, "wczytywanie zlecenia na całej szerokości")
	var at: int = Time.get_ticks_msec()
	_ok(await _until(func() -> bool: return not LoadingScreen.busy(), 90.0) and hq.world != null, "zlecenie gotowe (%.1f s)" % ((Time.get_ticks_msec() - at) / 1000.0))
	await _sec(5.0)
	_ok(Couch._halved and Net.get_player(1) != null and Net.get_player(2) != null, "na mapie zlecenia znowu dwie połowy")


## Minigierki: każdy w swojej i obaj w jednej.
func _play(me: Player, mate: Player) -> void:
	var scene: Node = get_tree().current_scene
	var darts: MiniGame = scene.find_child("Rzutki", true, false)
	var hammer: MiniGame = scene.find_child("Silomierz", true, false)
	var arcade: MiniGame = scene.find_child("Automat", true, false)
	for i: int in [1, 2]:
		var g: MiniGame = hammer if i == 1 else arcade
		Net.get_player(i).global_position = g.to_global(g.spot(0).origin + Vector3(0, 0.05, 0))
		await _sec(0.3)
		Couch.as_peer(i, g.join.bind(-1))
	await _sec(1.8)
	_ok(me.minigame == hammer and mate.minigame == arcade, "pierwszy przy siłomierzu, drugi na automacie")
	_ok(get_tree().root.get_camera_3d() != me.camera and Couch.view.get_camera_3d() != mate.camera and get_tree().root.get_camera_3d() != Couch.view.get_camera_3d(), "każdy ma kamerę swojej gry")
	_key(KEY_E, true)
	await _sec(0.1)
	_key(KEY_E, false)
	await _sec(1.0)
	_ok(me.minigame == null and mate.minigame == arcade, "pierwszy odchodzi, drugi gra dalej")
	await _press(P2, JOY_BUTTON_X)
	await _sec(1.0)
	_ok(mate.minigame == null and Couch.view.get_camera_3d() == mate.camera and get_tree().root.get_camera_3d() == me.camera, "obaj skończyli i widzą swoimi oczami")
	for i: int in [1, 2]:
		Net.get_player(i).global_position = darts.to_global(darts.spot(i - 1).origin + Vector3(0, 0.05, 0))
		await _sec(0.3)
		Couch.as_peer(i, darts.join.bind(-1))
		await _real(500)
	await _sec(1.2)
	_ok(me.minigame == darts and mate.minigame == darts and darts.count() == 2, "obaj w jednej grze w rzutki")
	for i: int in [1, 2]:
		Couch.as_peer(i, darts.leave)
	await _sec(1.2)
	_ok(me.minigame == null and mate.minigame == null, "i obaj wychodzą")


## Obaj wciskają, co popadnie (w Siedzibie, na zleceniu, w nocy, w kasynie): ma nie być błędów w logu.
func _monkey(me: Player, mate: Player) -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var place: String = a[1] if a.size() > 1 else "hq"
	var rng := RandomNumberGenerator.new()
	rng.seed = int(a[2]) if a.size() > 2 else 1
	if place in ["kasyno", "miasto", "noc"]:
		var hq: Node = get_tree().current_scene
		var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
		var what: String = HeistCatalog.contracts(maxi(1, pc.board_seed))[rng.seed % 3]["id"] if place == "noc" else JobComputer.FREE_ROAM
		pc._broadcast(0, what, 1, 7919 * (rng.seed if place == "miasto" else 3))
		await _until(func() -> bool: return LoadingScreen.busy(), 10.0)
		_ok(await _until(func() -> bool: return not LoadingScreen.busy() and hq.world != null, 80.0), "%s wczytane" % place)
		await _sec(1.5)
		if place == "kasyno":
			await _casino(hq, me, mate)
		elif place == "noc":
			_ok(pc.heist != null and pc.heist._works.size() == 2, "we włamaniu każdy ma swoje wytrychy")
	elif place != "hq":
		var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
		pc._broadcast(0, JobBoard.test_id(rng.seed, place), 1, 4242 + rng.seed)
		await _until(func() -> bool: return LoadingScreen.busy(), 10.0)
		await _until(func() -> bool: return not LoadingScreen.busy(), 60.0)
		await _sec(1.0)
	var spots: Array[Node] = _spots(place)
	var buttons: Array[JoyButton] = [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_X, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_STICK,
			JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_START, JOY_BUTTON_BACK]
	var keys: Array[Key] = [KEY_SPACE, KEY_CTRL, KEY_E, KEY_E, KEY_E, KEY_Q, KEY_F, KEY_R, KEY_X, KEY_T, KEY_G, KEY_1, KEY_2, KEY_TAB, KEY_N, KEY_B, KEY_ESCAPE, KEY_SHIFT, KEY_H]
	var did: int = 0
	for step in (220 if place == "hq" else 90):
		if not is_instance_valid(me) or not is_instance_valid(mate) or not Net.game_started:
			break                            # ktoś wyszedł z gry w menu
		if step % 12 == 0 and not spots.is_empty():
			for p: Player in [me, mate]:
				var to := spots[rng.randi() % spots.size()] as Node3D
				if p.vehicle == null and p.minigame == null and is_instance_valid(to):
					p.global_position = to.global_position + Vector3(rng.randf_range(-1, 1), 0.3, rng.randf_range(-1, 1))
					var look: Vector3 = to.global_position - p.global_position
					p.rotation.y = atan2(-look.x, -look.z)
		_axis(P2, JOY_AXIS_LEFT_X, rng.randf_range(-1, 1))
		_axis(P2, JOY_AXIS_LEFT_Y, rng.randf_range(-1, 1))
		_axis(P2, JOY_AXIS_RIGHT_X, rng.randf_range(-1, 1))
		_axis(P2, JOY_AXIS_TRIGGER_RIGHT, float(rng.randi() % 2))
		_axis(P2, JOY_AXIS_TRIGGER_LEFT, float(rng.randi() % 5 == 0))
		var b: JoyButton = buttons[rng.randi() % buttons.size()]
		var k: Key = keys[rng.randi() % keys.size()]
		var w: Key = [KEY_W, KEY_A, KEY_S, KEY_D][rng.randi() % 4]
		_hold(P2, b, true)
		_key(k, true)
		_key(w, true)
		_mouse(rng.randi() % 2 == 0)
		var turn := InputEventMouseMotion.new()
		turn.relative = Vector2(rng.randf_range(-300, 300), rng.randf_range(-60, 60))
		Input.parse_input_event(turn)
		await _sec(rng.randf_range(0.05, 0.25))
		_hold(P2, b, false)
		_key(k, false)
		_key(w, false)
		did += 1
	_mouse(false)
	print("   %s: %d wciśnięć" % [place, did])


## Kasyno w mieście: obaj wchodzą, drugi kupuje żetony dla ekipy, każdy siada do swojej gry.
func _casino(hq: Node, me: Player, mate: Player) -> void:
	var c: CasinoHouse = hq.world.casino
	_ok(c != null, "w mieście stoi kasyno")
	if c == null:
		return
	me.global_position = c.to_global(Vector3(3.3, 0.4, -1.9))
	mate.global_position = c.to_global(Vector3(2.3, 0.4, -1.9))
	await _sec(1.5)
	c.bank.server_open(3000, 1000, "")
	var ids: Array = c.games.keys()
	for i: int in [1, 2]:
		var g: CasinoGame = c.games[ids[i * 2]]
		Net.get_player(i).global_position = g.to_global(g.spot(0).origin + Vector3(0, 0.05, 0))
	await _sec(1.0)
	for i: int in [1, 2]:
		var g: CasinoGame = c.games[ids[i * 2]]
		Couch.as_peer(i, g.join.bind(0))
		await _real(500)
	await _sec(1.0)
	_ok(me.minigame == c.games[ids[2]] and mate.minigame == c.games[ids[4]], "każdy przy swojej grze w kasynie (%s, %s)" % [ids[2], ids[4]])
	for i: int in [1, 2]:
		var g: CasinoGame = c.games[ids[i * 2]]
		Couch.as_peer(i, func() -> void:
			_ok(g.hud != null and is_instance_valid(g.hud) and g.hud.get_viewport() == Couch.views()[i - 1], "gracz %d ma HUD gry na swojej połowie" % i)
			for q: Dictionary in g.buttons():
				if q.get("key", "") == "Space":
					g.click(q["id"]))
	await _sec(6.0)
	var t: Dictionary = c.bank.totals
	print("   stawki: ", t)
	for i: int in [1, 2]:
		Couch.as_peer(i, c.games[ids[i * 2]].leave)
	await _sec(1.5)
	_ok(me.minigame == null and mate.minigame == null, "i obaj wstają od gier")


## Zlecenie od początku do podsumowania, potem drugie: obaj niosą, kończą przy komputerze, zamykają podsumowanie i jadą znowu.
func _whole(me: Player, mate: Player) -> void:
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	var hq: Node = get_tree().current_scene
	var home: Array[Vector3] = [me.global_position, mate.global_position]
	for round_ in 2:
		pc._broadcast(0, JobBoard.test_id(round_ + 1, "winda"), 1, 4242 + round_)
		await _until(func() -> bool: return LoadingScreen.busy(), 10.0)
		_ok(await _until(func() -> bool: return not LoadingScreen.busy() and hq.world != null, 90.0), "zlecenie %d gotowe" % (round_ + 1))
		await _sec(2.0)
		var things: Array = pc.session.item_states()
		_ok(not things.is_empty(), "jest co wozić (%d)" % things.size())
		me.global_position = home[0]
		mate.global_position = home[1]
		await _sec(0.3)
		var mine: Array = get_tree().get_nodes_in_group("grabbables").filter(func(g: Grabbable) -> bool: return g.mass < 12.0 and g.is_visible_in_tree() and g.size.length() < 1.2 and not g.freeze and g.holders.is_empty() and not hq.world.is_ancestor_of(g))
		var theirs: Array = hq.world.find_children("*", "Grabbable", true, false).filter(func(g: Grabbable) -> bool: return g.mass < 15.0 and g.stowed == null and g.size.length() < 1.6)
		theirs[0].freeze = false                                # rzecz klienta przywieziona do Siedziby
		theirs[0].global_position = mine[1].global_position + Vector3(0, 0.6, 0)
		await _sec(0.6)
		await _face(mate, theirs[0])
		_axis(P2, JOY_AXIS_TRIGGER_RIGHT, 1.0)
		await _sec(0.6)
		await _face(me, mine[0])
		_mouse(true)
		await _sec(0.6)
		_ok(me.grabber.is_holding() and mate.grabber.is_holding(), "obaj coś trzymają")
		for door: Node in [pc.gate, pc.front_door]:
			if door != null and door.is_open:
				door.is_open = false
		_ok(pc.finish_blocker() == "", "można kończyć: „%s”" % pc.finish_blocker())
		pc._broadcast(2, pc.accepted_job, 1, pc.world_seed)      # kończy drugi gracz, przy komputerze
		await _sec(0.6)
		_ok(pc._screen_ui != null and pc._screen_ui.get_viewport() == Couch.view, "komputer otwarty na połowie drugiego")
		Couch.as_peer(2, pc.request_finish)
		await _sec(0.5)
		_mouse(false)
		_axis(P2, JOY_AXIS_TRIGGER_RIGHT, 0.0)
		_ok(not me.grabber.is_holding() and not mate.grabber.is_holding(), "obaj puścili rzeczy, zanim zniknęło miasto")
		var sum: Node = get_tree().get_first_node_in_group("summary")
		_ok(sum != null and not Couch._halved, "podsumowanie na całej szerokości")
		await _sec(4.0)
		if sum != null:
			await _press_button(sum, "Next")
		_ok(get_tree().get_first_node_in_group("summary") == null, "drugi gracz zamyka podsumowanie padem")
		await _sec(3.0)
		_ok(Couch._halved and is_instance_valid(me) and is_instance_valid(mate), "po podsumowaniu znowu dwie połowy")
		_ok(Couch._mouse == [Input.MOUSE_MODE_CAPTURED, Input.MOUSE_MODE_CAPTURED] and not Net.input_locked, "i obaj znowu sterują")
		_ok((AwardTracker.results.get("stats", {}) as Dictionary).size() == 2, "nagrody liczą obu graczy")


## Gdzie jest co robić: przedmioty, minigierki, auta, klient, szafki.
func _spots(place: String) -> Array[Node]:
	var out: Array[Node] = []
	out.append_array(get_tree().get_nodes_in_group("vehicles"))
	out.append_array(get_tree().get_nodes_in_group("grabbables").filter(func(g: Node) -> bool: return (g as Node3D).is_visible_in_tree()).slice(0, 25))
	var all: Node = get_tree().current_scene
	for kind: String in ["MiniGame", "CasinoGame", "JobComputer", "Workbench", "Wardrobe", "JobClient", "CasinoWindow", "Storage", "Door", "HeistSpot"]:
		out.append_array(all.find_children("*", kind, true, false).slice(0, 12))
	return out
