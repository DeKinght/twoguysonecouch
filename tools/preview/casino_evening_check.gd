extends Node
## Wieczór w kasynie: odciąganie kumpla, wyzwania, podsumowanie, rozbity bank i ochroniarz po zamknięciu.
## Sam:      godot --headless --fixed-fps 60 --path . res://tools/preview/casino_evening_check.tscn
## We dwóch: godot --headless --fixed-fps 60 --path . --audio-driver Dummy res://tools/preview/casino_evening_check.tscn -- host|join <port>

const LEVEL := preload("res://scripts/casino/casino_level.gd")
var bad: int = 0
var host: bool = true
var house: CasinoHouse
var ev: CasinoEvening
var bank: CasinoBank
var _marks: Dictionary = {}


func _ready() -> void:
	_run.call_deferred()


func _check(text: String, ok: bool) -> void:
	print(("ok   " if ok else "BŁĄD ") + text)
	bad += int(not ok)


func _sec(s: float) -> void:
	for i in int(s * 60.0):
		await get_tree().physics_frame


func _until(what: Callable, s: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(s * 1000.0)
	while not what.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().process_frame
	return true


func _meet(id: String) -> void:
	_mark.rpc(id)
	_check("spotkanie: %s" % id, await _until(func() -> bool: return _marks.get(id, 0) >= 2, 40.0))


@rpc("any_peer", "call_local", "reliable")
func _mark(id: String) -> void:
	_marks[id] = int(_marks.get(id, 0)) + 1


func _me() -> Player:
	return Net.get_player(multiplayer.get_unique_id())


func _at(local: Vector3) -> void:
	_me().global_position = house.to_global(local)
	_me().velocity = Vector3.ZERO


func _load() -> void:
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.get("house") != null and get_tree().current_scene.house.evening != null and not Net.players.is_empty(), 60.0)
	house = get_tree().current_scene.house
	bank = house.bank
	ev = house.evening
	house.decor.guests_play = false


func _run() -> void:
	reparent(get_tree().root)
	name = "KasynoWieczor"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	TestCompany.open()
	if a.is_empty():
		await _alone()
	else:
		await _pair(a)
	print("WIECZÓR %s: %d błędów" % ["sam" if a.is_empty() else a[0], bad])
	await get_tree().create_timer(0.8).timeout
	get_tree().quit(1 if bad > 0 else 0)


# --- Sam ------------------------------------------------------------------------------------------------------------

