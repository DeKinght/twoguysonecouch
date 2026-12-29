class_name CupsGame
extends CasinoGame
## Trzy kubki: cwaniak pokazuje nos, miesza kubki, a ty mówisz, gdzie jest. Po każdej wygranej miesza szybciej, aż do końca dnia.
## Czasem oszukuje: zakrywa usta ręką, a w tej chwili nos znika. Każdy przy stoliku może wtedy krzyknąć „Mam cię!” - wypłata x3.
## Fałszywy alarm = stawka przepada. Pierwsze miejsce gra, dwa następne patrzą mu na ręce.

const Y: float = 0.742
const GAP: float = 0.30
const SHOW: float = 1.5
const PICK: float = 9.0
const CHEAT: float = 0.18
enum { READY, MIX, END }

var phase: int = READY
var t: float = 9.0
var fast: int = 0                              ## ile wygranych dziś
var amount: int = 0
var swaps: Array = []                          ## [[miejsce a, miejsce b, strona]]
var step: float = 0.5
var ball: int = 1                              ## numer kubka z nosem
var cheat: int = -1                            ## przy której zamianie nos znika (-1 = gra czysto)
var pick: int = -1                             ## wskazane miejsce
var _day: int = -1
var _cups: Array[Node3D] = []
var _nose: Node3D
var _done: int = 0


func _init() -> void:
	super("kubki")


func _ready() -> void:
	super()
	thing("kubki_stol")
	art("kubki_szyld", Vector2(0.54, 0.372), Transform3D(Basis(Vector3.RIGHT, -0.08), Vector3(0, 0.45, 0.262)))
	art("kubki_sukno", Vector2(1.24, 0.48), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, Y - 0.0012, 0)))
	for i in 3:
		_cups.append(thing("kubek"))
	_nose = thing("nos")
	MiniSeat.make(self, Vector3(0, 0.4, 0), Vector3(1.32, 0.86, 0.56), -1, true)
	CasinoDealer.make(self, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.62)), CasinoDealer.HUSTLER, _hustle)
	_place()


func spot(seat: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, [0.0, -0.5, 0.5][seat]), Vector3([0.0, -0.92, 0.92][seat], 0, [0.72, 0.52, 0.52][seat]))


func view(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, 1.52, 1.18)).looking_at(Vector3(0, 0.88, -0.12), Vector3.UP)


func shows_me() -> bool:
	return false


func mix_end() -> float:
	return SHOW + swaps.size() * step


# --- Host ---------------------------------------------------------------------------------------------------------

func server_ask(seat: int, what: StringName, args: Array) -> void:
	match what:
		&"start":
			if seat != 0 or phase != READY or args.size() != 1:
				return
			if bank().day != _day:
				_day = bank().day
				fast = 0
			var bet: int = server_stake(0, int(args[0]))
			if bet <= 0:
				return
			var list: Array = []
			var n: int = 5 + mini(fast, 7)
			for i in n:
				var a: int = rng.randi() % 3
				list.append([a, (a + 1 + rng.randi() % 2) % 3, 1 if rng.randf() < 0.5 else -1])
			push(&"mix", [list, maxf(0.56 * pow(0.88, fast), 0.15), rng.randi() % 3, 1 + rng.randi() % (n - 1) if fast > 0 and rng.randf() < CHEAT else -1, bet, seats[0]])
			var round_: Array = swaps
			later(mix_end() + PICK, func() -> void:
				if phase == MIX and swaps == round_:
					_server_end(rng.randi() % 3, false))
		&"pick":
			if seat == 0 and phase == MIX and t >= mix_end() - 0.15 and args.size() == 1:
				_server_end(clampi(int(args[0]), 0, 2), false)
		&"catch":
			if phase == MIX and t > SHOW:
				_server_end(-1, true)


var _payer: int = 0


func _server_end(where: int, caught: bool) -> void:
	var m: float = 0.0
	if caught:
		m = 3.0 if cheat >= 0 and t >= SHOW + cheat * step else 0.0
	elif cheat < 0 and _order()[where] == ball:
		m = 2.0
	push(&"end", [where, caught, m])
	later(0.9, func() -> void: push(&"paid", [_payer, bank().server_pay(_payer, amount, m, id)]))
	later(3.0, func() -> void: push(&"ready", [fast + int(m > 0.0)]))


