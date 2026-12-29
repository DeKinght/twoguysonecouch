class_name JackGame
extends CasinoTable
## Oczko: każdy ma swoje pole, wszyscy grają przeciw jednemu krupierowi. Kolejno: dobierz, stój albo podwój (jedna karta i koniec).
## Krupier dobiera do 17. Sześć talii tasowanych przed każdym rozdaniem; zakrytej karty krupiera host nikomu nie zdradza.

const TOP: float = 0.7815
const BOX: Array[Vector3] = [Vector3(0, TOP, 0.33), Vector3(-0.56, TOP, 0.25), Vector3(0.56, TOP, 0.25)]
const IDLE: float = 20.0

var hands_: Dictionary = {}                    ## peer -> karty
var dealer: Array = []                         ## -1 = zakryta
var turn: int = -1                             ## miejsce, które gra (-1 = nikt)
var _hidden: int = -1                          ## tylko host
var _shoe: Array[int] = []
var _order: Array = []                         ## tylko host: kto jeszcze gra
var _wait: float = 0.0
var _table: CasinoCards
var _nums: Array[Label3D] = []


func _init() -> void:
	super("oczko")


func _ready() -> void:
	super()
	thing("stol_karciany")
	art("oczko_sukno", Vector2(1.80, 0.94), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, TOP - 0.0005, 0)), 0.0, true)
	_table = CasinoCards.make(self)
	_table.big = 1.3
	for i in 4:
		var l: Label3D = label(Transform3D(Basis(Vector3.RIGHT, -PI / 2 + 0.25), Vector3.ZERO), 62, Color.WHITE, 18)
		_nums.append(l)
	MiniSeat.make(self, Vector3(0, 0.42, 0), Vector3(2.1, 0.86, 1.2), -1, true)
	CasinoDealer.make(self, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.92)), CasinoDealer.CROUPIER, _deal)


func spot(seat: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, [0.0, -0.35, 0.35][seat]), Vector3([0.0, -0.78, 0.78][seat], 0, [1.0, 1.0, 1.0][seat]))


func view(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, 1.80, 0.98)).looking_at(Vector3(0, 0.78, 0.03), Vector3.UP)


func options() -> Dictionary:
	return {"box": {"at": BOX[0], "r": 90.0, "name": "My spot", "mult": 2.0}}


func chip_shift(seat: int) -> Vector3:
	return BOX[seat] - BOX[0]


func targets() -> Array:
	return [["box", BOX[me], 90.0]] if phase == BET and me >= 0 else []


func field(what: Variant) -> Dictionary:
	return flat(BOX[me], Vector2(0.144, 0.144), true) if what is String and what == "box" and me >= 0 else {}


func winners() -> Array:
	var out: Array = []
	for p: int in wins:
		if int(wins[p]) > _staked(p) and seat_of(p) >= 0:
			out.append(flat(BOX[seat_of(p)], Vector2(0.144, 0.144), true))
	return out


# --- Host ---------------------------------------------------------------------------------------------------------

func _server_start() -> void:
	left_t = -1.0
	_shoe = CasinoCatalog.shoe(rng, 6)
	push(&"play", [0, bets])
	_order = []
	hands_ = {}
	for i: int in [1, 0, 2]:
		if bets.has(seats[i]):
			_order.append(seats[i])
			hands_[seats[i]] = [_shoe.pop_back(), _shoe.pop_back()]
	for p: int in bets:                          # kto obstawił i odszedł, też dostaje karty
		if not hands_.has(p):
			hands_[p] = [_shoe.pop_back(), _shoe.pop_back()]
	dealer = [_shoe.pop_back(), -1]
	_hidden = _shoe.pop_back()
	turn = -1
	_cards()
	later(1.9, _server_next)


func _cards() -> void:
	push(&"cards", [hands_, dealer, turn])


func _server_next() -> void:
	_wait = 0.0
	turn = -1
	if not CasinoCatalog.is_blackjack([dealer[0], _hidden]):
		while not _order.is_empty() and turn < 0:
			var p: int = _order.pop_front()
			if CasinoCatalog.jack_value(hands_[p])[0] < 21 and seat_of(p) >= 0:
				turn = seat_of(p)
	_cards()
	if turn < 0:
		later(0.6, _server_dealer)


func _server_dealer() -> void:
	dealer[1] = _hidden
	var alive: bool = hands_.values().any(func(c: Array) -> bool: return CasinoCatalog.jack_value(c)[0] <= 21 and not CasinoCatalog.is_blackjack(c))
	_cards()
	_server_draw(alive)


func _server_draw(alive: bool) -> void:
	if alive and CasinoCatalog.jack_value(dealer)[0] < 17:
		later(0.8, func() -> void:
			dealer.append(_shoe.pop_back())
			_cards()
			_server_draw(alive))
	else:
		later(1.0, _server_settle)


func _server_settle() -> void:
	var out: Dictionary = {}
	for p: int in bets:
		var m: float = CasinoCatalog.jack_pay(hands_[p], dealer)
		out[p] = bank().server_pay_many(p, (bets[p] as Array).map(func(c: Array) -> Array: return [c[1], m, c[2]]), id)
	push(&"show", [out])
	later(3.0, func() -> void:
		bets = {}
		go = []
		_share())


