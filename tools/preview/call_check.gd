extends Node
## Telefon służbowy (JobCalls): każdy rodzaj fuchy - wygrana, przegrana, nieodebranie - i miejsce w wypłacie.
## godot --headless --path . --fixed-fps 60 res://tools/preview/call_check.tscn -- <port>
## Dwa procesy (paczka i odbieranie przez sieć): ... call_check.tscn -- <port> host|join

var bad: int = 0
var calls: JobCalls
var session: JobSession
var level: Node
var log_: Array = []


func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var mode: String = a[1] if a.size() > 1 else ""
	if mode == "join":
		await _sec(3.0)
		Net.join_game("127.0.0.1", int(a[0]))
	else:
		Net.host_game(int(a[0]))
		if mode == "host":
			await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 40.0)
			await _sec(1.0)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.has_method("_start_session"), 60.0)
	level = get_tree().current_scene
	await _until(func() -> bool: return Net.players.size() == (1 if mode == "" or mode.begins_with("b") else 2), 30.0)
	if mode != "join":
		var pc: JobComputer = level.find_children("*", "JobComputer", true, false)[0]
		var pick: Dictionary = {}
		for o: Dictionary in pc.offers():
			if pick.is_empty() and not o["scrap"] and not o["contraband"] and JobCatalog.required_items(o).size() >= 4:
				pick = o
		if mode.begins_with("b"):          # konkretne zlecenie zamiast losowego: call_check -- <port> b<ziarno>_<nr>
			pick = JobBoard.get_offer(mode)
			mode = ""
		print("zlecenie: %s, %s" % [pick["id"], pick["title"]])
		pc._broadcast(0, pick["id"], 1, 7)
	await _until(func() -> bool: return JobCalls.of(get_tree()) != null, 60.0)
	calls = JobCalls.of(get_tree())
	session = calls.get_parent() as JobSession
	calls.ended.connect(func(r: String, text: String, pay: int) -> void:
		log_.append([r, pay])
		print("   %s: %s (%d zł)" % [r, text, pay]))
	calls.ringing.connect(func() -> void: print("  %s: %s" % [calls.call_data["name"], calls.call_data["offer"]]))
	if mode != "":
		await _pair(mode == "host")
	else:
		await _solo()
	print("WYNIK: %s" % ("OK" if bad == 0 else "BŁĘDY: %d" % bad))
	get_tree().quit(bad)


func _solo() -> void:
	calls._wait = 9999.0
	await _until(func() -> bool: return PedestrianManager.instance != null and PedestrianManager.instance._graph_ready, 20.0)
	await _sec(1.0)
	_check("rodzaje i kwestie", CallCatalog.KINDS.keys().all(func(k: String) -> bool:
		return (CallCatalog.OFFERS[k] as Array).all(func(o: Array) -> bool: return CallCatalog.PEOPLE.has(o[0]) and o.size() == 4)))
	var me: Player = Net.get_player(1)
	var van: Van = calls._van()
	var items: Array[Grabbable] = calls._waiting()

	# Ekipa gdziekolwiek w mieście: skoro telefon dzwoni, to jest też dokąd iść.
	var rare: int = 0
	var lost: int = 0
	for x in range(-700, 701, 20):
		for z in range(-700, 701, 20):
			var p := Vector3(x, 0, z)
			if calls._spot_near(p, 30.0, 110.0) == Vector3.INF:
				continue
			rare += int(calls._spot_near(p, 12.0, 60.0) == Vector3.INF)
			lost += int(calls._spot_near(p, 12.0, 60.0, true) == Vector3.INF or calls._spot_near(p, 45.0, 130.0, true) == Vector3.INF)
	_check("cel jest zawsze (z ubocza bliskiego nie ma w %d miejscach)" % rare, lost == 0)

	_ring("taniec")
	await _sec(JobCalls.RING_TIME + 0.5)
	_check("nieodebrany nic nie kosztuje", _last() == ["missed", 0] and calls.fines == 0 and calls.state == JobCalls.State.IDLE)

	_ring("taniec")
	calls.request_answer()
	await _until(func() -> bool:
		if me.emotes.current != "dance":
			me.emotes.start("dance")
		return calls.state == JobCalls.State.IDLE, 30.0)
	me.emotes.stop(true)
	_check("taniec", _last()[0] == "win" and calls.earned > 0)

	_ring("klakson")
	calls.request_answer()
	_check("klakson: cel %.0f m stąd, %.0f s" % [calls.spot.distance_to(me.global_position), calls.left], calls.spot != Vector3.INF)
	calls.on_horn(van)
	_check("z daleka się nie liczy", calls.have == 0)
	var home: Transform3D = van.global_transform
	van.global_position = calls.spot + Vector3.UP
	for k in 3:
		calls.on_horn(van)
		await _sec(0.1)
		calls._horn_ms = 0
	_check("trzy klaksony", _last()[0] == "win")
	van.global_transform = home

	_ring("paczka")
	calls.request_answer()
	await _sec(1.5)
	var box: Grabbable = calls.parcel
	_check("paczka stoi na chodniku", box != null and box.global_position.distance_to(calls.spot) < 1.5 and box.global_position.y > -0.2)
	box.global_position = calls._drop + Vector3.UP * 0.6
	box.linear_velocity = Vector3.ZERO
	await _until(func() -> bool: return calls.state == JobCalls.State.IDLE, 8.0)
	await _sec(0.1)
	_check("paczka dowieziona i znika", _last()[0] == "win" and not is_instance_valid(box))

	_ring("numery")
	calls.request_answer()
	for id: String in ["packed", "throw", "basket", "drop"]:
		calls._on_stunt({"id": id})
	await _sec(0.4)
	_check("trzy numery (pakowanie się nie liczy)", _last()[0] == "win")

	_ring("pilne")
	calls.request_answer()
	var it: Grabbable = calls._item(calls.call_data["node"])
	var zone: Vector3 = calls._home_of(it)
	_check("pilne: %s, %.0f s" % [it.item_name, calls.left], calls.left > 100.0)
	it.freeze = false
	it.global_position = zone + Vector3.UP * 0.5
	it.linear_velocity = Vector3.ZERO
	await _until(func() -> bool: return calls.state == JobCalls.State.IDLE, 10.0)
	_check("pilna rzecz dowieziona", _last()[0] == "win")

	# Bus pod dom klienta: zakład i jazda bez dzwona.
	var gate: Vector3 = level.world.pickup_house.global_position + level.world.pickup_house.global_basis.z * -12.0
	van.global_position = gate + Vector3.UP * 0.7   # dom może stać na wzgórzu
	van.linear_velocity = Vector3.ZERO
	items = calls._waiting()
	_ring("zaklad")
	calls.request_answer()
	calls.left = 0.4
	await _sec(1.0)
	_check("przegrany zakład kosztuje", _last()[0] == "lose" and _last()[1] < 0 and calls.fines > 0)
	_ring("zaklad")
	calls.request_answer()
	for k in mini(3, items.size()):
		items[k]._in_cargo = true
		items[k].set_physics_process(false)
	await _sec(0.5)
	_check("zakład wygrany", _last()[0] == "win")
	_ring("gladko")
	calls.request_answer()
	calls._sum = 50.0
	calls.on_van_crash(1.5)
	_check("krawężnik to nie dzwon", calls.state == JobCalls.State.ACTIVE)
	calls.on_van_crash(5.0)
	_check("dzwon przerywa", _last()[0] == "lose")
	_ring("gladko")
	calls.request_answer()
	calls._sum = 400.0
	await _sec(0.5)
	_check("przejechane bez dzwona", _last()[0] == "win")

	# Losowanie i rozliczenie.
	calls._count = 0
	calls._wait = 0.0
	await _sec(0.5)
	_check("sam dzwoni: %s" % calls.call_data["id"], calls.state == JobCalls.State.RINGING)
	calls._rpc_end("missed", "", 0)
	calls._count = JobCalls.MOST
	calls._wait = 0.0
	await _sec(0.5)
	_check("nie dzwoni bez końca", calls.state == JobCalls.State.IDLE)
	var stats: Dictionary = session.stats()
	stats["delivered"] = 1
	var with: Dictionary = JobCatalog.compute_result(session.job, stats, 0, 100.0)
	stats["calls"] = {}
	var without: Dictionary = JobCatalog.compute_result(session.job, stats, 0, 100.0)
	_check("rozliczenie: +%d −%d" % [calls.earned, calls.fines], with["total_pay"] - without["total_pay"] == calls.earned - calls.fines)
	print("   ", with["lines"])


