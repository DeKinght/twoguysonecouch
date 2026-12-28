class_name CasinoDesk
extends Node3D
## Kasa kasyna w mieście: żetony za pieniądze firmy, dzienny limit, zegar, wypłata. Dziecko CasinoHouse („Kasa”), tylko w mieście.
##
## Wszystko liczy host. Zegar (Company.CASINO_TIME na dzień) idzie, gdy ktoś jest w środku i macie żetony albo mebel na wadze.
## Po czasie albo po rozbiciu banku nowych stawek nie ma, rozpoczęte rundy się kończą, a pula sama wraca na konto. To, co ekipa wymieniła
## i ile zostało czasu, pamięta Company.casino do następnego spania - także między kasynami z dwóch wyjazdów.

const NOTE_EVERY: float = 10.0
const FIND: float = 60.0                ## z tak daleka ekipa „znajduje” kasyno i trafia ono na kompas [m]
const CAGE := Vector3(4.35, 0.15, -3.60)

var house: CasinoHouse
var bank: CasinoBank
var found: bool = false                 ## na kompasie
var left: float = 0.0                   ## czas na dziś [s], u wszystkich
var ticking: bool = false

var _peers: Array[int] = []             ## host: u kogo kasyno już stoi
var _second: float = 0.0
var _note: float = 0.0
var _pay: float = 0.0
var _gone: bool = false
var _sum_t: float = 0.0                 ## host: za tyle sekund po zamknięciu kartka z podsumowaniem
var _hud: HudCasino


func _ready() -> void:
	left = Company.casino_left()
	_window(-36.0, func() -> String: return buy_text(), _open_screen, "CHIPS")
	_window(22.0, func() -> String: return out_text(), func() -> void: _ask_out.rpc_id(1), "PAYOUT")
	_hud = HudCasino.new()
	_hud.desk = self
	add_child(_hud)
	bank.broken.connect(func() -> void: _over("bank"))
	if multiplayer.is_server():
		var open: Array = CasinoCatalog.GAMES.keys().filter(func(id: String) -> bool: return house.floor_open(int(CasinoCatalog.GAMES[id]["floor"])))
		var luck := RandomNumberGenerator.new()
		luck.seed = hash([Company.day, "the featured game"])
		_open.call_deferred(open[luck.randi_range(0, open.size() - 1)])
		multiplayer.peer_disconnected.connect(func(peer: int) -> void: _peers.erase(peer))


func _open(evening: String) -> void:
	bank.quiet = true
	bank.server_open(0, base_for(int(Company.casino.get("in", 0))), evening, Company.casino_limit())
	bank.all_in_used = bool(Company.casino.get("all_in", false))
	if Company.casino.get("over", false) or left <= 0.0:
		bank.server_close()
	bank.quiet = false


## Host: u tego gracza kasyno już stoi (HqLevel._casino_here).
func server_welcome(peer: int) -> void:
	if not peer in multiplayer.get_peers():
		return
	if not peer in _peers:
		_peers.append(peer)
	bank.server_state_to(peer)
	for g: CasinoGame in house.games.values():
		g._on_peer_ready(peer)
	house.evening.server_welcome(peer)
	_tick.rpc_id(peer, left, ticking)
	if found:
		_spotted.rpc_id(peer)


## Okienko w klatce: pole na [E] i mosiężna tabliczka na ladzie. `angle` jak w modelu klatki: stopnie od przodu, w stronę +X.
func _window(angle: float, text: Callable, act: Callable, sign_: String) -> void:
	var a: float = deg_to_rad(angle)
	var out := Vector3(sin(a), 0, cos(a))
	var w := CasinoWindow.new()
	w.text = text
	w.act = act
	w.collision_layer = Door.INTERACT_LAYER
	w.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.85, 1.15, 0.30)
	cs.shape = box
	w.add_child(cs)
	add_child(w)
	w.position = CAGE + out * 1.22 + Vector3(0, 1.25, 0)
	w.rotation.y = a
	var l := Label3D.new()
	l.text = sign_
	l.font_size = 52
	l.pixel_size = 0.0016
	l.modulate = Color("ffcf5a")
	l.outline_modulate = Color("3a1a14")
	l.outline_size = 14
	add_child(l)
	l.position = CAGE + out * 1.315 + Vector3(0, 0.955, 0)
	l.rotation.y = a


