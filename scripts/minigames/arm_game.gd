class_name ArmGame
extends MiniGame
## Siłowanie na rękę przy szpuli w szatni, zawsze we dwóch. Wskaźnik biegnie po pasku: klik na zielonym pcha rękę rywala,
## klik obok oddaje pole. Zielone skacze i z czasem wszystko przyspiesza. Ułożenie ręki liczy host.
## Mistrz (records "reka") to ten, kto wygrał ostatni, z liczbą wygranych z rzędu.

const TOP: float = 0.745                       ## blat szpuli
const REACH: float = 0.62                      ## od środka stołu do gracza
const ARM: float = 0.27                        ## od łokcia do dłoni
const PUSH: float = 0.135
const SLIP: float = 0.06
enum { WAIT, COUNT, FIGHT, DONE }

var phase: int = WAIT
var tilt: float = 0.0                          ## -1 = wygrywa miejsce 0, +1 = miejsce 1
var winner: int = -1
var _shown: float = 0.0
var _t: float = 0.0
var _needle: float:
	set(v): own_set(&"_needle", v)
	get: return own_get(&"_needle", 0.0)
var _way: float:
	set(v): own_set(&"_way", v)
	get: return own_get(&"_way", 1.0)
var _green: Vector2:   ## [środek, połowa szerokości]
	set(v): own_set(&"_green", v)
	get: return own_get(&"_green", Vector2(0.4, 0.17))
var _cool: float:
	set(v): own_set(&"_cool", v)
	get: return own_get(&"_cool", 0.0)
var _hud: Bar:
	set(v): own_set(&"_hud", v)
	get: return own_get(&"_hud", null)
var _good: float:
	set(v): own_set(&"_good", v)
	get: return own_get(&"_good", 9.0)
var _bad: float:
	set(v): own_set(&"_bad", v)
	get: return own_get(&"_bad", 9.0)


func _init() -> void:
	super(2)


func _ready() -> void:
	super()
	MiniSeat.make(self, Vector3(0, 0.45, 0), Vector3(0.84, 0.9, 0.84))


func seat_text(_seat: int) -> String:
	match count():
		0:
			return "Arm wrestle (two players)"
		1:
			return "Challenge: %s" % (who(0) if seats[0] != 0 else who(1))
	return "Match in progress"


func spot(seat: int) -> Transform3D:
	var s: float = -1.0 if seat == 0 else 1.0
	return Transform3D(Basis.looking_at(Vector3(-s, 0, 0), Vector3.UP), Vector3(s * REACH, 0, 0))


func view(seat: int) -> Transform3D:
	return orbit(Vector3(0.0, 0.98, 0), (-PI / 2 if seat == 0 else PI / 2) + (0.62 if seat == 0 else -2.52), 0.36, 1.75)


func view_fov(_seat: int) -> float:
	return 56.0


func hint() -> String:
	match phase:
		WAIT:
			return "It takes two to arm wrestle. Call a buddy!   [E]: get up"
		FIGHT:
			return "[LMB]: click when the needle's in the green   [E]: give up"
		DONE:
			return "[LMB]: rematch   [E]: get up"
	return "[E]: get up"


func make_hud() -> Control:
	_hud = Bar.new(self)
	return _hud


func state() -> Array:
	return [phase, tilt, winner]


func set_state(s: Array) -> void:
	phase = s[0]
	tilt = s[1]
	winner = s[2]
	_t = 0.0
	if phase == COUNT:
		_shown = 0.0
		_needle = 0.0
		_pick_green()


func server_joined(_seat: int) -> void:
	_server_go(COUNT if count() == 2 else WAIT)


func server_left(seat: int) -> void:
	if phase == FIGHT and seat >= 0 and count() == 1:
		_server_win(1 - seat)   # kto wstał od stołu, ten przegrał
	else:
		_server_go(WAIT)


func _server_go(to: int) -> void:
	tell(&"_rpc_state", [[to, 0.0, -1]])


func _server_win(seat: int) -> void:
	var was: Dictionary = Company.records.get("reka", {})
	var row: int = int(was["score"]) + 1 if not was.is_empty() and was["name"] == who(seat) else 1
	Company.server_set_record("reka", who(seat), row)
	tell(&"_rpc_state", [[DONE, -1.0 if seat == 0 else 1.0, seat]])


