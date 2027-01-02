class_name SpinToy
extends PlayToy
## Karuzela: A i D na zmianę odpychają nogą od ziemi (jadący pomagają sobie nawzajem). Im szybciej, tym bardziej wyrywa z siedzenia:
## SPACJA dociska chwyt, bez niego postać powiewa jak flaga i w końcu odlatuje. Po zejściu kręci się w głowie (Player.woozy).
## Rekord w obrotach na minutę. Karuzela zostaje zwykłą rzeczą z GardenProps: auto dalej może ją wybić, a wtedy jadący lecą.

const R_SIT: float = 0.60
const FLOOR_Y: float = 0.21
const DRAG: float = 0.10
const KICK: float = 0.62
const TOP: float = 17.0               ## [rad/s]
const LOOSE: float = 5.0              ## od tej prędkości chwyt słabnie
const LINES: Array[String] = ["Retirees spin faster.", "Your lunch is still down.", "Your lunch is no longer down.", "The space program wants your number.", "A washing machine's jealous of you!"]

var angle: float = 0.0
var speed: float = 0.0
var grip: Array[float] = [1.0, 1.0, 1.0]
var _foot: int:   ## ostatnio odepchnął: -1 = A, 1 = D
	set(v): own_set(&"_foot", v)
	get: return own_get(&"_foot", 0)
var _top: float:   ## najszybciej w tej jeździe
	set(v): own_set(&"_top", v)
	get: return own_get(&"_top", 0.0)
var _spun: float:
	set(v): own_set(&"_spun", v)
	get: return own_get(&"_spun", 0.0)
var _kick: Array[float] = [0.0, 0.0, 0.0]
var _beat: float = 0.0
var _sync: float = 0.0
var _hud: MiniHud:
	set(v): own_set(&"_hud", v)
	get: return own_get(&"_hud", null)


func _init() -> void:
	super(3)


func _ready() -> void:
	super()
	MiniSeat.make(self, Vector3(0, 0.5, 0), Vector3(2.0, 1.0, 2.0))


func exit_r() -> float:
	return 1.40


func comment() -> String:
	return "karuzela"


func seat_text(_seat: int) -> String:
	if gone():
		return ""
	return "Spin: %s" % who(seats.find_custom(func(p: int) -> bool: return p != 0)) if not seats.has(0) else "Hop on the merry-go-round"


func push_text(seat: int) -> String:
	return seat_text(seat)


func pushed(_seat: int, _dir: float) -> void:
	speed = minf(speed + KICK * 1.5, TOP)


func ride(seat: int) -> Transform3D:
	var a: float = angle + TAU * seat / 3.0 + 0.95
	var out := Vector3(sin(a), 0, cos(a))
	return Transform3D(Basis(Vector3.UP, a), out * R_SIT + Vector3(0, FLOOR_Y - 0.33, 0))      # twarzą do środka


## Jak bardzo wyrywa: 0 = siedzi, 1 = powiewa poziomo.
func pull(seat: int) -> float:
	return clampf(smoothstep(LOOSE, 13.0, speed) * 0.45 + (1.0 - grip[seat]) * 0.75, 0.0, 1.0) if speed > 2.0 else 0.0


func joined(seat: int, p: Player) -> void:
	super(seat, p)
	grip[seat] = 1.0
	if seat == me:
		_top = 0.0
		_spun = 0.0
		_foot = 0


func press(code: int) -> void:
	if code == KEY_SPACE:
		grip[me] = minf(grip[me] + 0.17, 1.0)
	elif code in [KEY_A, KEY_D]:
		var foot: int = -1 if code == KEY_A else 1
		if foot == _foot:
			_hud.pop("ALTERNATE!", Color("ff8a3d"))
			return
		_foot = foot
		tell(&"_rpc_kick", [me])


@rpc("any_peer", "call_local", "reliable")
func _rpc_kick(seat: int) -> void:
	if sender_seat() != seat or seat < 0:
		return
	speed = minf(speed + KICK * (1.0 - 0.75 * speed / TOP), TOP)
	_kick[seat] = 0.28
	sound("odepchniecie", ride(seat).origin, -8.0, 0.9 + speed * 0.035)


func step(delta: float) -> void:
	_top = maxf(_top, speed)
	_spun += speed * delta
	grip[me] = clampf(grip[me] - pow(maxf(speed - LOOSE, 0.0) / 9.0, 1.4) * delta * 0.75 + (0.25 * delta if speed < LOOSE else 0.0), 0.0, 1.0)
	if grip[me] <= 0.0:
		var a: Transform3D = global_transform * ride(me)
		var side: Vector3 = a.basis.x                       # styczna w stronę obrotu
		say("You couldn't hold on!", "CartoonRed")
		fling(side * speed * 0.62 + a.basis.z * 1.2 + Vector3.UP * (2.0 + speed * 0.14))