# --- Co pokazuje kasa -------------------------------------------------------------------------------------------------

## O tyle zmienia kwotę jedno [+] albo [-].
static func step() -> int:
	return 250 if Company.casino_limit() < 10000 else 500


## Najwięcej, ile da się teraz kupić: tyle, na ile pozwala dzienny limit i konto firmy.
static func most() -> int:
	return maxi(mini(Company.casino_room(), Company.money), 0)


## Od czego liczą się stawki, gdy ekipa kupiła dziś tyle żetonów.
static func base_for(bought: int) -> int:
	return maxi(bought, roundi(Company.casino_limit() * CasinoCatalog.BASE_LEAST))


## Ile żetonów, tyle ekipa wybiera na kartce (ChipsScreen), każdy u siebie.
func _open_screen() -> void:
	if buy_ok():
		var s := ChipsScreen.new()
		s.desk = self
		add_child(s)


func buy_ok() -> bool:
	return not over() and most() >= 5


func over() -> bool:
	return bank.closed or left <= 0.0


func buy_text() -> String:
	if over():
		return "Cashier: that's it for today, come back tomorrow"
	if Company.casino_room() <= 0:
		return "Cashier: daily limit of $%s reached" % CasinoCatalog.money(Company.casino_limit())
	if most() < 5:
		return "Cashier: you can't afford any chips"
	return "Buy chips (up to $%s more today)" % CasinoCatalog.money(Company.casino_room())


func out_text() -> String:
	return "Cash out the whole pool: $%s" % CasinoCatalog.money(bank.pool) if bank.pool > 0 else "Cash out: you have no chips"


# --- Host -------------------------------------------------------------------------------------------------------------

func _close_by() -> bool:
	var p: Player = Net.get_player(maxi(multiplayer.get_remote_sender_id(), 1))
	return multiplayer.is_server() and p != null and house.to_local(p.global_position).distance_to(CAGE) < 4.5


@rpc("any_peer", "call_local", "reliable")
func _ask_buy(sum: int) -> void:
	sum = mini(sum, most())                 # kumpel mógł w tej chwili wykupić część limitu
	if not _close_by() or over() or sum <= 0:
		return
	var bought: int = int(Company.casino.get("in", 0)) + sum
	Company.server_casino({"in": bought, "left": left}, -sum, "Casino: chips")
	bank.server_add(sum, base_for(bought))
	house.decor.cashier(CasinoLines.DESK_IN, {"kwota": CasinoCatalog.money(sum)}, maxi(multiplayer.get_remote_sender_id(), 1))
	_ring.rpc("zetony")


@rpc("any_peer", "call_local", "reliable")
func _ask_out() -> void:
	if _close_by() and bank.pool > 0:
		var sum: int = _cash_out()
		house.decor.cashier(CasinoLines.DESK_OUT, {"kwota": CasinoCatalog.money(sum)}, maxi(multiplayer.get_remote_sender_id(), 1))
		house.evening.server_summary(profit())


## O ile ekipa jest dziś na plusie: wypłacone i to, co jeszcze w puli, minus kupione żetony.
func profit() -> int:
	return int(Company.casino.get("out", 0)) + bank.pool - int(Company.casino.get("in", 0))


func _cash_out() -> int:
	var sum: int = bank.server_cash_out()
	if sum > 0:
		Company.server_casino({"pool": 0, "left": left, "all_in": bank.all_in_used, "out": int(Company.casino.get("out", 0)) + sum}, sum, "Casino: cash-out")
		_ring.rpc("fanfara" if sum >= bank.limit * 2 else "zetony")
	return sum


