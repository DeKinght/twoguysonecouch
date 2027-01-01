extends Node
## Rzucanie w przechodniów. Sam: piłka zachwiewa i się odbija, karton i kanapa przewracają, powolna rzecz nic nie robi, kto dostaje za często,
## ten rusza oddać, niesiony mebel odsuwa. We dwóch: rzuca gość, obaj widzą to samo.
## godot --headless --path . --audio-driver Dummy --fixed-fps 60 res://tools/preview/throw_check.tscn [-- host|join <port>]

const SEED: int = 2

var bad: int = 0
var who: String = "sam"
var step: int = 0
var told: Dictionary = {}
var mgr: PedestrianManager
var spot: Vector3
var way: Vector3


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "ThrowCheck"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	who = a[0] if a.size() > 0 else "sam"
	Company.save_path = "user://test_rzut_%s.cfg" % who
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()
	Company.career = false
	if who == "join":
		await _sec(4.0)
		Net.join_game("127.0.0.1", int(a[1]))
	else:
		if who == "host":
			Net.host_game(int(a[1]))
			await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 30.0)
			await _sec(0.5)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		if who == "host":
			Net.start_game()
		else:
			get_tree().change_scene_to_file(Net.level_scene)
	await _until(func() -> bool: return Net.players.size() == (1 if who == "sam" else 2) and get_tree().current_scene != null, 40.0)
	await _sec(1.5)
	if who != "join":
		var pc: JobComputer = get_tree().current_scene.find_children("*", "JobComputer", true, false)[0]
		pc.user_id = 1
		pc.crew_size = Net.players.size()
		pc._broadcast(1, JobComputer.FREE_ROAM, 1, SEED)
	await _until(func() -> bool: return PedestrianManager.instance != null and PedestrianManager.instance.graph != null, 60.0)
	await _sec(3.0)
	mgr = PedestrianManager.instance
	if who == "sam":
		await _alone()
	else:
		await _pair()
	_end()


## Wolny kawałek chodnika: `spot` - tu stanie przechodzień, `way` - stąd leci rzecz (3 m).
func _find_spot() -> void:
	var space: PhysicsDirectSpaceState3D = get_tree().root.get_world_3d().direct_space_state
	var shape := BoxShape3D.new()
	shape.size = Vector3(9.0, 1.6, 9.0)
	for n in mgr.graph.pos.size():
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform.origin = mgr.graph.pos[n] + Vector3.UP * 1.3
		q.collision_mask = 1 | GardenProps.PROP_LAYER
		if not mgr.graph.adj[n].is_empty() and space.intersect_shape(q, 1).is_empty():
			spot = mgr.graph.pos[n]
			way = Vector3.RIGHT
			return
	spot = mgr.graph.pos[0]
	way = Vector3.RIGHT


## Przechodzień danego rodzaju i charakteru stoi w `spot`.
func _ped(variant: int, temper: String) -> Pedestrian:
	for o: Pedestrian in mgr.peds.values():
		if o.global_position.distance_to(spot) < 12.0:
			mgr.despawn(o.id)
	var id: int = mgr._next_id
	while Pedestrian.variant_for(id) != variant or PedSocial.temper_for(id, variant) != temper:
		id += 1
	var n: int = mgr.graph.nearest(spot, 5.0)
	var ped: Pedestrian
	var place: int = mgr._node_busy[n]
	for other in 3:          # w swojej ulubionej dzielnicy, bo np. babci w przemysłowej nie ma
		if PedestrianManager.taste(variant, other) > PedestrianManager.taste(variant, mgr._node_busy[n]):
			mgr._node_busy[n] = other
	for attempt in 200:      # losowanie według dzielnicy potrafi przeskoczyć zamówiony numer
		mgr._next_id = id
		ped = mgr._spawn(n)
		if ped.id == id:
			break
		mgr.despawn(ped.id)
	mgr._node_busy[n] = place
	ped.pause_t = 9999.0
	ped._set_state(Pedestrian.IDLE)
	ped.unseen = 0.0
	return ped


