class_name CasinoEvening
extends Node
## Co się dzieje między graczami w kasynie: odciąganie kumpla od stołu, trzy wyzwania na dzień, statystyki do podsumowania i ochroniarz,
## który wyrzuca spłukanych (CasinoDesk.bust) i tych, co zostali po rozbiciu banku.
## Dziecko CasinoHouse („Wieczor”). Liczy host, HUD rysuje HudEvening.
##
## Odciąganie: duża stawka (10%, WSZYSTKO, mebel) czeka HOLD sekund, jeśli obok stoi ktoś, kto może złapać gracza. Do tego czasu żetony leżą w puli,
## więc odciągnięcie niczego nie cofa: prośba do gry po prostu przepada. Gdy nikt nie zareaguje, host powtarza ją i gra leci dalej (CasinoGame.serve).

signal dares_changed

const GROUP: String = "casino_evening"
const HOLD: float = 3.0
const NEAR: float = 6.0                 ## z tak daleka kumpel zdąży dobiec [m]
const REACH: float = 3.2                ## i z takiej odległości łapie
const AGAIN: float = 30.0               ## zwykła stawka 10% tego samego gracza zatrzymuje się najwyżej co tyle [s]
const FREE: float = 25.0                ## po odciągnięciu tyle ma spokój
const DARE_PART: float = 0.05           ## nagroda za wyzwanie: część limitu
const GRACE: float = 15.0               ## tyle ma się na ucieczkę, zanim ochroniarz wyrzuci na chodnik [s]

## Wyzwania. floor: piętro, bez którego się nie da; goal: ile razy. Czy się liczy, sprawdza _counts().
const DARES: Dictionary = {
	"trzy_gry": {"text": "Wygrajcie w trzy różne gry", "floor": 0, "goal": 3},
	"winda": {"text": "Wysiądźcie z windy powyżej x3", "floor": 0, "goal": 1},
	"szafa": {"text": "Niech w gonitwie wygra wasza szafa", "floor": 0, "goal": 1},
	"seria": {"text": "Wygrajcie trzy razy z rzędu", "floor": 0, "goal": 3},
	"piatka": {"text": "Wygrajcie pięć razy tyle, co stawka", "floor": 0, "goal": 1},
	"wieczor": {"text": "Wygrajcie dwa razy w grę wieczoru", "floor": 0, "goal": 2},
	"gruba": {"text": "Wygrajcie najwyższym żetonem (10%)", "floor": 0, "goal": 1},
	"trojka": {"text": "Trzy takie same na automacie", "floor": 0, "goal": 1},
	"ulica": {"text": "Przejdźcie przez ulicę i wróćcie z kasą", "floor": 1, "goal": 1},
	"kubki": {"text": "Znajdźcie kulkę pod kubkiem dwa razy", "floor": 1, "goal": 2},
	"czwarte": {"text": "Zejdźcie z czwartego piętra z co najmniej x2", "floor": 1, "goal": 1},
	"oczko": {"text": "Wygrajcie dwa rozdania w oczko", "floor": 2, "goal": 2},
	"karty": {"text": "Zgadnijcie „cięższe czy lżejsze” do x3", "floor": 2, "goal": 1},
}

var house: CasinoHouse
var bank: CasinoBank
var today: Array = []                   ## [[id, ile już, zrobione], ...] u wszystkich
var holds: Dictionary = {}              ## u wszystkich: gracz -> {amount, kind, t, game}
var stats: Dictionary = {}              ## host: gracz -> {bet, won, loss, best, lift, saved}
var evict_t: float = -1.0               ## u mnie: za tyle sekund ochroniarz mnie wyprosi

var _asks: Dictionary = {}              ## host: gracz -> [gra, miejsce, co, dane]
var _cleared: int = 0                   ## host: ten gracz już swoje odczekał
var _took: bool = false
var _last: Dictionary = {}              ## host: gracz -> kiedy ostatnio zatrzymany
var _free: Dictionary = {}              ## host: gracz -> do kiedy ma spokój
var _wins: Dictionary = {}              ## host: wygrane gry
var _row: int = 0
var _late: Dictionary = {}              ## host: gracz -> ile jest w środku, choć nie powinien
var _grips: Dictionary = {}             ## u mnie: gracz -> pole, za które się go łapie
var _t: float = 0.0
var _hud: HudEvening


static func of(tree: SceneTree) -> CasinoEvening:
	return tree.get_first_node_in_group(GROUP) as CasinoEvening


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	_hud = HudEvening.new()
	_hud.evening = self
	add_child(_hud)
	bank.settled.connect(_on_settled)
	if multiplayer.is_server():
		multiplayer.peer_disconnected.connect(func(peer: int) -> void:
			_asks.erase(peer)
			_late.erase(peer))
	_pick_dares()


