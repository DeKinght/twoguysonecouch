extends Node3D
## Sprzęt a ludzie: klient (pączki, megafon, kaczka, suchy lód, kaseta, konfetti), przechodnie (banknoty), policja.
## godot --headless --path . --fixed-fps 60 res://tools/preview/gear_job_check.tscn

var bad: int = 0
var me: Player
var gear: GearWorld
var client: JobClient


func _ready() -> void:
	var job: Dictionary = {}
	var world_seed: int = 0
	for w in range(1, 60):
		for offer: Dictionary in JobBoard.generate(w):
			if job.is_empty() and not offer["scrap"] and not offer["contraband"] and JobCatalog.required_items(offer).size() >= 6:
				job = JobCatalog.for_crew(offer, 1)
				world_seed = w
	gear = GearWorld.new()
	gear.name = "Gear"
	add_child(gear)
	var gen := WorldGenerator.new()
	gen.name = "World"
	gen.job = job
	add_child(gen)
	gen.generate(world_seed)
	var items: Array[Grabbable] = []
	for it: Grabbable in gen.target_items:
		if it.required:
			items.append(it)
	var session := JobSession.new()
	session.name = "Job"
	session.setup(job, gen.destination_house, items)
	client = JobClient.new()
	client.name = "Client"
	client.setup(job, gen.pickup_house, gen.destination_house)
	session.add_child(client)
	gen.add_child(session)
	me = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	me.name = "1"
	me.position = gen.pickup_house.global_position + Vector3(0, 40, 0)
	add_child(me)
	await _wait(1.0)
	var t: int = 0
	while client.ped() == null and t < 40:
		await _wait(0.5)
		t += 1
	var ped: Pedestrian = client.ped()
	_check("klient jest w domu", ped != null and client.is_home(ped.global_position))
	if ped == null:
		get_tree().quit(1)
		return
	# Klient stoi w głębi domu (bez własnych pomysłów), a gracz w wolnym miejscu obok niego.
	client.set_physics_process(false)
	client._walk.stop(ped)
	ped.global_position = _indoors()
	await _wait(0.3)
	var side: Vector3 = await _beside(ped)
	client.mood = 50.0
	await _use("paczki", {"ped": true})
	_check("pączki: humor 50 -> %.0f" % client.mood, client.mood > 62.0 and me.gear.slots[0].is_empty())
	await _beside(ped)
	client.mood = 50.0
	me.gear.server_clear(0)
	me.gear.server_put({"id": "megafon", "uses": 0})
	Voice._world_hears(1, 0.0)
	_check("megafon w kieszeni nic nie robi", client.mood == 50.0)
	me.gear.server_hand(0)
	Voice._world_hears(1, 0.0)
	Voice._world_hears(1, 0.0)
	_check("mówienie przez megafon w domu: humor 50 -> %.0f, klient się spieszy" % client.mood, client.mood == 47.0 and client._hurry_t > 5.0)
	me.gear.server_clear(0)
	# Kaseta.
	client.mood = 50.0
	me.gear.server_clear(0)
	me.gear.server_put({"id": "magnetofon", "uses": 0, "tape": client.favourite_tape(), "play": true})
	for k in 12:                          # reaguje w rytmie muzyki
		await _wait(0.25)
		if gear._tape_liked:
			break
	_check("ulubiona kaseta: humor 50 -> %.0f" % client.mood, gear._tape_liked)          # sam humor myli: w ciasnym domu w tej samej chwili coś mogło się obić
	me.gear.server_clear(0)
	# Kaczka.
	var duck: GearItem = gear.server_spawn({"id": "kaczka", "active": true}, Transform3D(Basis(), me.global_position + Vector3.UP * 0.5 + side))
	for k in 12:
		await _wait(0.25)
		if client._lure_t > 0.0:
			break
	_check("klient idzie do kaczki", client._lure_t > 0.0)
	client.set_physics_process(true)
	gear.server_remove(duck)
	# Suchy lód: alarm po kilku sekundach.
	var ice: GearItem = gear.server_spawn({"id": "suchy_lod", "active": true}, Transform3D(Basis(), _indoors() + Vector3.UP * 0.3))
	client.mood = 50.0
	await _wait(4.2)
	_check("mgła włącza czujnik dymu: humor %.0f" % client.mood, gear._alarm_cd > 0.0 and client.mood < 50.0)
	gear.server_remove(ice)
	# Konfetti: premia dopiero, gdy wszystko dowiezione.
	client.mood = 50.0
	await _use("petarda", {})
	_check("konfetti przed końcem: bez premii", client.mood < 52.0)
	# Zdjęcie obniża rachunek.
	var whole: Array = items.filter(func(g: Variant) -> bool: return is_instance_valid(g) and not (g as Grabbable)._destroyed)   # w ciasnym domu coś mogło już spaść
	var item: Grabbable = whole[0]
	gear.tell("photo", [item.get_path()])
	var before: int = session.charged_damage()
	Ledger.record(1, item.item_name, 100)
	item.value -= 100.0
	_check("zdjęcie: z szkody 100 zł płacimy %d" % (session.charged_damage() - before), session.charged_damage() - before == 60)
	# Klej skreśla część straty w notesie.
	var lost: int = Ledger.total_lost()
	Ledger.refund(item.item_name, 50)
	_check("klej w notesie: %d -> %d zł" % [lost, Ledger.total_lost()], Ledger.total_lost() == lost - 50)
	# Pączki dla policji.
	me.gear.server_clear(0)
	me.gear.server_put({"id": "paczki", "uses": 1})
	var police := PoliceWatch.new()
	police.name = "Police"
	session.add_child(police)
	await _wait(0.1)
	police._ticket()
	_check("pączki zamiast mandatu", me.gear.slots[0].is_empty())
	# Banknoty na chodniku.
	var m: PedestrianManager = PedestrianManager.instance
	var walker: Pedestrian = null
	for p: Pedestrian in m.peds.values():
		if not p.persistent and p.is_standing():
			walker = p
			break
	if walker != null:
		me.global_position = walker.global_position + Vector3(3, 0.1, 0)
		await _wait(0.1)
		var gap: float = walker.global_position.distance_to(me.global_position)
		me.gear.server_put({"id": "megafon", "uses": 0})
		me.gear.server_hand(0)
		for k in 5:
			Voice._world_hears(1, -10.0)
			await _wait(0.5)
		var now: float = walker.global_position.distance_to(me.global_position)
		_check("przechodzień ucieka przed megafonem: %.1f -> %.1f m" % [gap, now], walker._flee and now > gap + 1.0)
		me.gear.server_clear(0)
	if walker == null:
		print("   (nikogo na chodniku - pomijam banknoty)")
	else:
		gear.server_bills(gear.server_spawn({"id": "banknoty"}, Transform3D(Basis(), walker.global_position + Vector3.UP + Vector3.RIGHT * 2.0)))
		var from: Vector3 = walker.global_position
		_check("przechodzień rzuca się na banknoty", walker.pause_t > 9.0)
		await _wait(1.5)
		_check("i stoi przy nich", not is_instance_valid(walker) or walker.state == Pedestrian.CROSS or walker.global_position.distance_to(from) < 1.2)
	# Przebranie kanapy na chodniku: złodziej bierze gracza.
	# Na równym, wolnym chodniku i nie na człowieku: w ciasnym miejscu złodziej czeka, aż zrobi się luźniej, albo rezygnuje.
	me.global_position = _open_sidewalk(m) + Vector3.UP * 0.2
	await _wait(0.5)
	await _use("kanapa", {})
	await _wait(3.0)
	var couch: GearItem = me.gear.couch
	m.thief._cool = 1000.0
	_check("przebranie na ulicy", couch != null)
	if couch != null:
		m.thief._rest[couch] = [couch.global_position, 1000.0]
		print("   nadaje się: ", m.thief.can_steal(couch), ", na dworze: ", m.thief._outdoors(couch))
		m.thief._rest = {couch: [couch.global_position, 1000.0]}
		var began: bool = false
		for k in 20:
			m.thief._rest = {couch: [couch.global_position, 1000.0]}
			if m.thief.phase != PedThief.NONE or m.thief.try_start():
				began = true
				break
			await _wait(0.5)
		_check("złodziej się skusił", began)
		var from: Vector3 = couch.global_position
		var last: Vector3 = from
		var jump: float = 0.0
		var carried: bool = false
		var diary: Array[String] = []           # co robił złodziej - wypisywane tylko, gdy nie doniósł
		var phase: int = -1
		for k in 60 * 100:
			await get_tree().physics_frame
			if m.thief.phase != phase or k % 600 == 0:
				phase = m.thief.phase
				var who: Pedestrian = m.thief.ped
				diary.append("%.1f s: %s %s" % [k / 60.0, ["NIC", "IDZIE", "PODCHODZI", "CZEKA", "NIESIE", "UCIEKA"][phase], "" if who == null
						else "%.1f m od kanapy, %.2f m/s, blokuje %s" % [who.global_position.distance_to(couch.global_position), who.vel.length(), who._blocker]])
			jump = maxf(jump, last.distance_to(couch.global_position))
			last = couch.global_position
			carried = carried or couch.carrier != null
			if couch.carrier != null and from.distance_to(last) > 4.0:
				break
			if k % 60 == 0 and m.thief.phase == PedThief.NONE:   # ktoś się rozmyślił (nie dał rady dojść, tłok) - próbuje następny
				m.thief._rest = {couch: [last, 1000.0]}
				m.thief.try_start()
		_check("niesie gracza: %.1f m" % from.distance_to(last), carried and from.distance_to(last) > 4.0 and me.global_position.distance_to(last) < 1.0)
		if not carried or from.distance_to(last) <= 4.0:
			print("   ", "\n   ".join(diary))
		_check("kanapa z graczem nie przeskakuje (największy krok klatki %.2f m)" % jump, jump < 0.5)
		gear.server_uncouch(me)
		await _wait(0.3)
		_check("wyskoczył z kanapy", me.gear.couch == null and me.visible)
		await _wait(0.5)
		_check("złodziej bez kanapy: bez „!” i bez znacznika na kompasie", m.thief.carrier_id == -1 and m.thief._mark == null and m.thief.target_position() == null)
		me.gear.server_clear(0)
	# Upadek rozsypuje pączki, sprzątanie po zleceniu.
	me.gear.server_put({"id": "paczki", "uses": 1})
	var since: int = Time.get_ticks_msec()  # przerwa między glebami liczy prawdziwy czas, a test biegnie przyspieszony
	while Time.get_ticks_msec() - since < 5000:
		me.request_knockdown(Vector3(1, 1, 0), 1.0)
		await _wait(0.6)
		if me.gear.slots[0].is_empty():
			break
	_check("gleba rozsypuje pączki", me.gear.slots[0].is_empty())
	gear.server_spawn({"id": "wozek"}, Transform3D(Basis(), me.global_position + Vector3.UP * 2.0))
	gear.server_cleanup(func(_p: Vector3) -> bool: return false)
	await _wait(0.2)
	_check("po zleceniu sprzęt z miasta znika", gear.get_children().filter(func(n: Node) -> bool: return n is GearItem and not (n as GearItem)._destroyed).is_empty())
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(bad)


