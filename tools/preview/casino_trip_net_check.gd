extends Node
## Kasyno w mieście we dwóch: ta sama działka, stan kasy u gościa (także gdy buduje miasto dłużej albo krócej niż host), żetony kupuje gość,
## mebel ze zlecenia na wadze i jego strata, spłukany gość wyrzucony na chodnik, powrót do Siedziby. Dwa procesy naraz:
## godot --headless --path . --fixed-fps 60 --audio-driver Dummy res://tools/preview/casino_trip_net_check.tscn -- host|join <port> <ziarno> [wolny]
## „wolny” = ten gracz dostaje zadyszkę przy budowaniu miasta.

var bad: int = 0
var host: bool
var _marks: Dictionary = {}


func _ready() -> void:
	_run.call_deferred()


func _check(text: String, ok: bool) -> void:
	print(("ok   " if ok else "BŁĄD ") + text)
	bad += int(not ok)


func _sec(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Czeka na zmianę do 30 s i wypisuje, gdy trwało to dłużej niż `s`: na zajętym komputerze gość po zadyszce odbiera zaległe pakiety z opóźnieniem.
func _until(what: Callable, s: float) -> bool:
	var from: int = Time.get_ticks_msec()
	while not what.call():
		if Time.get_ticks_msec() - from > maxi(int(s * 1000.0), 30000):
			return false
		await get_tree().process_frame
	if Time.get_ticks_msec() - from > s * 1000.0:
		print("     (trwało %.1f s)" % ((Time.get_ticks_msec() - from) / 1000.0))
	return true


## Obaj doszli do tego miejsca.
func _meet(id: String) -> void:
	_mark.rpc(id)
	_check("spotkanie: %s" % id, await _until(func() -> bool: return _marks.get(id, 0) >= 2, 40.0))


@rpc("any_peer", "call_local", "reliable")
func _mark(id: String) -> void:
	_marks[id] = int(_marks.get(id, 0)) + 1


func _run() -> void:
	reparent(get_tree().root)
	name = "KasynoWycieczka"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	TestCompany.open()
	if host:
		Company.career = true
		Company.renoma = ProgressCatalog.need(2)
		Company.casino = {}
		Company.money = 3000
		Company._save()
		Net.host_game(int(a[1]))
		await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 30.0)
		await _sec(0.5)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
	else:
		await _sec(1.5)
		Net.join_game("127.0.0.1", int(a[1]))
	await _until(func() -> bool: return Net.players.size() == 2 and get_tree().get_first_node_in_group("job_computer") != null, 40.0)
	var hq: Node = get_tree().current_scene
	var pc: JobComputer = get_tree().get_first_node_in_group("job_computer")
	await _until(func() -> bool: return pc.market.size() > 0 and Company.money == 3000, 10.0)
	await _meet("siedziba")
	if "wolny" in a:
		pc.state_changed.connect(func() -> void: OS.delay_msec(5000), CONNECT_ONE_SHOT)
	if host:
		var jobs: Array = pc.market.map(func(e: Dictionary) -> Dictionary: return JobBoard.get_offer(e["id"])).filter(func(o: Dictionary) -> bool: return not o["scrap"] and not o.get("tender", false))
		pc._broadcast(1, jobs[0]["id"], 1, int(a[2]) * 7919)
	_check("kasyno stoi", await _until(func() -> bool: return hq.world != null and hq.world.casino != null and hq.world.casino.desk != null, 60.0))
	var c: CasinoHouse = hq.world.casino
	var want: String = "%s %s" % [c.position, c.rotation.y]
	await _meet("kasyno " + want)      # inne miejsce = spotkania nie ma
	var came: bool = await _until(func() -> bool: return c.bank.limit == 500 and c.bank.evening != "", 8.0)
	_check("stan kasy dotarł: limit %d, gra wieczoru „%s”" % [c.bank.limit, c.bank.evening], came)
	await _meet("gra wieczoru " + c.bank.evening)
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	c.decor.guests_play = false

	if not host:
		me.global_position = c.to_global(Vector3(3.3, 0.3, -1.9))
		me.velocity = Vector3.ZERO
	_check("host widzi gościa przy kasie", await _until(func() -> bool: return Net.players.values().any(func(p: Node3D) -> bool: return c.to_local(p.global_position).distance_to(Vector3(3.3, 0.15, -1.9)) < 1.2), 8.0))
	await _meet("przy kasie")
	if not host:
		c.desk._ask_buy.rpc_id(1, 250)
	var bought: bool = await _until(func() -> bool: return c.bank.pool == 250 and Company.money == 2750, 6.0)
	_check("gość kupił żetony, pula i konto te same u obu (%d, %d)" % [c.bank.pool, Company.money], bought)
	_check("kasyno na kompasie u obu", await _until(func() -> bool: return c.desk.found, 4.0))

	# mebel klienta na wagę
	var session: JobSession = pc.session
	var items: Array = session._items.filter(func(g: Grabbable) -> bool: return g.value <= c.bank.item_max() and g.value >= CasinoScale.LEAST and maxf(g.size.x, g.size.z) < 1.4)
	_check("w zleceniu jest co postawić (%d rzeczy)" % items.size(), not items.is_empty())
	if not items.is_empty():
		var it: Grabbable = items[0]
		var id: String = it.name
		var worth: int = roundi(it.value)
		if host:
			it.global_transform = Transform3D(c.global_basis.orthonormalized(), c.scale_.to_global(Vector3(0, 0.12 + it.size.y * 0.5, 0)))
			it.linear_velocity = Vector3.ZERO
			it.sleeping = false
		_check("%s klienta za %d zł jest żetonem u obu" % [it.item_name, worth], await _until(func() -> bool: return not c.bank.item.is_empty(), 10.0))
		var lost: int = Ledger.total_lost()       # przed spotkaniem: zaraz po nim host przegrywa mebel
		await _meet("mebel stoi")
		if host:
			c.bank.server_take(1, CasinoCatalog.ITEM, "ruletka")
			c.bank.server_pay(1, worth, 0.0, "ruletka")
		var fell: bool = await _until(func() -> bool: return c.bank.item.is_empty() and Ledger.total_lost() - lost >= worth * 0.9, 8.0)
		_check("przegrany znika u obu, szkoda w papierach (%d z %d zł)" % [Ledger.total_lost() - lost, worth], fell)
		var gone := func() -> bool:
			for e: Dictionary in session.item_states():
				if String(e["node"]) == id:
					return e["destroyed"]
			return false
		_check("w zleceniu liczy się jako zniszczony", await _until(gone, 6.0))
		await _meet("mebel przepadł")
		print("     po spotkaniu: szkoda %d, zniszczony %s, rzecz %s, na wadze %s" % [Ledger.total_lost() - lost, gone.call(), id, c.bank.item])

	# spłukani: gość jest w środku i ma 15 s, host stoi pod Siedzibą i nikt go nie rusza
	if host:
		Company.server_casino({"in": Company.casino_limit()})
		c.bank.server_take(1, CasinoCatalog.ALL_IN, "ruletka")
		c.bank.server_pay(1, 250, 0.0, "ruletka")
	_check("SPŁUKANI u obu", await _until(func() -> bool: return c.desk._hud._shout_t > 0.0 and c.bank.pool == 0, 8.0))
	if host:
		await _sec(1.0)
		_check("host na zewnątrz nie ma odliczania", c.evening.evict_t < 0.0)
	else:
		_check("gość ma %.1f s na ucieczkę" % c.evening.evict_t, await _until(func() -> bool: return c.evening.evict_t > 12.0 and c.evening.evict_t <= 15.0, 4.0))
	var kicked := func() -> bool: return Net.players.values().all(func(p: Node3D) -> bool: return not CasinoHouse.INSIDE.has_point(c.to_local(p.global_position)))
	_check("po 15 s gość jest na chodniku u obu", not kicked.call() and await _until(kicked, 20.0))
	await _meet("spłukani")
	if host:
		c.bank.server_add(250)

	if host:
		pc._broadcast(1, "", 0, 0)
	_check("powrót: żetony na koncie u obu", await _until(func() -> bool: return hq.world == null and Company.money == 3000 and int(Company.casino.get("in", 0)) == Company.casino_limit(), 10.0))
	await _meet("koniec")
	print("WYCIECZKA WE DWÓCH: %d błędów" % bad)
	await _sec(1.0)
	get_tree().quit(1 if bad > 0 else 0)
