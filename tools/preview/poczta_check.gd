extends "res://tools/preview/ulica_check.gd"
## Listonosz w pracy (PedMail): chodzi od skrzynki do skrzynki i wrzuca listy, brakującą skrzynkę komentuje, przewrócony rozsypuje koperty.
## godot --headless --path . --audio-driver Dummy --fixed-fps 60 res://tools/preview/poczta_check.tscn [-- zdjecia=<katalog>]
## We dwóch (bez --fixed-fps): ... -- host <port> i ... -- join <port>: gość widzi gest, kopertę i rozsypane listy.

const WATCH: float = 150.0


func _ready() -> void:
	who = "listonosz"
	super()


func _run() -> void:
	who = "listonosz"
	await super()


## Odcinek chodnika z największą liczbą skrzynek.
func _street() -> Array:
	var best: Array = [0, 1, 0]
	for e: Vector2i in m._mail_edge:
		if (m._mail_edge[e] as Array).size() > best[2]:
			best = [e.x, e.y, (m._mail_edge[e] as Array).size()]
	return best


func _place(a: int, b: int) -> Pedestrian:
	var ped: Pedestrian = _ped(m.graph.pos[a])
	ped.node_a = a
	ped.node_b = b
	ped.node_c = ped.pick_next(a, b)
	ped.side = 0.3
	var to: Vector3 = m.graph.pos[b] - m.graph.pos[a]
	ped.rotation.y = atan2(-to.x, -to.z)
	return ped


func _poses(_at: Vector3) -> void:
	me.set_physics_process(false)
	var all: Array = gen.props.frames_of(PedMail.BOXES)
	var near: int = 0
	var clear: int = 0
	for cell: Array in m._boxes.values():
		for b: Array in cell:
			var d: float = INF
			for n in m.graph.pos.size():
				if absf(m.graph.pos[n].x - b[1].x) + absf(m.graph.pos[n].z - b[1].z) > 120.0:
					continue
				for o: int in m.graph.adj[n]:
					if o > n and not m.graph.is_crossing(n, o):
						d = minf(d, (Geometry3D.get_closest_point_to_segment(b[1], m.graph.pos[n], m.graph.pos[o]) - b[1]).length())
			near += int(d < PedMail.SEEK - 0.6)
			var q := PhysicsShapeQueryParameters3D.new()
			var s := SphereShape3D.new()
			s.radius = 0.2
			q.shape = s
			q.transform.origin = b[1] + Vector3.UP * 0.7
			q.collision_mask = 1 | GardenProps.PROP_LAYER
			clear += int(me.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty())
	_ok("skrzynek w mieście %d, przy chodniku %d, z wolnym miejscem przed nimi %d" % [all.size(), near, clear],
			all.size() > 20 and near >= all.size() * 0.95 and clear >= all.size() * 0.95)
	var t0: int = Time.get_ticks_usec()
	m._boxes.clear()
	m._mail_edge.clear()
	m._find_mailboxes()
	var built: float = (Time.get_ticks_usec() - t0) / 1000.0
	_ok("odcinki ze skrzynkami: %d, policzone przy wczytywaniu w %.0f ms" % [m._mail_edge.size(), built], m._mail_edge.size() > 20 and built < 200.0)
	var way: Array = _street()
	var ped: Pedestrian = _place(way[0], way[1])
	_ok("ma torbę z listami i nie ma nic w rękach", ped.mail != null and not ped.is_armed())
	var posted: int = 0
	var seen: int = 0
	var shown: Dictionary = {}
	var crooked: float = 0.0
	var far: float = 0.0
	var was: int = -1
	var shot: bool = false
	m.social._rng.seed = 4
	for i in int(WATCH * 60.0):
		me.global_position = ped.global_position + Vector3(0, 12, 0)
		await get_tree().physics_frame
		if ped.mail._box >= 0 and was < 0:
			posted += 1
		was = ped.mail._box
		if ped.mail._letter.visible:
			seen += 1
			shown[ped.mail._box] = true
			var to: Vector3 = (ped.mail.spot - ped.global_position) * Vector3(1, 0, 1)
			crooked = maxf(crooked, rad_to_deg(ped.facing().angle_to(to.normalized())))
			if ped._gest_t > PedMail.SLOT - 0.1:
				far = maxf(far, (ped.mail._letter.global_position - ped.mail.spot).slide(Vector3.UP).length())
				if not shot:
					shot = true
					await _shot("1_list", ped, 1.6)
	print("    przy %d skrzynkach, obsłużone przez wszystkich %d, koperta w ręku przez %.1f s" % [posted, m.mail_done.size(), seen / 60.0])
	_ok("w %.0f s obszedł %d skrzynek" % [WATCH, posted], posted >= 5)
	_ok("stoi przodem do skrzynki (najgorzej %.0f°), list trafia %.2f m od jej środka" % [crooked, far], crooked < 25.0 and far < 0.45)
	_ok("list w ręce widać przy każdej skrzynce (%d)" % shown.size(), shown.size() >= posted - 1)      # raz może go ktoś zagadać
	# Skrzynka, której nie ma.
	m._despawn(ped.id)
	m.mail_done.clear()
	ped = _place(way[0], way[1])
	for b: Array in all:
		if ((b[1] as Transform3D).origin - m.graph.pos[way[0]]).length() < 60.0:
			gen.props._rpc_knock(b[0], Vector3.UP, (b[1] as Transform3D).origin)
	var line: String = ""
	m.social._said.clear()
	for i in 60 * 40:
		me.global_position = ped.global_position + Vector3(0, 12, 0)
		await get_tree().physics_frame
		for s: String in m.social._said:
			if s in PedLines.LINES["mail_gone"][kind]:
				line = s
		if line != "":
			break
	_ok("przy wybitej skrzynce: „%s”" % line, line != "")
	# Gleba.
	await _sec(0.5)
	m.social._finish(ped, m.social.mind(ped))
	m.knock(ped, ped.facing() * 1.6 + Vector3.UP * 0.4, 1.05, false, "gleba", 0)
	await _sec(1.5)
	var low: int = ped.mail._loose.filter(func(b: RigidBody3D) -> bool: return b.global_position.y - ped.ground_at(b.global_position + Vector3.UP * 0.5) < 0.12).size()
	_ok("rozsypał listy (%d, na ziemi %d)" % [ped.mail._loose.size(), low], ped.mail._loose.size() == PedMail.LETTERS and low >= PedMail.LETTERS - 1)
	await _shot("2_lezy", ped, 0.6)
	await _until(func() -> bool: return ped.is_standing(), 15.0)
	await _sec(0.3)
	_ok("wstał i pozbierał", ped.is_standing() and ped.mail._loose.is_empty())
	# Zagadany w drodze do skrzynki albo znikający nie zostawia po sobie listów.
	m.knock(ped, Vector3.UP * 0.5, 1.05, false, "gleba", 0)
	await _sec(0.5)
	var loose: Array = ped.mail._loose.duplicate()
	m._despawn(ped.id)
	await _sec(0.2)
	_ok("gdy znika, listy znikają z nim", loose.all(func(b: Variant) -> bool: return not is_instance_valid(b)))
	Night.active = true
	var by_night: int = 0
	for i in 400:
		by_night += int(Pedestrian.variant_for(m._take_id(1)) == kind)
	Night.active = false
	_ok("w nocy poczty nikt nie roznosi", by_night == 0)


