extends Node
## Gry kasyna. Bez argumentów: szanse i zwroty (każda gra losowa 100 tys. razy), zgodność obrazków z katalogiem i po kilka rund każdej gry.
## godot --headless --path . --audio-driver Dummy res://tools/preview/casino_check.tscn [-- szanse | gry [nazwa ...] | host|join <port>]

const ROUNDS: int = 100000

var bad: int = 0
var hall: Node
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	var a: Array = Array(OS.get_cmdline_user_args())
	var what: String = a.pop_front() if not a.is_empty() else ""
	rng.seed = 20261226
	if what in ["", "szanse"]:
		_odds()
	var level: String = "kasyno" if "budynek" in a else "kasyno_test"
	a.erase("budynek")
	if what in ["", "gry"]:
		TestCompany.open()
		get_tree().change_scene_to_file("res://scenes/levels/%s.tscn" % level)
		await _until(func() -> bool: return get_tree().current_scene != null and not Net.players.is_empty(), 20.0)
		hall = get_tree().current_scene
		if hall.get_node_or_null("Kasyno/Wystroj") != null:
			hall.get_node("Kasyno/Wystroj").guests_play = false      # tu gramy sami
		await _sec(0.5)
		_places()
		_furniture()
		for id: String in (a if not a.is_empty() else hall.games.keys()):
			await _game(id)
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(mini(bad, 1))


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


# --- Szanse -------------------------------------------------------------------------------------------------------

## Średni zwrot z `n` losowań w procentach i błąd (2 odchylenia).
func _back(one: Callable, n: int = ROUNDS) -> Array:
	var sum: float = 0.0
	var sq: float = 0.0
	for i in n:
		var m: float = one.call()
		sum += m
		sq += m * m
	var mean: float = sum / n
	return [mean * 100.0, 200.0 * sqrt(maxf(sq / n - mean * mean, 0.0) / n)]


func _odd(text: String, want: float, one: Callable, n: int = ROUNDS) -> void:
	var r: Array = _back(one, n)
	_check("%s: zwrot %.2f%% (+-%.2f), w katalogu %.1f%%" % [text, r[0], r[1], want], absf(r[0] - want) < r[1] * 1.5 + 0.06)


func _odds() -> void:
	var C := CasinoCatalog
	var g: Dictionary = C.GAMES
	_odd("Bandyta", g["bandyta"]["back"], func() -> float: return C.slot_pay(C.slot_spin(rng)))
	for m: int in C.WHEEL_BETS:
		_check("Koło x%d: %d pól z 50, zwrot 96%%" % [m, C.WHEEL.count(m)], C.WHEEL.size() == 50 and C.WHEEL.count(m) * m == 48)
	for b: String in ["n17", "red", "even", "low", "t1", "k2"]:
		var sum: float = 0.0
		for n in 37:
			sum += C.roulette_pay(b, n)
		_check("Ruletka %s: zwrot %.2f%%" % [b, sum / 0.37], absf(sum / 0.37 - 97.3) < 0.03)
	for i in C.RACE.size():
		_odd("Gonitwa: %s" % C.RACE[i][0], 96.0, func() -> float: return float(C.RACE[i][2]) if C.race_winner(rng) == i else 0.0)
	_odd("The Chute", g["zsyp"]["back"], func() -> float: return C.CHUTE[C.chute_bin(C.chute_path(rng))])
	for m: float in [1.5, 2.0, 5.0]:
		_odd("Winda, wyskok przy %s" % C.times(m), 97.0, func() -> float: return m if C.lift_crash(rng) > m else 0.0)
	_odd("Kości", g["kosci"]["back"], _craps)
	for b: int in C.FIRECRACKERS:
		_check("Kartony, %d petard: zwrot %.2f%% po 4 kartonach" % [b, 100.0 * C.box_chance(b, 4) * C.box_pay(b, 4)], absf(C.box_chance(b, 4) * C.box_pay(b, 4) - 0.97) < 0.001)
	for h in 3:
		var p: float = 1.0 - 1.0 / float(C.TOWER[h]["doors"])
		_check("Czwarte, %s: szczyt %s, zwrot 97%%" % [C.TOWER[h]["name"], C.times(C.tower_pay(h, C.TOWER[h]["floors"]))], absf(pow(p, C.TOWER[h]["floors"]) * C.tower_pay(h, C.TOWER[h]["floors"]) - 0.97) < 0.001)
	for n in range(1, 6):
		var ways: float = 0.0
		for hits: int in C.LOTTO[n]:
			ways += _choose(n, hits) * _choose(20 - n, 5 - hits) * float(C.LOTTO[n][hits])
		_check("Lotto, %d typów: zwrot %.2f%%" % [n, 100.0 * ways / _choose(20, 5)], ways / _choose(20, 5) > 0.945 and ways / _choose(20, 5) < 0.98)
	_odd("Lotto na żywo, 3 typy", 95.6, func() -> float: return C.lotto_pay([4, 9, 17], C.lotto_draw(rng)))
	_odd("Oczko, dobra gra", g["oczko"]["back"], _jack, 60000)
	_odd("Poker, prosta strategia", g["poker"]["back"], _poker, 60000)
	for b: String in C.BAC_PAY:
		_odd("Bakarat: %s" % b, {"gracz": 98.8, "bankier": 98.9, "remis": 95.2}[b], func() -> float: return C.bac_pay(b, C.bac_deal(_some_cards(6))))
	_odd("Heavier or Lighter", 97.0, _weigh)
	_check("Układy pokera", C.poker_hand([32, 36, 40, 44, 48]) == 8 and C.poker_hand([0, 4, 8, 12, 48]) == 7 and C.poker_hand([0, 1, 2, 3, 20]) == 6 and C.poker_hand([0, 1, 2, 20, 21]) == 5
			and C.poker_hand([0, 4, 8, 12, 20]) == 4 and C.poker_hand([0, 5, 8, 12, 48]) == 3 and C.poker_hand([36, 37, 0, 5, 10]) == 0 and C.poker_hand([32, 33, 0, 5, 10]) == -1)
	_same_as_art()


