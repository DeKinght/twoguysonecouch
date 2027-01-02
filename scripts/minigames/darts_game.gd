class_name DartsGame
extends MiniGame
## Rzutki w sypialni: 301, trzy lotki na kolejkę, wygrywa równe zero. Za dużo = FURA i wracasz do wyniku sprzed kolejki.
## Do trzech graczy na zmianę, sam bijesz rekord (jak najmniej lotek). Punkty liczy host z miejsca, w które trafiła lotka.
##
## Celowanie: ręka się trzęsie. Przytrzymany LPM ją uspokaja, ale po dwóch sekundach mięśnie mają dość. Puszczasz - leci.
## Zero gry leży na ścianie pod tarczą, +Z patrzy na rzucającego.

const BULL := Vector3(0, 1.72, 0.052)         ## środek tarczy
const R: float = 0.255                        ## promień czarnego brzegu [m]
const RINGS: Array[float] = [0.034, 0.086, 0.48, 0.56, 0.80, 0.88]   ## jak w tools/textures/minigry.py
const ORDER: Array[int] = [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5]
const START: int = 301
const FLIGHT: float = 0.26                    ## [s] lot lotki
const LINE := Vector3(-0.63, 0, 2.14)         ## skąd się rzuca
const BENCH: Array[Vector3] = [Vector3(-1.3, 0, 1.5), Vector3(-1.95, 0, 1.15), Vector3(-1.3, 0, 1.5)]
const ZOOM: float = 25.0
const COLORS: Array[String] = ["rzutka_a", "rzutka_b", "rzutka_c"]

var left_pts: Array[int] = [START, START, START]
var thrown: Array[int] = [0, 0, 0]            ## ile lotek poszło w tej partii
var turn: int = 0                             ## czyja kolejka (miejsce)
var base: int = START                         ## wynik na początku kolejki (do fury)
var marks: Array[String] = []                 ## co trafił w tej kolejce ("T20", "25", "0")
var phase: int = PLAY
enum { PLAY, REST, WON }

var _wait: float = 0.0                        ## host: do następnej kolejki
var _stuck: Array[Node3D] = []
var _flying: Array[Dictionary] = []           ## {node, from, to, t, data}
var _aim: Vector2:   ## dokąd celuję [m od środka tarczy]
	set(v): own_set(&"_aim", v)
	get: return own_get(&"_aim", Vector2.ZERO)
var _hold: float:   ## od ilu sekund trzymam LPM
	set(v): own_set(&"_hold", v)
	get: return own_get(&"_hold", -1.0)
var _t: float = 0.0
var _turn_t: float:   ## od kiedy trwa moja kolejka
	set(v): own_set(&"_turn_t", v)
	get: return own_get(&"_turn_t", 0.0)
var _sent: float = 0.0
var _swing: Array[float] = [9.0, 9.0, 9.0]    ## od rzutu (ruch ręki)
var _mine: Node3D:   ## lotka w mojej ręce, przed okiem
	set(v): own_set(&"_mine", v)
	get: return own_get(&"_mine", null)
var _inked: Label3D
var _hud: MiniHud:
	set(v): own_set(&"_hud", v)
	get: return own_get(&"_hud", null)


func _init() -> void:
	super(3)


func _ready() -> void:
	super()
	MiniSeat.make(self, BULL + Vector3(0, 0.05, 0.02), Vector3(1.06, 1.1, 0.12))
	sheet("tarcza", Vector2.ONE * R * 2.0 * 1024.0 / 1020.0, Transform3D(Basis.IDENTITY, BULL), 0.0, true)
	var board: Node3D = model("tabliczka_kredowa")
	board.position = Vector3(0, 2.3, 0)
	_inked = label(Transform3D(Basis.IDENTITY, Vector3(0, 2.5, 0.026)), 58, Color("f4efe2"))
	_inked.line_spacing = -14.0
	Company.changed.connect(_chalk)
	_chalk()


func seat_text(_seat: int) -> String:
	if not playing():
		return "Play darts"
	return "Join the darts game" if count() < seats.size() else "Game in progress"


func spot(seat: int) -> Transform3D:
	var at: Vector3 = LINE if seat == turn else BENCH[(seat - turn + 3) % 3 - 1]
	return Transform3D(Basis.IDENTITY, at).looking_at(Vector3(BULL.x, at.y, 0), Vector3.UP)


func hint() -> String:
	if me != turn or phase != PLAY:
		return "[mouse]: look around   [E]: quit"
	return "[mouse]: aim   [LMB]: hold, steady your hand, let go   [E]: quit"