func _item(label: String, kg: float, size: Vector3, ball: bool = false) -> Grabbable:
	var it := Grabbable.new()
	it.item_name = label
	it.mass = kg
	it.size = size
	it.value = 0.0
	it.roller = ball
	var cs := CollisionShape3D.new()
	if ball:
		var s := SphereShape3D.new()
		s.radius = size.x * 0.5
		cs.shape = s
	else:
		var b := BoxShape3D.new()
		b.size = size
		cs.shape = b
	it.add_child(cs)
	it.position = spot + way * 3.0 + Vector3.UP * 1.0
	get_tree().current_scene.add_child(it)
	return it


## Rzut prawdziwą drogą (chwyt gracza `peer` i puszczenie), z `far` metrów, w wysokość `high`.
func _throw(it: Grabbable, ped: Pedestrian, high: float, speed: float, peer: int = 1, far: float = 2.6) -> void:
	it.global_position = ped.global_position + way * far + Vector3.UP * (high + 0.02 * far)
	it.linear_velocity = Vector3.ZERO
	it.angular_velocity = Vector3.ZERO
	it.last_holder_id = peer
	it._thrown_until = Time.get_ticks_msec() / 1000.0 + Grabbable.THROW_SAFE
	it.linear_velocity = -way * speed + Vector3.UP * (4.9 * far / speed)
	it.sleeping = false


func _alone() -> void:
	_find_spot()
	var me: Player = Net.players.values()[0]
	me.global_position = spot + way * 5.0 + Vector3.UP * 0.3
	await _sec(0.5)
	# 1. Piłka w brzuch.
	var ped: Pedestrian = _ped(0, "spokojny")
	await _sec(0.5)
	_ok("stoi i czeka", ped.is_standing() and ped.global_position.distance_to(spot) < 1.0, ped.global_position)
	var ball: Grabbable = _item("Basketball", 0.6, Vector3.ONE * 0.26, true)
	_throw(ball, ped, 0.7, 9.0)
	var tilt: float = 0.0
	var back: float = 0.0
	var start: Vector3 = ped.global_position
	for i in 40:
		await get_tree().physics_frame
		tilt = maxf(tilt, ped._tilt.length())
		back = maxf(back, ball.linear_velocity.dot(way))
	_ok("piłka go zachwiała, ale stoi", ped.is_standing() and tilt > 0.05, "przechył %.2f" % tilt)
	_ok("piłka się odbiła", back > 1.5, "%.1f m/s z powrotem" % back)
	_ok("cofnął się od uderzenia", (ped.global_position - start).dot(-way) > 0.05, (ped.global_position - start).dot(-way))
	_ok("złapał się za brzuch", ped.gesture == "ouch", ped.gesture)
	_ok("skomentował", _bubble(ped) != "", _bubble(ped))
	# 2. Piłka w głowę.
	await _pause(0.8)
	ped = _ped(9, "spokojny")
	await _sec(0.4)
	_throw(ball, ped, ped.head_height() * 0.9, 9.0)
	await _sec(0.7)
	_ok("w głowę - łapie się za głowę", ped.is_standing() and ped.gesture == "ouch_head", ped.gesture)
	# 3. Karton, kanapa.
	for kind: Array in [["Box", 12.0, Vector3(0.5, 0.4, 0.5), 8.0], ["Couch", 45.0, Vector3(1.8, 0.8, 0.9), 5.0]]:
		await _pause(0.8)
		ped = _ped(1, "zadziorny")
		await _sec(0.4)
		var it: Grabbable = _item(kind[0], kind[1], kind[2])
		_throw(it, ped, 0.8, kind[3])
		await _sec(0.8)
		_ok("%s przewraca" % kind[0], ped.is_down(), "leży: %s, rzecz leci %.1f m/s" % [ped.is_down(), it.linear_velocity.length()])
		_ok("wie, kto rzucił", mgr.social.mind(ped).cause == "rzut" and mgr.social.mind(ped).peer == 1, mgr.social.mind(ped).cause)
		await _until(func() -> bool: return ped.is_standing(), 12.0)
		await _sec(0.5)
		_ok("wstał i reaguje", mgr.social.mind(ped).mode in [PedSocial.CHASE, PedSocial.SPEAK] and _bubble(ped) != "", "%d %s" % [mgr.social.mind(ped).mode, _bubble(ped)])
		it.queue_free()
	# 4. Powoli: nic. Leżąca rzecz nie łapie przechodniów.
	await _pause(0.8)
	ped = _ped(0, "spokojny")
	await _sec(0.4)
	var slow: Grabbable = _item("Box", 12.0, Vector3(0.5, 0.4, 0.5))
	slow.global_position = spot + way * 0.6 + Vector3.UP * 0.25
	slow.linear_velocity = -way * 1.2
	await _sec(1.0)
	_ok("wolno przesunięta nic mu nie robi", ped.is_standing() and ped.gesture == "" and slow.collision_mask & Pedestrian.LAYER == 0, slow.linear_velocity.length())
	slow.queue_free()
	# 5. Do trzech razy sztuka.
	ped = _ped(1, "zadziorny")
	await _sec(0.4)
	var hits: int = 0
	for k in 4:
		if mgr.social.mind(ped).mode == PedSocial.CHASE:
			break
		await _pause(0.75)
		_throw(ball, ped, 0.7, 9.0)
		hits += 1
		await _sec(0.6)
	_ok("po kilku trafieniach rusza oddać", mgr.social.mind(ped).mode == PedSocial.CHASE, "trafień %d, złość %.1f" % [hits, mgr.social.mind(ped).anger])
	# 6. Niesiony mebel odsuwa.
	await _pause(0.8)
	ped = _ped(0, "spokojny")
	await _sec(0.4)
	start = ped.global_position
	var sofa: Grabbable = _item("Couch", 45.0, Vector3(1.8, 0.8, 0.9))
	sofa.gravity_scale = 0.0
	sofa.global_position = ped.global_position + way * 1.6 + Vector3.UP * 0.8
	sofa.holders[1] = {"point": Vector3.ZERO, "target": sofa.global_position, "stamp": 1e9, "from": sofa.global_position, "max_n": 1}
	for i in 70:
		sofa.holders[1]["target"] = start + way * (1.6 - i * 0.02) + Vector3.UP * 0.8
		sofa.linear_velocity = -way * 1.2
		await get_tree().physics_frame
	var moved: float = (ped.global_position - start).dot(-way)
	_ok("niesiona kanapa odsuwa przechodnia", ped.is_standing() and moved > 0.3, "%.2f m" % moved)
	sofa.queue_free()
	await _hands()