## Host dzwoni, gość odbiera; paczkę widzą obaj i gość ją niesie.
func _pair(host: bool) -> void:
	calls._wait = 9999.0
	await _sec(5.0)
	if host:
		_ring("paczka")
	await _until(func() -> bool: return calls.state == JobCalls.State.RINGING, 20.0)
	if not host:
		await _sec(1.0)
		calls.request_answer()
	await _until(func() -> bool: return calls.state == JobCalls.State.ACTIVE, 20.0)
	await _sec(1.0)
	_check("fucha trwa u obu, odebrał gość", calls.state == JobCalls.State.ACTIVE and calls.call_data["by"] != 1)
	var box: Grabbable = calls.parcel
	_check("paczka u obu", box != null)
	if not host:
		var me: Player = Net.get_player(multiplayer.get_unique_id())
		me.global_position = box.global_position + Vector3(0, 0.6, 1.2)
		await _sec(0.5)
		box.request_begin_hold(Vector3.ZERO, box.global_position)
		var to: Vector3 = box.global_position + Vector3.UP * 0.8
		var held: Array = [false]
		await _until(func() -> bool:
			box.request_update_hold(to)
			held[0] = held[0] or (box.holder_count == 1 and box.global_position.distance_to(to) < 0.4)
			return held[0], 10.0)
		_check("gość podniósł paczkę", held[0])
	else:
		await _until(func() -> bool: return box.holder_count > 0, 15.0)
		await _sec(3.0)
		box.server_end_hold(box.last_holder_id)
		box.global_position = calls._drop + Vector3.UP * 0.6
		box.linear_velocity = Vector3.ZERO
	await _until(func() -> bool: return not log_.is_empty(), 25.0)
	_check("koniec u obu: %s, zarobek %d zł" % [log_, calls.earned], not log_.is_empty() and log_[0][0] == "win" and calls.earned > 0)
	await _sec(3.0 if host else 0.5)


func _ring(id: String) -> void:
	calls._count = 0
	_check("dzwoni: " + id, calls.server_ring(id))


func _last() -> Array:
	return log_.back() if not log_.is_empty() else ["", 0]


func _check(what: String, ok: bool) -> void:
	print(("OK   " if ok else "ŹLE  ") + what)
	bad += 0 if ok else 1


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(done: Callable, most: float) -> void:
	var t: float = 0.0
	while not done.call() and t < most:
		await get_tree().process_frame
		t += get_process_delta_time()
