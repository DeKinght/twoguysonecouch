class_name KeyCap
extends Control
## Klawisz na HUD-zie: gruby obrys, boczna ścianka i połysk; przyciski myszy to rysunek myszy z zaznaczonym
## przyciskiem. Z podaną akcją wciska się razem z prawdziwym klawiszem.

const FACE := Color("ffd23f")
const SIDE := Color("d9921c")
const CREAM := Color("fff6e2")
const PRESS: float = 4.0
const MOUSE: Array[String] = ["LPM", "PPM", "ŚPM", "mysz", "kółko"]

var text: String = "":
	set(v):
		if v != text or custom_minimum_size == Vector2.ZERO:
			text = v
			_fit()
var action: String = ""
var paper: bool = false              ## na kartkach: klawisz i myszka z renderów (RenderBox)
var _down: float = 0.0


static func make(key: String, input_action: String = "") -> KeyCap:
	var k := KeyCap.new()
	k.text = key
	k.action = input_action
	k.set_process(input_action != "")
	return k


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _fit() -> void:
	var w: float = 30.0
	if text == "mysz":
		w = 46.0
	elif not text in MOUSE:
		w = maxf(36.0, UITheme.hud_font(800).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x + 20.0)
	custom_minimum_size = Vector2(w, 40.0)
	queue_redraw()


func _font_size() -> int:
	return 20 if text.length() <= 2 else 17


func _process(delta: float) -> void:
	var want: float = 1.0 if InputMap.has_action(action) and Input.is_action_pressed(action) else 0.0
	if want != _down:
		_down = move_toward(_down, want, delta * 14.0)
		queue_redraw()


func _draw() -> void:
	if paper:
		_draw_render()
		return
	if text in MOUSE:
		_draw_mouse()
		return
	var ink: Color = UITheme.INK
	var dip: float = _down * PRESS
	_box(Rect2(0, dip, size.x, size.y - dip), ink, 11)
	_box(Rect2(3, 3 + dip, size.x - 6, size.y - 6 - dip), SIDE, 8)
	var face := Rect2(3, 3 + dip, size.x - 6, size.y - 6 - PRESS - 1.0)
	_box(face, FACE.lerp(Color.WHITE, _down * 0.35), 8)
	draw_line(face.position + Vector2(7, 4), face.position + Vector2(minf(face.size.x * 0.5, 20.0), 4), Color(1, 1, 1, 0.75), 3.0, true)
	var font: Font = UITheme.hud_font(800)
	var fs: int = _font_size()
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2((size.x - w) * 0.5, face.get_center().y + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


func _draw_render() -> void:
	if text in MOUSE:
		var picture: Texture2D = RenderBox.texture("mysz_" + {"LPM": "lpm", "PPM": "ppm", "mysz": "ruch"}.get(text, "spm"))
		var full: Vector2 = picture.get_size() * RenderBox.SCALE
		draw_texture_rect(picture, Rect2((size - full) * 0.5, full), false)
		return
	draw_style_box(RenderBox.make("klawisz", Color("fff4dc")), Rect2(0, 2, size.x, size.y - 4.0))
	var font: Font = UITheme.hud_font(800)
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x
	draw_string(font, Vector2((size.x - w) * 0.5, size.y * 0.5 - 3.0 + _font_size() * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size(), UITheme.MENU_INK)


func _draw_mouse() -> void:
	var ink: Color = UITheme.INK
	var r := Rect2((size.x - 28.0) * 0.5, 1.0, 28.0, 38.0)
	_box(r, ink, 14)
	_box(r.grow(-3.0), CREAM, 11)
	var mid: float = r.position.x + 14.0
	var split: float = r.position.y + 18.0
	var lit: Color = FACE.lerp(Color.WHITE, _down * 0.4)
	if text == "LPM" or text == "PPM":
		var left: bool = text == "LPM"
		var s := StyleBoxFlat.new()
		s.bg_color = lit
		if left:
			s.corner_radius_top_left = 11
		else:
			s.corner_radius_top_right = 11
		draw_style_box(s, Rect2(r.position.x + 3.0 if left else mid, r.position.y + 3.0, 11.0, 15.0))
	draw_line(Vector2(mid, r.position.y + 3.0), Vector2(mid, split), ink, 3.0)
	draw_line(Vector2(r.position.x + 3.0, split), Vector2(r.end.x - 3.0, split), ink, 3.0)
	if text == "ŚPM" or text == "kółko":
		_box(Rect2(mid - 5.0, r.position.y + 5.0, 10.0, 14.0), ink, 5)
		_box(Rect2(mid - 2.5, r.position.y + 7.5, 5.0, 9.0), lit, 3)
	elif text == "mysz":
		for side: float in [-1.0, 1.0]:
			var tip := Vector2(mid + side * 22.0, r.get_center().y)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-side * 6.0, -6.0), tip + Vector2(-side * 6.0, 6.0)]), ink)


func _box(r: Rect2, color: Color, radius: int) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	draw_style_box(s, r)
