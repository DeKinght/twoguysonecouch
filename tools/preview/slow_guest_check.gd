extends Node
## Gość ze słabym komputerem (dwa procesy): miasto powstaje u niego dopiero kilka sekund po hoście. Meble i piłki, które host potem
## przestawi, mają się ruszyć także u gościa, a klient ma być ten sam i w tym samym nastroju.
## godot --headless --path . --audio-driver Dummy res://tools/preview/slow_guest_check.tscn -- host|join <port> [sekundy opóźnienia]

var bad: int = 0
var host: bool
var told: Dictionary = {}                ## co host mówi gościowi: nazwa -> wartość
var step: int = 0


## Najwięcej par kolizji od wczytania miasta (meble na jednej kupie dawały ich 50 tysięcy i kilkusekundowe zacięcia).
var pairs: int = 0
var counting: bool = false


func _process(_delta: float) -> void:
	if counting:
		pairs = maxi(pairs, int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)))


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "SlowGuest"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	var late: float = float(a[2]) if a.size() > 2 else 6.0
	Company.save_path = "user://test_slow_guest_%s.cfg" % a[0]
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()
	Company.career = false
	Company._roll_shop()
	if host:
		Net.host_game(int(a[1]))
		await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 30.0)
		await _sec(0.5)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
	else:
		await _sec(3.0)
		Net.join_game("127.0.0.1", int(a[1]))
	await _until(func() -> bool: return Net.players.size() == 2, 40.0)
	var pc: JobComputer = get_tree().current_scene.find_children("*", "JobComputer", true, false)[0]
	if host:
		await _sec(1.0)
		pc.user_id = 1
		pc.crew_size = 2
		pc._broadcast(1, JobBoard.generate(3)[0]["id"], 1, 4242)
	else:
		pc.state_changed.connect(func() -> void:
			if pc.accepted_job != "":
				OS.delay_msec(int(late * 1000.0)), CONNECT_ONE_SHOT)   # wolny dysk: host już dawno ma miasto
	var hq: Node = get_tree().current_scene
	await _until(func() -> bool: return hq.world != null and hq.world.pickup_house != null and hq.world.find_child("Job", false, false) != null, 60.0)
	_check("miasto stoi", hq.world != null and hq.world.pickup_house != null)
	if hq.world == null:
		_end()
		return
	counting = true
	var world: WorldGenerator = hq.world
	var broken: String = (world.pickup_house as JobHouse).get_node("Items").get_child(3).name
	var props: GardenProps = world.props
	var loose: Array = []                # co host zdąży potłuc, zanim gość wczyta miasto: dwa płoty, dwie lampy, trzy rzeczy z ogródków
	for i in props._type.size():
		if int(props.types[props._type[i]]["kind"]) == GardenProps.Kind.KNOCK and loose.size() < 3:
			loose.append(i)
	if host:
		for i in 2:
			WorldGenerator.tell_crew(world.fences, &"_rpc_break", [i, Vector3.FORWARD, 9.0])
			WorldGenerator.tell_crew(world.lamps, &"_rpc_break", [i, Vector3.FORWARD, 9.0])
			world.fences._broken[i]["t"] = INF        # daleko od graczy odbudowałyby się w połowie testu
			world.lamps._broken[i]["t"] = INF
		for i: int in loose:
			props._server_take(i, 1)
		await _sec(0.5)
		props.item_of(loose[1]).global_position += Vector3(0, 6, 0)
		props.item_of(loose[1]).freeze = true
		props.item_of(loose[2])._server_destroy(false)
		_a_door(world)._server_toggle()
		_a_cupboard(world).server_set(1)
		(world.pickup_house.get_node("Items").get_child(3) as Grabbable)._server_destroy(false)
		await _sec(1.0)
		_check("gość jeszcze wczytuje", world.crew().is_empty())
	await _together(1)
	await _until(func() -> bool: return world.fences._broken.has(1) and _a_cupboard(world).mask == 1, 25.0)
	await _sec(1.5)
	_check("potłuczone bez gościa jest potłuczone i u niego: płoty %s, lampy %s" % [world.fences._broken.keys(), world.lamps._broken.keys()],
			world.fences._broken.has(0) and world.fences._broken.has(1) and world.lamps._broken.has(0) and world.lamps._broken.has(1))
	var up: Grabbable = props.item_of(loose[1])
	_check("rzeczy z ogródków też (jedna podniesiona o %.1f m, zniszczonej nie ma)" % (up.global_position.y - props._xf[loose[1]].origin.y if up != null else -1.0),
			props.item_of(loose[0]) != null and up != null and up.global_position.y - props._xf[loose[1]].origin.y > 5.0 and props._knocked.has(loose[2]) and props.item_of(loose[2]) == null)
	_check("otwarte drzwi i szafka są otwarte u obu", _a_door(world).is_open and _a_cupboard(world).mask == 1)
	_check("mebla, który przepadł bez gościa (%s), nie ma u obu" % broken, not world.pickup_house.get_node("Items").has_node(broken))
	var client := hq.world.get_node_or_null("Job/Client") as JobClient
	if host and client != null:
		await _until(func() -> bool: return client.ped() != null, 20.0)
		_tell.rpc("klient", [client.ped_id, client.mood])
	await _until(func() -> bool: return told.has("klient"), 25.0)
	await _until(func() -> bool: return client != null and client.ped() != null, 5.0)
	_check("klient: %s, nastrój %.0f" % [client.ped(), client.mood], client.ped() != null and client.ped_id == told["klient"][0] and absf(client.mood - float(told["klient"][1])) < 5.0)
	var items: Array[Grabbable] = []
	for node: Node in hq.world.pickup_house.get_node("Items").get_children():
		items.append(node as Grabbable)
	var balls: Array[Node] = hq.world.find_children("*", "KickBall", true, false)
	var all: Array[Grabbable] = items.duplicate()
	for b: Node in balls:
		all.append(b as Grabbable)
	if host:
		var to: Dictionary = {}
		for i in all.size():
			all[i].freeze = true
			all[i].global_position += Vector3(0, 5, 0)
		await _sec(1.0)
		for it: Grabbable in all:
			to[String(hq.world.get_path_to(it))] = it.global_position
		_tell.rpc("to", to)
	await _until(func() -> bool: return told.has("to"), 20.0)
	await _sec(2.0)
	var stuck: Array[String] = []
	for path: String in told["to"]:
		var it := hq.world.get_node_or_null(path) as Grabbable
		if it == null or it.global_position.distance_to(told["to"][path]) > 0.3:
			stuck.append(path)
	_check("rzeczy: %d (piłek %d), nie ruszyło się: %d %s" % [all.size(), balls.size(), stuck.size(), stuck.slice(0, 3)], stuck.is_empty())
	_check("meble nie zlatują się na jedną kupę (najwięcej par kolizji: %d)" % pairs, pairs < 15000)
	await _together(2)
	_end()