func make_hud() -> Control:
	_hud = Board.new(self)
	return _hud


func state() -> Array:
	return [left_pts, thrown, turn, base, marks, phase]


func set_state(s: Array) -> void:
	left_pts.assign(s[0])
	thrown.assign(s[1])
	turn = s[2]
	base = s[3]
	marks.assign(s[4])
	phase = s[5]
	_chalk()


# --- Host ---------------------------------------------------------------------------------------------------------

func server_joined(seat: int) -> void:
	left_pts[seat] = START
	thrown[seat] = 0
	if count() == 1:
		_server_turn(seat)
	else:
		tell(&"_rpc_turn", [state(), false])


func server_left(seat: int) -> void:
	if not playing():
		_server_turn(0)
	elif seat == turn or seats[turn] == 0:
		_server_turn(_after(turn))
	else:
		tell(&"_rpc_turn", [state(), false])


func _after(seat: int) -> int:
	for k in range(1, seats.size() + 1):
		if seats[(seat + k) % seats.size()] != 0:
			return (seat + k) % seats.size()
	return seat


func _server_turn(seat: int) -> void:
	turn = seat
	base = left_pts[seat]
	marks = []
	phase = PLAY
	tell(&"_rpc_turn", [state(), true])


func _server_new() -> void:
	left_pts = [START, START, START]
	thrown = [0, 0, 0]
	_server_turn(_after(turn))


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ask_throw(at: Vector2) -> void:
	if multiplayer.is_server():
		_server_throw(sender_seat(), at)


func _server_throw(seat: int, at: Vector2) -> void:
	if seat != turn or phase != PLAY or marks.size() >= 3 or not at.is_finite():
		return
	at = at.clamp(Vector2(-0.55, -0.6), Vector2(0.62, 0.5))
	var hit: Array = score_at(at)
	thrown[seat] += 1
	marks.append(hit[1])
	var event: String = "" if hit[0] > 0 or at.length() < R else "wall"
	left_pts[seat] -= int(hit[0])
	if left_pts[seat] < 0:
		left_pts[seat] = base
		phase = REST
		_wait = 2.4
		event = "bust"
	elif left_pts[seat] == 0:
		phase = WON
		_wait = 7.0
		event = "record" if Company.server_record("rzutki", who(seat), thrown[seat], true) else "win"
	elif marks.size() == 3:
		phase = REST
		_wait = 2.0
		if marks == ["T20", "T20", "T20"]:
			event = "180"
	tell(&"_rpc_dart", [seat, at, int(hit[0]), event, state()])


## [punkty, nazwa pola] za miejsce trafienia [m od środka].
static func score_at(at: Vector2) -> Array:
	var d: float = at.length() / R
	if d <= RINGS[0]:
		return [50, "50"]
	if d <= RINGS[1]:
		return [25, "25"]
	if d > RINGS[5]:
		return [0, "0"]
	var n: int = ORDER[posmod(roundi(atan2(at.x, at.y) / (TAU / 20.0)), 20)]
	if d > RINGS[2] and d <= RINGS[3]:
		return [n * 3, "T%d" % n]
	if d > RINGS[4]:
		return [n * 2, "D%d" % n]
	return [n, str(n)]


# --- U wszystkich -------------------------------------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func _rpc_turn(s: Array, clear: bool) -> void:
	set_state(s)
	if clear:
		_turn_t = 0.0
		_hold = -1.0
		_aim = Vector2(randf_range(-0.1, 0.1), randf_range(-0.12, -0.04))
		for d: Node3D in _stuck:
			d.queue_free()
		_stuck.clear()
		for f: Dictionary in _flying:   # rzucił i od razu odszedł: jego lotka nie może przywrócić starego wyniku i kolejki
			(f["node"] as Node3D).queue_free()
		_flying.clear()
	for f: Dictionary in _flying:       # ktoś doszedł albo odszedł w trakcie lotu
		f["state"] = s


@rpc("authority", "call_local", "reliable")
func _rpc_dart(seat: int, at: Vector2, points: int, event: String, s: Array) -> void:
	var d: Node3D = model(COLORS[seat])
	var from: Vector3 = BULL + Vector3(-0.5, 0.0, 1.9)
	if local(seat):
		from = to_local(Net.get_player(seats[seat]).camera.to_global(Vector3(0.05, -0.05, -0.45)))
	elif hands[seat] != null:
		from = to_local(_hand_at(seat))
	d.position = from
	_swing[seat] = 0.0
	sound("rzutka_lot", from, -14.0, randf_range(0.9, 1.1))
	_flying.append({"node": d, "from": from, "to": Vector3(BULL.x + at.x, BULL.y + at.y, BULL.z if at.length() < R * 1.9 else 0.0), "t": 0.0,
			"points": points, "event": event, "state": s, "seat": seat})
	phase = s[5]


