extends Node
## Gość w Siedzibie (dwa procesy) nie ma liczyć więcej niż host: leżące rzeczy śpią, a ruszone przez hosta dojeżdżają na miejsce
## i znowu śpią. Do tego gość wczytuje się wolno, a host już klika w komputer - bez błędów o brakującym węźle.
## godot --headless --path . --audio-driver Dummy res://tools/preview/guest_load_check.tscn -- host|join <port>     (bez --fixed-fps)

const SLOW: int = 2500               ## tyle trwa u gościa każda klatka wczytywania [ms]
const STEAM_CHANNELS: int = 4        ## GodotSteam ma kanały 0-3

var bad: int = 0
var host: bool
var step: int = 0
var ears := Ears.new()


func _ready() -> void:
	OS.add_logger(ears)
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "GuestLoad"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	if host:
		Net.host_game(int(a[1]))
		await _until(func() -> bool: return Net.names.size() == 2, 30.0)
		await _sec(0.5)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
		await _until(func() -> bool: return get_tree().get_first_node_in_group("job_computer") != null and 1 in Net.ready_peers, 40.0)
		var early := get_tree().get_first_node_in_group("job_computer") as JobComputer
		_ok(Net.ready_peers.size() == 1, "gość jeszcze wczytuje")
		early._server_notice("Test", "CartoonRed")
		early.market[0]["left"] = 7
		early._server_broadcast_market()
		early._broadcast(0, "", 0, 0)
	else:
		await _sec(2.0)
		Net.join_game("127.0.0.1", int(a[1]))
		await _until(func() -> bool: return LoadingScreen.busy(), 30.0)
		while get_tree().current_scene == null:      # wczytuje powoli, a sieć cały czas odbiera
			OS.delay_msec(SLOW)
			await get_tree().process_frame
	await _until(func() -> bool: return Net.players.size() == 2 and not LoadingScreen.busy(), 60.0)
	_ok(Net.players.size() == 2, "dwóch w Siedzibie")
	await _sec(4.0)
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	_ok(int(pc.market[0]["left"]) == 7, "giełda sprzed wczytania doszła do obu")
	_ok(ears.lost.is_empty(), "żadnych paczek do brakujących węzłów %s" % [ears.lost.slice(0, 2)])
	_channels()
	var items: Array[Node] = get_tree().get_nodes_in_group("grabbables")
	var up: Array = items.filter(func(g: Grabbable) -> bool: return not g.sleeping)
	_ok(items.size() > 20 and up.size() <= 2, "leżące rzeczy śpią: %d z %d nie śpi %s" % [up.size(), items.size(), up.map(func(g: Node) -> String: return g.name).slice(0, 4)])
	await _together(1)
	var one: Grabbable = items[items.find_custom(func(g: Grabbable) -> bool: return not g.start_frozen and g.stowed == null and g.size.y < 0.8)]
	var from: Transform3D = one.global_transform
	if host:
		one.freeze_here()
		for i in 60:
			one.global_transform = Transform3D(from.basis * Basis(Vector3.UP, i * 0.02), from.origin + Vector3(0, i * 0.02, 0))
			await get_tree().physics_frame
	else:
		await _sec(1.0)
	await _sec(1.5)
	_ok(one.global_position.y - from.origin.y > 1.1, "%s: ruszona przez hosta o %.2f m" % [one.name, one.global_position.y - from.origin.y])
	if not host:
		var off: float = one.global_position.distance_to(one.net_position)
		var turn: float = one.global_basis.get_rotation_quaternion().angle_to(one.net_rotation)
		_ok(off <= 0.0011 and turn < 0.004, "u gościa stoi %.2f mm i %.2f stopnia od miejsca u hosta" % [off * 1000.0, rad_to_deg(turn)])
		_ok(one.sleeping, "i znowu śpi")
	await _together(2)
	print("KONIEC %s, błędów: %d" % [a[0], bad])
	await _sec(1.0)
	get_tree().quit(mini(bad, 1))


## Każde RPC w grze musi mieścić się w kanałach Steama (w ENet kanałów jest dużo, więc bez tego nic by tu nie wyszło).
func _channels() -> void:
	var over: Array = []
	var top: int = 0
	for n: Node in get_tree().root.find_children("*", "", true, false):
		var s := n.get_script() as Script
		if s == null:
			continue
		var all: Variant = s.get_rpc_config()
		for m: Variant in (all as Dictionary if all is Dictionary else {}):
			var c: int = int(all[m].get("channel", 0))
			top = maxi(top, c)
			if c >= STEAM_CHANNELS and not over.has("%s.%s" % [s.resource_path.get_file(), m]):
				over.append("%s.%s" % [s.resource_path.get_file(), m])
	_ok(over.is_empty() and top > 0, "kanały sieci mieszczą się w Steamie (najwyższy %d) %s" % [top, over])


@rpc("any_peer", "call_local", "reliable")
func _rpc_here(n: int) -> void:
	step += n


func _together(_n: int) -> void:
	_rpc_here.rpc(1)
	var want: int = _n * 2
	await _until(func() -> bool: return step >= want, 30.0)


func _ok(good: bool, what: String) -> void:
	print("  %s %s: %s" % ["ok " if good else "ŹLE", "host" if host else "gość", what])
	if not good:
		bad += 1


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, limit: float) -> void:
	var t: int = Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t < limit * 1000.0:
		await get_tree().process_frame


## Zbiera błędy silnika o paczkach do węzłów, których tu nie ma.
class Ears extends Logger:
	var lost: Array = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor: bool, _type: int, _traces: Array[ScriptBacktrace]) -> void:
		var text: String = rationale if rationale != "" else code
		if text.contains("path from RPC") or text.contains("Requested node was not found") or text.contains("Node not found"):
			lost.append(text)
