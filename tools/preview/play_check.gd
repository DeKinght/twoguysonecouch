extends Node
## Prawdziwa rozgrywka z klawiszami: chwyt, zamach, rzut na pakę, jazda bokiem z ładunkiem; zdjęcia HUD-u.
## godot --path . --windowed --resolution 1600x900 res://tools/preview/play_check.tscn -- <katalog> <port>

var level: Node
var me: Player
var dir: String


func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	dir = a[0]
	DirAccess.make_dir_recursive_absolute(dir)
	Net.host_game(int(a[1]))
	Net.level_scene = "res://scenes/levels/hq.tscn"
	Net.start_game()
	await get_tree().create_timer(4.0).timeout
	level = get_tree().current_scene
	var pc: JobComputer = level.find_children("*", "JobComputer", true, false)[0]
	pc._broadcast(0, pc.offers()[0]["id"], 1, 7)
	var t: int = Time.get_ticks_msec()
	while (level.world == null or not level.world.has_node("Job")) and Time.get_ticks_msec() - t < 40000:
		await get_tree().process_frame
	await _frames(90)
	me = Net.get_player(1)
	var stunts := StuntWatch.of(get_tree())
	var session := stunts.get_parent() as JobSession
	print("gra: ", session.job["title"], "  zakłady: ", stunts.dares, "  myszka: ", Input.mouse_mode)
	stunts.stunt.connect(func(e: Dictionary) -> void: print("NUMER %s +%d zł x%.1f" % [e["text"], e["pay"], e["mult"]]))
	var van := level.get_node("Van") as Van
	# Bus na prostej ulicy, paka otwarta; gracz z rzeczą 5 m za nim.
	var gen: WorldGenerator = level.world
	var road: Vector3 = _road(gen)
	print("ulica: ", road)
	van.global_transform = Transform3D(Basis(Vector3.UP, 0.0), road + Vector3.UP * 0.6)
	van.linear_velocity = Vector3.ZERO
	van.net_door_open = true
	await _frames(90)
	var back: Vector3 = -van.global_basis.z
	var items: Array[Grabbable] = session.live_items()
	items.sort_custom(func(p: Grabbable, q: Grabbable) -> bool: return p.mass < q.mass)
	for k in 3:
		var item: Grabbable = items[k]
		me.velocity = Vector3.ZERO
		me.global_position = van.global_position + back * (7.5 + k * 0.5) + Vector3.UP * 0.3
		me.rotation.y = atan2(back.x, back.z)
		item.freeze = false
		item.linear_velocity = Vector3.ZERO
		item.global_position = me.global_position - back * 1.4 + Vector3.UP * 1.25
		item.sleeping = false
		await _frames(2)
		(me.grabber.camera.get_parent() as Node3D).rotation.x = -0.05
		me.grabber._begin_grab(item, item.global_position)
		Input.action_press("grab")
		await _frames(30)
		Input.action_press("throw")
		await _frames(25)
		if k == 1:
			await _shot("zamach")
		await _frames(35)
		# Celowanie jak gracz: głowa w górę, aż tor zrobi się zielony.
		var head := me.grabber.camera.get_parent() as Node3D
		for step in 50:
			if me.grabber.arc.on_target:
				break
			head.rotation.x += 0.02
			await _frames(3)
		print("  tor zielony: %s, wzniesienie %.2f, trafi w: %.1v" % [me.grabber.arc.on_target, head.rotation.x, van.to_local(me.grabber.arc.landing)])
		Input.action_release("throw")
		await _frames(24)
		if k == 1:
			await _shot("lot")
		Input.action_release("grab")
		await _frames(150)
		print("rzut %d: %s %.0f kg, na pace: %s, strata razem %d zł" % [k, item.item_name, item.mass, item.is_in_cargo(), Ledger.total_lost()], "  w busie: %.1v" % van.to_local(item.global_position), "  bus: %.1v" % van.global_position)
		if k == 2:
			await _shot("kosz")
	Input.action_press("notes")
	var ev := InputEventAction.new()
	ev.action = "notes"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(40)
	await _shot("notes")
	# Drift z ładunkiem.
	van.net_door_open = false
	van.net_seats = PackedInt32Array([1, 0, 0, 0])
	await _frames(20)
	Input.action_press("move_forward")
	var longest: float = 0.0
	for k in 480:
		if k == 260:
			Input.action_press("move_left")
			Input.action_press("jump")
		if k == 360:
			Input.action_release("jump")
		await get_tree().physics_frame
		if k % (12 if k > 250 and k < 380 else 60) == 0:
			var flat: Vector3 = van.linear_velocity
			print("  jazda %d: %.1f m/s, bokiem %.1f, gaz %.1f, koła %d, %.0v, ręczny %s %.2f, skręt %.2f" % [k, flat.length(), flat.dot(van.global_basis.x), van._in_throttle, van.wheels_down(), van.global_position, van._in_handbrake, van._drift_amount, van.angular_velocity.y])
		longest = maxf(longest, stunts._drift_t)
	print("najdłużej bokiem: %.1f s, w powietrzu maks. %.2f" % [longest, stunts._air_t])
	await _shot("jazda")
	print("KONIEC numery %d, premia %d zł, liczniki %s, wypłata teraz %d zł" % [stunts.stunts, stunts.total, stunts.counts, session.projected_pay()])
	get_tree().quit()


func _road(gen: WorldGenerator) -> Vector3:
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var best: Vector3 = Vector3.ZERO
	var room: float = 0.0
	for x in range(-14, 15):
		for z in range(-14, 15):
			var p := Vector3(x * 9.0, 0.2, z * 9.0)
			if WorldGenerator.HQ_RECT.grow(12.0).has_point(Vector2(p.x, p.z)):
				continue
			var ahead: float = 0.0
			for d: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
				var free: float = 60.0
				for off: float in [-2.6, 0.0, 2.6]:
					var from: Vector3 = p + Vector3(off, 0.9, 0)
					var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * 60.0, 1))
					free = minf(free, 60.0 if hit.is_empty() else from.distance_to(hit["position"]))
				ahead = free if ahead == 0.0 else minf(ahead, free)
			if ahead > room:
				room = ahead
				best = p
	return best


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(shot_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(shot_name + ".png"))
