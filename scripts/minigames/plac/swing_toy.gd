class_name SwingToy
extends PlayToy
## Huśtawka: W, gdy leci w przód, S, gdy wraca - w dobrym rytmie buja się coraz wyżej. SPACJA = skok na odległość, a druga SPACJA
## tuż przed ziemią = telemark (+50 cm za styl). Kto przegnie, robi obrót przez drążek: łańcuch się nawija i huśtawka robi się krótsza.
## Rekord w centymetrach, mierzony od drążka. Kumpel z boku może popchnąć (E).

const BAR: float = 2.25
const LONG: float = 1.77              ## [m] drążek - ławka
const SEAT_X: Array[float] = [-0.75, 0.75]
const HIP: float = 0.47               ## [m] biodra siedzącego nad jego "stopami"
const PULL: float = 11.5
const DRAG: float = 0.045
const PUMP: float = 1.05
const JUMP_MAX: float = 8.0            ## [m/s] najmocniejsze wybicie
const STYLE: int = 50
const TURNS_MAX: int = 3
const LINES: Array[String] = ["The mailman jumps farther.", "Nice. For a wardrobe.", "Your knees are already calling in sick.", "The Olympic judge stood up!", "That's close to the neighborhood record!"]

class Seat:
	var a: float = 0.0                ## wychylenie, + = w przód (-Z)
	var w: float = 0.0
	var turns: int = 0                ## obroty przez drążek (nawinięty łańcuch)
	var long: float = LONG
	var node: Node3D

var chairs: Array[Seat] = []
var _side: float = 0.0
var _hud: MiniHud:
	set(v): own_set(&"_hud", v)
	get: return own_get(&"_hud", null)


func _init() -> void:
	super(2)


func _ready() -> void:
	super()
	for i in 2:
		var c := Seat.new()
		c.node = _model("hustawka_lawka")
		c.a = [0.05, -0.12][i]
		chairs.append(c)
		MiniSeat.make(self, Vector3(SEAT_X[i], 0.75, 0), Vector3(0.62, 1.4, 0.6), i)
	var body := StaticBody3D.new()        # sama rama: między nogami się przechodzi
	body.collision_mask = 0
	for x: float in [-1.6, 1.6]:
		for z: float in [-1.0, 1.0]:
			var leg := CollisionShape3D.new()
			var rod := CapsuleShape3D.new()
			rod.radius = 0.055
			rod.height = 2.4
			leg.shape = rod
			leg.transform = Transform3D(Basis(Vector3.RIGHT, -z * atan2(0.75, BAR)), Vector3(x, BAR * 0.5, z * 0.375))
			body.add_child(leg)
	var bar := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.4, 0.1, 0.1)
	bar.shape = box
	bar.position.y = BAR
	body.add_child(bar)
	add_child(body)
	coast(0.0)


func _model(id: String) -> Node3D:
	var path: String = CityDecorCatalog.path(id)
	var n: Node3D = (load(path) as PackedScene).instantiate()
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.material_override = CityDecorCatalog.material(path)
		m.visibility_range_end = 85.0
	add_child(n)
	return n


func seat_text(seat: int) -> String:
	return "Push: %s" % who(seat) if seats[seat] != 0 else "Get on the swing"


func push_text(seat: int) -> String:
	return seat_text(seat)


func pushed(seat: int, dir: float) -> void:
	var c: Seat = chairs[seat]
	c.w += (signf(c.w) if absf(c.w) > 0.5 else dir) * 0.75


func ride(seat: int) -> Transform3D:
	var c: Seat = chairs[seat]
	return Transform3D(Basis(Vector3.RIGHT, c.a), Vector3(SEAT_X[seat], BAR, 0)) * Transform3D(Basis.IDENTITY, Vector3(0, -c.long - HIP + 0.02, 0.02))


func joined(seat: int, p: Player) -> void:
	super(seat, p)
	var c: Seat = chairs[seat]
	c.w = 0.0
	c.turns = 0
	_side = 0.0


func left(seat: int) -> void:
	super(seat)
	chairs[seat].turns = 0


func press(code: int) -> void:
	if code == KEY_SPACE:
		_jump()


func coast(delta: float) -> void:
	for i in 2:
		var c: Seat = chairs[i]
		var mine: bool = local(i) and not riders[i].fly
		var before: float = c.w
		var acc: float = -PULL / c.long * sin(c.a) - DRAG * c.w * (1.0 if seats[i] != 0 and not riders[i].fly else 9.0)
		if mine:
			var push: Array[float] = [0.0]
			Couch.as_peer(seats[i], func() -> void: push[0] = held().y * PUMP if _in_t > ENTER_TIME else 0.0)
			acc += push[0]
		c.w = clampf(c.w + acc * delta, -9.0, 9.0)
		c.a += c.w * delta
		c.long = move_toward(c.long, LONG - 0.24 * c.turns, delta * 1.2)
		if absf(c.a) > PI:
			c.a = wrapf(c.a, -PI, PI)
			if mine:
				Couch.as_peer(seats[i], _over.bind(c))
		if seats[i] != 0 and signf(before) != signf(c.w) and absf(c.a) > 0.15:
			sound("skrzyp_1" if c.a > 0.0 else "skrzyp_2", Vector3(SEAT_X[i], BAR, 0), -14.0 + minf(absf(c.a) * 7.0, 9.0), randf_range(0.94, 1.06))
		c.node.transform = Transform3D(Basis(Vector3.RIGHT, c.a) * Basis.from_scale(Vector3(1.0, c.long / LONG, 1.0)), Vector3(SEAT_X[i], BAR, 0))