func coast(delta: float) -> void:
	speed = maxf(speed - (DRAG * speed + 0.12) * delta, 0.0)
	angle = wrapf(angle + speed * delta, -PI, PI)
	for i in 3:
		_kick[i] = maxf(_kick[i] - delta, 0.0)
	_beat += speed * delta
	if _beat > PI * 0.5:                 # stuka co ćwierć obrotu
		_beat = 0.0
		if playing():
			sound("tyk", Vector3(0, 0.2, 0), -16.0, 0.5 + speed * 0.03)
	if not gone() and props != null and slot >= 0:
		props.pose(slot, Transform3D(Basis(Vector3.UP, angle), Vector3.ZERO))
	if multiplayer.is_server() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_sync -= delta
		if _sync <= 0.0 and playing():
			_sync = 0.25
			_rpc_turn.rpc(angle, speed)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_turn(a: float, v: float) -> void:
	angle = lerp_angle(angle, a, 0.35)
	speed = lerpf(speed, clampf(v, 0.0, TOP), 0.5)


func pack(seat: int) -> Array:
	return [grip[seat]]


func unpack(seat: int, data: Array) -> void:
	if data.size() == 1:
		grip[seat] = clampf(float(data[0]), 0.0, 1.0)


func left(seat: int) -> void:
	var peer: int = riders[seat].peer
	super(seat)
	if peer != 0 and Net.mine(peer):
		Couch.as_peer(peer, _got_off)


func _got_off() -> void:
	if _top < 2.0:
		return
	var p: Player = Net.me(self)
	if p != null:
		p.woozy = clampf(_spun / TAU * 0.35, 0.0, 9.0)
	var rpm: int = roundi(_top * 60.0 / TAU)
	report("karuzela", rpm)
	say("%d rpm  %s" % [rpm, LINES[clampi(rpm / 32, 0, LINES.size() - 1)]], "CartoonYellow")
	_top = 0.0


## Siedzi na podeście przodem do środka, trzyma pałąk; przy dużej prędkości nogi i tułów idą na zewnątrz.
func sit(m: WorkerMotion, t: float, seat: int) -> void:
	var k: float = pull(seat)
	var wave: float = sin(t * 21.0 + seat) * k
	var push: float = _kick[seat] / 0.28
	m.hips(body(Vector3(0, 0.36 * k, 0.32 * k)))
	m.pelvis(Vector3(-62.0 * k, 0, 5.0 * wave))
	m.chest(Vector3(-10.0 * k, 0, 4.0 * wave))
	m.head(Vector3(34.0 * k, 0, 0))
	for i in 2:
		var s: float = -1.0 if i == 0 else 1.0
		m.hand(i, body(Vector3(s * 0.11, 0.99, -0.385)), 1.0, 0.0, 1.0)
		m.curl(i, 0.95)
		var rest := Vector3(s * 0.05, 0.36, -0.30)
		if i == 1:
			rest = rest.lerp(Vector3(0.26, 0.13, 0.42), push)          # noga odpycha się od ziemi
		m.foot(i, body(rest.lerp(Vector3(s * 0.05, 0.98 + 0.10 * wave * s, 0.80), k)), lerpf(10.0, -70.0, k), 0.0, 1.0)


func view(seat: int) -> Transform3D:
	if riders[seat].fly:
		return chase(Vector3(1.4, 1.5, 3.4))
	return Transform3D(Basis.IDENTITY, Vector3(0.6, 2.35, 3.7)).looking_at(Vector3(0, 0.75, 0), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 62.0


func hint() -> String:
	if me >= 0 and riders[me].fly:
		return "[SPACE]: land on your feet, right before the ground!"
	return "alternate [A] [D]: speed up   [SPACE]: hold on!   [E]: get off"


func make_hud() -> Control:
	_hud = Board.new(self)
	return _hud


class Board extends MiniHud:
	func paint() -> void:
		var g := game as SpinToy
		if g.me < 0:
			return
		var mid := Vector2(size.x * 0.5, size.y - 150.0)
		if not g.riders[g.me].fly:
			cap("A", mid + Vector2(-70, 0), 74, Color("7fd36b"), g._foot == -1)
			cap("D", mid + Vector2(70, 0), 74, Color("7fd36b"), g._foot == 1)
			var r := Rect2(size.x * 0.5 - 260, size.y - 275, 520, 46)
			box("karta", r.grow(5.0))
			box("rowek", r.grow(-3.0), Color("dfcba2"))
			var k: float = g.grip[g.me]
			var shake: float = randf_range(-4, 4) if k < 0.35 else 0.0
			draw_rect(Rect2(r.position + Vector2(8 + shake, 8), Vector2((r.size.x - 16) * k, 30)), GREEN if k > 0.5 else (GOLD if k > 0.25 else RED))
			write("GRIP", r.get_center(), 24, INK, 0)
			if g.speed > SpinToy.LOOSE and k < 0.45:
				sticker("SPACE! HOLD ON!", Vector2(size.x * 0.5, size.y - 325), 38, RED, -1.5)
			var c := Vector2(size.x * 0.88, size.y * 0.42)
			dial(c, 128.0)
			var rpm: float = g.speed * 60.0 / TAU
			draw_arc(c, 88, PI * 0.8, PI * 2.2, 40, Color(INK, 0.14), 14, true)
			draw_arc(c, 88, PI * 0.8, PI * (0.8 + 1.4 * g.speed / SpinToy.TOP), 40, Color("f29a1c"), 14, true)
			write("%d" % roundi(rpm), c, 56, INK, 0)
			write("rpm", c + Vector2(0, 50), 21, SOFT, 0)
		var rec: String = PlayToy.best("karuzela", "rpm", 1.0, 0)
		if rec != "":
			record(rec)
