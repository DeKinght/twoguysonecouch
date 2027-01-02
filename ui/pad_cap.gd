class_name PadCap
## Przycisk pada PS4 rysowany w podpowiedziach: ciemne kółko z kolorowym znakiem, spust, gałka albo krzyżak z zaznaczonym ramieniem.

const DARK := Color("2f3038")
const EDGE := Color("fff4dc")
const INKS: Dictionary = {Pad.CROSS: Color("8ab8f5"), Pad.CIRCLE: Color("ff7a70"), Pad.SQUARE: Color("f39ad6"), Pad.TRIANGLE: Color("5fdcb0")}
const ARMS: Dictionary = {Pad.UP: [Vector2.UP], Pad.DOWN: [Vector2.DOWN], Pad.LEFT: [Vector2.LEFT], Pad.RIGHT: [Vector2.RIGHT], Pad.UP + Pad.DOWN: [Vector2.UP, Vector2.DOWN]}


static func width(mark: String) -> float:
	if INKS.has(mark) or ARMS.has(mark) or mark in [Pad.STICK_L, Pad.STICK_R]:
		return 36.0
	return 42.0 if mark.length() == 2 else _font().get_string_size(Lang.t(mark), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 24.0


static func _font() -> Font:
	return UITheme.hud_font(800)


## k = wielkość (1 = jak KeyCap), down 0..1 = wciśnięty.
static func paint(on: CanvasItem, mark: String, at: Vector2, k: float = 1.0, down: float = 0.0) -> void:
	var r: float = 17.0 * k * (1.0 - 0.07 * down)
	var body: Color = DARK.lerp(Color("5a5c6b"), down)
	if INKS.has(mark):
		_disc(on, at, r, body, k)
		var ink: Color = (INKS[mark] as Color).lightened(0.25 * down)
		var t: float = 3.2 * k
		var s: float = r * 0.42
		match mark:
			Pad.CROSS:
				on.draw_line(at - Vector2(s, s), at + Vector2(s, s), ink, t, true)
				on.draw_line(at - Vector2(s, -s), at + Vector2(s, -s), ink, t, true)
			Pad.CIRCLE:
				on.draw_arc(at, r * 0.50, 0.0, TAU, 32, ink, t, true)
			Pad.SQUARE:
				on.draw_rect(Rect2(at - Vector2(s, s), Vector2(s, s) * 2.0), ink, false, t, true)
			Pad.TRIANGLE:
				var tip: Vector2 = at + Vector2(0, -r * 0.55)
				var a: Vector2 = at + Vector2(r * 0.52, r * 0.34)
				var b: Vector2 = at + Vector2(-r * 0.52, r * 0.34)
				var mid: Vector2 = (tip + a) * 0.5                       # od środka boku, żeby wszystkie rogi były domknięte
				on.draw_polyline([mid, a, b, tip, mid], ink, t, true)
		return
	if ARMS.has(mark):
		var w: float = r * 0.38
		for pad: Array in [[2.4 * k, EDGE], [0.0, body]]:
			var g: float = pad[0]
			on.draw_rect(Rect2(at - Vector2(w + g, r + g), Vector2(w + g, r + g) * 2.0), pad[1])
			on.draw_rect(Rect2(at - Vector2(r + g, w + g), Vector2(r + g, w + g) * 2.0), pad[1])
		for way: Vector2 in ARMS[mark]:
			var side: Vector2 = way.orthogonal()
			var a: Vector2 = at + way * w * 1.15 - side * w
			on.draw_rect(Rect2(a, Vector2.ZERO).expand(at + way * r + side * w), Color("ff9d2e"))
		return
	if mark in [Pad.STICK_L, Pad.STICK_R]:
		_disc(on, at, r, body, k)
		on.draw_arc(at, r * 0.76, 0.0, TAU, 32, Color(EDGE, 0.35), 1.6 * k, true)
		_write(on, "L" if mark == Pad.STICK_L else "R", at, roundi(18 * k))
		return
	var size := Vector2(width(mark), 30.0) * k * Vector2(1.0, 1.0 - 0.07 * down)
	var style := StyleBoxFlat.new()
	style.bg_color = body
	style.border_color = EDGE
	style.set_border_width_all(roundi(2.0 * k))
	style.set_corner_radius_all(roundi(9.0 * k))
	style.anti_aliasing = true
	on.draw_style_box(style, Rect2(at - size * 0.5, size))
	_write(on, Lang.t(mark), at, roundi((18 if mark.length() == 2 else 16) * k))


static func _disc(on: CanvasItem, at: Vector2, r: float, body: Color, k: float) -> void:
	on.draw_circle(at, r + 1.0 * k, EDGE, true, -1.0, true)
	on.draw_circle(at, r - 1.2 * k, body, true, -1.0, true)


static func _write(on: CanvasItem, text: String, at: Vector2, size: int) -> void:
	var w: float = _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	on.draw_string(_font(), at + Vector2(-w * 0.5, size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, EDGE)
