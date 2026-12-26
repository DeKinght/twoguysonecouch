class_name MiniHud
extends Control
## Kontrolka minigierki na HUD-zie: przerysowuje się co klatkę i ma klocki do kart, napisów i klawiszy.

var game: MiniGame
var flash: String = ""            ## duży napis, który wyskakuje i znika
var _flash_t: float = 9.0
var _flash_color: Color = UITheme.HUD_YELLOW

const DARK := Color("2a2633")
const CREAM := Color("fff6e2")


func _init(p_game: MiniGame) -> void:
	game = p_game
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_flash_t += delta
	queue_redraw()


func pop(text: String, color: Color = UITheme.HUD_YELLOW) -> void:
	flash = text
	_flash_color = color
	_flash_t = 0.0


func _draw() -> void:
	paint()
	if _flash_t < 1.8 and flash != "":
		var k: float = 1.0 + 0.5 * exp(-_flash_t * 9.0) * cos(_flash_t * 22.0)
		var a: float = 1.0 - smoothstep(1.3, 1.8, _flash_t)
		write(flash, Vector2(size.x * 0.5, size.y * 0.23 - _flash_t * 14.0), roundi(74.0 * k), Color(_flash_color, a), 0, 16)


## Do nadpisania zamiast _draw.
func paint() -> void:
	pass


func card(r: Rect2, color: Color = DARK, radius: int = 16, line: int = 4) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.set_border_width_all(line)
	box.border_color = UITheme.INK
	box.anti_aliasing_size = 0.8
	draw_style_box(box, Rect2(r.position + Vector2(0, 5), r.size))
	draw_style_box(box, r)


## Napis: side -1 = od lewej, 0 = na środku, 1 = do prawej; `at` leży w połowie wysokości liter.
func write(text: String, at: Vector2, px: int, color: Color = Color.WHITE, side: int = -1, outline: int = 0, weight: int = 800) -> float:
	var font: Font = font_of(weight)
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := Vector2(at.x - w * 0.5 * float(side + 1), at.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5)
	if outline > 0:
		draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, outline, Color(UITheme.INK, color.a))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
	return w


static var _fonts: Dictionary = {}

static func font_of(weight: int) -> Font:
	if not _fonts.has(weight):
		_fonts[weight] = UITheme.hud_font(weight)
	return _fonts[weight]


## Klawisz z literą; down = wciśnięty.
func cap(text: String, center: Vector2, w: float, face: Color, down: bool = false) -> void:
	var r := Rect2(center.x - w * 0.5, center.y - w * 0.5 + (5.0 if down else 0.0), w, w)
	if not down:
		card(Rect2(r.position + Vector2(0, 3), r.size), face.darkened(0.35), 12)
	card(r, face.lightened(0.25) if down else face, 12)
	write(text, r.get_center(), roundi(w * 0.5), UITheme.INK, 0)


func stars(at: Vector2, n: int, of: int, px: float) -> void:
	for i in of:
		var c := at + Vector2(i * px * 1.25, 0)
		var pts := PackedVector2Array()
		for k in 10:
			var a: float = -PI / 2 + TAU * k / 10.0
			pts.append(c + Vector2(cos(a), sin(a)) * px * (0.62 if k % 2 == 0 else 0.27))
		draw_colored_polygon(pts, UITheme.HUD_YELLOW if i < n else Color(1, 1, 1, 0.22))
