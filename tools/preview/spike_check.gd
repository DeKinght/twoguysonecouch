extends "res://tools/preview/perf_check.gd"
## Przycięcia: jedzie przez miasto (18 m/s), wchodzi do kasyna i domu, zapisuje czas każdej klatki CPU i wypisuje najgorsze.
## godot --headless --path . --audio-driver Dummy --fixed-fps 60 res://tools/preview/spike_check.tscn -- <port>

const SPEED: float = 18.0
const DRIVE: int = 2400          ## klatek jazdy


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var args: PackedStringArray = OS.get_cmdline_user_args()
	Net.host_game(int(args[0]) if args.size() > 0 else 24999)
	Net.level_scene = "res://scenes/levels/hq.tscn"
	Net.start_game()
	Company.renoma = 400                # ranga z kasynem
	while get_tree().current_scene == null or get_tree().get_first_node_in_group("job_computer") == null or Net.get_player(1) == null:
		await get_tree().process_frame
	level = get_tree().current_scene
	await _frames("siedziba", 300, Callable())
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	pc._broadcast(0, pc.offers()[0]["id"], 1, 7)
	while level.world == null or not level.world.has_node("Job") or not get_tree().get_nodes_in_group("loading_screen").is_empty():
		await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout
	var gen: WorldGenerator = level.world
	var me: Player = Net.get_player(1)
	var way: Array = _route(gen)
	var at: Array = [0, 0.0]
	await _frames("jazda", DRIVE, func() -> void:
		at[1] += SPEED / 60.0 / WorldGenerator.M
		if at[1] >= 1.0:
			at[1] = 0.0
			at[0] = (at[0] + 1) % (way.size() - 1)
		var p: Vector3 = (way[at[0]] as Vector3).lerp(way[at[0] + 1], at[1])
		me.global_position = p + Vector3.UP * (gen.ground_y(p) + 0.3)
		me.velocity = Vector3.ZERO)
	me.global_position = gen.pickup_house.global_position + Vector3(0, 0.6, 0)
	await _frames("dom", 400, Callable())
	if gen.casino != null:
		me.global_position = gen.casino.to_global(Vector3(3.3, 0.4, -1.9))
		await _frames("kasyno", 600, Callable())
	get_tree().quit()


## Trasa po modułach ulic, zawsze dalej przed siebie.
func _route(gen: WorldGenerator) -> Array:
	var out: Array = []
	var m: Vector2i = gen._road_mask.keys()[0]
	var seen: Dictionary = {}
	for k in 200:
		out.append(gen._center(m) * Vector3(1, 0, 1))
		seen[m] = int(seen.get(m, 0)) + 1
		var next: Array = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP].map(func(d: Vector2i) -> Vector2i: return m + d).filter(func(n: Vector2i) -> bool: return gen._road_mask.has(n))
		if next.is_empty():
			break
		next.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return int(seen.get(a, 0)) < int(seen.get(b, 0)))
		m = next[0]
	return out


func _frames(what: String, count: int, each: Callable) -> void:
	var all: Array[float] = []
	var bad: Array = []
	for k in count:
		if each.is_valid():
			each.call()
		var t: int = Time.get_ticks_usec()
		var nodes: int = get_tree().get_node_count()
		await get_tree().process_frame
		var ms: float = (Time.get_ticks_usec() - t) / 1000.0
		all.append(ms)
		bad.append([ms, k, get_tree().get_node_count() - nodes])
	all.sort()
	bad.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("%-9s mediana %.1f ms  99%% %.1f ms  najgorsza %.1f ms  powyżej 16 ms: %d z %d   najgorsze: %s" % [what, all[count / 2], all[int(count * 0.99)], all[-1],
			all.filter(func(v: float) -> bool: return v > 16.0).size(), count, ", ".join(bad.slice(0, 6).map(func(b: Array) -> String: return "%.0f ms (kl. %d, węzły %+d)" % b))])
