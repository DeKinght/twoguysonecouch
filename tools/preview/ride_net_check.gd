extends Node
## Dwa procesy: host prowadzi busa, gość jedzie jako pasażer, rzuca, przechodzi na pakę i stoi na niej w czasie jazdy.
## Obie strony mierzą, jak bardzo druga postać (i trzymana rzecz) drga względem busa.
## godot --headless --path . res://tools/preview/ride_net_check.tscn -- host|join <port>

var bad: int = 0
var host: bool


func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "RideNet"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	Net.level_scene = "res://scenes/levels/street.tscn"
	if host:
		Net.host_game(int(a[1]))
		await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 20.0)
		await _sec(0.5)
		Net.start_game()
	else:
		await _sec(1.5)
		Net.join_game("127.0.0.1", int(a[1]))
	await _until(func() -> bool: return Net.players.size() >= 2 and get_tree().current_scene != null, 25.0)
	await _sec(2.0)
	var level: Node = get_tree().current_scene
	var van: Van = null
	for n: Node in get_tree().get_nodes_in_group("vehicles"):
		if n is Van and not n is Forklift:
			van = n
	_ok("dwóch graczy i bus", Net.players.size() == 2 and van != null)
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	var mate: int = Net.players.keys().filter(func(i: int) -> bool: return i != multiplayer.get_unique_id())[0]
	var pal: Player = Net.get_player(mate)
	if host:   # płyta nad miastem: długa prosta bez przeszkód
		van.server_park(Transform3D(Basis.IDENTITY, Vector3(0, 60.7, -150)))
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 900)
	cs.shape = box
	floor_body.add_child(cs)
	level.add_child(floor_body)
	floor_body.global_position = Vector3(0, 59.5, 0)
	await _sec(1.5)
	van.request_interact("seat0" if host else "seat1")
	await _until(func() -> bool: return van.net_seats[0] == 1 and van.net_seats[1] > 1, 5.0)
	_ok("host za kierownicą, gość obok", van.net_seats[0] == 1 and van.net_seats[1] > 1)
	if not host:
		Input.action_press("lean")
	await _until(func() -> bool: return van.crew.leaning(1), 3.0)
	await _sec(0.3)
	_ok("gość wychylony widoczny u obu", van.crew.leaning(1) and (not host or pal.visible))
	if not host:
		van.crew._ask(&"_rpc_throw", [Vector3(-1, 0.2, 0)])
	await _until(func() -> bool: return van.crew._flying.size() > 0, 3.0)
	_ok("ulotka leci u obu", van.crew._flying.size() > 0)
	if host:
		_drive(van)
	await _until(func() -> bool: return absf(van.net_speed) > 9.0, 10.0)
	if not host:
		Input.action_release("lean")
		me.leave_to_bed = true
		van.request_exit()
	await _until(func() -> bool: return van.net_seats[1] == 0, 4.0)
	await _sec(1.0)
	var who: Player = pal if host else me
	var from: Vector3 = van.to_local(who.global_position)
	var last: Vector3 = from
	var worst: float = 0.0
	var jerk: float = 0.0
	for k in 180:
		await get_tree().physics_frame
		await get_tree().process_frame
		var now: Vector3 = van.to_local(who.global_position)
		if now.distance_to(last) > 0.1:
			print("   skok %d: %.2v -> %.2v ride %s leży %s ziemia %s" % [k, last, now, who.net_ride, who.net_down, who.net_on_floor])
		worst = maxf(worst, now.distance_to(from))
		jerk = maxf(jerk, now.distance_to(last))
		last = now
	_ok("gość na pace przy %.0f km/h: w pace %s, zjechał o %.2f m, największy skok klatki %.3f m" % [van.speed_kmh(), van.is_in_cargo(who.global_position), worst, jerk],
			van.is_in_cargo(who.global_position) and worst < 1.2 and jerk < 0.12)
	await _sec(1.0)
	print("WYNIK %s: %s" % [a[0], "OK" if bad == 0 else "BŁĘDY: %d" % bad])
	get_tree().quit(bad)


func _drive(van: Van) -> void:
	for k in 60 * 14:
		if not is_instance_valid(van):
			return
		van.send_drive_input(0.8, sin(k * 0.02) * 0.12, false)
		await get_tree().physics_frame


func _until(test: Callable, most: float) -> void:
	var t: float = 0.0
	while not test.call() and t < most:
		await get_tree().process_frame
		t += get_process_delta_time()


func _sec(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _ok(text: String, good: bool) -> void:
	bad += 0 if good else 1
	print("%s %s" % ["OK  " if good else "ŹLE ", text])