func _choose(n: int, k: int) -> float:
	var r: float = 1.0
	for i in k:
		r = r * (n - i) / (i + 1)
	return r if k >= 0 and k <= n else 0.0


func _craps() -> float:
	var first: int = rng.randi() % 6 + rng.randi() % 6 + 2
	if first in [7, 11]:
		return 2.0
	if first in [2, 3, 12]:
		return 0.0
	while true:
		var x: int = rng.randi() % 6 + rng.randi() % 6 + 2
		if x == first:
			return 2.0
		if x == 7:
			return 0.0
	return 0.0


## Kilka różnych kart z ośmiu talii (całe tasowanie 416 kart na rozdanie trwałoby za długo).
func _some_cards(n: int) -> Array[int]:
	var used: Dictionary = {}
	var out: Array[int] = []
	while out.size() < n:
		var c: int = rng.randi() % 416
		if not used.has(c):
			used[c] = true
			out.append(c % 52)
	return out


## Oczko z prostą, dobrą strategią: dobiera zależnie od karty krupiera, podwaja 9-11.
func _jack() -> float:
	var C := CasinoCatalog
	var c: Array[int] = _some_cards(24)
	var me: Array = [c.pop_back(), c.pop_back()]
	var he: Array = [c.pop_back(), c.pop_back()]
	var up: int = C.jack_value([he[0]])[0]
	var bet: float = 1.0
	if not C.is_blackjack(me) and not C.is_blackjack(he):
		var v: Array = C.jack_value(me)
		if not v[1] and (v[0] == 11 and up != 11 or v[0] == 10 and up in range(2, 10) or v[0] == 9 and up in range(3, 7)):
			me.append(c.pop_back())
			bet = 2.0
		else:
			while true:
				v = C.jack_value(me)
				var stand: bool = v[0] >= 19 or v[0] == 18 and up in range(2, 9) if v[1] else (v[0] >= 17 or v[0] >= 13 and up in range(2, 7) or v[0] == 12 and up in range(4, 7))
				if stand:
					break
				me.append(c.pop_back())
		while C.jack_value(he)[0] < 17:
			he.append(c.pop_back())
	return 1.0 + bet * (C.jack_pay(me, he) - 1.0)


## Poker: zostawia układ, cztery do koloru albo strita, parę, a jak nic nie ma - figury.
func _poker() -> float:
	var C := CasinoCatalog
	var used: Dictionary = {}
	var c: Array[int] = []
	while c.size() < 10:
		var x: int = rng.randi() % 52
		if not used.has(x):
			used[x] = true
			c.append(x)
	var hand: Array = c.slice(0, 5)
	var keep: Array = PokerGame.advice(hand)
	var out: Array = []
	for i in 5:
		out.append(hand[i] if hand[i] in keep else c[5 + i])
	return C.poker_pay(out)


