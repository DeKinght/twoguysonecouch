extends Node
## Ile kosztuje klatka w prawdziwej grze (host, miasto ze zleceniem): czas skryptów i fizyki, a z oknem także liczba rysowań.
## Wyłącza po kolei części gry i pokazuje, ile każda z nich zabiera.
## godot --headless --path . --fixed-fps 60 res://tools/preview/perf_check.tscn -- <port>
## godot --path . --windowed --resolution 320x180 res://tools/preview/perf_check.tscn -- <port> rysowanie

var level: Node


func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var args: PackedStringArray = OS.get_cmdline_user_args()
	Net.host_game(int(args[0]) if args.size() > 0 else 24999)
	Net.level_scene = "res://scenes/levels/hq.tscn"
	Net.start_game()
	Company.renoma = 400                # ranga z kasynem
	var wait: int = Time.get_ticks_msec()
	while (get_tree().current_scene == null or get_tree().current_scene.find_children("*", "JobComputer", true, false).is_empty()) and Time.get_ticks_msec() - wait < 60000:
		await get_tree().process_frame
	level = get_tree().current_scene
	print("siedziba wczytana po %.0f s" % (Time.get_ticks_msec() / 1000.0))
	if "rysowanie" in args:
		get_viewport().disable_3d = true      # budowa miasta rysowana bez karty graficznej trwa wieki
	var pc: JobComputer = level.find_children("*", "JobComputer", true, false)[0]
	pc._broadcast(0, pc.offers()[0]["id"], 1, 7)
	var t: int = Time.get_ticks_msec()
	while (level.world == null or not level.world.has_node("Job")) and Time.get_ticks_msec() - t < 90000:
		await get_tree().process_frame
	await get_tree().create_timer(4.0).timeout
	print("miasto wczytane po %.0f s" % (Time.get_ticks_msec() / 1000.0))
	var gen: WorldGenerator = level.world
	var me: Player = get_tree().get_first_node_in_group("players")
	var spots: Dictionary = {"siedziba": me.global_position, "ulica": gen._center(Vector2i(0, 0)) + Vector3(0, 0.5, -10),
			"srodmiescie": _on_road(gen, gen._downtown), "dom": gen.pickup_house.global_position + Vector3(0, 0.6, 0)}
	if "rysowanie" in args:
		if gen.casino != null:
			spots["kasyno"] = gen.casino.to_global(Vector3(3.3, 0.4, -1.9))
		await _drawing(me, spots)
		get_tree().quit()
		return
	for n: String in spots:
		me.global_position = spots[n]
		await get_tree().create_timer(1.5).timeout
		print("%-12s %s" % [n, await _cost()])
	print("--- co ile kosztuje (śródmieście) ---")
	me.global_position = spots["srodmiescie"]
	await get_tree().create_timer(1.5).timeout
	var parts: Array = []
	for c: Node in gen.get_children() + level.get_children():
		if c.can_process() and not c is MeshInstance3D and not c is MultiMeshInstance3D and c != gen:
			parts.append(c)
	var toys: Array = parts.filter(func(c: Node) -> bool: return c is PlayToy)   # setki ławek i zabawek: razem
	var rows: Array = [["PlayToy x%d" % toys.size(), toys]]
	for c: Node in parts:
		if not (c is PlayToy or c is Label3D or c.name.begins_with("@")):
			rows.append([c.name, [c]])
	for row: Array in rows:
		var list: Array = (row[1] as Array).filter(is_instance_valid)
		var was: Array = list.map(func(c: Node) -> int: return c.process_mode)
		var on: float = await _measure(60)
		for c: Node in list:
			c.process_mode = Node.PROCESS_MODE_DISABLED
		var off: float = await _measure(60)
		for k in list.size():
			if is_instance_valid(list[k]):
				(list[k] as Node).process_mode = was[k] as Node.ProcessMode
		if on - off > 0.08 or list == toys:
			print("  %-18s %.2f ms" % [row[0], on - off])
	print("  razem: ", await _cost())
	get_tree().quit()


func _on_road(gen: WorldGenerator, at: Vector2) -> Vector3:
	var best: Vector3 = gen._center(Vector2i(0, 0))
	for m: Vector2i in gen._road_mask:
		var c: Vector3 = gen._center(m)
		if Vector2(c.x, c.z).distance_to(at) < Vector2(best.x, best.z).distance_to(at):
			best = c
	return best + Vector3(0, 0.5, 0)


## Czas [ms] pełnej klatki: skrypty + krok fizyki. Z --fixed-fps 60 każda klatka ma dokładnie jeden krok, więc wystarczy zegar.
func _measure(frames: int = 100) -> float:
	for k in 4:
		await get_tree().process_frame
	var a: Array[float] = []
	for k in frames:
		var t: int = Time.get_ticks_usec()
		await get_tree().process_frame
		a.append((Time.get_ticks_usec() - t) / 1000.0)
	a.sort()
	return a[frames / 2]


func _cost() -> String:
	return "klatka CPU %.2f ms  ruchome ciała %d  pary %d  węzły %d" % [await _measure(), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
			Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)]


func _drawing(me: Player, spots: Dictionary) -> void:
	var vp: RID = get_viewport().get_viewport_rid()
	RenderingServer.render_loop_enabled = false
	get_viewport().disable_3d = false
	for n: String in spots:
		me.global_position = spots[n]
		for side in 2:
			me.rotation.y = side * PI * 0.5
			for k in 20:
				await get_tree().process_frame
			RenderingServer.render_loop_enabled = true
			for k in 2:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var out: PackedStringArray = []
			for kind: int in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
				out.append("%d obiektów, %d rysowań, %.2f mln trójkątów" % [RenderingServer.viewport_get_render_info(vp, kind, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
						RenderingServer.viewport_get_render_info(vp, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
						RenderingServer.viewport_get_render_info(vp, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1e6])
			RenderingServer.render_loop_enabled = false
			print("%-12s widać: %s | cienie: %s" % [n, out[0], out[1]])
