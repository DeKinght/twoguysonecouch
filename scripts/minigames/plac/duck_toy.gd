class_name DuckToy
extends PlayToy
## Rodeo na kaczce: sprężyna wierzga coraz mocniej, WSAD łapie równowagę (strony jak na ekranie). Kto wychyli się za daleko, leci dziobem w piach.
## Rekord = czas w dziesiątych sekundy. Kaczka to rzecz z GardenProps (rysuje ją jej instancja, wygięta jak na sprężynie), więc
## dalej można ją podnieść albo wybić autem - także razem z jeźdźcem.

const SIT_Y: float = 0.79             ## wierzch siodła
const HIP: float = 0.47
const LIMIT: float = 1.0
const LINES: Array[String] = ["The duck didn't even break a sweat.", "Duck, one. You, zero.", "The duck's starting to respect you.", "A backyard cowboy!", "The duck wants your autograph."]

var lean := Vector2.ZERO              ## wychylenie: x = prawo, y = przód; 1 = spada
var hop: float = 0.0                  ## ugięcie sprężyny
var time: float = -1.0                ## [s] ile już siedzi (-1 = jeszcze nie ruszyła)
var _v := Vector2.ZERO
var _buck := Vector2.ZERO
var _next: float = 0.0
var _hop_t: float = 9.0
var _hud: MiniHud


func _ready() -> void:
	super()
	MiniSeat.make(self, Vector3(0, 0.6, 0.05), Vector3(0.62, 1.2, 1.05))


func exit_r() -> float:
	return 0.95


func comment() -> String:
	return "kaczka"


func seat_text(_seat: int) -> String:
	if gone():
		return ""
	return "Shake the duck" if seats[0] != 0 else "Saddle up the duck"


func push_text(seat: int) -> String:
	return seat_text(seat)


func pushed(_seat: int, _dir: float) -> void:
	_v += Vector2.from_angle(randf() * TAU) * 1.5
	quack(false)


func quack(big: bool) -> void:
	sound("kwak_dlugi" if big else "kwak_%d" % randi_range(1, 3), Vector3(0, 1.0, 0.4), -1.0 if big else -5.0, randf_range(0.92, 1.12))


## Wygięcie całej kaczki: podstawa stoi, im wyżej, tym dalej w bok.
func bend() -> Transform3D:
	var up: float = 1.0 - 0.13 * exp(-_hop_t * 5.0) * cos(_hop_t * 24.0)
	return Transform3D(Basis(Vector3.RIGHT, Vector3(-lean.x * 0.52, up, lean.y * 0.52), Vector3.BACK), Vector3.ZERO)


## Kaczka patrzy w +Z, jeździec razem z nią.
func ride(_seat: int) -> Transform3D:
	var seat: Vector3 = bend() * Vector3(0, SIT_Y, -0.10)
	var tilt := Basis(Vector3.RIGHT, lean.y * 0.50) * Basis(Vector3.BACK, lean.x * 0.50)
	return Transform3D(tilt * Basis(Vector3.UP, PI), seat) * Transform3D(Basis.IDENTITY, Vector3(0, -HIP, 0))


func joined(seat: int, p: Player) -> void:
	super(seat, p)
	lean = Vector2.ZERO
	_v = Vector2.ZERO
	_buck = Vector2.ZERO
	_next = 1.0
	time = -1.0
	quack(false)


func step(delta: float) -> void:
	if time < 0.0:
		time = 0.0
	time += delta
	var hard: float = 1.0 + time * 0.085 + pow(time / 24.0, 2.0)
	_next -= delta
	if _next <= 0.0:                       # wierzgnięcie
		_next = randf_range(0.55, 1.05) / (0.75 + hard * 0.25)
		_buck = Vector2.from_angle(randf() * TAU) * randf_range(0.8, 1.25) * hard * 2.1
		tell(&"_rpc_buck", [])
	_buck = _buck.lerp(Vector2.ZERO, 1.0 - exp(-4.5 * delta))
	var keys: Vector2 = -held().limit_length(1.0)      # kamera patrzy z przodu: D = w prawo na ekranie
	_v += (lean * 3.0 * hard + _buck + keys * (5.4 + hard * 0.8) - _v * 1.9) * delta
	lean += _v * delta
	if lean.length() >= LIMIT:
		_throw()


@rpc("any_peer", "call_local", "reliable")
func _rpc_buck() -> void:
	_hop_t = 0.0
	sound("sprezyna", Vector3(0, 0.3, 0), -9.0, randf_range(0.85, 1.2))
	if randf() < 0.45:
		quack(false)


func _throw() -> void:
	var dir: Vector3 = global_basis * Vector3(-lean.x, 0, lean.y).normalized()
	tell(&"_rpc_scream", [])
	fling(dir * (3.0 + minf(time * 0.06, 2.0)) + Vector3.UP * 4.1)


@rpc("any_peer", "call_local", "reliable")
func _rpc_scream() -> void:
	quack(true)
	_hop_t = 0.0