## Punkt chodnika z równą i wolną drogą na dwa odcinki w obie strony, najbliżej gracza, bez przechodniów obok.
func _open_sidewalk(m: PedestrianManager) -> Vector3:
	var g: SidewalkGraph = m.graph
	var best: Vector3 = me.global_position
	var best_d: float = INF
	for i in g.pos.size():
		var d: float = g.pos[i].distance_to(me.global_position)
		if d >= best_d or g.curb.has(i) or (g.adj[i] as Array).size() != 2 or not m.peds_near(g.pos[i]).is_empty():
			continue
		var ok: bool = true
		for a: int in g.adj[i]:
			ok = ok and _open_way(g, i, a)
			for b: int in g.adj[a]:
				ok = ok and (b == i or g.is_crossing(a, b) or _open_way(g, a, b))
		if ok:
			best = g.pos[i]
			best_d = d
	return best


func _open_way(g: SidewalkGraph, a: int, b: int) -> bool:
	var dir: Vector3 = g.pos[b] - g.pos[a]
	if absf(dir.y) > 0.05 or dir.length() < 2.0:
		return false
	var side: Vector3 = dir.normalized().cross(Vector3.UP)
	for k: float in [-0.9, 0.0, 0.9]:
		var from: Vector3 = g.pos[a] + Vector3.UP * 0.4 + side * k
		if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir, Pedestrian.PROBE_MASK)).is_empty():
			return false
	return true