func money(amount: int) -> String:
	return CasinoCatalog.money(amount)


# --- Odciąganie kumpla ------------------------------------------------------------------------------------------------

## Host, z CasinoGame.server_stake: true = stawka czeka (gra ma ją potraktować jak odmowę).
func server_hold(game: CasinoGame, seat: int, level: int) -> bool:
	var peer: int = game.seats[seat]
	if peer <= 0 or peer == _cleared:
		return false
	if _asks.has(peer):
		return true
	if level < 2 or game.asking.is_empty() or bank.blocker(level) != "" or _t < float(_free.get(peer, -1.0)):
		return false
	if level == 2 and _t - float(_last.get(peer, -999.0)) < AGAIN:
		return false
	if not _mate_near(peer):
		return false
	_last[peer] = _t
	_asks[peer] = [game, seat, game.asking[0], game.asking[1]]
	_rpc_hold.rpc(peer, bank.stake(level), level)
	return true


## Host: stawka właśnie poszła.
func server_took() -> void:
	_took = true


func _mate_near(peer: int) -> bool:
	var p: Player = Net.get_player(peer)
	return p != null and Net.players.keys().any(func(id: int) -> bool: return id != peer and _can_pull(Net.get_player(id), p, NEAR))


func _can_pull(who: Player, target: Player, reach: float) -> bool:
	return who != null and target != null and who.minigame == null and not who.is_down() and not who.cuffed \
			and who.global_position.distance_to(target.global_position) < reach and absf(who.global_position.y - target.global_position.y) < 1.4


@rpc("authority", "call_local", "reliable")
func _rpc_hold(peer: int, amount: int, kind: int) -> void:
	holds[peer] = {"amount": amount, "kind": kind, "t": HOLD}
	GearFx.sound(get_tree(), CasinoDecor.SOUNDS % "ding", _pos(peer), -2.0, 0.8, 16.0)
	if peer != multiplayer.get_unique_id():
		_grip(peer)


## how: 0 = zakład poszedł, 1 = gracz odszedł albo gra już ruszyła bez niego, 2 = odciągnięty przez `by`.
@rpc("authority", "call_local", "reliable")
func _rpc_hold_end(peer: int, how: int, by: int) -> void:
	var h: Dictionary = holds.get(peer, {})
	holds.erase(peer)
	if _grips.has(peer):
		(_grips[peer] as Node).queue_free()
		_grips.erase(peer)
	if h.is_empty():
		return
	if how == 2:
		var who: String = Net.get_player_name(peer)
		_hud.say("%s odciąga: %s" % [Net.get_player_name(by), who], "%s w puli" % _amount_text(h))
		GearFx.sound(get_tree(), CasinoDecor.SOUNDS % "przegrana", _pos(peer), -3.0, 1.15, 16.0)
	elif how == 1 and peer == multiplayer.get_unique_id():
		_hud.say("Zakład nie wszedł", "Gra ruszyła bez niego. Żetony zostały w puli.")


func _amount_text(h: Dictionary) -> String:
	return "mebel (%s zł) zostaje" % money(h["amount"]) if h["kind"] == CasinoCatalog.ITEM else "%s zł zostaje" % money(h["amount"])


func _pos(peer: int) -> Vector3:
	var p: Player = Net.get_player(peer)
	return (p.global_position if p != null else house.global_position) + Vector3.UP


## Pole na [E] wokół gracza, którego można odciągnąć.
func _grip(peer: int) -> void:
	var p: Player = Net.get_player(peer)
	if p == null or _grips.has(peer):
		return
	var w := CasinoWindow.new()
	w.text = func() -> String: return "ODCIĄGNIJ: %s" % Net.get_player_name(peer)
	w.act = func() -> void: _ask_pull.rpc_id(1, peer)
	w.collision_layer = Door.INTERACT_LAYER
	w.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.62
	cap.height = 2.1
	cs.shape = cap
	cs.position.y = 1.0
	w.add_child(cs)
	add_child(w)
	w.global_position = p.global_position
	_grips[peer] = w


@rpc("any_peer", "call_local", "reliable")
func _ask_pull(target: int) -> void:
	if multiplayer.is_server():
		server_pull(maxi(multiplayer.get_remote_sender_id(), 1), target)


## Host: `by` łapie gracza `target`. true = odciągnięty.
func server_pull(by: int, target: int) -> bool:
	var who: Player = Net.get_player(by)
	var p: Player = Net.get_player(target)
	if by == target or not _asks.has(target) or not _can_pull(who, p, REACH):
		return false
	var game: CasinoGame = _asks[target][0]
	_asks.erase(target)
	_free[target] = _t + FREE
	var saved: int = int(holds.get(target, {}).get("amount", 0))
	_stat(by)["saved"] += saved
	_rpc_hold_end.rpc(target, 2, by)
	game._server_leave(target)
	p.request_stumble(who.global_position - p.global_position)
	return true


