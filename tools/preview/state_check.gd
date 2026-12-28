extends "res://tools/preview/minigames_check.gd"
## Każdy stan gracza (minigra, emotka, przebranie, fotel, noszenie, komputer) x każde zdarzenie (przewrócenie, zachwianie, "Odklej postać",
## wsadzenie do auta). Po wszystkim gracz ma być widoczny, z kolizją, na własnej kamerze i dać się przejść.
## godot --headless --path . --audio-driver Dummy --fixed-fps 60 res://tools/preview/state_check.tscn [-- sam <stan>...]

const STATES: Array[String] = ["nic", "Rzutki", "Zespol", "Reka", "Automat", "Silomierz", "smoke", "beer", "pee", "nap", "dance", "kanapa", "folia", "fotel", "wozek", "skrzynia", "zamach", "komputer", "szafa", "warsztat",
		"hustawka", "karuzela", "bujak", "zjezdzalnia", "lot"]
const TOYS: Array[String] = ["hustawka", "karuzela", "bujak", "zjezdzalnia"]
const EVENTS: Array[String] = ["przewrócenie", "zachwianie", "odklejenie", "auto"]

var van: Van
var lift: Van


func _alone() -> void:
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		if v is Forklift:
			lift = v as Van
		elif van == null and not v is StolenCar:
			van = v as Van
	_toys()
	var want: PackedStringArray = OS.get_cmdline_user_args().slice(1 if who == "sam" else 2)
	for s: String in STATES:
		if not want.is_empty() and not s in want:
			continue
		for e: String in EVENTS:
			await _one(s, e)


## Zabawki z placu zabaw stoją w mieście, tu po jednej na wolnym kawałku placu przed Siedzibą (u obu graczy tak samo).
func _toys() -> void:
	var at := Vector3(0, 0, 0)
	for kind: String in TOYS:
		var toy: PlayToy = PlayToy.make(kind)
		toy.name = "Zabawka_" + kind
		get_tree().current_scene.add_child(toy)
		toy.global_position = _yard(at)
		print(kind, " stoi na ", toy.global_position)
		at.x += 6.0
		games[kind] = toy


## Pierwsze wolne i równe miejsce na ziemi pod gołym niebem, `skip` metrów w bok od gracza.
func _yard(skip: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = _me().get_world_3d().direct_space_state
	var room := SphereShape3D.new()
	room.radius = 2.2
	var mid: Vector3 = (get_tree().current_scene.get_node("SpawnPoints").get_child(0) as Node3D).global_position      # u obu to samo
	for k in 900:                         # coraz dalej od drzwi, na wszystkie strony
		var at: Vector3 = mid + skip + Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * (4.0 + 0.05 * k)
		at.y = 30.0
		var flat: bool = true
		for d: Vector3 in [Vector3.ZERO, Vector3(5, 0, 0), Vector3(-5, 0, 0), Vector3(0, 0, 5), Vector3(0, 0, -5)]:
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + d, at + d + Vector3.DOWN * 40.0, 1))
			flat = flat and not hit.is_empty() and absf(hit["position"].y - mid.y) < 0.25
		at.y = mid.y
		if not flat or games.values().any(func(g: Node3D) -> bool: return g.global_position.distance_to(at) < 5.0):
			continue
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = room
		q.transform.origin = at + Vector3.UP * 2.6
		q.collision_mask = 5
		if space.intersect_shape(q, 1).is_empty():
			return at
	push_error("nie ma gdzie postawić zabawki")
	return Vector3.ZERO


## Dwa procesy: gość przechodzi całą siatkę, host tylko podaje mu sprzęt.
func _pair() -> void:
	if who == "join":
		await _sec(3.0)
		await _alone()
		return
	_toys()
	while multiplayer.get_peers().size() > 0:
		await _sec(0.1)
		for peer: int in multiplayer.get_peers():
			var p := Net.get_player(peer)
			if p != null and p.gear != null:
				for i in 2:
					if p.gear.slots[i].is_empty():
						p.gear.server_put({"id": ["kanapa", "folia"][i], "uses": 9}, i)


func _gear() -> GearWorld:
	return GearWorld.of(get_tree())