func _a_door(world: WorldGenerator) -> Door:
	return world.destination_house.find_children("*", "Door", true, false)[0]


func _a_cupboard(world: WorldGenerator) -> Storage:
	return world.pickup_house.find_children("*", "Storage", true, false)[0]


## Obaj czekają na siebie przed następnym krokiem.
func _together(n: int) -> void:
	_tell.rpc("krok%d" % n, true)
	await _until(func() -> bool: return told.has("krok%d" % n) and step >= n, 40.0)
	await _sec(0.2)


@rpc("any_peer", "call_local", "reliable")
func _tell(what: String, value: Variant) -> void:
	told[what] = value
	if what.begins_with("krok") and not multiplayer.get_remote_sender_id() in [0, multiplayer.get_unique_id()]:
		step = int(what.substr(4))


func _end() -> void:
	print("KONIEC %s, błędów: %d" % ["host" if host else "gość", bad])
	await _sec(3.0 if host else 0.5)
	get_tree().quit(mini(bad, 1))


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, limit: float) -> void:
	var t: int = Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t < limit * 1000.0:
		await get_tree().physics_frame


func _check(what: String, ok: bool) -> void:
	print("OK  " if ok else "ŹLE ", what, "  (%.0f s)" % (Time.get_ticks_msec() / 1000.0))
	bad += int(not ok)