func server_gone(_peer: int, seat: int) -> void:
	if seat == 0 and phase == MIX:
		_server_end(rng.randi() % 3, false)


func state() -> Array:
	return [fast]


func set_state(s: Array) -> void:
	fast = s[0]


# --- U wszystkich -------------------------------------------------------------------------------------------------

func on_push(what: StringName, args: Array) -> void:
	match what:
		&"mix":
			swaps = args[0]
			step = args[1]
			ball = args[2]
			cheat = args[3]
			amount = args[4]
			_payer = args[5]
			phase = MIX
			t = 0.0
			_done = 0
			pick = -1
			if level >= CasinoCatalog.ALL_IN:
				level = 1
		&"end":
			phase = END
			swaps = swaps.duplicate()
			t = 0.0
			pick = args[0]
			play("kubek_stuk", Vector3(0, Y, 0), -4.0)
			if me >= 0:
				if args[1]:
					hud.pop("GOTCHA!" if args[2] > 0.0 else "He played fair!", UITheme.HUD_GREEN if args[2] > 0.0 else UITheme.HUD_RED)
				elif args[2] == 0.0:
					hud.pop("He cheated you!" if cheat >= 0 else "Miss!", UITheme.HUD_RED)
		&"paid":
			celebrate(args[0], amount, args[1], Vector3(0, 1.1, 0.1))
			if args[1] == 0:
				play("przegrana", Vector3(0, 1, 0), -10.0)
		&"ready":
			fast = args[0]
			phase = READY
			t = 9.0
	_place()


## Które kubki stoją teraz na miejscach 0-2 (po zamianach, które już się skończyły).
func _order() -> Array:
	var on: Array = [0, 1, 2]
	var n: int = swaps.size() if phase == END else clampi(floori((t - SHOW) / step), 0, swaps.size())
	if phase != READY:
		for i in n:
			var x: int = on[swaps[i][0]]
			on[swaps[i][0]] = on[swaps[i][1]]
			on[swaps[i][1]] = x
	return on


func _place() -> void:
	var on: Array = _order()
	for i in 3:
		_cups[on[i]].position = Vector3((i - 1) * GAP, Y, 0.02)
		_cups[on[i]].rotation = Vector3.ZERO
	_nose.visible = false
	if phase == READY:
		return
	var at: int = on.find(ball)
	if phase == MIX:
		if t < SHOW:
			var up: float = smoothstep(0.1, 0.35, t) * (1.0 - smoothstep(1.05, 1.35, t))
			_cups[ball].position.y += 0.17 * up
			_cups[ball].rotation.x = -0.5 * up
			_nose.visible = true
			_nose.position = Vector3((at - 1) * GAP, Y, 0.02)
			return
		var u: float = (t - SHOW) / step
		var n: int = floori(u)
		if n < swaps.size():
			var k: float = smoothstep(0.0, 1.0, u - n)
			var a: int = swaps[n][0]
			var b: int = swaps[n][1]
			var arc: float = 0.115 * sin(k * PI) * float(swaps[n][2])
			_cups[on[a]].position = Vector3(lerpf(a - 1, b - 1, k) * GAP, Y, 0.02 + arc)
			_cups[on[b]].position = Vector3(lerpf(b - 1, a - 1, k) * GAP, Y, 0.02 - arc)
		return
	for i in 3:                                  # koniec: wskazany w górę, potem reszta
		var up: float = smoothstep(0.1, 0.4, t) if i == pick or pick < 0 else smoothstep(0.9, 1.2, t)
		up *= 1.0 - smoothstep(2.5, 2.85, t)
		_cups[on[i]].position.y += 0.17 * up
		_cups[on[i]].rotation.x = -0.5 * up
	_nose.visible = cheat < 0
	_nose.position = Vector3((at - 1) * GAP, Y, 0.02)


func frame(delta: float) -> void:
	t += delta
	if phase == READY:
		return
	_place()
	if phase == MIX and t > SHOW:
		var n: int = clampi(floori((t - SHOW) / step), 0, swaps.size())
		if n >= _done and n < swaps.size():
			_done = n + 1
			play("kubek", Vector3(0, Y, 0), -9.0, clampf(0.5 / step, 0.9, 1.9))
			if n == cheat:
				play("karta", Vector3(0, 1.1, -0.5), -16.0, 0.8)


