extends Node3D
## Lepkie ręce z żywym klientem: chowanie (pełne i zielone pole), limit kieszeni, wysypanie przy upadku, rewizja, ucieczka,
## zagadanie, podanie kumplowi, zamówienie pasera i rozliczenie.
## godot --headless --path . --fixed-fps 60 res://tools/preview/theft_check.tscn [-- katalog na zdjęcia (bez --headless)]

var bad: int = 0
var tracker: LootTracker
var client: JobClient
var me: Player
var mate: Player
var shots: String = ""


func _check(what: String, ok: bool) -> void:
	print("OK   " if ok else "ŹLE  ", what)
	bad += int(not ok)


func _sec(s: float) -> void:
	for i in int(s * 60):
		await get_tree().physics_frame


func _shot(shot_name: String) -> void:
	if shots != "":
		me.camera.top_level = true
		me.camera.global_position = me.global_position + Vector3.UP * 1.6
		for i in 30:
			me.camera.look_at(client.ped().global_position + Vector3.UP * 1.15)
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(shots.path_join(shot_name + ".png"))


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	shots = args[0] if args.size() > 0 else ""
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	var job: Dictionary = {}
	for w in range(1, 400):
		if not job.is_empty():
			break
		for offer: Dictionary in JobBoard.generate(w):
			if job.is_empty() and String(offer["pickup"]["scene"]).ends_with("/babcia.tscn"):
				job = JobCatalog.for_crew(offer, 2)
	var chest: String = ""
	for it: Dictionary in job["items"]:
		if chest == "" and Storage.MODELS.has(it["model"]):
			chest = it["node"]
	var loot: Array[Dictionary] = []
	for kind: String in ["phone", "watch", "teddy", "album", "remote"]:
		loot.append({"node": "loot_%d" % (loot.size() + 1), "kind": kind, "name": LootCatalog.info(kind)["name"], "value": 200, "mass": 0.3, "durability": 300.0,
				"on": chest, "in": 0, "off": Vector2.ZERO, "yaw": 0.0, "wish": kind == "watch"})
	job["loot"] = loot
	var gen := WorldGenerator.new()
	gen.name = "World"
	gen.job = job
	add_child(gen)
	gen.generate(7)
	var session := JobSession.new()
	session.name = "Job"
	session.setup(job, gen.destination_house, gen.target_items.filter(func(it: Grabbable) -> bool: return it.required) as Array[Grabbable], gen.second_house)
	tracker = LootTracker.new()
	tracker.name = "Loot"
	tracker.setup(gen.pickup_house.loot)
	session.add_child(tracker)
	client = JobClient.new()
	client.name = "Client"
	client.setup(job, gen.pickup_house, gen.destination_house)
	session.add_child(client)
	gen.add_child(session)
	me = _player("1", gen.pickup_house.global_position + Vector3(0, 40, 0))
	mate = _player("2", gen.pickup_house.global_position + Vector3(0, 43, 0))
	for i in 3000:
		await get_tree().physics_frame
		if client._ready_host:
			break
	_check("klient jest na miejscu", client._ready_host and client.ped() != null)
	for pl: Player in [me, mate]:
		pl.set_physics_process(false)
		pl._down_timer = 0.0        # spadli z nieba
	client.trait_id = "wyluz"
	client.info = ClientPersona.trait_info("wyluz")
	client._listen_n = 0
	var pd: Pedestrian = client.ped()
	var items: Array[Grabbable] = tracker.items
	_check("rzeczy na miejscu: %d" % items.size(), items.size() == 5)
	var far: Vector3 = gen.pickup_house.global_position + Vector3(0, 60, 0)
	me.global_position = far
	mate.global_position = far + Vector3(2, 0, 0)
	for it: Grabbable in items:          # wyjęte z szuflady na potrzeby testu
		it.server_unstow()
	# --- chowanie
	await _pocket(items[0], 0.12)
	_check("puszczone za wcześnie: nic", tracker.count_of(1) == 0 and items[0].pocket_of == 0)
	tracker._server_pocket(1, String(items[0].name), 1)
	await _sec(1.5)
	_check("i dalej nic, bo przerwał", tracker.count_of(1) == 0)
	await _pocket(items[0], LootCatalog.quick_zone("loot_1").x - 0.3)
	_check("host dostał początek z opóźnieniem: chwilę czeka", tracker.count_of(1) == 0)
	await _sec(1.2)
	_check("i rzecz ląduje w kieszeni", tracker.count_of(1) == 1 and items[0].pocket_of == 1)
	tracker.server_take(1)
	await _pocket(items[0], LootCatalog.quick_zone("loot_1").x + 0.03)
	_check("zielone pole: od razu w kieszeni", tracker.count_of(1) == 1 and items[0].pocket_of == 1 and not items[0].visible)
	await _pocket(items[1], 1.0)
	await _pocket(items[2], 1.0)
	_check("trzy rzeczy, warte %d zł" % tracker.worth_of(1), tracker.count_of(1) == 3 and tracker.worth_of(1) == 600)
	await _sec(0.5)
	_check("w kieszeni nic się nie obija: %s" % [items.slice(0, 3).map(func(it: Grabbable) -> float: return it.value)],
			items.slice(0, 3).all(func(it: Grabbable) -> bool: return it.value == 200.0 and not it._destroyed))
	await _pocket(items[3], 1.0)
	_check("czwarta się nie mieści", tracker.count_of(1) == 3 and items[3].pocket_of == 0)
	# --- upadek
	_near(1.6)        # tak blisko widzi, jakkolwiek stoi
	me._down_timer = 1.0
	await _sec(0.3)
	_check("upadek: wszystko na podłodze", tracker.count_of(1) == 0 and items[0].visible and not items[0].freeze and items[0].pocket_of == 0)
	me._down_timer = 0.0
	_check("klient widział i chce rewizji", client.searched() == 1 and tracker.caught == 1)
	client._search_peer = 0
	tracker.caught = 0
	await _sec(1.0)
	# --- podanie i rewizja
	await _pocket(items[0], 1.0)
	client._search_peer = 0
	mate.global_position = me.global_position + Vector3(1.2, 0, 0)
	tracker._server_pass(1, 2)
	_check("fant u kumpla", tracker.count_of(1) == 0 and tracker.count_of(2) == 1 and items[0].pocket_of == 2)
	var mood: float = client.mood
	await _search()
	_check("rewizja pustych kieszeni: humor %.0f -> %.0f, przyłapań %d" % [mood, client.mood, tracker.caught], client.searched() == 0 and tracker.caught == 0 and client.mood > mood - 14.0)
	_check("kumpel dalej ma fant", tracker.count_of(2) == 1)
	await _pocket(items[1], 1.0)
	await _search()
	_check("rewizja z fantem: klient go odebrał (kieszeń %d, właściciel %d, przyłapań %d)" % [tracker.count_of(1), items[1].pocket_of, tracker.caught], tracker.count_of(1) == 0 and items[1].pocket_of == 0 and items[1].visible and tracker.caught == 1)
	_check("odebrany leży przy kliencie (%.1f m)" % items[1].global_position.distance_to(pd.global_position), items[1].global_position.distance_to(pd.global_position) < 4.0)
	# --- ucieczka
	await _pocket(items[1], 1.0)
	client._catch_pocketing(pd, me, 1, tracker)
	me.global_position = pd.global_position + Vector3(0, 0, 40)
	await _sec(1.0)
	_check("ucieczka: fant zostaje w kieszeni", client.searched() == 0 and tracker.count_of(1) == 1)
	# --- zagadanie
	client._stop(pd)
	client._listen_rest = 0.0
	client.mood = 60.0
	client.set_physics_process(false)
	pd.set_physics_process(false)
	pd.set_process(false)
	pd.rotation.y = 0.0
	var spot: Vector3 = _clear(pd)
	_put(me, spot)
	mate.global_position = pd.global_position + (spot - pd.global_position) * 0.6
	_check("klient widzi złodzieja (poziom %d, %.1f m, widać %s)" % [client.watch_level(me), me.global_position.distance_to(pd.global_position), client._sees(pd, me)], client.watch_level(me) == 3)
	await _shot("widzi")
	client._say_t = 0.0
	client.on_talk(mate, "talk")
	_check("zagadany nie widzi (jeszcze %.0f s)" % client.listen_left(), client.watch_level(me) == 4 and client.listen_left() > 5.0)
	await _shot("zagadany")
	if shots != "":            # kółko z zielonym polem
		var it: Grabbable = items[4]
		it.freeze = true
		it.global_position = me.global_position + (pd.global_position - me.global_position).normalized() * 0.6 + Vector3.UP * 0.9
		me.pocketing._begin(it)
		me.pocketing._t = LootCatalog.POCKET_TIME * (LootCatalog.quick_zone(String(it.name)).x + 0.04)
		await _shot("kolko")
		me.pocketing.cancel()
	# --- rozliczenie
	var got: Dictionary = tracker.server_settle({}, func(_p: Vector3) -> bool: return false)
	print("  ", got)
	var wish: Array = (got["hideout"] as Array).filter(func(h: Dictionary) -> bool: return h["kind"] == "watch")
	_check("paser płaci za zamówienie więcej", wish.size() == 1 and int(wish[0]["price"]) == roundi(LootCatalog.fence_price("watch", int(wish[0]["value"])) * LootCatalog.WISH_MULT))
	_check("łup kumpla też się liczy", (got["hideout"] as Array).size() == 2)
	# --- rzecz znika w trakcie chowania
	if is_instance_valid(items[4]):
		me.pocketing._begin(items[4])
		var behind: bool = me.emotes._cam_hold
		items[4].free()
		me.pocketing.local_update(0.016, true)
		_check("rzecz zniknęła w trakcie: kamera wraca do oczu", behind and not me.emotes._cam_hold and not me.pocketing.is_active())
	print("KONIEC, błędów: ", bad)
	get_tree().quit(mini(bad, 100))


