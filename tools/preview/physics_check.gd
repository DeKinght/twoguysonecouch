extends "res://tools/preview/perf_check.gd"
## Ile kosztuje fizyka w ciężkich chwilach: pokój śpi, wszystko w domu poderwane naraz, pełna paka w jeździe, trzy upadki.
## Dla każdej: czas kroku silnika fizyki, czas całej klatki i ile rzeczy się jeszcze rusza.
## godot --headless --path . --audio-driver Dummy --fixed-fps 60 res://tools/preview/physics_check.tscn -- <port>


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var args: PackedStringArray = OS.get_cmdline_user_args()
	seed(7)
	Net.host_game(int(args[0]) if args.size() > 0 else 24999)
	Net.level_scene = "res://scenes/levels/hq.tscn"
	Net.start_game()
	while get_tree().current_scene == null or get_tree().get_first_node_in_group("job_computer") == null or Net.get_player(1) == null:
		await get_tree().process_frame
	level = get_tree().current_scene
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	pc._broadcast(0, pc.offers()[0]["id"], 1, 7)
	while level.world == null or not level.world.has_node("Job") or not get_tree().get_nodes_in_group("loading_screen").is_empty():
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	var me: Player = Net.get_player(1)
	var house: JobHouse = level.world.pickup_house
	me.global_position = house.global_position + Vector3(0, 0.6, 0)
	await _phase("śpi", 180)
	var items: Array = house.items.filter(func(i: Variant) -> bool: return is_instance_valid(i) and not (i as Grabbable).freeze)
	_try_out(args, items)
	for it: Grabbable in items:
		it.sleeping = false
		it.linear_velocity = Vector3(randf_range(-2, 2), 3.0, randf_range(-2, 2))
		it.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
	await _phase("wszystko w górę (%d rzeczy)" % items.size(), 120)
	await _phase("2 s później", 120)
	await _phase("4 s później", 120)
	await _phase("6 s później", 240)
	var van: Van = null
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		if v is Van and not v is Forklift and not v is StolenCar and van == null:
			van = v as Van
	var k: int = 0
	for it: Variant in items:
		if is_instance_valid(it) and (it as Grabbable).size.length() < 1.6 and k < 24:
			(it as Grabbable).global_position = van.to_global(Vector3(-0.5 + 0.5 * (k % 3), 1.2 + 0.5 * (k / 12), -0.4 - 0.55 * (k / 3 % 4)))
			(it as Grabbable).linear_velocity = Vector3.ZERO
			(it as Grabbable).sleeping = false
			k += 1
	me.global_position = van.global_position + van.global_basis.x * 3.0 + Vector3.UP
	await _phase("paka, %d rzeczy, stoi" % k, 180)
	await _phase("paka, po 6 s", 240)
	me.knock_down(Vector3(2, 2, 0), 1.5)
	await _phase("gracz leży", 120)
	get_tree().quit()


## Próby na boku: jaki zysk da zmiana jednego ustawienia (iter=8, pudla, kontakty).
func _try_out(args: PackedStringArray, items: Array) -> void:
	for a: String in args:
		if a.begins_with("iter="):
			PhysicsServer3D.space_set_param(get_viewport().find_world_3d().space, PhysicsServer3D.SPACE_PARAM_SOLVER_ITERATIONS, float(a.trim_prefix("iter=")))
	var hulls: int = 0
	for it: Grabbable in items:
		if "kontakty" in args:
			it.contact_monitor = false
			it.max_contacts_reported = 0
		var cols: Array = it.find_children("*", "CollisionShape3D", false, false)
		hulls += cols.size()
		if "pudla" in args:
			for k in cols.size():
				(cols[k] as CollisionShape3D).disabled = k > 0
			var box := BoxShape3D.new()
			box.size = it.size
			(cols[0] as CollisionShape3D).shape = box
			(cols[0] as CollisionShape3D).position = Vector3.ZERO
	print("brył kolizji: %d w %d rzeczach" % [hulls, items.size()])


func _phase(what: String, count: int) -> void:
	var phys: Array[float] = []
	var all: Array[float] = []
	var awake: int = 0
	for n in count:
		var t: int = Time.get_ticks_usec()
		await get_tree().process_frame
		all.append((Time.get_ticks_usec() - t) / 1000.0)
		phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		awake = maxi(awake, int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)))
	all.sort()
	phys.sort()
	print("%-34s klatka: mediana %.1f  99%% %.1f ms | w tym fizyka: mediana %.1f  najgorzej %.1f ms | ruszało się do %d, na koniec %d, pary %d" % [what, all[count / 2], all[int(count * 0.99)],
			phys[count / 2], phys[-1], awake, int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)), int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))])