## Rzeczy w rękach: laska stoi na ziemi pod dłonią, kto dzwoni, ten ma telefon przy uchu, a potem go chowa.
func _hands() -> void:
	AnimPace.full = true
	var ped: Pedestrian = _ped(2, "spokojny")
	ped.pause_t = 0.0
	ped._set_state(Pedestrian.WALK)
	var low: float = 9.0
	var far: float = 0.0
	for i in 240:
		await get_tree().process_frame
		if i > 60 and ped._cane._step >= 1.0 and ped._cane._w >= 1.0:   # przy geście laska na chwilę opiera się o biodro
			var tip: Vector3 = ped._cane.global_transform * Vector3(0, -ped._cane.length, -0.062)
			low = minf(low, absf(tip.y - ped.global_position.y))
			far = maxf(far, ped._cane.global_position.distance_to(ped.grip(0).origin))
	_ok("laska pod dłonią, stopka na ziemi", low < 0.03 and far < 0.06, "%.3f %.3f" % [low, far])
	for v: int in [1, 11]:
		ped = _ped(v, "spokojny")
		await _sec(0.5)
		ped.gesture = "phone"
		await _sec(2.0)
		var hd: Transform3D = ped.head_axes()
		var at: Vector3 = hd.affine_inverse() * ped._phone.global_position / ped.size
		_ok("telefon przy uchu, nie w głowie (%s)" % ped._v["name"], ped._phone.visible and absf(at.x) > float(Pedestrian.FIGURE[v][1]) - 0.01 and at.length() < 0.3, at)
		ped.gesture = ""
		await _sec(2.0)
		_ok("po rozmowie %s" % ("dalej ma telefon" if v == 11 else "schował"), ped._phone.visible == (v == 11))


