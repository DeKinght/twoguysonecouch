extends "res://tools/preview/restart_check.gd"
## Koniec wolnej jazdy w dziwnym momencie: miasto znika razem z rzeczami z ulicy i pożyczonym autem, a gracz właśnie w nim siedzi, trzyma
## taką rzecz, ma ją na haku, na widłach albo leży. Potem gracz ma być cały, chodzić, a Siedziba ma działać. (Po zwykłym zleceniu jest lobby.)
## godot --headless --path . --fixed-fps 60 res://tools/preview/job_end_check.tscn -- <port> [stan...]

const STATES: Array[String] = ["auto", "mebel", "zamach", "tasma", "widly", "kanapa", "hak", "lezy", "bus"]

var me: Player
var hq: Node
var _van_home := Transform3D()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	TestCompany.open()
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var port: int = int(a[0]) if a.size() > 0 else 27744
	_check("gra się otworzyła", Net.host_game(port) == OK)
	Net.level_scene = "res://scenes/levels/hq.tscn"
	Net.start_game()
	_check("postać stoi", await _until(func() -> bool: return Net.get_player(1) != null and not LoadingScreen.busy(), 60.0))
	await _sec(1.0)
	hq = get_tree().current_scene
	me = Net.get_player(1)
	var job: String = JobComputer.FREE_ROAM
	for s: String in STATES:
		if a.size() <= 1 or s in a.slice(1):
			await _case(s, job)
	print("KONIEC, błędów: ", bad)
	get_tree().quit(mini(bad, 1))