func landed(_at: Vector3, stood: bool) -> void:
	_score(stood)


func left(seat: int) -> void:
	var peer: int = riders[seat].peer
	var walked: bool = peer != 0 and Net.mine(peer) and not riders[seat].fly
	super(seat)
	if walked and time > 1.0:
		Couch.as_peer(peer, _score.bind(false))


func _score(stood: bool) -> void:
	if time < 0.0:
		return
	var tenths: int = roundi(time * 10.0)
	time = -1.0
	report("kaczka", tenths)
	say("%s s  %s" % [number(tenths / 10.0, 1), "You dismount like a pro!" if stood else LINES[clampi(tenths / 80, 0, LINES.size() - 1)]], "CartoonGreen" if stood else "CartoonYellow")


func coast(delta: float) -> void:
	_hop_t += delta
	if seats[0] == 0 or riders[0].fly:       # sama się uspokaja
		_v += (-lean * 160.0 - _v * 5.0) * minf(delta, 0.02)
		lean += _v * minf(delta, 0.02)
	elif me < 0:
		lean = (lean + _v * delta).limit_length(1.1)
	if not gone() and props != null and slot >= 0:
		props.pose(slot, bend())


func pack(_seat: int) -> Array:
	return [lean, _v, time]


func unpack(_seat: int, data: Array) -> void:
	if data.size() != 3 or not data[0] is Vector2 or not data[1] is Vector2:
		return
	lean = lean.lerp((data[0] as Vector2).limit_length(1.1), 0.6)
	_v = (data[1] as Vector2).limit_length(8.0)
	time = float(data[2])


func sit(m: WorkerMotion, t: float, _seat: int) -> void:
	var bump: float = exp(-_hop_t * 5.0) * cos(_hop_t * 24.0)
	var free: float = smoothstep(0.35, 0.85, lean.length())        # przy dużym wychyleniu jedna ręka macha jak na rodeo
	m.hips(body(Vector3(0, 0.05 * bump, 0)))
	m.pelvis(Vector3(-4.0, 0, 0))
	m.chest(Vector3(-6.0 + 24.0 * lean.y, 0, 22.0 * lean.x))
	m.head(Vector3(10.0 * bump - 10.0 * lean.y, 0, -14.0 * lean.x))
	m.hand(0, body(Vector3(-0.235, 0.54, -0.20)), 1.0, 0.0, 1.0)
	m.curl(0, 0.95)
	var wave := Vector3(0.46 + 0.10 * sin(t * 11.0), 1.42 + 0.06 * cos(t * 9.0), 0.02 + 0.10 * cos(t * 11.0))
	m.hand(1, body(Vector3(0.235, 0.54, -0.20).lerp(wave, free)), 1.0, 0.0, 1.0 - free)
	m.curl(1, lerpf(0.95, 0.15, free))
	for i in 2:
		var s: float = -1.0 if i == 0 else 1.0
		m.foot(i, body(Vector3(s * 0.13, 0.11 + 0.05 * bump, -0.22)), 8.0, s * -18.0, 1.0)


func view(seat: int) -> Transform3D:
	if riders[seat].fly:
		return chase(Vector3(1.0, 1.0, 3.2))
	return Transform3D(Basis.IDENTITY, Vector3(1.0, 1.25, 2.75)).looking_at(Vector3(0, 1.0, 0.0), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 58.0


func hint() -> String:
	if me >= 0 and riders[me].fly:
		return "[SPACE]: land on your feet, right before the ground!"
	if Couch.pad().active:
		return "[Ⓛ]: keep your balance   [E]: get off"
	return "[W] [S] [A] [D]: keep your balance   [E]: get off"


func make_hud() -> Control:
	_hud = Board.new(self)
	return _hud


class Board extends MiniHud:
	func paint() -> void:
		var g := game as DuckToy
		if g.me < 0:
			return
		if not g.riders[g.me].fly:
			var c := Vector2(size.x * 0.86, size.y * 0.5)
			dial(c, 146.0)
			draw_circle(c, 128, Color("f0907f"), true, -1.0, true)
			draw_circle(c, 92, Color("ffd07a"), true, -1.0, true)
			draw_circle(c, 48, GREEN, true, -1.0, true)
			var at: Vector2 = c + Vector2(-g.lean.x, g.lean.y) * 128.0
			draw_circle(at + Vector2(1, 4), 19, Color(INK, 0.35), true, -1.0, true)
			draw_circle(at, 19, Color("ffcf33"), true, -1.0, true)                # łebek kaczki
			draw_circle(at + Vector2(-5, -4), 3, UITheme.INK)
			draw_circle(at + Vector2(5, -4), 3, UITheme.INK)
			draw_rect(Rect2(at + Vector2(-7, 2), Vector2(14, 6)), Color("ff6a3d"))
			sticker("%s s" % PlayToy.number(maxf(g.time, 0.0), 1), c - Vector2(0, 208), 56)
		var rec: String = PlayToy.best("kaczka", "s", 10.0, 1)
		if rec != "":
			record(rec)
