extends Node
## Ile kosztuje klatka u gościa i u hosta w tym samym zleceniu (dwa procesy): spokój, host rzuca meblami, obaj na ulicy, jazda z pełną paką.
## Mierzy pracę procesora od początku kroku fizyki do końca _process (skrypty, fizyka, odbiór z sieci), bez czekania na limit klatek.
## godot --headless --path . --audio-driver Dummy res://tools/preview/guest_perf.tscn -- host|join <port>     (bez --fixed-fps)
## Co kosztuje w skryptach: ten sam gość z „-d --profiling” (< /dev/null).

var host: bool
var _t0: int = 0
var _ticks: int = 0
var _took: Array[float] = []
var _on: bool = false


func _ready() -> void:
	TestCompany.open()
	process_priority = 1 << 20
	get_tree().physics_frame.connect(func() -> void:
		if _t0 == 0:
			_t0 = Time.get_ticks_usec()
		_ticks += 1)
	_run.call_deferred()


func _process(_delta: float) -> void:
	if _t0 > 0 and _on and _ticks > 0:
		_took.append((Time.get_ticks_usec() - _t0) / 1000.0)
	_t0 = 0
	_ticks = 0


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	if host:
		Net.host_game(int(a[1]))
		await _until(func() -> bool: return Net.names.size() == 2, 40.0)
		await _sec(0.5)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
	else:
		await _sec(2.0)
		Net.join_game("127.0.0.1", int(a[1]))
	await _until(func() -> bool: return Net.players.size() == 2 and not LoadingScreen.busy() and get_tree().get_first_node_in_group("job_computer") != null, 90.0)
	await _sec(4.0)
	await _phase("siedziba", 4.0)
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	if host:
		await _sec(1.0)
		pc._broadcast(0, _big_job(), 1, 4242)
	var hq: Node = get_tree().current_scene
	await _until(func() -> bool: return hq.world != null and hq.world.has_node("Job"), 90.0)
	var gen: WorldGenerator = hq.world
	print("%s miasto po %d s" % [a[0], Time.get_ticks_msec() / 1000])
	await _until(func() -> bool: return not LoadingScreen.busy(), 60.0)
	await _sec(6.0)
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	var house: Vector3 = gen.pickup_house.global_position + Vector3(0.6 if host else -0.6, 0.8, 0)
	me.global_position = house
	if host:                                    # gość wczytuje się dłużej: fazy ruszają razem, gdy on też stoi w domu
		var other: int = Net.players.keys().filter(func(p: int) -> bool: return p != 1)[0]
		await _until(func() -> bool: return Net.get_player(other) != null and Net.get_player(other).global_position.distance_to(house) < 6.0, 60.0)
	await _sec(6.0)
	await _phase("dom, spokój", 6.0)
	await _sec(1.0)
	var items: Array = gen.target_items.filter(is_instance_valid)
	if host:
		for k in 5:
			items = items.filter(is_instance_valid)
			for g: Grabbable in items:
				g.sleeping = false
				g.apply_central_impulse(Vector3(sin(k * 7.0 + g.mass), 3.5, cos(k * 5.0 + g.mass)) * g.mass)
			await _phase("host rzuca %d rzeczami" % items.size() if k == 0 else "", 1.6)
	else:
		await _phase("host rzuca %d rzeczami" % items.size(), 8.0)
	await _sec(12.0)
	await _phase("dom, 12 s później", 5.0)
	me.global_position = gen._center(Vector2i(0, 0)) + Vector3(0.6 if host else -0.6, 0.6, -10)
	await _sec(8.0)
	await _phase("ulica", 6.0)
	# Pełna paka w drodze: u gościa rusza się wtedy wszystko naraz.
	var van: Van = get_tree().get_nodes_in_group("vehicles").filter(func(v: Node) -> bool: return v is Van and (v as Van).is_company_van())[0]
	if host:
		van.net_door_open = false
		var k: int = 0
		var x: float = -0.6
		var z: float = Van.CARGO_FRONT_U * Van.S - 0.45
		for g: Variant in items:
			if not is_instance_valid(g) or (g as Grabbable).size.y > 1.4 or (g as Grabbable).size.x > 1.5:
				continue
			(g as Grabbable).global_transform = van.global_transform * Transform3D(Basis.IDENTITY, Vector3(x, Van.CARGO_FLOOR_U * Van.S + (g as Grabbable).size.y * 0.5 + 0.05 + 0.5 * (k / 9), z))
			(g as Grabbable).linear_velocity = Vector3.ZERO
			k += 1
			x += 0.6
			if x > 0.7:
				x = -0.6
				z -= 0.6
				if z < Van.HINGE_U.z * Van.S + 0.4:
					z = Van.CARGO_FRONT_U * Van.S - 0.45
		print("host w pace %d rzeczy" % k)
	me.global_position = van.global_position + van.global_basis.x * (3.0 if host else -3.0) + Vector3.UP * 0.5
	await _sec(3.0)
	if host:
		van.net_seats = PackedInt32Array([1, Net.players.keys().filter(func(p: int) -> bool: return p != 1)[0], 0, 0])
		_drive(van, 11.0)
	await _sec(2.0)
	await _phase("jazda z pełną paką", 8.0)
	print("%s KONIEC" % a[0])
	await _sec(1.0 if not host else 3.0)
	get_tree().quit()


## Zawsze to samo zlecenie, z dużego domu: przebiegi da się porównywać.
func _big_job() -> String:
	for week: int in range(1, 300):
		for o: Dictionary in JobBoard.generate(week):
			if String(o["pickup"].get("scene", "")).contains("willa"):
				return o["id"]
	return ""


func _drive(van: Van, sec: float) -> void:
	var end: int = Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end:
		van._server_set_input(1, 0.6, sin(Time.get_ticks_msec() * 0.001) * 0.4, false)
		await get_tree().physics_frame


func _phase(what: String, sec: float) -> void:
	_took.clear()
	_on = true
	await _sec(sec)
	_on = false
	if what == "" or _took.is_empty():
		return
	_took.sort()
	var n: int = _took.size()
	print("%s %-26s mediana %5.2f ms   95%% %5.2f   najgorsza %5.2f   (%d klatek)" % ["HOST" if host else "GOSC", what, _took[n / 2], _took[int(n * 0.95)], _took[n - 1], n])


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, limit: float) -> void:
	var end: int = Time.get_ticks_msec() + int(limit * 1000.0)
	while not what.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
