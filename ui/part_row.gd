class_name PartRow
extends Control
## Wiersz karty warsztatowej (ModShopMenu): zdjęcie kategorii albo próbka koloru, nazwa, a po prawej cena na metce, kłódka, ptaszek albo strzałka.
## Zaznaczony kładzie się na pomarańczowej etykiecie, która wystaje poza kartkę. Wysokość ustala menu: krótkie listy mają duże wiersze.

const INK := Color("2b1a10")
const SOFT := Color("7d6753")
const RED := Color("b3271c")

var label: String = ""
var note: String = ""                ## opis pod nazwą, tylko w dużych wierszach
var picture: Texture2D
var overlay: Texture2D               ## barwiona warstwa na zdjęciu (nasadka i etykieta sprayu); bez niej barwi się całe zdjęcie
var tint: Color = Color.WHITE        ## kolor tej warstwy
var swatch: Color = Color.TRANSPARENT ## próbka koloru zamiast zdjęcia
var wide: bool = false               ## szeroki obrazek (okleina)
var right: String = ""
var tag: Color = Color.TRANSPARENT   ## kolor metki z ceną; przezroczysty = sam tekst
var locked: bool = false
var installed: bool = false
var arrow: bool = false
var selected: bool = false
var _lit: float = 0.0

static var _plates: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _process(delta: float) -> void:
	var want: float = 1.0 if selected else 0.0
	if _lit != want:
		_lit = move_toward(_lit, want, delta * 9.0)
		queue_redraw()


static func _plate(color: Color) -> RenderBox:
	if not _plates.has(color):
		_plates[color] = RenderBox.make("etykieta", color)
	return _plates[color]


func _draw() -> void:
	var out: float = ease(_lit, 0.4)
	var h: float = size.y
	var mid: float = h * 0.5
	if _lit > 0.0:
		var back := Rect2(-12.0 * out, 2.0, size.x + 30.0 * out, h - 5.0)
		draw_set_transform(Vector2(0, mid), deg_to_rad(-0.35 * out))
		back.position.y -= mid
		draw_style_box(_plate(Color("ffb038")), back)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_line(Vector2(0, h - 0.5), Vector2(size.x, h - 0.5), Color("d8c6a2"), 1.5)
	var big: bool = h > 80.0
	var x: float = 10.0 * out
	var side: float = h * (1.10 if big else 1.18)
	if picture != null:
		var full: Vector2 = picture.get_size()
		var k: float = minf(side / full.y, side * (1.9 if wide else 1.35) / full.x) * (1.0 + 0.08 * _lit)
		var spot := Vector2(x + side * (0.80 if wide else 0.56) + 2.0, mid - 1.0)
		var dim: Color = Color(0.72, 0.68, 0.62, 0.75) if locked else Color.WHITE
		draw_texture_rect(picture, Rect2(spot - full * k * 0.5, full * k), false, dim if overlay != null else tint * dim)
		if overlay != null:
			draw_texture_rect(overlay, Rect2(spot - full * k * 0.5, full * k), false, tint * dim)
	if swatch.a > 0.0:
		var chip := Rect2(x + 10.0, mid - h * 0.30 - 1.0, 62.0, h * 0.60)
		draw_style_box(_plate(swatch.lightened(0.05)), chip)
		x += 88.0
	else:
		x += side * (1.62 if wide else 1.16) + 8.0 if picture != null else 12.0
	# Prawa strona najpierw, żeby nazwa wiedziała, ile ma miejsca.
	var end: float = size.x - 4.0 + 8.0 * out
	var bold: Font = UITheme.app_font(800, 0)
	var ink: Color = Color(INK, 0.55) if locked else INK
	if arrow:
		draw_string(bold, Vector2(end - 14.0, mid + 10.0), "›", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(INK, 0.55 + 0.45 * _lit))
		end -= 24.0
	if installed:
		draw_texture_rect(RenderBox.texture("ptaszek"), Rect2(end - 40.0, mid - 21.0, 44, 39), false)
		end -= 46.0
	if locked:
		var lock: Texture2D = RenderBox.texture("klodka")
		draw_texture_rect(lock, Rect2(end - 34.0, mid - 21.0, 40, 40), false)
		end -= 38.0
	if right != "":
		var fs: int = 19
		var w: float = bold.get_string_size(Lang.t(right), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		while w > size.x * 0.42 and fs > 13:
			fs -= 1
			w = bold.get_string_size(Lang.t(right), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if tag.a > 0.0:
			draw_style_box(_plate(tag), Rect2(end - w - 22.0, mid - 17.0, w + 22.0, 33.0))
			draw_string(bold, Vector2(end - w - 11.0, mid + 5.0), Lang.t(right), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
			end -= w + 32.0
		else:
			draw_string(UITheme.app_font(700, 0), Vector2(end - w - 2.0, mid + 6.0), Lang.t(right), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, 0.8) if selected else SOFT)
			end -= w + 14.0
	var room: float = maxf(end - x, 40.0)
	var px: int = 29 if big else (24 if h > 52.0 else 22)
	while px > 14 and bold.get_string_size(Lang.t(label), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	if big and note != "":
		draw_string(bold, Vector2(x, mid - 6.0), Lang.t(label), HORIZONTAL_ALIGNMENT_LEFT, room, px, ink)
		draw_multiline_string(UITheme.app_font(600, -4), Vector2(x + 1.0, mid + 15.0), Lang.t(BossNote.glue(note)), HORIZONTAL_ALIGNMENT_LEFT, room, 16, 2, Color(INK, 0.75) if selected else SOFT)
	else:
		draw_string(bold, Vector2(x, mid + px * 0.34), Lang.t(label), HORIZONTAL_ALIGNMENT_LEFT, room, px, ink)
