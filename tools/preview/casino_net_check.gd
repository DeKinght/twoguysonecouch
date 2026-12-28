extends Node
## Gry kasyna we dwóch, w dwóch procesach: ta sama pula i te same wyniki u hosta i gościa, wspólny stół, winda, wyjście w trakcie.
## godot --headless --path . --audio-driver Dummy res://tools/preview/casino_net_check.tscn -- host|join <port>

const TABLES: Array[String] = ["kolo", "ruletka", "gonitwa", "bakarat"]
const SOLO: Array[String] = ["bandyta", "zsyp"]

var bad: int = 0
var host: bool = false
var hall: Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "KasynoNet"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	TestCompany.open()
	if host:
		Net.host_game(int(a[1]))
		await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 40.0)
		await _sec(0.5)
		Net.level_scene = "res://scenes/levels/%s.tscn" % ("kasyno" if "budynek" in a else "kasyno_test")
		Net.start_game()
	else:
		await _sec(3.0)
		Net.join_game("127.0.0.1", int(a[1]))
	_check("dwóch graczy na sali", await _until(func() -> bool: return Net.players.size() == 2 and get_tree().current_scene != null, 60.0))
	hall = get_tree().current_scene
	if hall.get_node_or_null("Kasyno/Wystroj") != null:
		hall.get_node("Kasyno/Wystroj").guests_play = false      # tu gramy sami
	await _sec(1.5)
	if host:
		hall.bank.server_open(5000, 1000, "")
	_check("pula 5000 u obu", await _until(func() -> bool: return hall.bank.pool == 5000, 10.0))
	for id: String in TABLES:
		await _table(id)
	if hall.get_node_or_null("Kasyno/Waga") != null:
		await _scale()
	await _lift()
	if not host:                                # gość gra sam, host tylko patrzy
		for id: String in SOLO:
			await _solo(id)
	await _meet("solo")
	for id: String in hall.games:
		if host:
			_check("%s: nikt nie został przy grze" % id, not (hall.games[id] as CasinoGame).playing())
	_say_pool.rpc(hall.bank.pool, hall.bank.totals)
	await _sec(1.5)
	print("KONIEC %s, błędów: %d" % ["host" if host else "join", bad])
	await _sec(0.5)
	get_tree().quit(mini(bad, 1))


var _met: Dictionary = {}


## Czeka, aż druga strona dojdzie do tego samego miejsca.
func _meet(point: String) -> void:
	_rpc_met.rpc(point)
	_check("spotkanie: %s" % point, await _until(func() -> bool: return _met.has(point), 60.0))


@rpc("any_peer", "call_remote", "reliable")
func _rpc_met(point: String) -> void:
	_met[point] = true


@rpc("any_peer", "call_remote", "reliable")
func _say_pool(pool: int, totals: Dictionary) -> void:
	_check("ta sama pula: %d i %d, te same sumy" % [pool, hall.bank.pool], pool == hall.bank.pool and totals == hall.bank.totals)


@rpc("any_peer", "call_remote", "reliable")
func _say_out(id: String, out: Variant) -> void:
	_check("%s: ten sam wynik u obu" % id, str(out) == str((hall.games[id] as CasinoTable).outcome))


func _me() -> int:
	return multiplayer.get_unique_id()


func _go(id: String, seat: int) -> CasinoGame:
	var g: CasinoGame = hall.games[id]
	Net.get_player(_me()).global_position = g.to_global(g.spot(seat).origin + Vector3(0, 0.05, 0))
	var sat: bool = false
	for i in 6:                                 # po teleporcie druga strona widzi gracza na nowym miejscu dopiero po chwili
		await _sec(0.7)
		g._asked = 0.0
		g.join(seat)
		if await _until(func() -> bool: return g.me == seat, 1.0):
			sat = true
			break
	_check("%s: siedzę na miejscu %d" % [id, seat], sat)
	return g


