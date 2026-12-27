class_name SlideToy
extends PlayToy
## Zjeżdżalnia dla dzieci, a dupa dorosła: postać wchodzi drabinką, siada i co kawałek się klinuje. A i D na zmianę = wiercenie się.
## Rekord w dziesiątych sekundy od góry do piachu (mniej = lepiej).

const LADDER := [Vector3(0, 0.0, -2.22), Vector3(0, 1.42, -1.42), Vector3(0, 1.42, -0.80)]
const CHUTE := [Vector3(0, 1.42, -0.62), Vector3(0, 1.20, -0.20), Vector3(0, 0.45, 0.95), Vector3(0, 0.25, 1.35), Vector3(0, 0.22, 1.72)]
const CLIMB_TIME: float = 1.5
const HIP: float = 0.45
const WIGGLES: int = 7
const LINES: Array[String] = ["Dupa jak z masła!", "Prawie jak na basenie.", "Zjeżdżalnia była ciasna. Tak, zjeżdżalnia.", "Straż pożarna już jechała."]

var s: float = 0.0                    ## [m] droga po rynnie
var climb: float = 0.0                ## 0..1 wejście
var v: float = 0.0
var stuck: int = 0                    ## ile razy jeszcze się powiercić
var time: float = 0.0
var _stops: Array[float] = []
var _last: int = 0
var _wig: float = 0.0
var _long: float = 0.0
var _hud: MiniHud


func _ready() -> void:
	super()
	for i in CHUTE.size() - 1:
		_long += (CHUTE[i] as Vector3).distance_to(CHUTE[i + 1])
	MiniSeat.make(self, Vector3(0, 1.0, -1.3), Vector3(1.0, 2.1, 1.7))
	MiniSeat.make(self, Vector3(0, 0.6, 0.7), Vector3(0.75, 1.2, 2.3))
	var body := StaticBody3D.new()
	body.collision_mask = 0
	for box: Array in [[Vector3(0, 1.28, -0.97), Vector3(0.84, 2.56, 0.9), 0.0], [Vector3(0, 0.4, -1.67), Vector3(0.62, 0.8, 0.5), 0.0],
			[Vector3(0, 0.72, 0.4), Vector3(0.62, 0.16, 1.95), atan2(0.97, 1.55)], [Vector3(0, 0.14, 1.5), Vector3(0.62, 0.28, 0.45), 0.0]]:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box[1]
		cs.shape = shape
		cs.transform = Transform3D(Basis(Vector3.RIGHT, float(box[2])), box[0])
		body.add_child(cs)
	add_child(body)


func comment() -> String:
	return "zjezdzalnia"


func seat_text(_seat: int) -> String:
	return "Poczekaj, zjeżdża %s" % who(0) if playing() else "Zjedź na dupie"


func _at(x: float) -> Array:
	for i in CHUTE.size() - 1:
		var a: Vector3 = CHUTE[i]
		var b: Vector3 = CHUTE[i + 1]
		var d: float = a.distance_to(b)
		if x <= d or i == CHUTE.size() - 2:
			return [a.lerp(b, clampf(x / d, 0.0, 1.0)), (b - a) / d]
		x -= d
	return [CHUTE[0], Vector3.BACK]


func ride(_seat: int) -> Transform3D:
	if climb < 1.0:
		var u: float = climb * 1.35
		var p: Vector3 = (LADDER[0] as Vector3).lerp(LADDER[1], u) if u < 1.0 else (LADDER[1] as Vector3).lerp(LADDER[2], (u - 1.0) / 0.35)
		return Transform3D(Basis(Vector3.UP, PI), p)
	var here: Array = _at(s)
	var dir: Vector3 = here[1]
	var tilt: float = atan2(-dir.y, dir.z)
	var b := Basis(Vector3.RIGHT, tilt * 0.75) * Basis(Vector3.BACK, sin(_wig * 24.0) * 0.16 * clampf(_wig * 4.0, 0.0, 1.0)) * Basis(Vector3.UP, PI)
	return Transform3D(b, here[0]) * Transform3D(Basis.IDENTITY, Vector3(0, -HIP + 0.12, 0))


func joined(seat: int, p: Player) -> void:
	super(seat, p)
	s = 0.0
	climb = 0.0
	v = 0.0
	stuck = 0
	time = 0.0
	_last = 0
	_stops = [randf_range(0.35, 0.8), randf_range(1.15, 1.75)]


func step(delta: float) -> void:
	if climb < 1.0:
		climb = minf(climb + delta / CLIMB_TIME, 1.0)
		return
	time += delta
	if stuck > 0:
		return
	var dir: Vector3 = _at(s)[1]
	v = minf(v + (-dir.y * 9.0 + 0.8) * delta, 5.5)
	s += v * delta
	if not _stops.is_empty() and s >= _stops[0]:
		_stops.pop_front()
		stuck = WIGGLES
		v = 0.0
		_last = 0
		_hud.pop("ZAKLINOWANY!", Color("ff6a4d"))
		tell(&"_rpc_rub", [])
	elif s >= _long:
		var t: Transform3D = global_transform
		fling(t.basis * Vector3(0, 2.3, 2.6 + v * 0.45))


