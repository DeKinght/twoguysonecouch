extends "res://tools/preview/roboty_net_check.gd"
## Kontrola drogowa przez sieć (dwa procesy, prawdziwe zlecenie): gość widzi te same auta, światła i gliniarza przy oknie, słyszy te same
## kwestie, widzi łapówkę i odjazd. Potem wtrąca się: obelga i pałka, łapówka od ekipy, kradzież radiowozu.
## godot --headless --path . --audio-driver Dummy res://tools/preview/kontrola_net_check.tscn -- host|join <port>

var stops: TrafficStops
var me: Player


func _city() -> void:
	stops = works.stops
	me = Net.get_player(multiplayer.get_unique_id())
	if host:
		await _until(func() -> bool: return stops.sites.size() >= 1, 12.0)
		await _sec(1.0)
		stops.auto = false
		works.auto = false
		_tell.rpc("lista", _stops())
	else:
		await _until(func() -> bool: return told.has("lista"), 25.0)
		await _sec(0.5)
	_check("te same kontrole u obu: %d" % _stops().size(), str(_stops()) == str(told["lista"]) and not _stops().is_empty())
	await _together(2)

	var s: TrafficStop = await _stop("tail", 11, 0)
	await _until(func() -> bool: return s._cop() != null and s.civil_id != 0, 12.0)
	await _sec(1.0)
	var patrol: TrafficCar = stops.traffic.cars.get(s.patrol_id)
	var civil: TrafficCar = stops.traffic.cars.get(s.civil_id)
	_check("radiowóz miga, w zatrzymanym aucie siedzi kierowca", patrol != null and patrol.has_node("Swiatla") and civil != null and civil.occupied)
	_check("gliniarz w czapce i z pałką", s._cop() != null and s._cop()._v["name"] == "gliniarz" and s._cop().cop != null and s._cop()._hats.size() == 2)
	await _until(func() -> bool: return s._cop() != null and s._cop().gesture == "lean", 20.0)
	await _sec(0.3)
	if host:
		_tell.rpc("gdzie", [s._cop().global_position, _line(s)])
	await _until(func() -> bool: return told.has("gdzie"), 10.0)
	_check("przy oknie, tam gdzie u hosta (%.2f m), mówi: %s" % [s._cop().global_position.distance_to(told["gdzie"][0]), _line(s)],
			s._cop().global_position.distance_to(told["gdzie"][0]) < 0.4 and _line(s) != "" and _line(s) == told["gdzie"][1])
	if host:
		s.step = 2          # od razu lampa
	var seen: Dictionary = {}
	var from: Vector3 = civil.global_position
	await _until(func() -> bool:
		if s._cop() != null:
			seen[s._cop().gesture] = true
		if host and seen.get("szklo", false) and s.step < 9:
			s.step = 9          # reszta rozmowy jest w kontrola_check
		seen["szklo"] = seen.get("szklo", false) or s.get_children().any(func(c: Node) -> bool: return c is CPUParticles3D)
		return seen.has("take") and (not is_instance_valid(civil) or civil.global_position.distance_to(from) > 6.0), 100.0)
	_check("rozbił lampę, wziął w łapę, kierowca odjechał (%s)" % [seen.keys()], seen["szklo"] and seen.has("swat") and seen.has("take")
			and (not is_instance_valid(civil) or not civil.parked))
	await _together(3)
	await _until(func() -> bool: return stops.traffic.cars.get(s.patrol_id) == null or not (stops.traffic.cars[s.patrol_id] as TrafficCar).parked, 30.0)
	await _sec(0.5)
	_check("radiowóz odjechał bez świateł, gliniarza nie ma (%s)" % [[s.phase, s._cop() != null, is_instance_valid(patrol) and patrol.parked, s._lit]], s._cop() == null and (not is_instance_valid(patrol) or not patrol.has_node("Swiatla")))
	await _together(4)

	# Gość się wtrąca.
	s = await _stop("song", 12, 1)
	await _until(func() -> bool: return s._cop() != null and s._cop().gesture == "lean", 25.0)
	if host:
		Company.money = 300
	else:
		me.global_position = s._cop().global_position - s._cop().facing() * 1.2 + Vector3.UP * 0.1
		await _sec(0.5)
		stops.peds.social.request_talk(s._cop(), "bribe")
	await _until(func() -> bool: return Company.money < 300 and s._cop() != null and s._cop().gesture == "bribe", 8.0)
	_check("gość dał mu w łapę (kasa %d)" % Company.money, s._cop() != null and s._cop().gesture == "bribe" and (not host or Company.money == 300 - PedSocial.COP_BRIBE))
	await _together(5)
	await _sec(6.0)
	if not host:
		me.global_position = s._cop().global_position - s._cop().facing() * 1.2 + Vector3.UP * 0.1
		await _sec(0.4)
		stops.peds.social.request_talk(s._cop(), "insult")
	var guest: Player = null
	for id: int in Net.players:
		if id != 1:
			guest = Net.players[id]
	var baton: Array = [false]
	await _until(func() -> bool:
		baton[0] = baton[0] or s._cop() != null and s._cop().gesture in ["baton", "swat"]
		return guest.is_down() and baton[0], 10.0)
	_check("za obelgę dostał pałką", guest.is_down() and baton[0])
	await _until(func() -> bool: return stops.traffic.cars.get(s.civil_id) == null, 10.0)
	_check("kierowca w tym czasie uciekł", stops.traffic.cars.get(s.civil_id) == null)
	await _together(6)

	# Ktoś kradnie radiowóz.
	s = await _stop("photo", 13, 2)
	if host:
		await _until(func() -> bool: return s.step >= 1, 25.0)
	await _together(14)
	await _sec(0.5)
	var id: int = s.patrol_id
	if host:          # jak TrafficManager._server_steal, tylko bez wytrycha i wsiadania
		var tm: TrafficManager = stops.traffic
		var car: TrafficCar = tm.cars[id]
		var t: Transform3D = car.global_transform
		tm._despawn(id)
		tm._add_stolen(id, car.model_index, car.paint, t)
		tm._rpc_stolen.rpc(id, car.model_index, car.paint, t)
		get_tree().call_group("theft_watch", "on_car_theft", t.origin, 1)
	await _until(func() -> bool: return stops.traffic.stolen.has(id), 8.0)
	_check("radiowóz skradziony", stops.traffic.stolen.has(id))
	await _sec(0.6)
	_check("i dalej miga", stops.traffic.stolen.has(id) and (stops.traffic.stolen[id] as Node).has_node("Swiatla"))
	var yell: Array = [false]
	await _until(func() -> bool:
		yell[0] = yell[0] or StopLines.TALK["car"].has(_line(s))
		return yell[0], 8.0)
	_check("gliniarz się drze: %s" % _line(s), yell[0])
	await _together(7)


