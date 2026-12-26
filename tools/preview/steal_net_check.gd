extends Node
## Kradzież auta przez sieć (dwa procesy na poziomie z miastem): otwiera klient, jedzie klient, wsiada też host - sprawdzają obaj.
## godot --headless --path . --audio-driver Dummy res://tools/preview/steal_net_check.tscn -- host|join <port>

var bad: int = 0
var host: bool


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "StealNet"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	Company.save_path = "user://test_steal_net_%s.cfg" % a[0]
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()
	Company.career = false  # bez rang: sprawdzamy zasady, nie progresję (ta ma progress_check)
	Company._roll_shop()
	if host:
		Net.host_game(int(a[1]))
		await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 30.0)
		await _sec(0.5)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
	else:
		await _sec(4.0)
		Net.join_game("127.0.0.1", int(a[1]))
	await _until(func() -> bool: return Net.players.size() == 2, 40.0)
	if host:                                  # miasto stawia dopiero wyjazd z Siedziby: jazda bez zlecenia
		var pc: JobComputer = get_tree().current_scene.find_children("*", "JobComputer", true, false)[0]
		await _sec(1.0)
		pc.user_id = 1
		pc.request_free_roam()
	await _until(func() -> bool: return TrafficManager.of(get_tree()) != null, 40.0)
	await _sec(3.0)
	var traffic: TrafficManager = TrafficManager.of(get_tree())
	_check("ruch uliczny u obu", traffic != null)
	if traffic == null:
		var scene: Node = get_tree().current_scene
		var pcs: Array = scene.find_children("*", "JobComputer", true, false) if scene != null else []
		print("   scena %s, komputer: %s, ziarno %s, świat %s, wczytuje %s" % [scene, pcs[0].accepted_job if not pcs.is_empty() else "-", pcs[0].world_seed if not pcs.is_empty() else 0,
				scene.get("world") if scene != null else null, scene.get("_loading_job") if scene != null else null])
		_end()
		return
	var them: Player = null
	for id: int in Net.players:
		if id != 1:
			them = Net.players[id]
	var peer: int = them.get_multiplayer_authority()
	var id: int = 9001
	var gen: WorldGenerator = traffic.gen
	var way: Vector2i = Vector2i.ZERO         # prosta, płaska ulica na wschód: to samo miasto u obu, więc ten sam wynik
	var longest: int = 0
	var keys: Array = gen._road_mask.keys()
	keys.sort()
	for m: Vector2i in keys:
		var n: int = 0
		while gen._road_mask.has(m + Vector2i(n, 0)) and gen.terrain.is_flat(m + Vector2i(n, 0)) and not gen.curves.at.has(m + Vector2i(n, 0)):
			n += 1
		if n > longest:
			longest = n
			way = m
	var at: Vector3 = gen.on_ground(gen._center(way + Vector2i(1, 0)) + Vector3(0, 0, 1.4)) + Vector3(0, 0.05, 0)
	if not host:
		them.global_position = at + Vector3(0, 0.2, 2.2)
	await _until(func() -> bool: return them.global_position.distance_to(at) < 4.0, 5.0)
	await _sec(0.5)
	if host:
		traffic._create(id, NpcCars.names().find("kombi"), 6, Transform3D(Basis(Vector3.UP, PI * 0.5), at), -1, true)
		for p: int in traffic._peers:
			traffic._rpc_spawn.rpc_id(p, id, NpcCars.names().find("kombi"), 6, true, Transform3D(Basis(Vector3.UP, PI * 0.5), at), traffic.time)
		them.gear.server_put({"id": "wytrych"})
	await _until(func() -> bool: return traffic.cars.has(id) and them.gear.has("wytrych"), 10.0)
	_check("zaparkowane auto i wytrych u obu", traffic.cars.has(id) and them.gear.has("wytrych"))
	if not host:
		traffic.request_steal(id)
	await _until(func() -> bool: return traffic.stolen.has(id) and them.vehicle != null if not host else traffic.stolen.has(id), 8.0)
	var car: StolenCar = traffic.stolen.get(id)
	_check("zamienione na nasze u obu", car != null and not traffic.cars.has(id))
	if car == null:
		_end()
		return
	await _until(func() -> bool: return car.driver_id() == peer, 5.0)
	_check("prowadzi klient", car.driver_id() == peer)
	if host:
		car.request_interact("seat1")
	await _until(func() -> bool: return car.seat_of(1) == 1, 5.0)
	await _sec(0.3)
	_check("host na fotelu pasażera", car.seat_of(1) == 1 and Net.get_player(1).vehicle == car if host else car.seat_of(1) == 1)
	var from: Vector3 = car.global_position
	var t: int = Time.get_ticks_msec()
	if not host:
		Input.action_press("move_forward")       # jak gracz: gaz wysyła jego postać
	while Time.get_ticks_msec() - t < 3500:
		await get_tree().physics_frame
	_check("jedzie u obu: %.1f m, %.0f km/h" % [car.global_position.distance_to(from), car.speed_kmh()], car.global_position.distance_to(from) > 1.5)
	if not host:
		Input.action_release("move_forward")
		car.request_exit()
	await _until(func() -> bool: return car.driver_id() == 0, 5.0)
	_check("kierowca wysiadł u obu", car.driver_id() == 0)
	await _sec(1.0)
	_end()


func _end() -> void:
	print("KONIEC %s, błędów: %d" % ["host" if host else "klient", bad])
	get_tree().quit(mini(bad, 1))


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(what: Callable, limit: float) -> void:
	var t: int = Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - t < limit * 1000.0:
		await get_tree().physics_frame


func _check(what: String, ok: bool) -> void:
	print("OK  " if ok else "ŹLE ", what)
	bad += int(not ok)
