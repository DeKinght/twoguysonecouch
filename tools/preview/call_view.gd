extends "res://tools/preview/stunt_view.gd"
## Zdjęcia komórki służbowej (dzwoni, trwa, koniec).
## godot --path . --windowed --resolution 1280x720 res://tools/preview/call_view.tscn -- <katalog> <port>


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	dir = a[0]
	DirAccess.make_dir_recursive_absolute(dir)
	Net.host_game(int(a[1]))
	Net.level_scene = "res://scenes/levels/test_room.tscn"
	Net.start_game()
	while get_tree().current_scene == null or Net.get_player(1) == null:
		await get_tree().process_frame
	await _frames(10)
	var level: Node = get_tree().current_scene
	var session := JobSession.new()
	session.name = "Job"
	session.setup(JobBoard.generate(3)[0], null, [])
	var calls := JobCalls.new()
	calls.name = "Calls"
	session.add_child(calls)
	level.add_child(session)
	var me: Player = Net.get_player(1)
	var n: int = 0
	for id: String in ["zaklad", "klakson", "paczka"]:
		var o: Array = CallCatalog.OFFERS[id].back()
		var fill: Dictionary = {"n": CallCatalog.KINDS[id]["goal"], "m": 200, "item": "Kanapa", "rival": "Szybki Karton"}
		calls._rpc_ring({"id": id, "who": o[0], "name": String(CallCatalog.PEOPLE[o[0]]["name"]).format(fill), "offer": String(o[1]).format(fill),
				"win": o[2], "lose": o[3], "task": String(CallCatalog.KINDS[id]["task"]).format(fill), "goal": fill["n"], "time": 95.0,
				"reward": 240, "fine": 120 if id == "zaklad" else 0, "node": ""})
		await _frames(24)
		await _shot("%d_%s_1" % [n, id])
		if id == "klakson":
			calls._rpc_start(1, 95.0, me.global_position - me.global_basis.z * 7.0 - Vector3.UP * 0.9 if id != "taniec" else Vector3.INF)
			calls.have = 1
			calls._tick = 99.0
			await _frames(14)
			await _shot("%d_%s_2" % [n, id])
		calls._rpc_end("win" if n != 0 else "lose", o[2] if n != 0 else o[3], 240 if n != 0 else -120)
		await _frames(14)
		if n == 1:
			await _shot("%d_%s_3" % [n, id])
		n += 1
	get_tree().quit()