func _pair() -> void:
	var ped: Pedestrian
	if side == "host":
		for p: Pedestrian in m.peds.values():
			m._despawn(p.id)
		m._spawn_timer = 9999.0
		var way: Array = _street()
		ped = _place(way[0], way[1])
		_say.rpc("p", ped.id)
		_say.rpc("at", ped.global_position)
	else:
		await _until(func() -> bool: return told.has("at"), 30.0)
	me.global_position = (told["at"] if side == "join" else ped.global_position) + Vector3(2.0 if side == "join" else 3.5, 0.3, 1.5)
	if side == "join":
		await _until(func() -> bool: return m.peds.has(told["p"]), 15.0)
		ped = m.peds.get(told["p"])
		_ok("gość widzi listonosza z torbą", ped != null and ped.mail != null)
	await _together(1)
	var letter: Array = [0, false]
	await _until(func() -> bool:
		me.global_position = ped.global_position + Vector3(0, 9, 0)
		letter[0] += int(ped.mail._letter.visible)
		letter[1] = letter[1] or (letter[0] > 5 and ped.mail._rang)
		return letter[1], 45.0)
	_ok("widzi kopertę w ręku (%d klatek) i słyszy klapkę skrzynki" % letter[0], letter[1])
	await _together(2)
	if side == "host":
		m.knock(ped, ped.facing() * 1.6 + Vector3.UP * 0.4, 1.05, false, "gleba", 0)
	await _until(func() -> bool: return ped.state == Pedestrian.DOWN, 8.0)
	await _sec(0.6)
	_ok("listy rozsypane (%d)" % ped.mail._loose.size(), ped.mail._loose.size() == PedMail.LETTERS)
	await _until(func() -> bool: return ped.is_standing(), 15.0)
	await _sec(0.8)
	_ok("wstał, listy pozbierane", ped.is_standing() and ped.mail._loose.is_empty())
	await _together(3)