func running() -> bool:
	return super() or phase != READY


# --- Grający ------------------------------------------------------------------------------------------------------

func targets() -> Array:
	if phase != MIX or me != 0 or t < mix_end():
		return []
	return [[0, Vector3(-GAP, Y + 0.06, 0.02), 95.0], [1, Vector3(0, Y + 0.06, 0.02), 95.0], [2, Vector3(GAP, Y + 0.06, 0.02), 95.0]]


func field(what: Variant) -> Dictionary:
	return flat(Vector3((int(what) - 1) * GAP, Y, 0.02), Vector2(0.19, 0.19), true) if what is int else {}


func hover_text(what: Variant) -> String:
	return "Here!" if what is int else ""


func can_stake() -> bool:
	return phase == READY and me == 0


func buttons() -> Array:
	if phase == READY and me == 0:
		return [{"id": "start", "text": "Shuffle", "key": "Space", "color": UITheme.HUD_GREEN}]
	if phase == MIX and t > SHOW:
		return [{"id": "catch", "text": "GOTCHA!", "key": "Space", "color": UITheme.HUD_RED}]
	return []


func click(what: Variant) -> void:
	if what is int:
		ask(&"pick", [what])
	elif what == "start" and can_pay():
		ask(&"start", [level])
	elif what == "catch":
		ask(&"catch")


func hint() -> String:
	if me > 0:
		return "Watch his hands!   [Space]: gotcha!   [E]: walk away"
	return "[LMB]: point to a cup   [Space]: shuffle / gotcha!   [E]: walk away"


func rows() -> Array:
	return [["Right cup", "x2"], ["Caught him", "x3"], ["Speed", "%d" % (fast + 1), true]]


## Cwaniak: ręce jeżdżą z kubkami, a przy przekręcie prawa wędruje do ust.
func _hustle(m: WorkerMotion, time: float) -> void:
	var l := Vector3(-GAP, 0, 0)
	var r := Vector3(GAP, 0, 0)
	if phase == MIX and t > SHOW and t < mix_end():
		var n: int = floori((t - SHOW) / step)
		var on: Array = _order()
		l = _cups[on[swaps[n][0]]].position
		r = _cups[on[swaps[n][1]]].position
		if l.x < r.x:                            # stoi po drugiej stronie stolika: jego lewa to nasza prawa
			var x: Vector3 = l
			l = r
			r = x
		m.hand(0, Vector3(-l.x, 0.90, -0.62 - l.z), 1.0, 0.0, 0.0)
		m.hand(1, Vector3(-r.x, 0.90, -0.62 - r.z), 1.0, 0.0, 0.0)
	else:
		m.hand(0, Vector3(-0.42, 0.80, -0.42), 1.0, 0.0, 0.0)
		m.hand(1, Vector3(0.42, 0.80, -0.42), 1.0, 0.0, 0.0)
	var sly: float = 0.0
	if phase == MIX and cheat >= 0:
		var s: float = t - SHOW - cheat * step
		sly = smoothstep(-0.05, 0.10, s) * (1.0 - smoothstep(0.40, 0.60, s))
	m.hand(1, Vector3(0.07, 1.16, -0.24), sly, 0.0, 0.0)
	m.curl(0, 0.5)
	m.curl(1, 0.5 + 0.4 * sly)
	m.chest(Vector3(-9.0, 4.0 * sin(time * 1.9), 0))
	m.head(Vector3(-7.0, 9.0 * sin(time * 1.3), 5.0 * sin(time * 0.9)))


func pose(m: WorkerMotion, time: float, seat: int) -> void:
	if seat == 0:
		m.hand(0, Vector3(-0.22, 0.80, -0.34), 1.0, 0.0, 0.0)
		m.hand(1, Vector3(0.22, 0.80, -0.34), 1.0, 0.0, 0.0)
		m.chest(Vector3(-12.0, 0, 0))
	else:
		m.akimbo(0, 1.0)
		m.akimbo(1, 1.0)
	m.head(Vector3(-10.0, 8.0 * sin(time * 2.2 + seat), 0))
