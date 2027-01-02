class_name MiniHud
extends Control
## Kontrolka minigierki na HUD-zie: przerysowuje się co klatkę i ma klocki do kart, metek, kartek i klawiszy.
## Wygląd jak reszta gry: papier i metki z renderów (RenderBox), napisy atramentem. Napis poza kartą idzie na metkę (sticker).

var game: MiniGame
var flash: String = ""            ## duży napis, który wyskakuje i znika
var _flash_t: float = 9.0
var _flash_color: Color = UITheme.HUD_YELLOW

const PAPER := Color("fff6e2")
const GOLD := Color("ffbe45")
const GREEN := Color("7cc86f")
const RED := Color("e2574c")
const INK := Color("2b1a10")
const SOFT := Color("7a6552")


func _init(p_game: MiniGame) -> void:
	game = p_game
	add_to_group("mini_huds")
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_flash_t += delta
	queue_redraw()


func pop(text: String, color: Color = UITheme.HUD_YELLOW) -> void:
	if Couch.split() and not Couch.who in [Couch.ONE, Couch.TWO]:       # coś stało się w grze: widzą to obaj, jeśli obaj grają
		for h: MiniHud in get_tree().get_nodes_in_group("mini_huds"):
			if h.game == game:
				h._pop(text, color)
		return
	_pop(text, color)


func _pop(text: String, color: Color) -> void:
	flash = text
	_flash_color = color
	_flash_t = 0.0


func _draw() -> void:
	Couch.as_owner(self, _paint_all)      # rysowanie jest odkładane na koniec klatki


func _paint_all() -> void:
	paint()
	if _flash_t < 1.8 and flash != "":      # duży napis: naklejka, która wskakuje i znika
		var k: float = 1.0 + 0.4 * exp(-_flash_t * 9.0) * cos(_flash_t * 22.0)
		sticker(flash, Vector2(size.x * 0.5, size.y * 0.23 - _flash_t * 12.0), 62, _flash_color, -2.5, k, 1.0 - smoothstep(1.4, 1.8, _flash_t))


## Do nadpisania zamiast _draw.
func paint() -> void:
	pass


## Render rozciągnięty na prostokąt (etykieta, karta, klawisz, notatka).
func box(kind: String, r: Rect2, tint: Color = PAPER, press: float = 0.0) -> void:
	draw_style_box(RenderBox.make(kind, tint, 0.0, 0.0, press), r)


## Napis na metce, ze środkiem w `at` (RenderBox.sticker).
func sticker(text: String, at: Vector2, px: int, color: Color = PAPER, turn: float = 0.0, k: float = 1.0, alpha: float = 1.0) -> void:
	RenderBox.sticker(self, text, at, px, color, turn, k, alpha)


## Kartka przyklejona taśmą, z odręcznym tytułem na zakreślaczu.
func note(r: Rect2, title: String) -> void:
	box("notatka", r, Color.WHITE)
	draw_set_transform(Vector2(r.position.x + r.size.x * 0.72, r.position.y + 1), deg_to_rad(3.5))
	draw_texture_rect(RenderBox.texture("tasma"), Rect2(-60, -24, 120, 47), false)
	draw_set_transform(Vector2.ZERO)
	var hand: Font = BossNote.hand_font()
	var px: int = 40
	while hand.get_string_size(Lang.t(title), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > r.size.x - 56 and px > 24:
		px -= 2
	var wide: float = hand.get_string_size(Lang.t(title), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_texture_rect(RenderBox.texture("zakreslacz"), Rect2(r.position + Vector2(14, 40), Vector2(wide + 24, 26)), false, Color(1, 1, 1, 0.85))
	draw_string(hand, r.position + Vector2(26, 58), Lang.t(title), HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)


## Napis: side -1 = od lewej, 0 = na środku, 1 = do prawej; `at` leży w połowie wysokości liter.
func write(text: String, at: Vector2, px: int, color: Color = INK, side: int = -1, weight: int = 800) -> float:
	var font: Font = font_of(weight)
	var w: float = font.get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2(at.x - w * 0.5 * float(side + 1), at.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5), Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
	return w


static var _fonts: Dictionary = {}

static func font_of(weight: int) -> Font:
	if not _fonts.has(weight):
		_fonts[weight] = UITheme.hud_font(weight)
	return _fonts[weight]


## Kolorowy klawisz z literą; down = wciśnięty.
func cap(text: String, center: Vector2, w: float, face: Color, down: bool = false) -> void:
	var button: String = Couch.pad(self).game_cap(text) if Couch.pad(self).active else ""
	var r := Rect2(center.x - w * 0.5, center.y - w * 0.5, w, w)
	if down:
		draw_circle(center, w * 0.78, Color(face.lightened(0.4), 0.45), true, -1.0, true)
	if button != "":
		PadCap.paint(self, button, center, w / 42.0, float(down))
		return
	box("klawisz", r, face.lightened(0.35) if down else face.lerp(PAPER, 0.18), 4.0 if down else 0.0)
	write(text, r.get_center() + Vector2(0, 1.0 if down else -3.0), roundi(w * 0.5), INK, 0)


## Pasek w rowku, wypełniony do `part`.
func bar(r: Rect2, part: float, color: Color) -> void:
	box("rowek", r.grow(4.0), Color("dfcba2"))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(part, 0.0, 1.0), r.size.y)), color)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(part, 0.0, 1.0), r.size.y * 0.3)), Color(1, 1, 1, 0.28))


## Pionowy znacznik na pasku: czerwony klocek z jasną kreską.
func marker(at: Vector2, h: float) -> void:
	box("klawisz", Rect2(at.x - 11, at.y - h * 0.5, 22, h), RED)
	draw_line(at - Vector2(0, h * 0.5 - 9), at + Vector2(0, h * 0.5 - 13), PAPER, 3.0, true)


## Metka z rekordem w lewym górnym rogu.
func record(text: String) -> void:
	sticker(text, Vector2(40 + (font_of(800).get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 28) * 0.5, 68), 28)


## Okrągła tarcza w chromowanym ringu (ta sama, co prędkościomierz); r = promień całości.
func dial(at: Vector2, r: float) -> void:
	var side: float = 284.0 * r / 126.0
	draw_texture_rect(RenderBox.texture("zegar"), Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)


func stars(at: Vector2, n: int, of: int, px: float) -> void:
	for i in of:
		var c := at + Vector2(i * px * 1.25, 0)
		var pts := PackedVector2Array()
		for k in 11:
			var a: float = -PI / 2 + TAU * k / 10.0
			pts.append(c + Vector2(cos(a), sin(a)) * px * (0.62 if k % 2 == 0 else 0.27))
		var color: Color = Color("f29a1c") if i < n else Color("dccaa6")
		draw_colored_polygon(pts.slice(0, 10), color)
		draw_polyline(pts, color, 1.5, true)