func _tick_holds(delta: float) -> void:
	for peer: int in holds.keys():
		holds[peer]["t"] = maxf(float(holds[peer]["t"]) - delta, 0.0)
	if not multiplayer.is_server():
		return
	for peer: int in _asks.keys():
		var a: Array = _asks[peer]
		var game: CasinoGame = a[0]
		if game.seat_of(peer) != a[1]:
			_asks.erase(peer)
			_rpc_hold_end.rpc(peer, 1, 0)
		elif holds.has(peer) and float(holds[peer]["t"]) <= 0.0:
			_asks.erase(peer)
			_cleared = peer
			_took = false
			game.serve(a[1], a[2], a[3])
			_cleared = 0
			_rpc_hold_end.rpc(peer, 0 if _took else 1, 0)


# --- Wyzwania ---------------------------------------------------------------------------------------------------------

func _day() -> int:
	return Company.day if house.city else bank.day


## Trzy na dzień, u każdego policzone tak samo; postęp dnia pamięta Company.casino.
func _pick_dares() -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([_day(), "wyzwania kasyna"])
	var free: Array = DARES.keys().filter(func(id: String) -> bool: return house.floor_open(int(DARES[id]["floor"])))
	var done: Dictionary = Company.casino.get("dares", {}) if house.city else {}
	today = []
	while today.size() < 3 and not free.is_empty():
		var id: String = free.pop_at(luck.randi_range(0, free.size() - 1))
		var n: int = int(done.get(id, 0))
		today.append([id, n, n >= int(DARES[id]["goal"])])
	dares_changed.emit()


func dare_pay() -> int:
	return maxi(roundi(bank.limit * DARE_PART / 5.0) * 5, 5)


## O ile rusza się wyzwanie po tej rundzie; -99 = od zera. `chips` jak w CasinoBank.server_pay_many.
func _counts(id: String, game: String, chips: Array, up: bool, top: float) -> int:
	match id:
		"trzy_gry":
			return int(up and not _wins.has(game))
		"winda":
			return int(game == "winda" and top > 3.0)
		"szafa":
			return int(game == "gonitwa" and top >= 12.0)
		"seria":
			return 1 if up else -99
		"piatka":
			return int(top >= 5.0)
		"wieczor":
			return int(up and game == bank.evening)
		"gruba":
			return int(chips.any(func(c: Array) -> bool: return float(c[1]) > 1.0 and int(c[0]) >= CasinoCatalog.stake(bank.limit, 2)))
		"trojka":
			return int(game == "bandyta" and chips.any(func(c: Array) -> bool: return float(c[1]) in CasinoCatalog.SLOT_THREE))
		"ulica", "kubki":
			return int(up and game == id)
		"czwarte":
			return int(game == "czwarte" and top >= 2.0)
		"oczko":
			return int(up and game == "oczko")
		"karty":
			return int(game == "ciezsze" and top >= 3.0)
	return 0


## Host: runda gracza `peer` rozliczona.
func _on_settled(peer: int, game: String, chips: Array, won: int) -> void:
	var bet: int = 0
	var top: float = 0.0
	for c: Array in chips:
		bet += int(c[0])
		top = maxf(top, float(c[1]))
	var up: bool = won > bet
	var s: Dictionary = _stat(peer)
	s["bet"] += bet
	s["won"] += won
	s["best"] = maxi(s["best"], won - bet)
	s["loss"] = maxi(s["loss"], bet - won)
	if game == "winda":
		s["lift"] = maxf(s["lift"], top)
	var moved: bool = false
	for d: Array in today:
		if d[2]:
			continue
		var step: int = _counts(d[0], game, chips, up, top)
		var now: int = clampi(int(d[1]) + step, 0, int(DARES[d[0]]["goal"]))
		if now == int(d[1]):
			continue
		d[1] = now
		d[2] = now >= int(DARES[d[0]]["goal"])
		moved = true
		if d[2]:
			_dare_done.call_deferred(d[0])
	if up:
		_wins[game] = true
	if moved:
		_share_dares()


func _share_dares() -> void:
	if house.city:
		var keep: Dictionary = {}
		for d: Array in today:
			keep[d[0]] = d[1]
		Company.casino["dares"] = keep      # zapisze się razem z pulą (CasinoDesk)
	_rpc_dares.rpc(today)


@rpc("authority", "call_local", "reliable")
func _rpc_dares(list: Array) -> void:
	today = list.duplicate(true)
	dares_changed.emit()