func _city() -> void:
	get_tree().change_scene_to_file("res://scenes/levels/kasyno.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	await _load()
	await _sec(0.5)


func _alone() -> void:
	LEVEL.city = true
	Company.career = true
	Company.renoma = ProgressCatalog.need(6)
	Company.casino = {}
	Company.money = 5000
	Company._save()
	await _city()
	_check("trzy różne wyzwania: %s" % [ev.today.map(func(d: Array) -> String: return d[0])], ev.today.size() == 3 and ev.today[0][0] != ev.today[1][0] and ev.today[1][0] != ev.today[2][0])
	var seen: Dictionary = {}
	for d in 60:
		Company.day = d
		ev._pick_dares()
		for q: Array in ev.today:
			seen[q[0]] = true
	_check("w dwa miesiące trafia się każde z %d" % CasinoEvening.DARES.size(), seen.size() == CasinoEvening.DARES.size())
	Company.day = 1

	# każde wyzwanie: co się liczy, a co nie
	bank.evening = "kolo"
	var big: int = CasinoCatalog.stake(bank.limit, 2)
	for q: Array in [
			["trzy_gry", [["kolo", [[10, 2.0]]], ["kolo", [[10, 2.0]]], ["ruletka", [[10, 2.0]]]], [["zsyp", [[10, 1.5]]]]],
			["winda", [["winda", [[10, 3.0]]], ["zsyp", [[10, 9.0]]]], [["winda", [[10, 3.01]]]]],
			["szafa", [["gonitwa", [[10, 8.0]]]], [["gonitwa", [[10, 0.0], [10, 12.0]]]]],
			["seria", [["kolo", [[10, 2.0]]], ["kolo", [[10, 2.0]]], ["kolo", [[10, 0.0]]], ["kolo", [[10, 2.0]]], ["kolo", [[10, 2.0]]]], [["zsyp", [[10, 2.0]]]]],
			["piatka", [["kolo", [[10, 4.9]]]], [["kolo", [[10, 5.0]]]]],
			["wieczor", [["ruletka", [[10, 2.0]]], ["kolo", [[10, 2.0]]]], [["kolo", [[10, 2.0]]]]],
			["gruba", [["kolo", [[big - 5, 2.0]]], ["kolo", [[big, 0.0]]]], [["kolo", [[big, 1.5]]]]],
			["trojka", [["bandyta", [[10, 5.0]]]], [["bandyta", [[10, 6.0]]]]],
			["ulica", [["ulica", [[10, 0.0]]]], [["ulica", [[10, 1.4]]]]],
			["kubki", [["kubki", [[10, 2.0]]]], [["kubki", [[10, 2.0]]]]],
			["czwarte", [["czwarte", [[10, 1.9]]]], [["czwarte", [[10, 2.0]]]]],
			["oczko", [["oczko", [[10, 2.0]]], ["oczko", [[10, 1.0]]]], [["oczko", [[10, 2.5]]]]],
			["karty", [["ciezsze", [[10, 2.9]]]], [["ciezsze", [[10, 3.0]]]]]]:
		ev.today = [[q[0], 0, false]]
		ev._wins = {}
		var early: bool = false
		for r: Array in q[1]:
			_settle(r)
			early = early or ev.today[0][2]
		var before: int = bank.pool
		_settle(q[2][0])
		await get_tree().process_frame
		_check("wyzwanie „%s”" % CasinoEvening.DARES[q[0]]["text"], not early and ev.today[0][2] and bank.pool == before + ev.dare_pay())
	_check("zrobione nie płaci drugi raz", _again())
	_check("nagroda to 5%% limitu (%d zł)" % ev.dare_pay(), ev.dare_pay() == 25)

	# sam nikogo nie ma do odciągania, więc duża stawka idzie od razu
	bank.server_add(1000)
	var g: CasinoGame = house.games["bandyta4"]
	_at(house.to_local(g.to_global(g.spot(0).origin)) + Vector3(0, 0.1, 0))
	await _sec(0.3)
	g._asked = 0.0
	g.join(0)
	await _sec(0.6)
	var pool: int = bank.pool
	g.level = 2
	g.click("pull")
	await _sec(0.2)
	_check("sam: stawka 10%% idzie od razu (%d)" % (pool - bank.pool), pool - bank.pool == big and ev.holds.is_empty())
	await _sec(5.0)
	g.leave()

	# podsumowanie
	ev.stats = {}
	_settle(["kolo", [[50, 0.0]]])
	_settle(["winda", [[50, 4.2]]])
	Company.casino["in"] = 500
	Company.casino["out"] = 0
	ev.server_summary(house.desk.profit())
	await _sec(0.2)
	var words: String = _text(ev._hud._card)
	_check("kartka: %s" % words, ev._hud._card.visible and "Card Shark" in words and "+$160" in words and "Flop" in words and "x4.20" in words)

	# rozbity bank: światła, okleina, zamknięcie
	var lamps: Array = house.find_children("*", "Light3D", true, false)
	var bright: float = lamps.reduce(func(n: float, l: Light3D) -> float: return n + l.light_energy, 0.0)
	bank.server_pay(1, 50, 900.0, "kolo")
	await _sec(3.0)
	var dim: float = lamps.reduce(func(n: float, l: Light3D) -> float: return n + l.light_energy, 0.0)
	_check("rozbity bank: światła gasną (%.0f -> %.0f), okleina „%s” jest wasza" % [bright, dim, DeedCatalog.livery_name(DeedCatalog.find("casino"))], dim < bright * 0.45 and 35 in Company.owned.get("livery", []))

	# ochroniarz
	_at(Vector3(0.0, 0.2, 0.9))
	await _sec(1.0)
	_check("po rozbiciu banku leci odliczanie (%.0f s)" % ev.evict_t, ev.evict_t > 10.0 and ev.evict_t <= CasinoEvening.GRACE and ev._hud._late.visible)
	_at(Vector3(0.0, 0.4, -7.0))
	await _sec(0.5)
	_check("kto wyszedł sam, ma spokój", ev.evict_t < 0.0)
	_at(Vector3(0.0, 0.2, 0.9))
	await _sec(CasinoEvening.GRACE + 0.6)
	var at: Vector3 = house.to_local(_me().global_position)
	_check("kto został, ląduje na chodniku %s" % at, at.z < -4.4 and at.y > -0.5 and _me().is_down())
	await _sec(4.0)
	at = house.to_local(_me().global_position)
	_check("i wstaje cały %s" % at, not _me().is_down() and at.y > -0.3)


func _settle(r: Array) -> void:
	var won: int = 0
	for c: Array in r[1]:
		won += roundi(c[0] * c[1])
	ev._on_settled(1, r[0], r[1], won)


func _again() -> bool:
	var before: int = bank.pool
	_settle(["ciezsze", [[10, 3.0]]])
	return bank.pool == before


func _text(n: Node) -> String:
	var out: PackedStringArray = []
	for l: Node in n.find_children("*", "Label", true, false):
		out.append((l as Label).text)
	return " | ".join(out)


# --- We dwóch -------------------------------------------------------------------------------------------------------

func _sit(id: String) -> CasinoGame:
	var g: CasinoGame = house.games[id]
	_at(house.to_local(g.to_global(g.spot(0).origin)) + Vector3(0, 0.1, 0))
	await _sec(0.8)
	g._asked = 0.0
	g.join(0)
	await _until(func() -> bool: return g.me >= 0, 6.0)
	return g


func _pair(a: PackedStringArray) -> void:
	host = a[0] == "host"
	if host:
		Net.host_game(int(a[1]))
		await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 40.0)
		await _sec(0.5)
		Net.level_scene = "res://scenes/levels/kasyno.tscn"
		Net.start_game()
	else:
		await get_tree().create_timer(2.0).timeout
		Net.join_game("127.0.0.1", int(a[1]))
	await _until(func() -> bool: return Net.players.size() == 2, 60.0)
	await _load()
	await _sec(1.0)
	if host:
		bank.server_open(1000, 1000, "")
	await _until(func() -> bool: return bank.pool == 1000, 8.0)
	await _meet("sala")
	var guest: int = multiplayer.get_peers()[0] if host else multiplayer.get_unique_id()

	# gość stawia 10% na automacie, host stoi obok i go odciąga
	var g: CasinoGame = house.games["bandyta4"]
	if host:
		_at(house.to_local(g.to_global(g.spot(0).origin)) + Vector3(-1.4, 0.1, -0.6))
	else:
		await _sit("bandyta4")
	_check("gość siedzi u obu", await _until(func() -> bool: return g.seats[0] == guest, 8.0))
	await _meet("przy automacie")
	if not host:
		g.level = 2
		g.click("pull")
	_check("obaj widzą dużą stawkę", await _until(func() -> bool: return ev.holds.has(guest) and ev.holds[guest]["amount"] == 100, 5.0))
	await _sec(0.3)
	_check("żetony czekają w puli, jest baner", bank.pool == 1000 and ev._hud._hold.visible)
	print("     „%s” / „%s”" % [ev._hud._hold_who.text, ev._hud._hold_do.text])
	await _meet("baner")
	if host:
		_check("jest za co złapać: %s" % (ev._grips[guest] as CasinoWindow).interact_text(), ev._grips.has(guest))
		(ev._grips[guest] as CasinoWindow).interact()
	_check("odciągnięty: wstał od gry, pula cała", await _until(func() -> bool: return ev.holds.is_empty() and g.seats[0] == 0 and bank.pool == 1000 and Net.get_player(guest).minigame == null, 5.0))
	await _sec(2.0)
	_check("automat się nie zakręcił", bank.pool == 1000 and not g.running())
	await _meet("odciągnięty")

	# przez chwilę ma spokój: ta sama stawka idzie bez czekania
	if not host:
		await _sit("bandyta4")
		g.level = 2
		g.click("pull")
	_check("zaraz potem gra bez przeszkód", await _until(func() -> bool: return bank.totals.has(guest), 8.0) and ev.holds.is_empty())
	await _sec(5.0)
	if host:
		ev._free.clear()
	await _meet("druga gra")

	# nikt nie reaguje: po 3 s WSZYSTKO idzie samo
	var before: int = bank.pool
	if not host:
		g.level = CasinoCatalog.ALL_IN
		g.click("pull")
	_check("WSZYSTKO czeka", await _until(func() -> bool: return ev.holds.has(guest) and ev.holds[guest]["kind"] == CasinoCatalog.ALL_IN, 5.0) and bank.pool == before)
	_check("po 3 s idzie samo", await _until(func() -> bool: return bank.all_in_used and ev.holds.is_empty(), 8.0))
	await _sec(6.0)
	await _meet("wszystko")
	if host:
		bank.server_add(1000)

	# stół: ktoś odszedł sam w trakcie czekania
	if not host:
		g.leave()
	await _sec(1.0)
	var w: CasinoGame = house.games["kolo"]
	if host:
		ev._free.clear()
		ev._last.clear()
		_at(house.to_local(w.to_global(w.spot(0).origin)) + Vector3(-1.5, 0.1, -0.5))
	else:
		await _sit("kolo")
	await _until(func() -> bool: return guest in w.seats, 8.0)
	await _meet("koło")
	before = bank.pool
	if not host:
		w.ask(&"bet", [(w.options() as Dictionary).keys()[0], 2])
	_check("koło: stawka czeka", await _until(func() -> bool: return ev.holds.has(guest), 5.0))
	await _sec(0.5)
	if not host:
		w.leave()
	_check("odszedł sam: czekanie znika, pula cała", await _until(func() -> bool: return ev.holds.is_empty() and ev._grips.is_empty(), 5.0) and bank.pool == before)
	await _meet("koniec")