func server_ask(seat: int, what: StringName, args: Array) -> void:
	if phase == BET:
		super(seat, what, args)
		return
	if phase != PLAY or seat != turn:
		return
	var p: int = seats[seat]
	_wait = 0.0
	match what:
		&"hit":
			hands_[p].append(_shoe.pop_back())
			_cards()
			if CasinoCatalog.jack_value(hands_[p])[0] >= 21:
				turn = -1
				later(0.7, _server_next)
		&"stand":
			_server_next()
		&"double":
			var sum: int = _staked(p)
			if hands_[p].size() == 2 and bank().server_take_amount(p, sum, id):
				bets[p].append(["box", sum, -1])
				push(&"chips", [bets])
				hands_[p].append(_shoe.pop_back())
				turn = -1
				_cards()
				later(0.9, _server_next)


func server_gone(peer: int, seat: int) -> void:
	super(peer, seat)
	if phase == PLAY and seat == turn and seat >= 0:
		_server_next()


func state() -> Array:
	return super() + [hands_, dealer, turn]


func set_state(s: Array) -> void:
	super(s)
	_on_cards(s[5], s[6], s[7])


# --- U wszystkich -------------------------------------------------------------------------------------------------

func on_push(what: StringName, args: Array) -> void:
	match what:
		&"cards":
			_on_cards(args[0], args[1], args[2])
		&"chips":
			bets = (args[0] as Dictionary).duplicate(true)
			_lay_chips()
			play("zetony", BOX[0], -8.0)
		_:
			super(what, args)
			if what == &"bets" and phase_t < 0.05:
				_table.clear()
				hands_ = {}
				dealer = []
				turn = -1
			elif what == &"play":
				play("tasowanie", Vector3(0.7, 0.9, -0.2), -6.0)


func _on_cards(h: Dictionary, d: Array, who_plays: int) -> void:
	if who_plays >= 0 and who_plays == me and turn != me:
		play("ding", Vector3(0, 1, 0), -16.0, 1.5)
	hands_ = h.duplicate(true)
	dealer = d.duplicate()
	turn = who_plays
	var n: int = 0
	for p: int in hands_:
		var seat: int = maxi(seat_of(p), 0)
		for i in hands_[p].size():
			_table.lay("%d_%d" % [p, i], hands_[p][i], _card_at(seat, i, hands_[p].size()), 0.16 * n if hands_[p].size() == 2 else 0.0)
			n += 1
	for i in dealer.size():
		_table.lay("d%d" % i, dealer[i], Vector3((i - (dealer.size() - 1) * 0.5) * 0.13, TOP + 0.002 + 0.0016 * i, -0.225), 0.16 * (n + i) if dealer.size() == 2 and dealer[1] < 0 else 0.0)


func _card_at(seat: int, i: int, of: int) -> Vector3:
	return BOX[seat] + Vector3((i - (of - 1) * 0.5) * 0.080, 0.002 + 0.0016 * i, -0.165 + 0.006 * i)


func frame(delta: float) -> void:
	super(delta)
	for l: Label3D in _nums:
		l.text = ""
	var ready_: bool = phase != BET and phase_t > 1.6
	if ready_ and not dealer.is_empty():
		_nums[3].text = str(CasinoCatalog.jack_value(dealer.filter(func(c: int) -> bool: return c >= 0))[0])
		_nums[3].position = Vector3(-0.25 - 0.065 * (dealer.size() - 2), TOP + 0.02, -0.225)
		for p: int in hands_:
			var seat: int = seat_of(p)
			if seat < 0:
				continue
			var v: int = CasinoCatalog.jack_value(hands_[p])[0]
			_nums[seat].text = "BLACKJACK" if CasinoCatalog.is_blackjack(hands_[p]) else ("BUST" if v > 21 else str(v))
			_nums[seat].modulate = UITheme.HUD_YELLOW if seat == turn else (UITheme.HUD_RED if v > 21 else Color.WHITE)
			_nums[seat].position = BOX[seat] + Vector3(-0.17 - 0.04 * hands_[p].size(), 0.02, -0.16)
	if multiplayer.is_server() and phase == PLAY and turn >= 0:
		_wait += delta
		if _wait > IDLE:
			_server_next()


# --- Grający ------------------------------------------------------------------------------------------------------

func buttons() -> Array:
	if phase == PLAY:
		if me != turn or me < 0:
			return []
		var p: int = seats[me]
		var out: Array = [{"id": "hit", "text": "Hit", "key": "Space", "color": UITheme.HUD_GREEN}, {"id": "stand", "text": "Stand", "key": "RMB"}]
		if hands_.has(p) and hands_[p].size() == 2:
			out.append({"id": "double", "text": "Double", "off": _staked(p) > bank().pool, "color": UITheme.HUD_YELLOW})
		return out
	return super()


func click(what: Variant) -> void:
	if what is String and what in ["hit", "stand", "double"]:
		ask(StringName(what))
	else:
		super(what)


func undo() -> void:
	if phase == PLAY and me == turn:
		ask(&"stand")
	else:
		super()


func rows() -> Array:
	return [["Win", "x2"], ["Blackjack (ace and a ten)", "x2.5"], ["Tie", "refund"], ["Dealer stands on", "17"]]


func _deal(m: WorkerMotion, t: float) -> void:
	croupier(m, t, phase == PLAY)


func pose(m: WorkerMotion, t: float, seat: int) -> void:
	table_pose(m, t, seat, 0.86)