func _case(state: String, job: String) -> void:
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	var home := Vector3(5.0, 0.1, 8.0)
	me.unstuck()
	await _sec(0.5)
	home = me.global_position
	print("     ", state, ": zlecenie ", job)
	pc._broadcast(0, job, 1, 4242)
	await _until(func() -> bool: return hq.world != null and not LoadingScreen.busy(), 80.0)
	await _sec(1.0)
	me.global_position = home
	print("     miasto stoi: ", hq.world != null)
	var world: WorldGenerator = hq.world
	var item: Grabbable = null
	item = Grabbable.new()           # jak każda rzecz z ulicy: należy do miasta i znika razem z nim
	item.item_name = "Rzecz z miasta"
	item.size = Vector3(0.5, 0.5, 0.5)
	item.mass = 8.0
	item.name = "ZMiasta"
	world.add_child(item)
	var ball: Grabbable = null
	for it: Node in get_tree().get_nodes_in_group("grabbables"):
		if (it as Grabbable).item_name == "Traffic Cone":
			ball = it
	var gear := GearWorld.of(get_tree())
	var van: Van = null
	var lift: Van = null
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		if v is Forklift:
			lift = v
		elif v is Van and (v as Van).is_company_van():
			van = v
	if _van_home == Transform3D():
		_van_home = van.global_transform
	van.global_transform = _van_home          # poprzedni stan mógł go odstawić na bok
	van.linear_velocity = Vector3.ZERO
	var here: Vector3 = home - me.global_basis.z * 1.3 + Vector3.UP * 0.7
	me.gear.server_clear(0)
	me.gear.server_clear(1)
	if item != null and state != "kanapa" and state != "auto":
		item.freeze = false
		item.global_transform = Transform3D(Basis(), here)
		await _sec(0.1)
	var inside: bool = true
	match state:
		"auto":
			var car: StolenCar = world.get_node("Traffic")._add_stolen(987654, 0, 0, Transform3D(Basis(), van.global_position + Vector3(0, 0.6, 0)))
			van.global_position += Vector3(0, 0, -30)
			await _sec(0.5)
			car._server_interact(1, "seat0")
			await _sec(0.6)
			inside = me.vehicle == car
		"mebel", "zamach", "lezy":
			me.grabber._begin_grab(item, item.global_position)
			Input.action_press("grab")
			await _sec(0.4)
			if state == "zamach":
				Input.action_press("throw")
				await _sec(0.4)
			inside = me.grabber.held == item
			if state == "lezy":
				me.request_knockdown(Vector3(0.5, 1.0, 0.0), 3.0)
				await _sec(0.3)
				inside = me.is_down()
		"tasma":
			ball.global_position = here + Vector3(item.size.x * 0.5 + 0.2, 0, 0)
			gear.tell("tape", [ball.get_path(), item.get_path()])
			gear.tell("wheels", [item.get_path(), "wozek"])
			inside = ball.gear.partner == item
		"widly":
			lift.global_position = home + Vector3.UP * 0.4      # w hali, bo do końca jazdy wszyscy muszą być w Siedzibie
			lift._server_interact(1, "seat0")
			await _sec(0.5)
			item.global_position = (lift as Forklift)._forks.global_position + Vector3.UP * (item.size.y * 0.5 + 0.3) - lift.global_basis.z * 0.6
			await _sec(0.5)
			inside = me.vehicle == lift
		"bus":
			item.global_position = van.to_global(Vector3(0, 1.5, 0.8))
			van._server_interact(1, "seat0")
			await _sec(0.6)
			inside = me.vehicle == van
		"kanapa":
			gear.server_give(me, "kanapa")
			me.gear.server_hand(0)
			await _sec(0.2)
			gear.request("use", [{"from": me.global_position + Vector3.UP, "pos": me.global_position, "dir": Vector3.FORWARD}])
			await _sec(0.5)
			inside = me.gear.couch != null
		"hak":
			gear.server_give(me, "hak")
			me.gear.server_hand(0)
			await _sec(0.2)
			var from: Vector3 = me.camera.global_position
			gear.request("use", [{"from": from, "pos": item.global_position, "dir": (item.global_position - from).normalized()}])
			gear.request("reel", [1.0])
			await _sec(0.2)
			inside = gear._hooks.has(1)
	# Koniec: brama i drzwi zamknięte, przy komputerze.
	for d: Door in [pc.gate, pc.front_door]:
		if d != null and d.is_open:
			d._server_toggle()
	pc._broadcast(1, pc.accepted_job, pc.crew_size, pc.world_seed)
	var block: String = pc.finish_blocker()
	pc._server_finish(1)
	await _sec(0.5)
	var gone: bool = pc.accepted_job == "" and hq.world == null
	await _sec(3.5)
	Input.action_release("grab")
	Input.action_release("throw")
	await _sec(1.5)
	var why: PackedStringArray = []
	if not inside:
		why.append("nie wszedł w stan")
	if not gone:
		why.append("jazda się nie skończyła (%s)" % block)
	if state in ["widly", "bus"] and me.vehicle != null:
		me.vehicle.request_exit()
		await _sec(0.8)
	if me.gear.couch != null:
		gear.server_uncouch(me)
		await _sec(0.5)
	if me.vehicle != null:
		why.append("dalej w aucie, którego nie ma")
	if not me.visible or me.collision.disabled or me.is_down():
		why.append("widać: %s, kolizja: %s, leży: %s" % [me.visible, not me.collision.disabled, me.is_down()])
	if get_viewport().get_camera_3d() != me.camera:
		why.append("cudza kamera")
	if Settings.input_blocked():
		why.append("zablokowane klawisze")
	if me.grabber.is_holding() or me.grabber.charge >= 0.0:
		why.append("dalej trzyma")
	if not gear._hooks.is_empty() or not gear._ropes.is_empty():
		why.append("hak dalej zaczepiony")
	if me.global_position.y < -1.0 or not me.global_position.is_finite():
		why.append("pod podłogą (%s)" % me.global_position)
	if state == "tasma":
		if ball.gear.partner != null or ball.gear._tape != null or ball.freeze:
			why.append("pachołek dalej sklejony z niczym")
	me.unstuck()
	await _sec(0.5)
	var walked: float = 0.0
	var from2: Vector3 = me.global_position
	for way: float in [0.0, PI * 0.5, PI, -PI * 0.5]:
		me.global_position = from2
		me.global_basis = Basis(Vector3.UP, way)
		Input.action_press("move_forward")
		await _sec(0.6)
		Input.action_release("move_forward")
		walked = maxf(walked, me.global_position.distance_to(from2))
	if walked < 0.8:
		print("     stan: pozycja %s, auto %s, wózek %s, leży %s, zablokowane %s, lata %s, na ziemi %s, kolizja %s" % [me.global_position, me.vehicle, lift.global_position, me.is_down(), Settings.input_blocked(), me.flying, me.is_on_floor(), me.test_move(me.global_transform, -me.global_basis.z * 0.3)])
		why.append("nie chodzi (%.2f m)" % walked)
	_check("koniec wolnej jazdy: %s%s" % [state, "" if why.is_empty() else ": " + ", ".join(why)], why.is_empty())
	for n: Node in gear.get_children():
		if n is GearItem:
			gear.server_remove(n as GearItem)
