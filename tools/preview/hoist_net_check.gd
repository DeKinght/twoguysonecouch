extends Node
## Dwa procesy: kosz za oknem kamienicy (FreightHoist) zjeżdża, a pod nim stoi gość. Platforma ma czekać u obu tak samo, bez podskoków,
## a gdy gość odejdzie, zjechać do końca.
## godot --headless --path . res://tools/preview/hoist_net_check.tscn -- host|join <port>

const AT := Vector3(0, 40, 0)
var bad: int = 0
var host: bool


func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "HoistNet"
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
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 1, 20)
	cs.shape = box
	ground.add_child(cs)
	level.add_child(ground)
	ground.global_position = AT - Vector3.UP * 0.5
	var house: Node = (load("res://scenes/houses/czwarte.tscn") as PackedScene).instantiate()
	var hoist: FreightHoist = house.find_children("*", "FreightHoist", true, false)[0]
	hoist.get_parent().remove_child(hoist)
	house.free()
	hoist.name = "Kosz"
	level.add_child(hoist)
	hoist.global_position = AT
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	me.global_position = AT + (Vector3(4, 0.1, 4) if host else Vector3(-4, 0.1, 4))
	await _sec(2.0)
	hoist.y = hoist.top
	hoist.goal = hoist.top
	hoist._rise = false
	await _sec(1.0)
	if host:
		hoist.ask()
	else:
		me.global_position = AT + Vector3(0, 0.1, 0)
	await _until(func() -> bool: return hoist._held, 25.0)
	_ok("platforma czeka nad gościem (%.2f m)" % hoist.y, hoist._held and hoist.y > 1.5)
	await _sec(0.5)
	var low: float = INF
	var high: float = -INF
	for i in 240:
		await get_tree().physics_frame
		low = minf(low, hoist.y)
		high = maxf(high, hoist.y)
	_ok("i nie podskakuje (%.3f m w 4 s)" % (high - low), high - low < 0.03)
	if not host:
		me.global_position = AT + Vector3(-4, 0.1, 4)
	await _until(func() -> bool: return hoist.y < 0.01, 15.0)
	_ok("gość odszedł: zjechała na dół", hoist.y < 0.01 and not hoist.falling)
	await _sec(1.0)
	print("KONIEC ", "host" if host else "gość", ", błędów: ", bad)
	get_tree().quit()


func _ok(what: String, good: bool) -> void:
	if not good:
		bad += 1
	print("OK  " if good else "ŹLE ", what)


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(done: Callable, limit: float) -> void:
	var t: int = Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - t < limit * 1000.0:
		await get_tree().process_frame