func press(code: int) -> void:
	if climb < 1.0 or stuck <= 0 or not code in [KEY_A, KEY_D]:
		return
	var side: int = -1 if code == KEY_A else 1
	if side == _last:
		return
	_last = side
	stuck -= 1
	s += 0.02
	tell(&"_rpc_rub", [])
	if stuck == 0:
		v = 1.6


@rpc("any_peer", "call_local", "reliable")
func _rpc_rub() -> void:
	_wig = 0.28
	sound("tylek", _at(s)[0], -3.0, randf_range(0.85, 1.2))


func coast(delta: float) -> void:
	_wig = maxf(_wig - delta, 0.0)


func landed(_at_pos: Vector3, stood: bool) -> void:
	var tenths: int = maxi(roundi(time * 10.0), 1)
	report("zjezdzalnia", tenths, true)
	say("%s s  %s" % [number(tenths / 10.0, 1), "I jeszcze na nogach!" if stood else LINES[clampi((tenths - 30) / 14, 0, LINES.size() - 1)]], "CartoonGreen" if stood else "CartoonYellow")


func pack(_seat: int) -> Array:
	return [climb, s, stuck]


func unpack(_seat: int, data: Array) -> void:
	if data.size() != 3:
		return
	climb = clampf(float(data[0]), 0.0, 1.0)
	s = lerpf(s, clampf(float(data[1]), 0.0, _long), 0.6)
	stuck = int(data[2])


func sit(m: WorkerMotion, t: float, _seat: int) -> void:
	if climb < 1.0:                     # po drabince
		var ph: float = climb * 5.0 * PI
		for i in 2:
			var side: float = -1.0 if i == 0 else 1.0
			var up: float = 0.5 + 0.5 * sin(ph + PI * i)
			m.hand(i, body(Vector3(side * 0.25, 0.85 + 0.28 * up, -0.34)), 1.0, 0.0, 1.0)
			m.curl(i, 0.9)
			m.foot(i, body(Vector3(side * 0.02, 0.05 + 0.24 * (1.0 - up), -0.16)), 6.0, 0.0, 1.0)
		m.chest(Vector3(-10.0, 0, 5.0 * sin(ph)))
		return
	var jam: float = 1.0 if stuck > 0 else 0.0
	m.pelvis(Vector3(8.0, 0, 0))
	m.chest(Vector3(6.0 - 20.0 * jam, 14.0 * sin(t * 3.0) * jam, 0))
	m.head(Vector3(-6.0 + 14.0 * jam, 22.0 * sin(t * 3.0) * jam, 0))
	for i in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var high := Vector3(side * 0.42, 1.44 + 0.05 * sin(t * 17.0 + i), -0.05)           # jazda: ręce w górę
		m.hand(i, body(high.lerp(Vector3(side * 0.32, 0.53, -0.06), jam)), 1.0, 0.0, jam)
		m.curl(i, lerpf(0.1, 0.85, jam))
		m.foot(i, body(Vector3(side * 0.03, 0.34 + 0.06 * jam * sin(t * 13.0 + PI * i), -0.34)), 24.0, 0.0, 1.0)


func view(seat: int) -> Transform3D:
	if riders[seat].fly:
		return chase(Vector3(2.4, 0.9, 1.6))
	return Transform3D(Basis.IDENTITY, Vector3(3.1, 1.9, 2.6)).looking_at(Vector3(0, 0.95, 0.1), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 60.0


func hint() -> String:
	if me >= 0 and riders[me].fly:
		return "[SPACJA]: lądowanie na nogach tuż przed ziemią!"
	return "[A] [D] na zmianę: wierć się, gdy utkniesz   [E]: zejdź"


func make_hud() -> Control:
	_hud = Board.new(self)
	return _hud


class Board extends MiniHud:
	func paint() -> void:
		var g := game as SlideToy
		if g.me < 0:
			return
		if g.climb >= 1.0:
			write("%s s" % PlayToy.number(g.time, 1), Vector2(size.x * 0.86, size.y * 0.4), 64, Color.WHITE, 0, 14)
		if g.stuck > 0:
			var mid := Vector2(size.x * 0.5, size.y - 170.0)
			cap("A", mid + Vector2(-70, 0), 84, Color("ffb35c"), g._last == -1)
			cap("D", mid + Vector2(70, 0), 84, Color("ffb35c"), g._last == 1)
			var r := Rect2(mid.x - 200, mid.y - 100, 400, 34)
			card(r)
			draw_rect(Rect2(r.position + Vector2(7, 7), Vector2((r.size.x - 14) * (1.0 - float(g.stuck) / SlideToy.WIGGLES), 20)), Color("5fd068"))
		var rec: String = PlayToy.best("zjezdzalnia", "s", 10.0, 1)
		if rec != "":
			card(Rect2(40, 40, 60 + font_of(800).get_string_size(rec, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x, 56))
			write(rec, Vector2(70, 68), 26, UITheme.HUD_YELLOW)
