class_name BoxesGame
extends CasinoGame
## Kartony: 25 pudełek, w 3, 5 albo 10 siedzi petarda. Każde otwarte bez huku podnosi mnożnik; kasę można wziąć w każdej chwili.
## Gdzie są petardy, wie tylko host - reszta dowiaduje się po wybuchu albo po wypłacie.

const TOP: float = 0.721
const GAP: float = 0.190
enum { READY, PLAY, OVER }

var phase: int = READY
var bombs: int = 1                             ## indeks w CasinoCatalog.FIRECRACKERS
var opened: Array[int] = []
var amount: int = 0
var peer_in: int = 0
var _where: Array[int] = []                    ## tylko host
var _shut: Array[Node3D] = []
var _open: Dictionary = {}
var _boom: float = 9.0
var _lifted: Array[float] = []


func _init() -> void:
	super("kartony")


func _ready() -> void:
	super()
	thing("kartony_stol")
	art("kartony_szyld", Vector2(1.14, 0.289), Transform3D(Basis.IDENTITY, Vector3(0, 1.32, -0.587)))
	art("kartony_mata", Vector2(1.0, 1.0), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, TOP + 0.0006, 0)))
	for i in 25:
		var b: Node3D = thing("karton_maly")
		b.position = _at(i)
		b.rotation.y = randf_range(-0.09, 0.09)
		art("kartony_gora", Vector2(0.146, 0.146), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.1156, 0)), 0.0, false, b)
		_shut.append(b)
		_lifted.append(0.0)
	MiniSeat.make(self, Vector3(0, 0.42, 0), Vector3(1.06, 0.86, 1.06), -1, true)


func _at(i: int) -> Vector3:
	return Vector3((i % 5 - 2) * GAP, TOP, (i / 5 - 2) * GAP)


func spot(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.92))


func view(_seat: int) -> Transform3D:
	var shake := Vector3(sin(_boom * 70.0), cos(_boom * 61.0), 0) * 0.05 * exp(-_boom * 6.0)
	return Transform3D(Basis.IDENTITY, Vector3(0, 1.98, 1.02) + shake).looking_at(Vector3(0, 0.74, 0.06) + shake, Vector3.UP)


func view_fov(_seat: int) -> float:
	return 50.0


func shows_me() -> bool:
	return false


func count_bombs() -> int:
	return CasinoCatalog.FIRECRACKERS[bombs]


func mult(extra: int = 0) -> float:
	return CasinoCatalog.box_pay(count_bombs(), opened.size() + extra)


# --- Host ---------------------------------------------------------------------------------------------------------

func server_ask(seat: int, what: StringName, args: Array) -> void:
	match what:
		&"bombs":
			if phase == READY and args.size() == 1:
				push(&"bombs", [clampi(int(args[0]), 0, 2)])
		&"start":
			if phase != READY or args.size() != 1:
				return
			var bet: int = server_stake(seat, int(args[0]))
			if bet <= 0:
				return
			_where.assign(range(25))
			for i in range(24, 0, -1):
				var j: int = rng.randi() % (i + 1)
				var x: int = _where[i]
				_where[i] = _where[j]
				_where[j] = x
			_where = _where.slice(0, count_bombs())
			push(&"start", [bet, seats[seat]])
		&"open":
			if phase != PLAY or args.size() != 1 or int(args[0]) in opened or int(args[0]) < 0 or int(args[0]) > 24:
				return
			if int(args[0]) in _where:
				push(&"boom", [int(args[0]), _where])
				bank().server_pay(peer_in, amount, 0.0, id)
				_server_reset()
				return
			push(&"open", [int(args[0])])
			if opened.size() >= 25 - count_bombs():
				_server_cash()
		&"cash":
			if phase == PLAY and not opened.is_empty():
				_server_cash()


func _server_cash() -> void:
	push(&"cash", [bank().server_pay(peer_in, amount, mult(), id), _where])
	_server_reset()


func _server_reset() -> void:
	later(3.0, func() -> void: push(&"ready"))


func server_gone(peer: int, _seat: int) -> void:
	if phase == PLAY and peer == peer_in:
		if opened.is_empty():
			bank().server_refund(peer, amount, id)
			push(&"ready")
		else:
			_server_cash()


func state() -> Array:
	return [bombs, phase, opened, amount, peer_in]


func set_state(s: Array) -> void:
	bombs = s[0]
	phase = s[1]
	for i: int in s[2]:
		_lift(i, "kasa")
	opened.assign(s[2])
	amount = s[3]
	peer_in = s[4]


# --- U wszystkich -------------------------------------------------------------------------------------------------