## Seria trzech dobrych typów (zawsze pewniejsza strona).
func _weigh() -> float:
	var C := CasinoCatalog
	var v: int = 1 + rng.randi() % (C.WEIGHTS.size() - 2)
	var mult: float = 1.0
	var n: int = 0
	while n < 3:
		var up: bool = C.weigh_chance(v, true) >= 0.5
		var x: int = rng.randi() % C.WEIGHTS.size()
		if x == v:
			continue
		if (x > v) != up:
			return 0.0
		mult = C.weigh_next(mult, C.weigh_chance(v, up), n == 0)
		n += 1
		v = x
	return mult


## Obrazki rysuje Python: kolejność pól musi być ta sama co w katalogu.
func _same_as_art() -> void:
	var src: String = FileAccess.get_file_as_string("res://tools/textures/kasyno.py")
	for pair: Array in [["REEL", CasinoCatalog.REEL], ["WHEEL", CasinoCatalog.WHEEL], ["ROULETTE", CasinoCatalog.ROULETTE], ["REDS", CasinoCatalog.REDS]]:
		var at: int = src.find("\n%s = (" % pair[0]) + String(pair[0]).length() + 5
		var nums: Array = Array(src.substr(at, src.find(")", at) - at).replace("\n", " ").split(",")).map(func(s: String) -> int: return int(s.strip_edges()))
		_check("obrazek zgadza się z %s" % pair[0], nums == Array(pair[1]))


# --- Gry na sali --------------------------------------------------------------------------------------------------

## Miejsca graczy są wolne i stoją na podłodze.
func _places() -> void:
	var p: Player = Net.get_player(1)
	for id: String in hall.games:
		var g: CasinoGame = hall.games[id]
		for i in g.seats.size():
			var shape := CapsuleShape3D.new()
			shape.radius = 0.28
			shape.height = 1.4
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = shape
			q.transform = Transform3D(Basis.IDENTITY, g.to_global(g.spot(i).origin + Vector3(0, 0.80, 0)))
			q.collision_mask = p.collision_mask
			q.exclude = [p.get_rid()]
			var hits: Array = p.get_world_3d().direct_space_state.intersect_shape(q, 4)
			if not hits.is_empty() and not g.has_method("sits"):
				_check("%s, miejsce %d zajęte przez %s" % [id, i, hits.map(func(h: Dictionary) -> String: return str(h["collider"].get_parent().name))], false)


## Mebel jako stawka: wygrana daje zysk i mebel zostaje, przegrana zabiera tylko mebel, remis i cofnięcie nic nie zmieniają.
func _furniture() -> void:
	var b: CasinoBank = hall.bank
	b.server_open(1000, 1000, "")
	b.server_take_item_back()
	_check("mebel: bez mebla nie da się postawić", b.blocker(4) != "" and b.server_take(1, 4, "x") == 0)
	b.server_put_item("Armchair", "meble/fotel_uszak", 180)
	_check("mebel: na wadze jeden naraz", not b.server_put_item("Couch", "meble/sofa_pastelowa", 400) and b.stake(4) == 180)
	_check("mebel: stawka nie rusza puli", b.server_take(1, 4, "x") == 180 and b.pool == 1000 and b.blocker(4) != "" and b.server_take_item_back().is_empty())
	_check("mebel: wygrana x2,4 = +252, mebel zostaje (%d)" % b.pool, b.server_pay(1, 180, 2.4, "x") == 432 and b.pool == 1252 and b.blocker(4) == "")
	b.server_take(1, 4, "x")
	b.server_refund(1, 180, "x")
	b.server_take(1, 4, "x")
	b.server_pay(1, 180, 1.0, "x")
	_check("mebel: cofnięcie i remis nic nie zmieniają", b.pool == 1252 and b.blocker(4) == "")
	b.server_take(1, 4, "x")
	b.server_pay_many(1, [[180, 2.0, 1], [180, 0.0, 4]], "x")
	_check("mebel: przegrał, a zwykły żeton obok wygrał (%d)" % b.pool, b.pool == 1612 and b.item.is_empty())


