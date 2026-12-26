extends Node
## Tryb kreatywny: latanie i meble z listy, przez sieć. Host lata klawiszami, otwiera listę, stawia i usuwa, gość dostaje to samo i sam
## też stawia; potem poziom wczytuje się od nowa i meble stoją tam, gdzie stały.
## godot --headless --path . --audio-driver Dummy res://tools/preview/build_check.tscn -- host|join <port>   (dwa procesy naraz)

var bad: int = 0
var host: bool
var me: Player
var build: BuildWorld
var _turn: int = 0                    ## czyja kolej: 1 = gość zaczyna swoje, 2 = gość skończył


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "BuildCheck"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	var port: int = int(a[1]) if a.size() > 1 else 7793
	if host:
		await _host(port)
	else:
		await _guest(port)
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(bad)


func _host(port: int) -> void:
	_catalog()
	# Prawdziwy zapis gracza wraca na koniec na swoje miejsce.
	var kept: PackedByteArray = FileAccess.get_file_as_bytes(Company.CREATIVE_PATH)
	var kept_slot: int = Settings.save_slot
	DirAccess.remove_absolute(Company.CREATIVE_PATH)
	Company.use_slot(Company.CREATIVE)
	Net.host_game(port)
	await _until(func() -> bool: return Net.names.size() == 2, 40.0)
	_check("gość dołączył", Net.names.size() == 2)
	if bad > 0:
		return
	await _sec(0.5)
	Net.level_scene = Net.LEVELS.values()[0]
	Net.start_game()
	if not await _level():
		return
	await _flight()
	await _furniture()

	# Gość stawia swoje i usuwa jedno nasze.
	_rpc_turn.rpc(1)
	await _until(func() -> bool: return _turn == 2, 30.0)
	_check("gość postawił krzesło", build.pieces().any(func(it: Grabbable) -> bool: return it.get_meta("furniture")[1] == "chair"))
	_check("i usunął jeden nasz mebel", build.pieces().size() == 3)

	# Zapis i powrót: poziom od nowa, meble na swoich miejscach.
	await _sec(3.0)
	var was: Array = build.snapshot()
	_check("w zapisie %d z %d mebli" % [Company.furniture.size(), build.pieces().size()], Company.furniture.size() == was.size() and was.size() == build.pieces().size())
	Net.restart_level()
	await _sec(1.0)
	if not await _level():
		return
	await _sec(1.0)
	var now: Array = build.snapshot()
	var moved: float = 0.0
	for i in mini(was.size(), now.size()):
		moved = maxf(moved, (was[i]["xf"] as Transform3D).origin.distance_to((now[i]["xf"] as Transform3D).origin))
	_check("po wczytaniu %d mebli, najdalej %.3f m od swojego miejsca" % [now.size(), moved], now.size() == was.size() and moved < 0.05)

	# Meble poza Siedzibą znikają z miastem, a limit trzyma.
	build._server_spawn("m_kettlebell", "kettlebell", Transform3D(Basis(), Vector3(300, 1, 0)))
	build.server_cleanup(build.at_home)
	await _sec(0.8)
	_check("mebel z miasta zniknął, reszta stoi", build.pieces().size() == now.size())
	for i in BuildWorld.MAX - build.pieces().size():
		build._server_spawn("pacholek", "traffic_cone", Transform3D(Basis(), me.global_position + Vector3(0, 2.0 + i * 0.75, 0)), true)
	build.request_place("pacholek", "traffic_cone", Transform3D(Basis(), me.global_position + Vector3.UP * 2.0))
	_check("limit %d mebli" % BuildWorld.MAX, build.pieces().size() == BuildWorld.MAX)
	for it: Grabbable in build.pieces():
		it._server_destroy(false)
	await _sec(0.8)

	# W zwykłej firmie nic z tego nie działa.
	Company.creative = false
	await _tap("build")
	_check("w firmie B nic nie otwiera", get_tree().root.find_children("*", "FurnitureScreen", true, false).is_empty())
	await _double_jump()
	_check("w firmie się nie lata", not me.flying)
	build.request_place("pacholek", "traffic_cone", Transform3D(Basis(), me.global_position + Vector3.UP * 2.0))
	_check("w firmie nie da się postawić mebla", build.pieces().is_empty())
	Company.creative = true
	await _sec(2.0)
	Net.leave()
	get_tree().change_scene_to_file(Net.MENU_SCENE)
	await _sec(1.0)
	DirAccess.remove_absolute(Company.CREATIVE_PATH)
	if not kept.is_empty():
		FileAccess.open(Company.CREATIVE_PATH, FileAccess.WRITE).store_buffer(kept)
	Company.use_slot(kept_slot)


