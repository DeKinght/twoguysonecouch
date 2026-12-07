class_name MoodFace
extends Control
## Buźka nastroju klienta (0-100): kolor od czerwieni do zieleni, brwi i usta z nastroju.
## Rysowana (bez tekstur), w stylu naklejek z HUD - gruby ciemny kontur.

const OUTLINE: Color = Color(0.13, 0.1, 0.12)
const ANGRY: Color = Color(0.9, 0.25, 0.2)
const MEH: Color = Color(1.0, 0.78, 0.25)
const HAPPY: Color = Color(0.45, 0.82, 0.35)

var mood: float = 70.0:
	set(v):
		if not is_equal_approx(v, mood):
			mood = v
			queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(34, 34)


static func color_for(m: float) -> Color:
	var t: float = clampf(m / 100.0, 0.0, 1.0)
	return ANGRY.lerp(MEH, t * 2.0) if t < 0.5 else MEH.lerp(HAPPY, (t - 0.5) * 2.0)


func _draw() -> void:
	var r: float = minf(size.x, size.y) * 0.5 - 2.0
	var c: Vector2 = size * 0.5
	var t: float = clampf(mood / 100.0, 0.0, 1.0)
	var w: float = maxf(2.0, r * 0.16)
	draw_circle(c, r + w * 0.5, OUTLINE)
	draw_circle(c, r - w * 0.5, color_for(mood))
	# Oczy.
	var eye_y: float = c.y - r * 0.18
	var eye_dx: float = r * 0.36
	for s: float in [-1.0, 1.0]:
		draw_circle(Vector2(c.x + s * eye_dx, eye_y), r * 0.12, OUTLINE)
		# Brwi: zły - ściągnięte do środka, w dół.
		var anger: float = clampf((0.45 - t) / 0.45, 0.0, 1.0)
		if anger > 0.05:
			var inner := Vector2(c.x + s * eye_dx * 0.45, eye_y - r * (0.24 - 0.1 * anger))
			var outer := Vector2(c.x + s * eye_dx * 1.45, eye_y - r * (0.36 + 0.06 * anger))
			draw_line(inner, outer, OUTLINE, w * 0.9, true)
	# Usta: łuk od smutku (t=0) do uśmiechu (t=1).
	var curve: float = (t - 0.45) * 2.0  # -0,9 .. 1,1
	var pts := PackedVector2Array()
	var mouth_w: float = r * 0.5
	var mouth_y: float = c.y + r * 0.38
	for i in 9:
		var u: float = i / 8.0 * 2.0 - 1.0
		pts.append(Vector2(c.x + u * mouth_w, mouth_y + (1.0 - u * u) * r * 0.28 * curve - r * 0.08 * curve))
	draw_polyline(pts, OUTLINE, w, true)