func _game(id: String) -> void:
	var g: CasinoGame = hall.games[id]
	var bank: CasinoBank = hall.bank
	if CasinoEvening.of(get_tree()) != null:
		CasinoEvening.of(get_tree()).today = []      # nagrody za wyzwania mąciłyby rachunek (sprawdza je casino_evening_check)
	var p: Player = Net.get_player(1)
	bank.server_open(5000, 1000, "")
	if hall.get("house") != null:
		var from: Vector3 = hall.house.to_local(g.to_global(g.view(0).origin))
		_check("%s: z kamery przy grze widać jej piętro" % id, CasinoDecor.seen_from(from)[CasinoDecor._level(g.position.y)])
	p.global_position = g.to_global(g.spot(0).origin + Vector3(0, 0.05, 0))
	await _sec(0.3)
	g._asked = 0.0
	g.join(0)
	_check("%s: gram" % id, await _until(func() -> bool: return g.me == 0 and p.minigame == g, 3.0))
	await _sec(0.4)
	Engine.time_scale = 6.0
	var ok: bool = true
	for i in 3:
		ok = ok and await _round(g)
	Engine.time_scale = 1.0
	await _sec(0.2)
	var t: Array = bank.totals.get(1, [0, 0])
	_check("%s: 3 rundy, postawione %d, wygrane %d, pula %d" % [id, t[0], t[1], bank.pool], ok and t[0] > 0 and bank.pool == 5000 - t[0] + t[1])
	# odejście w połowie nie gubi pieniędzy
	await _round(g, true)
	g.leave()
	Engine.time_scale = 6.0
	await _until(func() -> bool: return not g.running(), 90.0)
	Engine.time_scale = 1.0
	await _sec(0.6)
	t = bank.totals.get(1, [0, 0])
	_check("%s: odejście w trakcie, pula %d się zgadza, gra zasnęła" % [id, bank.pool], bank.pool == 5000 - t[0] + t[1] and p.minigame == null and not g.is_processing())
	_check("%s: żadna stawka nie wisi w grze (%d)" % [id, bank.riding], bank.riding == 0)      # inaczej ochroniarz nigdy by nie przyszedł


## Jedna runda: _play_<gra>, a jak jej nie ma, to stół z losowymi polami albo główny przycisk. half = tylko postaw.
func _round(g: CasinoGame, half: bool = false) -> bool:
	if has_method("_play_" + g.id):
		return await call("_play_" + g.id, g, half)
	if g is CasinoTable:
		var table := g as CasinoTable
		if not await _until(func() -> bool: return table.phase == CasinoTable.BET, 60.0):
			return false
		var all: Array = table.options().keys()
		g.ask(&"bet", [all.pick_random(), 1])
		g.ask(&"bet", [all.pick_random(), 0])
		await _sec(0.1)
		if half:
			return true
		g.click("go")
		return await _until(func() -> bool: return table.phase == CasinoTable.SHOW, 60.0) and await _until(func() -> bool: return table.phase == CasinoTable.BET, 60.0)
	for q: Dictionary in g.buttons():
		if q.get("key", "") == "Space":
			g.click(q["id"])
	if half:
		return true
	return await _until(func() -> bool: return g._queue.is_empty(), 60.0)


func _play_winda(g: LiftGame, half: bool) -> bool:
	if not await _until(func() -> bool: return g.phase == LiftGame.BET, 60.0):
		return false
	g.click("in")
	if not await _until(func() -> bool: return g.phase == LiftGame.RIDE, 20.0) or half:
		return half
	await _until(func() -> bool: return g.phase != LiftGame.RIDE or g.mult() > 1.3, 20.0)
	if g.phase == LiftGame.RIDE:
		g.click("out")
	return await _until(func() -> bool: return g.phase == LiftGame.BET, 60.0)


func _play_kosci(g: DiceGame, half: bool) -> bool:
	if not await _until(func() -> bool: return g.phase == CasinoTable.BET, 60.0):
		return false
	g.ask(&"bet", ["win", 1])
	if half:
		return true
	g.click("go")
	return await _until(func() -> bool: return g.phase == CasinoTable.SHOW, 200.0)


func _play_kubki(g: CupsGame, half: bool) -> bool:
	if not await _until(func() -> bool: return g.phase == CupsGame.READY, 60.0):
		return false
	g.click("start")
	if half:
		return true
	await _until(func() -> bool: return g.t >= g.mix_end(), 60.0)
	g.click(g._order().find(g.ball))
	return await _until(func() -> bool: return g.phase == CupsGame.READY, 60.0)


func _play_kartony(g: BoxesGame, half: bool) -> bool:
	if not await _until(func() -> bool: return g.phase == BoxesGame.READY, 60.0):
		return false
	g.click("start")
	g.click(rng.randi() % 12)
	if half:
		return true
	g.click(12 + rng.randi() % 12)
	g.click("cash")
	return await _until(func() -> bool: return g.phase == BoxesGame.READY, 60.0)