func _land(f: Dictionary) -> void:
	var to: Vector3 = f["to"]
	var d: Node3D = f["node"]
	d.position = to
	d.rotation = Vector3(randf_range(-0.14, 0.1), randf_range(-0.12, 0.12), randf() * TAU)
	_stuck.append(d)
	set_state(f["state"])
	var wall: bool = f["event"] == "wall"
	sound("rzutka_sciana" if wall else "rzutka", to, -2.0 if wall else 0.0, randf_range(0.92, 1.08))
	if wall:
		GearFx.puff(get_tree(), to_global(to), Color(0.85, 0.82, 0.76), 10, 0.5, 0.03, 0.6, 1.5, global_basis.z, 60.0)
	if _hud == null or not is_instance_valid(_hud):
		if f["event"] in ["win", "record"]:
			sound("brawa", to, -4.0)
		return
	var name: String = who(f["seat"])
	match String(f["event"]):
		"bust":
			_hud.pop("BULLSEYE!", UITheme.HUD_RED)
			sound("wtopa", to, -6.0)
			say("%s went over. Back to %d." % [name, base] if not local(f["seat"]) else "Too many! Back to %d." % base, "CartoonRed")
		"win", "record":
			_hud.pop("ZERO! YOU WIN!")
			sound("brawa", to, -2.0)
			say("%s finishes in %s. %s" % [name, darts_text(thrown[f["seat"]]), "NEW RECORD!" if f["event"] == "record" else "Throws furniture like that too."], "CartoonGreen")
			if f["event"] == "record":
				cheer(BULL + Vector3(0, 0.4, 0.3))
		"180":
			_hud.pop("180!!!")
			sound("brawa", to, -2.0)
			say("ONE HUNDRED AND EIGHTY! The guy downstairs is applauding with a hammer.", "CartoonGreen")
		"wall":
			_hud.pop("WALL!", UITheme.HUD_RED)
			if randf() < 0.5:
				say(["The plaster did nothing to you.", "Aim for the round thing.", "Wall, 1. You, 0.", "That's coming out of the deposit."].pick_random(), "CartoonPanel")
		_:
			_hud.pop(marks[-1] if f["points"] > 0 and not marks.is_empty() else "MISS", UITheme.HUD_YELLOW if f["points"] > 0 else Color("d8d2e2"))


static func darts_text(n: int) -> String:
	return "%d %s" % [n, "dart" if n == 1 else "darts"]


func _chalk() -> void:
	if playing():
		var rows: PackedStringArray = []
		for i in seats.size():
			if seats[i] != 0:
				rows.append("%s%s  %d" % ["> " if i == turn else "", who(i).left(12), left_pts[i]])
		_inked.text = "\n".join(rows)
	else:
		var r: Dictionary = Company.records.get("rzutki", {})
		_inked.text = "DARTS: 301" + ("" if r.is_empty() else "\nRECORD\n%s, %s" % [String(r["name"]).left(12), darts_text(int(r["score"]))])


func joined(seat: int, _p: Player) -> void:
	prop(seat, COLORS[seat])
	if seat == me:
		_turn_t = 0.0
	_chalk()


func left(seat: int) -> void:
	Couch.each(func() -> void:
		if me < 0 and _mine != null:
			_mine.queue_free()
			_mine = null)
	left_pts[seat] = START
	_chalk()


func my_frame(delta: float) -> void:
	_my_eyes(delta)


func frame(delta: float) -> void:
	_t += delta
	for i in 3:
		_swing[i] += delta
	for f: Dictionary in _flying.duplicate():
		f["t"] += delta / FLIGHT
		var k: float = minf(f["t"], 1.0)
		var d: Node3D = f["node"]
		d.position = (f["from"] as Vector3).lerp(f["to"], k) + Vector3.UP * 0.07 * sin(k * PI)
		d.rotation = Vector3(lerpf(0.12, -0.08, k), 0.0, k * 9.0)
		if k >= 1.0:
			_flying.erase(f)
			_land(f)
	if multiplayer.is_server() and phase != PLAY and _flying.is_empty():
		_wait -= delta
		if _wait <= 0.0:
			if phase == WON:
				_server_new()
			else:
				_server_turn(_after(turn))
	for i in seats.size():
		if hands[i] == null or hands[i].get_child_count() == 0:
			continue
		var held: Node3D = hands[i].get_child(0)
		held.visible = i == turn and phase == PLAY and _swing[i] > 0.6
		if held.visible:
			held.global_transform = Transform3D(global_basis.rotated(global_basis.x.normalized(), 0.2), _hand_at(i))