## Stawia gracza metr od klienta: w domu i bez ściany albo mebla pomiędzy. Zwraca przesunięcie od klienta.
func _beside(ped: Pedestrian) -> Vector3:
	var side: Vector3 = Vector3.FORWARD * 0.9
	for k in 16:
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 16.0)
		var from: Vector3 = ped.global_position + Vector3.UP * 0.5
		var q := PhysicsRayQueryParameters3D.create(from, from + way * 1.4, 1 | 4)
		if client.is_home(ped.global_position + way * 1.2) and get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			side = way * 0.9
			break
	me.global_position = ped.global_position + side + Vector3.UP * 0.1
	me.velocity = Vector3.ZERO
	await _wait(0.4)
	return side


## Miejsce w głębi domu klienta: na metr dookoła nadal wnętrze.
func _indoors() -> Vector3:
	var nav: HouseNav = client._nav()
	var best: Vector3 = me.global_position
	for k in 60:
		var p: Vector3 = nav.random_point(true)
		var ok: bool = p.distance_to(me.global_position) > 1.2
		for a in 8:
			ok = ok and client.is_home(p + Vector3.FORWARD.rotated(Vector3.UP, a * PI / 4.0))
		if ok:
			return p
		if client.is_home(p) and p.distance_to(me.global_position) > 1.2:
			best = p
	return best


func _use(id: String, extra: Dictionary) -> void:
	me.gear.server_clear(0)
	me.gear.server_put({"id": id, "uses": int(GearCatalog.info(id).get("uses", 0))})
	me.gear.server_hand(0)
	var a: Dictionary = {"item": NodePath(), "van": NodePath(), "ped": false, "player": 0, "ground": false,
			"pos": me.global_position, "from": me.camera.global_position, "dir": -me.camera.global_basis.z, "power": 1.0}
	a.merge(extra, true)
	gear.request("use", [a])
	await _wait(0.1)
	if me.gear.active >= 0:
		me.gear.server_hand(me.gear.active)


func _wait(seconds: float) -> void:
	for i in maxi(roundi(seconds * 60.0), 1):
		await get_tree().physics_frame


func _check(text: String, ok: bool) -> void:
	print("OK   " if ok else "ŹLE  ", text)
	if not ok:
		bad += 1