## Host: ekipa wraca do Siedziby, miasto znika.
func server_leave_city() -> void:
	if _gone or not multiplayer.is_server():
		return
	_gone = true
	_cash_out()
	Company.server_casino({"pool": 0, "left": left, "all_in": bank.all_in_used})


func _over(why: String) -> void:
	if not multiplayer.is_server() or bank.closed:
		return
	bank.server_close()
	Company.server_casino({"left": left, "over": true, "all_in": bank.all_in_used})
	house.decor.cashier(CasinoLines.DESK_BROKEN if why == "bank" else CasinoLines.DESK_OVER, {})
	_pay = 2.5
	_sum_t = 7.0
	if why == "bank":
		Company.server_bank_broken()
	_tell_over.rpc(why)


@rpc("authority", "call_local", "reliable")
func _tell_over(why: String) -> void:
	_hud.shout("YOU BROKE THE BANK!" if why == "bank" else "CASINO CLOSED", "Everything in the safe is yours!" if why == "bank" else "Your chips go back to the account. We'll play again tomorrow.")
	GearFx.sound(get_tree(), CasinoDecor.SOUNDS % ("wygrana_duza" if why == "bank" else "ding"), house.to_global(CAGE + Vector3.UP * 2.0), 0.0, 1.0, 30.0)
	if why == "bank":
		for x: float in [-3.0, 0.0, 3.0]:
			GearFx.confetti(get_tree(), house.to_global(Vector3(x, 2.6, 0.6)), Vector3.UP)


@rpc("authority", "call_local", "reliable")
func _ring(id: String) -> void:
	if ResourceLoader.exists(CasinoDecor.SOUNDS % id):
		GearFx.sound(get_tree(), CasinoDecor.SOUNDS % id, house.to_global(CAGE + Vector3.UP * 1.4), -4.0, 1.0, 16.0)


func _inside(p: Node3D) -> bool:
	return CasinoHouse.INSIDE.has_point(house.to_local(p.global_position))


func _process(delta: float) -> void:
	if not multiplayer.is_server() or _gone:
		return
	var someone: bool = false
	for id: int in Net.players:
		var p := Net.players[id] as Node3D
		if p == null:
			continue
		someone = someone or _inside(p)
		if not found and p.global_position.distance_to(house.global_position) < FIND:
			_spotted.rpc()
	ticking = someone and not over() and (bank.pool > 0 or not bank.item.is_empty() or house.games.values().any(func(g: CasinoGame) -> bool: return g.playing()))
	if ticking:
		var was: float = left
		left = maxf(left - delta, 0.0)
		for mark: float in [60.0, 15.0]:
			if was > mark and left <= mark:
				house.decor.cashier(CasinoLines.DESK_SOON, {"czas": "one minute" if mark == 60.0 else "fifteen seconds"})
				_ring.rpc("ding")
		if left <= 0.0:
			_over("czas")
	if bank.closed and bank.pool > 0:         # po zamknięciu: także to, co wpada z kończących się rund
		_pay -= delta
		if _pay <= 0.0:
			_pay = 3.0
			_cash_out()
	if _sum_t > 0.0:
		_sum_t -= delta
		if _sum_t <= 0.0:
			house.evening.server_summary(profit())
	_second -= delta
	if _second <= 0.0:
		_second = 0.5
		for peer: int in _peers:
			_tick.rpc_id(peer, left, ticking)
	_note -= delta
	if _note <= 0.0:
		_note = NOTE_EVERY
		if int(Company.casino.get("pool", 0)) != bank.pool or absf(Company.casino_left() - left) > 1.0:
			Company.server_casino_note(bank.pool, left)


@rpc("authority", "call_remote", "unreliable_ordered")
func _tick(p_left: float, p_ticking: bool) -> void:
	left = p_left
	ticking = p_ticking


@rpc("authority", "call_local", "reliable")
func _spotted() -> void:
	found = true