func _table(id: String) -> void:
	await _meet(id)
	Engine.time_scale = 1.0
	var g := await _go(id, 0 if host else 1) as CasinoTable
	await _until(func() -> bool: return g.count() == 2, 10.0)
	await _meet(id + " przy stole")
	g.ask(&"bet", [g.options().keys()[0 if host else 1], 1])
	_check("%s: żetony obu widać" % id, await _until(func() -> bool: return g.bets.size() == 2, 8.0))
	await _meet(id + " obstawione")
	g.click("go")
	await _sec(0.3)
	Engine.time_scale = 4.0
	_check("%s: runda skończona" % id, await _until(func() -> bool: return g.phase == CasinoTable.SHOW, 40.0))
	_say_out.rpc(id, g.outcome)
	await _until(func() -> bool: return g.phase == CasinoTable.BET, 20.0)
	Engine.time_scale = 1.0
	await _meet(id + " koniec")
	g.leave()
	await _sec(0.6)


## Obaj wsiadają, gość wychodzi z gry w trakcie jazdy albo spada z hostem.
func _lift() -> void:
	await _meet("winda")
	var g := await _go("winda", 0 if host else 1) as LiftGame
	await _until(func() -> bool: return g.count() == 2, 10.0)
	await _meet("winda wsiadanie")
	g.ask(&"bet", [0])
	_check("winda ruszyła", await _until(func() -> bool: return g.phase != LiftGame.BET, 20.0))
	await _until(func() -> bool: return g.phase != LiftGame.RIDE or g.mult() > (1.6 if host else 1.2), 20.0)
	if host:
		g.ask(&"out")
	g.leave()
	_check("winda: koniec jazdy", await _until(func() -> bool: return not g.running() or g.phase == LiftGame.BET, 30.0))
	await _meet("winda koniec")


func _solo(id: String) -> void:
	var g: CasinoGame = await _go(id, 0)
	var before: int = hall.bank.totals.get(_me(), [0, 0])[0]
	g.click("pull" if id == "bandyta" else "drop")
	_check("%s: stawka gościa poszła z puli" % id, await _until(func() -> bool: return hall.bank.totals.get(_me(), [0, 0])[0] > before, 5.0))
	await _sec(4.5)
	g.leave()
	await _sec(0.5)


func _check(text: String, ok: bool) -> void:
	print(("OK  " if ok else "BŁĄD ") + text)
	bad += int(not ok)


func _sec(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _until(what: Callable, most: float) -> bool:
	var t: float = 0.0
	while t < most:
		if what.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return false


## Waga na meble: host stawia fotel, klient widzi go na wadze jako żeton, gra nim i przegrywa; zapadnię widzą obaj.
func _scale() -> void:
	var w: CasinoScale = hall.get_node("Kasyno/Waga")
	var chair: Grabbable = hall.get_node("Meble").get_child(0)
	if host:
		chair.global_transform = Transform3D(Basis.IDENTITY, w.to_global(Vector3(0, 0.1 + chair.size.y * 0.5, 0)))
		chair.linear_velocity = Vector3.ZERO
	_check("waga: fotel jest żetonem u obu", await _until(func() -> bool: return not hall.bank.item.is_empty() and w._sum.text.begins_with("$"), 20.0))
	_check("waga: fotel stoi na platformie", await _until(func() -> bool: return is_instance_valid(chair) and w.to_local(chair.global_position).length() < 1.2, 5.0))
	if host:
		await _sec(2.0)
		var peer: int = multiplayer.get_peers()[0]
		var bet: int = hall.bank.server_take(peer, CasinoCatalog.ITEM, "x")
		await _sec(1.0)
		hall.bank.server_pay(peer, bet, 0.0, "x")
	else:
		_check("waga: napis W GRZE", await _until(func() -> bool: return w._sum.text == "IN PLAY", 10.0))
	_check("waga: zapadnia otwarta, mebel przepadł", await _until(func() -> bool: return w._open >= 0.0 and hall.bank.item.is_empty(), 10.0))
	_check("waga: fotela już nie ma", await _until(func() -> bool: return not is_instance_valid(chair) or not chair.visible, 5.0))
	await _sec(2.5)
	_check("waga: fotel w klatce", hall.get_node("Kasyno/Wystroj/Fanty").has_node("Fant0"))