func _one(state: String, event: String) -> void:
	var me: Player = _me()
	me.unstuck()
	me.stamina = 1.0
	await _sec(0.5)
	var home: Vector3 = me.global_position
	var box: Grabbable = null
	var inside: bool = true
	var stayed: float = 0.0
	match state:
		"nic":
			pass
		"Rzutki", "Zespol", "Reka", "Automat", "Silomierz":
			var g: MiniGame = games[state]
			me.global_position = g.to_global(g.spot(0).origin + Vector3(0, 0.05, 0))
			await _sec(0.4)
			g._asked = 0.0
			g.join(0)
			await _sec(0.6)
			inside = me.minigame == g
		"hustawka", "karuzela", "bujak", "zjezdzalnia", "lot":
			var toy: PlayToy = games["hustawka" if state == "lot" else state]
			me.global_position = toy.global_position + Vector3(1.6, 0.1, 1.6)
			await _sec(0.4)
			toy._asked = 0.0
			toy.join(0)
			await _sec(1.0)
			inside = me.minigame == toy
			if state == "lot":
				toy.fling(Vector3(0.5, 6.0, 1.0))
				await _sec(0.4)
				inside = inside and toy.me >= 0 and toy.flying(toy.me)
		"smoke", "beer", "pee", "nap", "dance":
			me.request_emote(state)
			await _sec(0.8)
			inside = me.emotes.is_playing()
		"kanapa", "folia":
			if who != "join":
				me.gear.server_clear(0)
				me.gear.server_clear(1)
				me.gear.server_put({"id": state, "uses": int(GearCatalog.info(state).get("uses", 0))})
				me.gear.server_hand(0)
			else:
				_gear().request("hand", [0 if state == "kanapa" else 1])
			await _sec(0.5)
			if state == "kanapa":
				await _tap_long("grab", 0.1)
				await _sec(0.4)
				inside = me.gear.couch != null
			else:
				inside = me.gear.in_hand()
		"fotel", "wozek":
			var v: Van = van if state == "fotel" else lift
			v.request_interact("seat0")
			await _sec(0.6)
			inside = me.vehicle == v
		"skrzynia", "zamach":
			box = Grabbable.new()
			box.size = Vector3(0.5, 0.5, 0.5)
			box.mass = 6.0
			box.value = 100.0
			_gear().add_child(box)
			box.global_position = me.camera.global_position - me.global_basis.z * 1.3 - Vector3.UP * 0.4
			await _sec(0.05)
			me.grabber._begin_grab(box, box.global_position)
			Input.action_press("grab")
			await _sec(0.4)
			if state == "zamach":
				Input.action_press("throw")
				await _sec(0.4)
			inside = me.grabber.held == box and (state == "skrzynia" or me.grabber.charge >= 0.0)
		"komputer":
			var pc: Node = get_tree().current_scene.find_children("*", "JobComputer", true, false)[0]
			pc.call("interact")
			await _sec(0.6)
			inside = Settings.input_blocked()
		"szafa":
			var w: Wardrobe = get_tree().current_scene.find_children("*", "Wardrobe", true, false)[0]
			w.interact()
			await _sec(0.6)
			inside = is_instance_valid(w._screen)
		"warsztat":
			var b: Node = get_tree().current_scene.find_children("*", "Workbench", true, false)[0]
			b.call("interact")
			await _sec(0.6)
			inside = Settings.input_blocked()
	match event:
		"przewrócenie":
			me.request_knockdown(Vector3(1.0, 1.5, 0.5), 1.5)
			await _sec(0.5)
		"zachwianie":
			me.request_stumble(Vector3(1.0, 0.0, 0.3))
			await _sec(0.5)
		"odklejenie":
			me.global_position += Vector3(1.5, 0.0, 0.0)
			me.unstuck()
			await _sec(0.5)
			stayed = me.global_position.distance_to(home)
		"auto":
			(lift if state == "fotel" else van).request_interact("seat0")
			await _sec(0.8)
			if me.vehicle != null:
				me.vehicle.request_exit()
				await _sec(0.5)
	Input.action_release("grab")
	Input.action_release("throw")
	await _sec(3.6)
	# Wyjście z tego, w czym wolno dalej być.
	if me.minigame != null:
		me.minigame.leave()
	if me.vehicle != null:
		me.vehicle.request_exit()
	if me.gear.couch != null or me.gear.in_hand():
		if me.gear.couch != null:
			_gear().request("hand", [0])
			await _sec(0.4)
		if me.gear.active >= 0:
			_gear().request("hand", [me.gear.active])
	if state in ["komputer", "warsztat", "szafa"]:
		await _esc()
	me.request_emote("")
	await _sec(0.8)
	var why: PackedStringArray = []
	if not inside:
		why.append("nie wszedł w stan")
	if stayed > 1.5:
		why.append("odklejenie nie przeniosło (%.1f m od startu)" % stayed)
	if not me.visible:
		why.append("niewidzialny")
	if me.collision.disabled:
		why.append("bez kolizji")
	if me.is_down():
		why.append("dalej leży")
	if me.vehicle != null or me.minigame != null or me.gear.couch != null:
		why.append("dalej w środku")
	if get_viewport().get_camera_3d() != me.camera:
		why.append("cudza kamera (%s)" % get_viewport().get_camera_3d())
	if Settings.input_blocked():
		why.append("zablokowane klawisze")
	if me.grabber.charge >= 0.0 or me.grabber.is_holding():
		why.append("dalej trzyma")
	if me.global_position.y < home.y - 1.5 or not me.global_position.is_finite():
		why.append("pod podłogą %s, start %s, zabawka %s" % [me.global_position, home, (games[state] as Node3D).global_position if games.has(state) else Vector3.ZERO])
	if box != null:
		box.queue_free()
	# Czy da się chodzić (na wolnym miejscu startowym).
	me.unstuck()
	await _sec(0.4)
	var from: Vector3 = me.global_position
	for way: float in [0.0, PI * 0.5, PI, -PI * 0.5]:
		me.global_basis = Basis(Vector3.UP, way)
		Input.action_press("move_forward")
		await _sec(0.5)
		Input.action_release("move_forward")
	await _sec(0.1)
	var walked: float = 0.0
	me.global_position = from
	me.global_basis = Basis(Vector3.UP, 0.0)
	for way: float in [0.0, PI * 0.5, PI, -PI * 0.5]:
		me.global_position = from
		me.global_basis = Basis(Vector3.UP, way)
		Input.action_press("move_forward")
		await _sec(0.6)
		Input.action_release("move_forward")
		walked = maxf(walked, me.global_position.distance_to(from))
	if walked < 0.8:
		why.append("nie chodzi (%.2f m)" % walked)
	_check("%s + %s%s" % [state, event, "" if why.is_empty() else ": " + ", ".join(why)], why.is_empty())


func _tap_long(action: String, t: float) -> void:
	Input.action_press(action)
	await _sec(t)
	Input.action_release(action)


func _esc() -> void:
	for code: Key in [KEY_ESCAPE]:
		for down: bool in [true, false]:
			var e := InputEventKey.new()
			e.physical_keycode = code
			e.keycode = code
			e.pressed = down
			Input.parse_input_event(e)
			await _sec(0.1)