func _guest(port: int) -> void:
	for i in 12:                                   # host może wstawać dłużej niż gość
		await _sec(1.0)
		Net.join_game("127.0.0.1", port)
		await _until(func() -> bool: return Net.names.size() == 2, 3.0)
		if Net.names.size() == 2:
			break
		Net.leave()
	if not await _level():
		return
	await _until(func() -> bool: return _turn == 1, 80.0)
	await _sec(0.5)
	_check("gość widzi %d meble hosta" % build.pieces().size(), build.pieces().size() == 3)
	var boss: Player = Net.get_player(1)
	_check("gość widzi hosta z powrotem na ziemi", boss.global_position.y < me.global_position.y + 1.5)
	me.builder.pick({"kind": "krzeslo", "model": "chair", "name": "Krzesło"})
	_check("gość ma gdzie postawić krzesło", await _look_for_room())
	var ghost: Vector3 = me.builder._at.origin
	await _tap("grab")
	me.builder.stop()
	await _until(func() -> bool: return build.pieces().size() == 4, 8.0)
	_check("krzesło gościa wróciło od hosta", build.pieces().size() == 4 and build.pieces()[3].global_position.distance_to(ghost) < 0.15)
	await _sec(1.0)
	build.request_remove(build.pieces()[0])
	await _until(func() -> bool: return build.pieces().size() == 3, 8.0)
	_check("i usunięty mebel zniknął u gościa", build.pieces().size() == 3)
	build = null
	_rpc_turn.rpc(2)
	await _sec(5.0)
	if not await _level():
		return
	await _until(func() -> bool: return build.pieces().size() == 3, 20.0)
	_check("po wczytaniu gość ma te same 3 meble", build.pieces().size() == 3)
	await _sec(1.0)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_turn(n: int) -> void:
	_turn = n


func _level() -> bool:
	await _until(func() -> bool:
		return Net.players.size() == 2 and BuildWorld.of(get_tree()) != null and not LoadingScreen.busy(), 70.0)
	await _sec(1.0)
	me = Net.get_player(multiplayer.get_unique_id())
	build = BuildWorld.of(get_tree())
	_check("poziom wczytany", me != null and build != null)
	return me != null and build != null


## Każdy model z katalogu jest na liście dokładnie raz.
func _catalog() -> void:
	var seen: Dictionary = {}
	var count: int = 0
	for g: Array in FurnitureCatalog.groups():
		for it: Dictionary in g[1]:
			count += 1
			seen[it["model"]] = true
	var missing: Array = []
	for kind: String in ItemCatalog.KINDS:
		missing.append_array(ItemCatalog.models_for(kind).filter(func(m: String) -> bool: return not seen.has(m)))
	_check("%d mebli na liście, bez powtórek, brakuje: %s" % [count, str(missing)], missing.is_empty() and count == seen.size())
	_check("każdy rodzaj ma swój dział", FurnitureCatalog.groups().back()[0] != FurnitureCatalog.OTHER)
	_check("„lozko” znajduje łóżka", FurnitureCatalog.search("lozko").size() >= 4 and FurnitureCatalog.search("LÓŻKO pikow").size() <= 1)


