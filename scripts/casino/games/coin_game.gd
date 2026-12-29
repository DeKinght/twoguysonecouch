class_name CoinGame
extends CasinoGame
## Podwójnie albo nic: cała pula ekipy na jeden rzut wielką monetą, równo 50 na 50. Rusza dopiero, gdy na scenę wejdą i zgodzą się wszyscy z ekipy.
## Kanapa podwaja, Teściowa zabiera.

const REST := Vector3(0, 1.25, 0.0)
const FLIP: float = 3.2
enum { READY, FLY, SHOW }

var phase: int = READY
var yes: Array = []                            ## kto się zgodził
var win: bool = true
var amount: int = 0
var _t: float = 9.0
var _coin: Node3D


func _init() -> void:
	super("moneta")


func _ready() -> void:
	super()
	thing("scena")
	art("moneta_szyld", Vector2(2.80, 0.317), Transform3D(Basis.IDENTITY, Vector3(0, 2.68, -0.312)), 0.5)
	_coin = thing("moneta")
	_coin.position = REST
	art("moneta_kanapa", Vector2(0.78, 0.78), Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0315)), 0.05, true, _coin)
	art("moneta_tesciowa", Vector2(0.78, 0.78), Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, PI), Vector3(0, 0, -0.0315)), 0.05, true, _coin)
	var spot_ := SpotLight3D.new()
	spot_.position = Vector3(0, 2.4, 1.3)
	spot_.look_at_from_position(spot_.position, REST)
	spot_.light_energy = 5.0
	spot_.spot_range = 4.0
	spot_.spot_angle = 24.0
	spot_.light_color = Color("ffe6b0")
	add_child(spot_)
	solid([[Vector3(0, 0.12, -0.05), Vector3(2.7, 0.24, 0.9)], [Vector3(0, 1.3, -0.62), Vector3(3.0, 2.6, 0.3)], [Vector3(0, 0.5, 0), Vector3(0.6, 0.6, 0.6)]])
	MiniSeat.make(self, REST, Vector3(0.9, 1.6, 0.4))


func lamp() -> float:
	return 0.3


func spot(seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3([0.0, -0.95, 0.95][seat], 0, 1.35))


func view(_seat: int) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, 1.75, 3.6)).looking_at(Vector3(0, 1.45, 0), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 48.0


func shows_me() -> bool:
	return false


func can_stake() -> bool:
	return false


func crew() -> int:
	return clampi(Net.players.size(), 1, 3)


# --- Host ---------------------------------------------------------------------------------------------------------

func server_ask(seat: int, what: StringName, _args: Array) -> void:
	var peer: int = seats[seat]
	if phase != READY:
		return
	if what == &"no":
		yes.erase(peer)
	elif what == &"yes" and not peer in yes:
		yes.append(peer)
	push(&"yes", [yes])
	if what == &"yes" and yes.size() >= crew():
		var sum: int = bank().pool
		if bank().server_take_amount(peer, sum, id):
			var ok: bool = rng.randf() < 0.5
			push(&"flip", [ok, sum])
			later(FLIP + 0.2, func() -> void: push(&"show", [peer, bank().server_pay(peer, sum, 2.0 if ok else 0.0, id)]))
			later(FLIP + 4.0, func() -> void: push(&"ready"))


func server_gone(peer: int, _seat: int) -> void:
	if phase == READY and peer in yes:
		yes.erase(peer)
		push(&"yes", [yes])


# --- U wszystkich -------------------------------------------------------------------------------------------------

func on_push(what: StringName, args: Array) -> void:
	match what:
		&"yes":
			yes = (args[0] as Array).duplicate()
			play("zeton", REST, -4.0)
		&"flip":
			win = args[0]
			amount = args[1]
			phase = FLY
			_t = 0.0
			play("werble", REST, -4.0)
			later(1.0, play.bind("moneta_lot", REST, -4.0))
			later(FLIP - 0.35, play.bind("moneta", REST, -2.0))
		&"show":
			phase = SHOW
			_t = 0.0
			if args[1] > 0:
				celebrate(args[0], amount, args[1], REST + Vector3(0, 0.8, 0.3))
				GearFx.confetti(get_tree(), to_global(REST + Vector3(0, 0.6, 0.3)), Vector3.UP)
				play("wygrana_duza", REST, 0.0)
			else:
				play("tesciowa", REST, 0.0)
				if me >= 0:
					hud.pop("NOTHING!", UITheme.HUD_RED)
		&"ready":
			phase = READY
			yes = []


func frame(delta: float) -> void:
	_t += delta
	if phase == READY:
		_coin.position = REST
		_coin.rotation = Vector3(0, 0.35 * sin(Time.get_ticks_msec() * 0.0008), 0)
		return
	var end: float = 0.0 if win else PI
	if phase == SHOW:
		_coin.position = REST
		_coin.rotation = Vector3(end, 0, 0)
		return
	var u: float = clampf((_t - 1.0) / (FLIP - 1.4), 0.0, 1.0)
	_coin.position = REST + Vector3(0, 0.95 * sin(u * PI) + 0.03 * sin(_t * 40.0) * float(_t < 1.0), 0)
	_coin.rotation = Vector3(end - TAU * 9.0 * (1.0 - u), 0, 0)


# --- Grający ------------------------------------------------------------------------------------------------------

func buttons() -> Array:
	if phase != READY or me < 0:
		return []
	if seats[me] in yes:
		return [{"id": "no", "text": "Changed My Mind", "key": "RMB"}]
	return [{"id": "yes", "text": "Bet everything: $%s" % CasinoCatalog.money(bank().pool), "key": "Space", "color": UITheme.HUD_YELLOW, "off": bank().pool <= 0}]


func click(what: Variant) -> void:
	if what is String and what in ["yes", "no"]:
		ask(StringName(what))


func undo() -> void:
	ask(&"no")


func hint() -> String:
	return "[Space]: I agree   [RMB]: take it back   [E]: walk away"


func rows() -> Array:
	return [["Couch", "x2"], ["The mother-in-law", "nothing"], ["Agreed", "%d of %d" % [yes.size(), crew()], true]]


func pose(m: WorkerMotion, t: float, seat: int) -> void:
	var a: float = t + seat * 1.3
	var up: float = float(phase == SHOW and win)
	var down: float = float(phase == SHOW and not win)
	for i in 2:
		var s: float = -1.0 if i == 0 else 1.0
		m.hand(i, Vector3(0.10 * s, 1.12, -0.26), 1.0, 0.0, 0.0)
		m.hand(i, Vector3(0.28 * s, 1.46 + 0.07 * sin(a * 13.0 + i), -0.1), up, 0.0, 0.0)
		m.hand(i, Vector3(0.17 * s, 1.50, 0.0), down, 0.0, 0.0)
		m.curl(i, 0.7)
	m.hips(Vector3(0, 0.06 * absf(sin(a * 7.0)) * up - 0.10 * down, 0))
	m.head(Vector3((16.0 if phase == FLY else 4.0) - 26.0 * down, 7.0 * sin(a * 5.0) * down, 0))