func _pair() -> void:
	var props: GardenProps = get_tree().root.find_children("*", "GardenProps", true, false)[0]
	var guest: int = multiplayer.get_unique_id() if who == "join" else multiplayer.get_peers()[0]
	if who == "host":
		_find_spot()
		for p: Player in Net.players.values():
			p.global_position = spot + way * (4.0 + p.get_multiplayer_authority() % 2) + Vector3.UP * 0.3
		var pick: int = -1
		for i in props.count():
			if String(props.types[props._type[i]]["label"]).to_lower().contains("hydrant"):
				pick = i
				break
		var ped: Pedestrian = _ped(1, "zadziorny")
		_say.rpc("ped", ped.id)
		_say.rpc("spot", spot)
		_say.rpc("prop", pick)
		told["prop"] = pick
		told["ped"] = ped.id
		props._rpc_knock.rpc(pick, Vector3.ZERO, spot)
	else:
		await _until(func() -> bool: return told.has("prop"), 30.0)
		spot = told["spot"]
		way = Vector3.RIGHT
		(Net.players[guest] as Player).global_position = spot + way * 5.0 + Vector3.UP * 0.3
	await _sec(1.5)
	var item: Grabbable = props._body_of(told["prop"])
	var target: Pedestrian = mgr.peds.get(told["ped"])
	_ok("ten sam przechodzień i hydrant", target != null and item != null)
	if target == null or item == null:
		return
	await _together(1)
	item.item_name = "Fire Hydrant"
	if who == "host":
		await _pause(0.8)
		var kg: float = item.mass
		item.mass = 1.0                                    # najpierw lekko: tylko zachwieje
		_throw(item, target, 0.7, 7.0, guest)
		var t: float = 0.0
		for i in 60:
			await get_tree().physics_frame
			t = maxf(t, target._tilt.length())
		_ok("lekki hydrant zachwiał", t > 0.05 and target.is_standing(), t)
		_ok("wie, że rzucił gość", mgr.social.mind(target).peer == guest, mgr.social.mind(target).peer)
		item.mass = kg
	else:
		var t: float = 0.0
		var g: String = ""
		for i in 240:
			await get_tree().physics_frame
			t = maxf(t, target._tilt.length())
			g = target.gesture if target.gesture.begins_with("ouch") else g
		_ok("gość widzi zachwianie i gest", t > 0.05 and g != "", "%.2f %s" % [t, g])
	await _together(2)
	if who == "host":
		await _pause(0.8)
		target.pause_t = 9999.0
		_throw(item, target, 0.7, 7.0, guest, 1.6)
		await _sec(1.0)
	else:
		await _until(func() -> bool: return target.is_down(), 6.0)
	_ok("ciężki hydrant przewrócił u obu", target.is_down())
	await _together(3)


func _bubble(ped: Pedestrian) -> String:
	var b: ClientBubble = mgr.social._bubbles.get(ped.id)
	if b == null:
		return ""
	var out: String = ""
	for l: Node in b.find_children("*", "", true, false):
		if l is Label or l is RichTextLabel:
			out += String(l.get("text")) + " "
	return out.strip_edges()


# --- Pomocnicze --------------------------------------------------------------------------------------------------------

func _ok(what: String, good: bool, extra: Variant = "") -> void:
	print("%s %s: %s  %s" % [who, "OK  " if good else "BŁĄD", what, extra])
	bad += 0 if good else 1


func _sec(t: float) -> void:
	for i in ceili(t * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


## Prawdziwe sekundy (odstępy między trafieniami liczy zegar, nie klatki).
func _pause(t: float) -> void:
	var to: int = Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < to:
		await get_tree().physics_frame


func _until(test: Callable, limit: float) -> void:
	var t: int = Time.get_ticks_msec()
	while not test.call() and Time.get_ticks_msec() - t < int(limit * 1000.0):
		await get_tree().physics_frame


@rpc("any_peer", "call_remote", "reliable")
func _say(what: String, value: Variant) -> void:
	told[what] = value


@rpc("any_peer", "call_remote", "reliable")
func _at_step(n: int) -> void:
	step = maxi(step, n)


func _together(n: int) -> void:
	_at_step.rpc(n)
	await _until(func() -> bool: return step >= n, 25.0)


func _end() -> void:
	print("KONIEC %s, błędów: %d" % [who, bad])
	await _sec(1.0)
	get_tree().quit(mini(bad, 1))