func _player(id: String, at: Vector3) -> Player:
	var pl: Player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	pl.name = id
	pl.position = at
	pl.set_multiplayer_authority(int(id))
	add_child(pl)
	Net.players[int(id)] = pl
	return pl


## Stawia gracza w domu, `d` metrów od klienta, tam, gdzie klient dojdzie.
func _near(d: float) -> void:
	var pd: Pedestrian = client.ped()
	var nav: HouseNav = client._nav()
	for k in 24:
		var at: Vector3 = nav.closest(pd.global_position + Vector3(0, 0, d).rotated(Vector3.UP, TAU * k / 24.0))
		if absf(at.distance_to(pd.global_position) - d) < 0.5 and absf(at.y - pd.global_position.y) < 0.3:
			_put(me, at + Vector3.UP * 0.05)
			if client._sees(pd, me):
				return


func _put(pl: Player, at: Vector3) -> void:
	pl.global_position = at


## Miejsce przed klientem, z którego go widać.
func _clear(pd: Pedestrian) -> Vector3:
	for k in 72:
		pd.rotation.y = TAU * k / 24.0
		var at: Vector3 = pd.global_position + pd.facing() * [3.0, 2.2, 1.6][k / 24]
		_put(me, at)
		if client._sees(pd, me):
			return at
	return pd.global_position + pd.facing() * 2.5


## Chowanie: start i koniec po `part` pełnego czasu (host liczy zegarem).
func _pocket(it: Grabbable, part: float) -> void:
	tracker._server_pocket(1, String(it.name), 0)
	if tracker.pocketing.has(1):        # zegar hosta cofamy, zamiast czekać
		tracker.pocketing[1]["t"] = Time.get_ticks_msec() - int(LootCatalog.POCKET_TIME * part * 1000.0)
	tracker._server_pocket(1, String(it.name), 2)
	await get_tree().physics_frame


## Przyłapany stoi i czeka, aż klient dojdzie i go przeszuka.
func _search() -> void:
	var pd: Pedestrian = client.ped()
	_near(2.2)
	client._catch_pocketing(pd, me, 1, tracker)
	for i in 60 * 16:
		if client.searched() == 0:
			print("  rewizja po %.1f s" % (i / 60.0))
			return
		if i % 240 == 239:
			print("  pościg %.0f s: %.1f m, stoi %s, gdzie %d, szuka %.1f s, idzie %s, humor %.0f" % [i / 60.0, me.global_position.distance_to(pd.global_position), pd.is_standing(), client.where, client._search_t, client._moving, client.mood])
		await get_tree().physics_frame