func _flight() -> void:
	var ground: float = me.global_position.y
	await _double_jump()
	_check("dwa skoki: lot", me.flying)
	await _sec(1.0)
	var y: float = me.global_position.y
	await _sec(1.0)
	_check("wisi w miejscu (%.2f m nad podłogą, dryf %.3f)" % [y - ground, me.global_position.y - y], absf(me.global_position.y - y) < 0.05 and y > ground + 0.2)
	await _hold(["jump"], 0.35)
	var up: float = me.global_position.y
	_check("skok w górę: +%.2f m" % (up - y), up > y + 0.5)
	await _hold(["jump", "sprint"], 2.0)
	var top: float = me.global_position.y
	_check("dach zatrzymuje na %.1f m" % top, top < 14.0)
	await _hold(["move_forward", "sprint"], 2.0)
	_check("ściana w pełnym pędzie nie przewraca", me.flying and not me.is_down() and me.global_position.is_finite())
	await _double_jump()
	_check("dwa skoki: koniec lotu", not me.flying)
	await _until(func() -> bool: return me.is_on_floor(), 6.0)
	await _sec(0.3)
	_check("miękkie lądowanie z %.1f m" % (top - me.global_position.y), me.is_on_floor() and not me.is_down())
	await _double_jump()
	await _hold(["jump"], 0.3)
	await _hold(["crouch"], 1.5)
	_check("kucanie do podłogi: ląduje", not me.flying and me.is_on_floor())
	me.unstuck()
	await _sec(0.5)


func _furniture() -> void:
	await _tap("build")
	await _sec(0.3)
	var screens: Array = get_tree().root.find_children("*", "FurnitureScreen", true, false)
	_check("B otwiera listę i blokuje sterowanie", screens.size() == 1 and Settings.input_blocked())
	if screens.is_empty():
		return
	var screen: FurnitureScreen = screens[0]
	for i in FurnitureCatalog.groups().size():
		screen._open_group(i)
		if screen._grid.get_child_count() != (FurnitureCatalog.groups()[i][1] as Array).size():
			_check("dział %d ma swoje karty" % i, false)
	screen._search.text = "kanapa po pradziadku"
	screen._fill()
	_check("wyszukiwarka: 1 karta", screen._grid.get_child_count() == 1)
	(screen._grid.get_child(0) as Button).pressed.emit()
	await _sec(0.4)
	_check("kanapa pod celownikiem, sterowanie wraca", me.builder.active() and not Settings.input_blocked())

	# Szukamy kierunku, w którym jest miejsce, i stawiamy.
	var free: bool = await _look_for_room()
	_check("jest miejsce na podłodze", free)
	var ghost: Transform3D = me.builder._at
	await _tap("grab")
	await _sec(1.5)
	_check("LPM stawia kanapę", build.pieces().size() == 1)
	if build.pieces().is_empty():
		return
	var sofa: Grabbable = build.pieces()[0]
	_check("stoi tam, gdzie podgląd (%.2f m)" % sofa.global_position.distance_to(ghost.origin), sofa.global_position.distance_to(ghost.origin) < 0.1 and sofa.global_basis.y.y > 0.99)
	_check("nic nie kosztuje i się nie psuje", not sofa.has_value() and sofa.item_name == "Kanapa po pradziadku")
	await _sec(1.0)
	_check("chwytak czeka, póki mebel jest pod celownikiem", me.grabber.held == null and me.builder.active())

	# Kółko obraca, sufit i ściana też dają miejsce na podłodze.
	var yaw: float = me.builder._yaw
	me.builder._input(_wheel())
	_check("kółko obraca o 15°", absf(wrapf(me.builder._yaw - yaw, -PI, PI) - Builder.TURN) < 0.001)
	me.builder.pick({"kind": "m_lampa", "model": "lampa_stojaca", "name": "Lampa stojąca"})
	var walls: int = 0
	for i in 24:
		_look(TAU * i / 24.0, 0.05)
		await get_tree().physics_frame
		await get_tree().physics_frame
		walls += int(me.builder.fits)
	_check("lampa przy ścianie: mieści się w %d z 24 kierunków" % walls, walls >= 8)
	for k in 2:
		await _look_for_room()
		await _tap("grab")
		await _sec(0.5)
	_check("dwie lampy z rzędu", build.pieces().size() == 3)

	# Z usuwa to, na co się patrzy, PPM chowa.
	var lamp: Grabbable = build.pieces()[2]
	await _until(func() -> bool: return lamp.linear_velocity.length() < 0.05, 4.0)
	await _carry(lamp)
	_look_at(lamp.global_position)
	await _sec(0.2)
	_check("celownik widzi lampę", me.builder.aimed_piece() == lamp)
	await _tap("build_remove")
	await _sec(0.8)
	_check("Z usuwa lampę", build.pieces().size() == 2)
	await _look_for_room()
	await _tap("grab")
	await _sec(0.4)
	_check("i stawia się nową", build.pieces().size() == 3)
	var e := InputEventAction.new()
	e.action = "rotate"
	e.pressed = true
	me.builder._input(e)
	_check("PPM chowa mebel", not me.builder.active() and not me.builder.fits)
	await _tap("grab")
	_check("bez mebla LPM nic nie stawia", build.pieces().size() == 3)