func _play_czwarte(g: TowerGame, half: bool) -> bool:
	if not await _until(func() -> bool: return g.phase == TowerGame.READY, 60.0):
		return false
	g.click("start")
	await _sec(0.7)
	g.click(0)
	if half:
		return true
	await _sec(0.7)
	g.click(1)
	g.click("cash")
	return await _until(func() -> bool: return g.phase == TowerGame.READY, 60.0)


## Skacze, gdy na następnym pasie jest pusto; bez kasy po drugim pasie nie schodzi.
func _play_ulica(g: CrossGame, half: bool) -> bool:
	if not await _until(func() -> bool: return g.phase == CrossGame.READY, 60.0):
		return false
	if g.me < 0:                                # po potrąceniu trzeba wstać i podejść jeszcze raz
		var p: Player = Net.get_player(1)
		await _until(func() -> bool: return not p.is_down(), 30.0)
		await _sec(1.5)
		p.global_position = g.to_global(Vector3(0, 0.15, 0.42))
		await _sec(0.5)
		g._asked = 0.0
		g.join(0)
		await _until(func() -> bool: return g.me == 0, 5.0)
		await _sec(0.5)
	g.click("start")
	for i in 2:
		await _until(func() -> bool: return absf(g._car_x(g.lane, 0)) > 1.0 and absf(g._car_x(g.lane, 1)) > 1.0, 20.0)
		g.click("hop")
		if half:
			return true
		await _sec(0.3)
	g.click("cash")
	return await _until(func() -> bool: return g.phase == CrossGame.READY, 60.0)


func _play_lotto(g: LottoGame, half: bool) -> bool:
	if not await _until(func() -> bool: return g.phase == CasinoTable.BET, 60.0):
		return false
	if g.mine().is_empty():
		for n in [3, 8, 14]:
			g.click(str(n))
	g.click("go")
	return half or await _until(func() -> bool: return g.phase == CasinoTable.SHOW, 60.0)


func _play_oczko(g: JackGame, half: bool) -> bool:
	if not await _until(func() -> bool: return g.phase == CasinoTable.BET, 60.0):
		return false
	g.ask(&"bet", ["box", 1])
	g.click("go")
	if half:
		return true
	var t: float = 0.0
	var doubled: bool = false
	while g.phase != CasinoTable.SHOW and t < 60.0:
		if g.phase == CasinoTable.PLAY and g.turn == 0:
			var v: int = CasinoCatalog.jack_value(g.hands_[1])[0]
			if not doubled and v < 12 and g.hands_[1].size() == 2:
				doubled = true
				g.click("double")
			else:
				g.click("hit" if v < 16 else "stand")
		await get_tree().process_frame
		t += get_process_delta_time()
	return g.phase == CasinoTable.SHOW


func _play_poker(g: PokerGame, half: bool) -> bool:
	if not await _until(func() -> bool: return g.phase == PokerGame.READY, 60.0):
		return false
	g.click("deal")
	g.click("tip")
	if half:
		return true
	g.click("draw")
	return await _until(func() -> bool: return g.phase == PokerGame.READY, 60.0)


func _play_ciezsze(g: WeighGame, half: bool) -> bool:
	if not await _until(func() -> bool: return g.phase == WeighGame.READY, 60.0):
		return false
	g.click("start")
	g.click("up" if g.chance(true) >= 0.5 else "down")
	if half:
		return true
	await _until(func() -> bool: return g.phase in [WeighGame.PLAY, WeighGame.READY], 30.0)
	while g.phase == WeighGame.PLAY and g.streak == 0:   # remis
		g.click("up" if g.chance(true) >= 0.5 else "down")
		await _until(func() -> bool: return g.phase in [WeighGame.PLAY, WeighGame.READY], 30.0)
	g.click("cash")
	return await _until(func() -> bool: return g.phase == WeighGame.READY, 60.0)


## Całej puli drugi raz się nie postawi, jeśli przepadła, więc wystarczy jeden rzut na rundę, na którą są pieniądze.
func _play_moneta(g: CoinGame, half: bool) -> bool:
	if not await _until(func() -> bool: return g.phase == CoinGame.READY, 60.0):
		return false
	if hall.bank.pool <= 0 or half:
		return true
	g.click("yes")
	return await _until(func() -> bool: return g.phase == CoinGame.READY and g._queue.is_empty(), 60.0)