@rpc("authority", "call_local", "reliable")
func _rpc_state(s: Array) -> void:
	set_state(s)
	if phase == DONE:
		sound("stol", Vector3(0, TOP, 0), 0.0)
		sound("brawa", Vector3(0, TOP, 0), -5.0)
		GearFx.puff(get_tree(), to_global(Vector3(0, TOP, 0)), Color(0.8, 0.7, 0.55), 12, 0.8, 0.04)
		each_me(func() -> void:
			var row: int = int(Company.records.get("reka", {}).get("score", 1))
			_hud.pop("YOU WIN!" if winner == me else "YOU'RE DOWN!", UITheme.HUD_YELLOW if winner == me else UITheme.HUD_RED)
			say("%s wins%s. %s" % [who(winner), " %d in a row" % row if row > 1 else "", ["The cable spool's creaking with admiration.", "Loser does the dishes.", "Left arm now? Or chess.", "You still have to carry furniture with that arm!"].pick_random()],
					"CartoonGreen" if winner == me else "CartoonRed"))


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask_push(good: bool) -> void:
	if multiplayer.is_server():
		_server_push(sender_seat(), good)


func _server_push(seat: int, good: bool) -> void:
	if phase == DONE and seat >= 0 and _t > 1.2 and count() == 2:
		_server_go(COUNT)
		return
	if phase != FIGHT or seat < 0:
		return
	var way: float = -1.0 if seat == 0 else 1.0
	tilt = clampf(tilt + way * (PUSH if good else -SLIP), -1.0, 1.0)
	if absf(tilt) >= 0.99:
		_server_win(0 if tilt < 0.0 else 1)
	else:
		tell(&"_rpc_tilt", [tilt])


@rpc("authority", "call_local", "reliable")
func _rpc_tilt(now: float) -> void:
	tilt = now
	sound("tyk", Vector3(0, TOP, 0), -14.0, randf_range(0.7, 0.9))


func key(event: InputEvent) -> bool:
	var click := event as InputEventMouseButton
	var k := event as InputEventKey
	if not (click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed or k != null and k.pressed and not k.echo and k.physical_keycode == KEY_SPACE):
		return false
	if phase == FIGHT and _cool > 0.0 or phase in [WAIT, COUNT]:
		return true
	var good: bool = absf(_needle - _green.x) <= _green.y
	if phase == FIGHT:
		_cool = 0.16
		if good:
			_good = 0.0
			_pick_green()
		else:
			_bad = 0.0
	if multiplayer.is_server():
		_server_push(me, good)
	else:
		_rpc_ask_push.rpc_id(1, good)
	return true


func _pick_green() -> void:
	var was: float = _green.x
	var half: float = maxf(0.095 - 0.0016 * _t, 0.05)
	for _try in 8:
		_green = Vector2(randf_range(0.12, 0.88), half)
		if absf(_green.x - was) > 0.25:
			return


func speed() -> float:
	return minf(0.85 + 0.022 * _t, 1.7)


func my_frame(delta: float) -> void:
	_cool -= delta
	_good += delta
	_bad += delta
	if phase == FIGHT:
		_needle += _way * speed() * delta
		if _needle > 1.0 or _needle < 0.0:
			_needle = clampf(_needle, 0.0, 1.0)
			_way = -_way


func frame(delta: float) -> void:
	_t += delta
	_shown = lerpf(_shown, tilt, 1.0 - exp(-7.0 * delta))
	if phase == COUNT and _t >= 2.4 and multiplayer.is_server():
		tell(&"_rpc_state", [[FIGHT, 0.0, -1]])


# --- Postacie -----------------------------------------------------------------------------------------------------

## Złączone dłonie nad stołem (układ gry): łokcie zostają, dłonie idą w bok wygrywającego.
func clasp() -> Vector3:
	var a: float = _shown * deg_to_rad(74.0) + (0.02 * sin(_t * 31.0) if phase == FIGHT else 0.0)
	return Vector3(0, TOP + 0.035 + ARM * cos(a), ARM * sin(a))