func on_push(what: StringName, args: Array) -> void:
	match what:
		&"bombs":
			bombs = args[0]
			play("tak", Vector3(0, 1, 0), -10.0)
		&"start":
			amount = args[0]
			peer_in = args[1]
			opened.clear()
			phase = PLAY
			if level >= CasinoCatalog.ALL_IN:
				level = 1
			play("tasowanie", Vector3(0, 0.8, 0), -6.0, 0.7)
		&"open":
			opened.append(args[0])
			_lift(args[0], "kasa")
			play("klapy", _at(args[0]), -4.0, 1.0 + 0.03 * opened.size())
			play("zetony", _at(args[0]), -14.0, 1.1)
		&"boom":
			phase = OVER
			_boom = 0.0
			_lift(args[0], "petarda")
			var at: Vector3 = to_global(_at(args[0]) + Vector3(0, 0.12, 0))
			play("huk", _at(args[0]), 2.0)
			GearFx.puff(get_tree(), at, Color("ffb347"), 26, 2.6, 0.07, 0.6, 0.0, Vector3.UP, 80.0)
			GearFx.puff(get_tree(), at, Color(0.25, 0.23, 0.26), 20, 1.0, 0.11, 1.6, -0.4, Vector3.UP, 60.0)
			if me >= 0:
				hud.pop("BOOM!", UITheme.HUD_RED)
			later(0.9, _show_rest.bind(args[1]))
		&"cash":
			phase = OVER
			celebrate(peer_in, amount, args[0], Vector3(0, 1.1, 0))
			later(0.7, _show_rest.bind(args[1]))
		&"ready":
			phase = READY
			opened.clear()
			for i: int in _open:
				_open[i].queue_free()
				_shut[i].visible = true
			_open.clear()


func _show_rest(where: Array) -> void:
	if phase == OVER:
		for i: int in where:
			if not _open.has(i):
				_lift(i, "petarda")


func _lift(i: int, what: String) -> void:
	if _open.has(i):
		return
	_shut[i].visible = false
	var b: Node3D = thing("karton_otwarty")
	b.position = _at(i)
	b.rotation.y = _shut[i].rotation.y
	thing(what, b)
	_open[i] = b


func frame(delta: float) -> void:
	_boom += delta
	for i in 25:                                 # karton pod kursorem podskakuje i się trzęsie
		var on: float = float(phase == PLAY and me >= 0 and hover is int and hover == i)
		_lifted[i] = move_toward(_lifted[i], on, delta * 7.0)
		_shut[i].position.y = TOP + 0.022 * _lifted[i]
		_shut[i].rotation.z = 0.045 * _lifted[i] * sin(Time.get_ticks_msec() * 0.03)


func field(what: Variant) -> Dictionary:
	return flat(_at(what), Vector2(0.176, 0.176)) if what is int else {}


func running() -> bool:
	return super() or phase == OVER


# --- Grający ------------------------------------------------------------------------------------------------------

func targets() -> Array:
	if phase != PLAY:
		return []
	return range(25).filter(func(i: int) -> bool: return not i in opened).map(func(i: int) -> Array: return [i, _at(i) + Vector3(0, 0.115, 0), 60.0])


func hover_text(what: Variant) -> String:
	return "%s if it's quiet" % CasinoCatalog.times(mult(1)) if what is int else ""


func can_stake() -> bool:
	return phase == READY


func buttons() -> Array:
	if phase == READY:
		var out: Array = []
		for i in 3:
			out.append({"id": "b%d" % i, "text": "%d firecrackers" % CasinoCatalog.FIRECRACKERS[i], "color": UITheme.HUD_YELLOW if i == bombs else Color("fff6e2")})
		out.append({"id": "start", "text": "Start", "key": "Space", "color": UITheme.HUD_GREEN})
		return out
	if phase == PLAY:
		return [{"id": "cash", "text": "Take $%s" % CasinoCatalog.money(worth(amount, mult())), "key": "Space", "color": UITheme.HUD_GREEN, "off": opened.is_empty()}]
	return []


func click(what: Variant) -> void:
	if what is int:
		ask(&"open", [what])
	elif what == "start":
		if can_pay():
			ask(&"start", [level])
	elif what == "cash":
		ask(&"cash")
	else:
		ask(&"bombs", [int(String(what).right(1))])


func rows() -> Array:
	var out: Array = []
	var from: int = maxi(opened.size() - 2, 1)
	for k in range(from, mini(from + 7, 26 - count_bombs())):
		out.append(["Box %d" % k, CasinoCatalog.times(CasinoCatalog.box_pay(count_bombs(), k)), k == opened.size()])
	return out


func pose(m: WorkerMotion, t: float, _seat: int) -> void:
	var bang: float = exp(-_boom * 1.4) if phase == OVER else 0.0
	for i in 2:
		var s: float = -1.0 if i == 0 else 1.0
		m.hand(i, Vector3(0.20 * s, 0.84, -0.40).lerp(Vector3(0.15 * s, 1.30, -0.16), clampf(bang * 2.0, 0.0, 1.0)), 1.0, 0.0, 0.0)
		m.curl(i, 0.4)
	m.chest(Vector3(-10.0 + 20.0 * bang, 3.0 * sin(t), 0))
	m.head(Vector3(-9.0 + 12.0 * bang, 0, 9.0 * sin(t * 25.0) * bang))