## Miejsce między palcami prawej dłoni [świat].
func _hand_at(seat: int) -> Vector3:
	var fx: EmoteFx = hands[seat]
	var h: Dictionary = fx.hand_rest("R")
	return fx.place(fx.attach(h["bone"], Transform3D(Basis.IDENTITY, h["knuckle"] + h["finger"] * 0.045 + h["palm"] * 0.03))).origin


# --- Moja kolejka -------------------------------------------------------------------------------------------------

func my_turn() -> bool:
	return me >= 0 and me == turn and phase == PLAY


## Rozmach drżenia łapy [m na tarczy].
func shake() -> float:
	var amp: float = 0.052
	if _hold >= 0.0:
		amp = lerpf(0.052, 0.0095, smoothstep(0.0, 0.85, _hold)) + 0.07 * smoothstep(1.9, 4.6, _hold)
	var p: Player = Net.me(self)
	return amp * (1.9 if p != null and p.gear.drunk() else 1.0)


func _sway() -> Vector2:
	return Vector2(sin(_t * 2.3) * 0.7 + sin(_t * 5.1 + 1.0) * 0.3, cos(_t * 1.9 + 0.6) * 0.65 + sin(_t * 6.3) * 0.35) * shake()


func _my_eyes(delta: float) -> void:
	var p: Player = Net.me(self)
	_turn_t += delta
	var zoom: bool = me == turn and phase != WON and _in_t > 0.2
	var fov: float = lerpf(p.camera.fov, ZOOM if zoom else 62.0, 1.0 - exp(-7.0 * delta))
	if me != turn:
		p.look_at_game(p.head.rotation.x, fov)
		_show_mine(p, false)
		return
	if _hold >= 0.0:
		_hold += delta
	var goal: Vector3 = to_global(BULL + Vector3(_aim.x, _aim.y, 0) + (Vector3(_sway().x, _sway().y, 0) if my_turn() else Vector3.ZERO))
	var d: Vector3 = goal - p.head.global_position
	var k: float = clampf(delta * 6.0 / maxf(0.4 - _turn_t, 0.001) * 0.2, 0.0, 1.0) if _turn_t < 0.4 else 1.0
	p.rotation.y = lerp_angle(p.rotation.y, atan2(-d.x, -d.z), k)
	p.look_at_game(lerpf(p.head.rotation.x, atan2(d.y, Vector2(d.x, d.z).length()), k), fov)
	_show_mine(p, my_turn() and _swing[me] > 0.35 and marks.size() < 3)


func _show_mine(p: Player, on: bool) -> void:
	if _mine == null:
		if not on:
			return
		_mine = model(COLORS[me], p.camera)
		_mine.scale = Vector3.ONE * 0.62
	_mine.visible = on
	if on:
		var back: float = 0.05 * smoothstep(0.0, 0.5, _hold) if _hold >= 0.0 else 0.0
		_mine.position = Vector3(0.045, -0.052 - 0.05 * (1.0 - smoothstep(0.35, 0.6, _swing[me])), -0.47 + back)
		_mine.rotation = Vector3(0.12, 0.14, 0.0)


func free_look() -> bool:
	return true


func mouse(relative: Vector2, sens: float) -> void:
	if me == turn:
		_aim = (_aim + Vector2(relative.x, -relative.y) * sens * 0.95).clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.45))
		return
	var p: Player = Net.me(self)
	p.rotate_y(-relative.x * sens)
	p.look_at_game(p.head.rotation.x - relative.y * sens, p.camera.fov)


func key(event: InputEvent) -> bool:
	var b := event as InputEventMouseButton
	if b == null or b.button_index != MOUSE_BUTTON_LEFT:
		return false
	if b.pressed:
		_hold = 0.0 if my_turn() and _turn_t > 0.4 and _swing[me] > 0.5 else -1.0
	elif _hold >= 0.0 and my_turn():
		_throw()
	return true