func _dare_done(id: String) -> void:
	if bank.is_broken:
		return
	bank.server_add(dare_pay())
	_rpc_dare_done.rpc(id, dare_pay())


@rpc("authority", "call_local", "reliable")
func _rpc_dare_done(id: String, pay: int) -> void:
	if _hud.near():
		_hud.say("Wyzwanie zrobione: +%s zł" % money(pay), DARES[id]["text"])
		GearFx.sound(get_tree(), CasinoDecor.SOUNDS % "fanfara", house.to_global(Vector3(0, 2.4, 0.5)), -6.0, 1.0, 30.0)


## Host: temu graczowi kasyno właśnie stanęło.
func server_welcome(peer: int) -> void:
	_rpc_dares.rpc_id(peer, today)


# --- Podsumowanie -----------------------------------------------------------------------------------------------------

func _stat(peer: int) -> Dictionary:
	return stats.get_or_add(peer, {"bet": 0, "won": 0, "loss": 0, "best": 0, "lift": 0.0, "saved": 0})


## Host: kartka na koniec gry. `total` = o ile ekipa jest dziś na plusie. Bez ani jednego zakładu kartki nie ma.
func server_summary(total: int) -> void:
	if stats.values().all(func(s: Dictionary) -> bool: return s["bet"] == 0 and s["saved"] == 0):
		return
	var rows: Array = []
	for q: Array in [["best", "Rekin", "+%s zł jednym zakładem"], ["loss", "Wtopa wieczoru", "%s zł jednym zakładem"], ["lift", "Najwyżej w windzie", "x%s"], ["saved", "Głos rozsądku", "%s zł uratowane"]]:
		var best: int = 0
		for peer: int in stats:
			if float(stats[peer][q[0]]) > 0.0 and (best == 0 or float(stats[peer][q[0]]) > float(stats[best][q[0]])):
				best = peer
		if best != 0:
			var v: String = ("%.2f" % stats[best][q[0]]).replace(".", ",") if q[0] == "lift" else money(int(stats[best][q[0]]))
			rows.append([q[1], Net.get_player_name(best), q[2] % v])
	_rpc_summary.rpc(total, rows)


@rpc("authority", "call_local", "reliable")
func _rpc_summary(total: int, rows: Array) -> void:
	_hud.summary(total, rows)


# --- Ochroniarz -------------------------------------------------------------------------------------------------------

## Host: czy w środku nie ma już czego szukać.
func _unwanted() -> bool:
	return house.desk != null and (house.desk.bust or bank.closed)


## Host: znów jest za co grać (ktoś postawił mebel, na konto wpadły pieniądze).
func _forgive() -> void:
	for id: int in _late:
		_rpc_late.rpc_id(id, -1.0)
	_late.clear()


func _tick_late(delta: float) -> void:
	for id: int in Net.players:
		var p: Player = Net.get_player(id)
		if p == null or not CasinoHouse.INSIDE.has_point(house.to_local(p.global_position)):
			if _late.has(id):
				_late.erase(id)
				_rpc_late.rpc_id(id, -1.0)
			continue
		if not _late.has(id):
			_late[id] = 0.0
			_rpc_late.rpc_id(id, GRACE)
			if not bank.closed:
				house.decor.bouncer_says(CasinoLines.BOUNCER_BUST, id)
		_late[id] += delta
		if _late[id] >= GRACE:
			_late.erase(id)
			house.decor.bouncer_says(CasinoLines.BOUNCER_OUT if bank.closed else CasinoLines.BOUNCER_KICK, id)
			_rpc_out.rpc_id(id, randf_range(-0.9, 0.9))


@rpc("authority", "call_local", "reliable")
func _rpc_late(sec: float) -> void:
	evict_t = sec


## U wyproszonego: ląduje na chodniku, na czterech literach.
@rpc("authority", "call_local", "reliable")
func _rpc_out(side: float) -> void:
	evict_t = -1.0
	var p: Player = Net.get_player(multiplayer.get_unique_id())
	if p == null:
		return
	if p.minigame != null:
		p.minigame.leave()
	p.grabber.release()
	p.global_position = house.to_global(Vector3(side, 0.35, -5.0))
	p.velocity = Vector3.ZERO
	p.knock_down(-house.global_basis.z * 3.6 + Vector3.UP * 2.2, 1.8)


func _process(delta: float) -> void:
	_t += delta
	if not holds.is_empty() or not _asks.is_empty():
		_tick_holds(delta)
	if evict_t > 0.0:
		evict_t = maxf(evict_t - delta, 0.0)
	if multiplayer.is_server() and _unwanted():
		_tick_late(delta)
	elif not _late.is_empty():
		_forgive()
