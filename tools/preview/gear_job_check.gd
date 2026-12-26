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
	# Gracz obok klienta.
	var side := Vector3.ZERO
	for k in 8:
		side = Vector3.FORWARD.rotated(Vector3.UP, k * PI / 4.0) * 0.9
		if client.is_home(ped.global_position + side) and client.is_home(ped.global_position + side * 2.0):
			break
	me.global_position = ped.global_position + side + Vector3.UP * 0.1
	me.velocity = Vector3.ZERO
	await _wait(0.5)
	client.mood = 50.0
	await _use("paczki", {"ped": true})
	_check("pączki: humor 50 -> %.0f" % client.mood, client.mood > 62.0 and me.gear.slots[0].is_empty())
	client.mood = 50.0
	await _use("megafon", {})
	_check("megafon w domu: humor 50 -> %.0f, klient się spieszy" % client.mood, client.mood < 48.0 and client._hurry_t > 5.0)
	# Kaseta.
	client.mood = 50.0
	me.gear.server_clear(0)
	me.gear.server_put({"id": "magnetofon", "uses": 0, "tape": client.favourite_tape(), "play": true})
	await _wait(0.6)
	_check("ulubiona kaseta: humor 50 -> %.0f" % client.mood, client.mood > 53.0)
	me.gear.server_clear(0)
	# Kaczka.
	var duck: GearItem = gear.server_spawn({"id": "kaczka", "active": true}, Transform3D(Basis(), me.global_position + Vector3.UP * 0.5 + side))
	await _wait(1.0)
	_check("klient idzie do kaczki", client._lure_t > 0.0)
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
	var item: Grabbable = items[0]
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
	if walker == null:
		print("   (nikogo na chodniku - pomijam banknoty)")
	else:
		gear.server_bills(gear.server_spawn({"id": "banknoty"}, Transform3D(Basis(), walker.global_position + Vector3.UP + Vector3.RIGHT * 2.0)))
		var from: Vector3 = walker.global_position
		_check("przechodzień rzuca się na banknoty", walker.pause_t > 9.0)
		await _wait(1.5)
		_check("i stoi przy nich", not is_instance_valid(walker) or walker.state == Pedestrian.CROSS or walker.global_position.distance_to(from) < 1.2)
	# Przebranie kanapy na chodniku: złodziej bierze gracza.
	# Obok przechodnia, nie na nim: kanapa postawiona na człowieku więzi go w środku.
	var graph_spot: Vector3 = walker.global_position + Vector3(1.6, 0, 0) if is_instance_valid(walker) else me.global_position
	me.global_position = graph_spot + Vector3.UP * 0.2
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
		for k in 60 * 100:
			await get_tree().physics_frame
			jump = maxf(jump, last.distance_to(couch.global_position))
			last = couch.global_position
			carried = carried or couch.carrier != null
			if couch.carrier != null and from.distance_to(last) > 4.0:
				break
			if k % 60 == 0 and m.thief.phase == PedThief.NONE:   # ktoś się rozmyślił (nie dał rady dojść, tłok) - próbuje następny
				m.thief._rest = {couch: [last, 1000.0]}
				m.thief.try_start()
		_check("niesie gracza: %.1f m" % from.distance_to(last), carried and from.distance_to(last) > 4.0 and me.global_position.distance_to(last) < 1.0)
		_check("kanapa z graczem nie przeskakuje (największy krok klatki %.2f m)" % jump, jump < 0.5)
		gear.server_uncouch(me)
		await _wait(0.3)
		_check("wyskoczył z kanapy", me.gear.couch == null and me.visible)
		me.gear.server_clear(0)
	# Upadek rozsypuje pączki, sprzątanie po zleceniu.
	me.gear.server_put({"id": "paczki", "uses": 1})
	me.request_knockdown(Vector3(1, 1, 0), 1.0)
	await _wait(0.6)
	_check("gleba rozsypuje pączki", me.gear.slots[0].is_empty())
	gear.server_spawn({"id": "wozek"}, Transform3D(Basis(), me.global_position + Vector3.UP * 2.0))
	gear.server_cleanup(func(_p: Vector3) -> bool: return false)
	await _wait(0.2)
	_check("po zleceniu sprzęt z miasta znika", gear.get_children().filter(func(n: Node) -> bool: return n is GearItem and not (n as GearItem)._destroyed).is_empty())
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(bad)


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