func _throw() -> void:
	var at: Vector2 = _aim + _sway() + Vector2(randfn(0.0, 0.003), randfn(0.0, 0.003))
	_hold = -1.0
	_swing[me] = 0.0
	if multiplayer.is_server():
		_server_throw(me, at)
	else:
		_rpc_ask_throw.rpc_id(1, at)


# --- Postać -------------------------------------------------------------------------------------------------------

func pose(m: WorkerMotion, t: float, seat: int) -> void:
	if seat != turn:
		var w: float = smoothstep(0.0, 0.4, _turn_t)
		m.akimbo(0, w)
		m.hand(1, Vector3(0.24, 0.62 + 0.012 * sin(t * 2.0), -0.30), w * 0.8, 0.0, 0.0)
		m.head(Vector3(2.0 * sin(t * 1.3), 4.0 * sin(t * 0.7), 0))
		return
	var s: float = _swing[seat]
	var ready := Vector3(0.19, 1.05, -0.24)
	var out := Vector3(0.13, 1.13, -0.62)
	var at: Vector3 = ready.lerp(out, smoothstep(0.0, 0.1, s) * (1.0 - smoothstep(0.35, 0.8, s))) + Vector3(sin(t * 5.0), cos(t * 4.1), 0) * 0.006
	m.hand(1, at, 1.0, 0.0, 0.0)
	m.curl(1, 0.55 if s > 0.5 else 0.1)
	m.hand(0, Vector3(-0.27, 0.46, 0.02), 0.8, 0.0, 0.0)
	m.chest(Vector3(-5.0 - 4.0 * WorkerEmotes.on(s, 0.0, 0.5, 0.1), 12.0, 0))
	m.head(Vector3(3.0, -10.0, 4.0))
	m.foot(1, Vector3(0.0, 0.0, -0.14), 0.0, 0.0, 1.0)


class Board extends MiniHud:
	func paint() -> void:
		var g := game as DartsGame
		var n: int = g.count()
		var r := Rect2(38, 46, 390, 196 + n * 58)
		note(r, "Darts 301")
		var y: float = r.position.y + 112
		for i in g.seats.size():
			if g.seats[i] == 0:
				continue
			var on: bool = i == g.turn
			if on:
				draw_texture_rect(RenderBox.texture("zakreslacz"), Rect2(r.position.x + 10, y - 27, r.size.x - 20, 54), false, Color(1, 1, 1, 0.9))
			write(("You" if i == g.me else g.who(i)).left(14), Vector2(r.position.x + 26, y), 27, INK if on else SOFT, -1, 700)
			write(str(g.left_pts[i]), Vector2(r.end.x - 26, y), 38, INK if on else SOFT, 1)
			y += 58
		for i in 3:   # lotki tej kolejki
			var spot := Rect2(r.position.x + 22 + i * 117, r.end.y - 92, 110, 50)
			if i < g.marks.size():
				box("etykieta", spot, GOLD)
				write(g.marks[i], spot.get_center() - Vector2(0, 3), 28, INK, 0)
			else:
				box("rowek", spot, Color("eadbb9"))
				write("dart %d" % (i + 1), spot.get_center(), 18, Color("a08d76"), 0, 700)
		if not g.my_turn():
			return
		var tip: String = finish(g.left_pts[g.me])
		if tip != "":
			sticker("Hit %s and you're out!" % tip, Vector2(size.x * 0.5, size.y - 116), 27, GREEN)
		var mid: Vector2 = size * 0.5
		var calm: float = g.shake()
		var ring: float = 9.0 + calm * size.y * 0.55
		var good: Color = UITheme.HUD_GREEN if calm < 0.014 else (UITheme.HUD_YELLOW if calm < 0.034 else Color.WHITE)
		for k in 4:
			draw_arc(mid, ring, TAU * k / 4.0 + 0.35, TAU * (k + 1) / 4.0 - 0.35, 12, Color(INK, 0.75), 7.0, true)
			draw_arc(mid, ring, TAU * k / 4.0 + 0.35, TAU * (k + 1) / 4.0 - 0.35, 12, good, 4.0, true)
		draw_circle(mid, 5.0, INK, true, -1.0, true)
		draw_circle(mid, 3.0, good, true, -1.0, true)

	## Jedna lotka, która kończy partię.
	func finish(n: int) -> String:
		if n == 50 or n == 25:
			return "the bull" if n == 50 else "the green ring"
		if n <= 20:
			return "a %d" % n
		if n <= 40 and n % 2 == 0:
			return "a double %d" % (n / 2)
		if n <= 60 and n % 3 == 0:
			return "a triple %d" % (n / 3)
		return ""