func _over(c: Seat) -> void:
	c.turns += 1
	sound("syrena", Vector3(0, BAR, 0), -10.0)
	if c.turns > TURNS_MAX:
		say("End of the chain! The bar says enough.", "CartoonRed")
		_jump()
		return
	_hud.pop("OVER THE BAR!" if c.turns == 1 else "OVER THE BAR ×%d!" % c.turns, Color("ff8a3d"))


func _jump() -> void:
	var c: Seat = chairs[me]
	if _in_t < 0.6:
		return
	var v: Vector3 = Vector3(0, sin(c.a), -cos(c.a)) * clampf(c.w * c.long * 1.35, -JUMP_MAX, JUMP_MAX)
	v.y = maxf(v.y, 0.0) + 1.9
	fling(global_basis * v)


func landed(at: Vector3, stood: bool) -> void:
	var p: Vector3 = to_local(at)
	var cm: int = roundi(Vector2(clampf(absf(p.x) - 1.0, 0.0, 9.0), p.z).length() * 100.0) + (STYLE if stood else 0)
	if stood:
		sound("brawa", p, -8.0)
	report("hustawka", cm)
	var n: int = clampi(cm / 170, 0, LINES.size() - 1)
	say("%s m%s  %s" % [number(cm / 100.0, 2), " (stuck the landing!)" if stood else "", LINES[n]], "CartoonGreen" if stood else "CartoonYellow")


func pack(seat: int) -> Array:
	var c: Seat = chairs[seat]
	return [c.a, c.w, c.turns]


func unpack(seat: int, data: Array) -> void:
	var c: Seat = chairs[seat]
	if data.size() != 3:
		return
	c.a = lerp_angle(c.a, float(data[0]), 0.5)
	c.w = clampf(float(data[1]), -9.0, 9.0)
	c.turns = clampi(int(data[2]), 0, TURNS_MAX)


func sit(m: WorkerMotion, _t: float, seat: int) -> void:
	var c: Seat = chairs[seat]
	var go: float = clampf(c.w / 2.5, -1.0, 1.0)       # w przód: nogi prosto i odchyla się; w tył: nogi pod siebie
	for i in 2:
		var s: float = -1.0 if i == 0 else 1.0
		m.hand(i, body(Vector3(s * 0.235, 1.02, -0.03)), 1.0, 0.0, 1.0)
		m.curl(i, 0.95)
		m.elbow_out(i, 0.6)
		m.foot(i, body(Vector3(s * 0.02, 0.27 + 0.13 * go, -0.30 - 0.05 * go)), 12.0 + 26.0 * go, 0.0, 1.0)
	m.pelvis(Vector3(5.0 + 7.0 * go, 0, 0))
	m.chest(Vector3(4.0 + 15.0 * go, 0, 0))
	m.head(Vector3(-8.0 - 14.0 * go, 0, 0))


func view(seat: int) -> Transform3D:
	if riders[seat].fly:
		return chase(Vector3(3.2 * signf(SEAT_X[seat]), 0.7, -1.2))
	var s: float = signf(SEAT_X[seat])
	return Transform3D(Basis.IDENTITY, Vector3(s * 3.5, 1.45, -2.9)).looking_at(Vector3(SEAT_X[seat] * 0.6, 1.25, -0.1), Vector3.UP)


func view_fov(_seat: int) -> float:
	return 68.0


func hint() -> String:
	if me >= 0 and riders[me].fly:
		return "[SPACE]: stick the landing, right before the ground!"
	return "[W]: forward   [S]: back   [SPACE]: jump   [E]: get off"


func make_hud() -> Control:
	_hud = Board.new(self)
	return _hud


class Board extends MiniHud:
	func paint() -> void:
		var g := game as SwingToy
		if g.me < 0:
			return
		var c: SwingToy.Seat = g.chairs[g.me]
		var mid := Vector2(size.x * 0.5, size.y - 150.0)
		if not g.riders[g.me].fly:
			var go: bool = c.w > 0.0                    # podpowiada rytm
			var turn: bool = absf(c.w) < 0.5 and absf(c.a) < 0.1
			cap("S", mid + Vector2(-70, 0), 74, Color("ffb35c"), not go and not turn)
			cap("W", mid + Vector2(70, 0), 74, Color("7fd36b"), go or turn)
			var pivot := Vector2(size.x * 0.88, size.y * 0.40)      # wychylenie
			box("karta", Rect2(pivot - Vector2(166, 44), Vector2(332, 290)))
			draw_arc(pivot, 150, PI * 0.5 - 1.05, PI * 0.5 + 1.05, 40, Color("dccaa6"), 8, true)
			var tip: Vector2 = pivot + Vector2(sin(c.a), cos(c.a)) * 150.0
			draw_line(pivot, tip, SOFT, 6, true)
			draw_texture_rect(RenderBox.texture("suwak"), Rect2(tip - Vector2(34, 36), Vector2(68, 68)), false)
			draw_circle(pivot, 9, INK, true, -1.0, true)
			write("%d°" % roundi(absf(rad_to_deg(c.a))), pivot + Vector2(0, 212), 34, INK, 0)
		var rec: String = PlayToy.best("hustawka", "m", 100.0, 2)
		if rec != "":
			record(rec)