## Host otwiera jedną kontrolę, obaj stają obok; zwraca ją u każdego.
func _stop(scene: String, krok: int, k: int) -> TrafficStop:
	var old: Array = stops.sites.keys()
	if host:
		for n: int in old:
			stops.close(n)
		for m: Vector2i in works._half:
			var st: Vector2i = works._step(m)
			var head: int = TrafficManager.dir_of(Vector3(st.x, 0, st.y))
			if stops.room(m, head) and works.near(stops.gen._center(m), 30.0) == null:
				k -= 1
				if k < 0:
					stops.open(m, head, scene)
					break
	await _until(func() -> bool: return stops.sites.size() == 1 and not old.has(stops.sites.keys()[0]), 10.0)
	var s: TrafficStop = stops.sites.values()[0]
	me.global_position = s.at(6.0 if host else -2.2, 4.0 if host else 5.0, 0.6)
	await _sec(0.5)
	await _together(krok)
	return s


func _stops() -> Array:
	return stops.sites.values().map(func(s: TrafficStop) -> Array: return [s.n, s.module, s.seed_, s.frame.origin])


func _line(s: TrafficStop) -> String:
	var ped: Pedestrian = s._cop()
	var b: ClientBubble = stops.peds.social._bubbles.get(ped.id) if ped != null else null
	return b._text.text if b != null else ""