## W locie nosi się jak na ziemi: łapie lampę, wzbija się z nią i odstawia. Potem znowu wybiera lampę z listy.
func _carry(lamp: Grabbable) -> void:
	me.builder.stop()
	var way: Vector3 = lamp.global_position - me.global_position
	way.y = 0.0
	me.global_position = lamp.global_position - way.normalized() * 1.3
	me.global_position.y = 0.02
	await _sec(0.3)
	_look_at(lamp.global_position)
	await _sec(0.3)
	var low: float = lamp.global_position.y
	Input.action_press("grab")
	await _sec(0.4)
	await _double_jump()
	await _hold(["jump"], 0.35)
	_check("w locie niesie lampę (+%.2f m)" % (lamp.global_position.y - low), me.flying and me.grabber.held == lamp and lamp.global_position.y > low + 0.4)
	await _hold(["crouch"], 1.2)
	Input.action_release("grab")
	await _until(func() -> bool: return lamp.linear_velocity.length() < 0.05, 4.0)
	await _sec(0.5)
	me.builder.pick({"kind": "m_lampa", "model": "lampa_stojaca", "name": "Lampa stojąca"})


func _wheel() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_UP
	e.pressed = true
	return e


func _look(yaw: float, pitch: float) -> void:
	me.rotation.y = yaw
	me._pitch = pitch
	me.head.rotation.x = pitch


func _look_at(at: Vector3) -> void:
	var way: Vector3 = at - me.camera.global_position
	_look(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


## Obraca się, aż mebel zmieści się na podłodze (nie na innym meblu, z którego by spadł).
func _look_for_room() -> bool:
	await _sec(Builder.REPEAT + 0.1)
	for pitch: float in [-0.35, -0.5, -0.25, -0.7]:
		for i in 24:
			_look(TAU * i / 24.0, pitch)
			await get_tree().physics_frame
			await get_tree().physics_frame
			if me.builder.fits and me.builder._at.origin.y - me.builder._size.y * 0.5 < 0.1:
				await get_tree().physics_frame
				return me.builder.fits
	return false


func _tap(action: String) -> void:
	Input.action_press(action)
	await _ticks(3)
	Input.action_release(action)
	await _ticks(3)


func _double_jump() -> void:
	await _tap("jump")
	await _tap("jump")


func _hold(actions: Array, time: float) -> void:
	for a: String in actions:
		Input.action_press(a)
	await _sec(time)
	for a: String in actions:
		Input.action_release(a)
	await _sec(0.3)


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _until(done: Callable, limit: float) -> void:
	var end: int = Time.get_ticks_msec() + int(limit * 1000.0)
	while not done.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _sec(time: float) -> void:
	await get_tree().create_timer(time).timeout


func _check(what: String, ok: bool) -> void:
	print(("  OK   " if ok else "  ŹLE  ") + what)
	bad += int(not ok)