func pose(m: WorkerMotion, t: float, seat: int) -> void:
	var here: Transform3D = spot(seat).affine_inverse()
	var both: bool = count() == 2
	var hold: Vector3 = here * (clasp() + Vector3(-0.02 if seat == 0 else 0.02, 0, 0)) / Player.MODEL_SCALE
	if not both:
		hold = here * Vector3(0.03 * sin(t * 2.0), TOP + ARM, 0.06) / Player.MODEL_SCALE
	m.hand(1, hold, 1.0, 0.0, 1.0 if both else 0.0)
	m.aim_hand(1, Vector3(-0.25, 0.9, -0.45), 1.0)
	m.curl(1, 0.8 if both else 0.15)
	m.hand(0, Vector3(-0.20, (TOP + 0.03) / Player.MODEL_SCALE, -0.36), 1.0, 0.0, 0.0)
	m.curl(0, 0.85 if phase == FIGHT else 0.2)
	var win: float = _shown * (-1.0 if seat == 0 else 1.0)       # + = wygrywam
	var strain: float = 1.0 if phase == FIGHT else 0.0
	m.hips(Vector3(0, -0.05, -0.12))
	m.chest(Vector3(-24.0, 0, 9.0 * win + 1.2 * sin(t * 37.0 + seat) * strain))
	m.head(Vector3(15.0 + 7.0 * clampf(-win, 0.0, 1.0), 10.0 * win, 6.0 * win + 2.5 * sin(t * 41.0 + seat) * strain))
	if phase == DONE and winner == seat:
		var w: float = smoothstep(0.35, 0.8, _t) * (1.0 - smoothstep(4.0, 5.0, _t))
		for i in 2:
			m.hand(i, Vector3(-0.34 if i == 0 else 0.34, 1.18 + 0.05 * sin(t * 13.0 + i), -0.12), w, 0.0, 0.0)


class Bar extends MiniHud:
	func paint() -> void:
		var g := game as ArmGame
		if g.me < 0:
			return
		var mid: float = size.x * 0.5
		if g.phase == ArmGame.WAIT:
			sticker("Waiting for a rival…", Vector2(mid, 95), 34)
			return
		# kto wygrywa: moja strona zawsze z lewej
		var mine: float = g._shown * (-1.0 if g.me == 0 else 1.0)
		var r := Rect2(mid - 420, 60, 840, 54)
		box("karta", r.grow(6.0))
		box("rowek", Rect2(r.position + Vector2(3, 3), r.size - Vector2(6, 6)), Color("dfcba2"))
		var x: float = r.position.x + r.size.x * (0.5 + 0.5 * mine)
		draw_rect(Rect2(r.position + Vector2(8, 8), Vector2(maxf(x - r.position.x - 8, 0.0), r.size.y - 16)), GREEN)
		draw_rect(Rect2(Vector2(x, r.position.y + 8), Vector2(maxf(r.end.x - 8 - x, 0.0), r.size.y - 16)), RED)
		draw_rect(Rect2(r.position + Vector2(8, 8), Vector2(r.size.x - 16, 11)), Color(1, 1, 1, 0.22))
		draw_texture_rect(RenderBox.texture("suwak"), Rect2(x - 43, r.get_center().y - 47, 86, 86), false)
		write("You", Vector2(r.position.x + 24, r.get_center().y), 28)
		write(g.who(1 - g.me).left(14), Vector2(r.end.x - 24, r.get_center().y), 28, INK, 1)
		if g.phase == ArmGame.COUNT:
			var n: int = clampi(int(g._t / 0.75), 0, 3)
			sticker(["3", "2", "1", "WRESTLE!"][n], Vector2(mid, size.y * 0.32), 100, GOLD, -2.5, 1.0 + 0.35 * exp(-fmod(g._t, 0.75) * 9.0))
			return
		if g.phase != ArmGame.FIGHT:
			return
		var b := Rect2(mid - 340, size.y - 196, 680, 72)
		b.position += Vector2(sin(g._bad * 60.0) * 9.0 * exp(-g._bad * 9.0), 0)
		box("karta", b.grow(6.0), Color("ffc3b8") if g._bad < 0.2 else PAPER)
		box("rowek", Rect2(b.position + Vector2(4, 4), b.size - Vector2(8, 8)), Color("dfcba2"))
		var w: float = b.size.x - 28.0
		var x0: float = b.position.x + 14.0
		draw_rect(Rect2(x0 + (g._green.x - g._green.y) * w, b.position.y + 10, g._green.y * 2.0 * w, b.size.y - 20), Color("d8ffc9") if g._good < 0.08 else GREEN)
		marker(Vector2(x0 + g._needle * w, b.get_center().y), b.size.y + 26)
