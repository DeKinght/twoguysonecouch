class_name RankBadge
extends Control
## Odznaka z numerem: tarcza rangi (metal i gwiazdki rosną razem z firmą, ostatnia ma koronę) albo medal za miejsce w rankingu.
## Obrazki bez numerów: tools/ui/odznaki.py.

const ART: String = "res://assets/ui/odznaki/%s.svg"
const CREAM := Color("fff6e2")
const PALE := Color("8f7f64")               ## numer na odznace, której jeszcze nie ma

var number: int = 1
var on: bool = true
var place: bool = false                     ## medal zamiast tarczy
var _pic: Texture2D


static func make(no: int, side: float, earned: bool = true, medal: bool = false) -> RankBadge:
	var b := RankBadge.new()
	b.number = no
	b.on = earned
	b.place = medal
	b.custom_minimum_size = Vector2(side, side)
	return b


func _init() -> void:
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	var side: float = minf(size.x, size.y)
	var file: String
	if place:
		file = "medal_%s" % (str(number) if number <= 3 else "dalej")
	else:
		file = "ranga_%s" % (str(clampi(number, 1, ProgressCatalog.MAX_RANK)) if on else "potem")
	_pic = load(ART % file) as Texture2D      # trzymana, bo samo narysowanie nie utrzymuje tekstury
	draw_texture_rect(_pic, Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side)), false)
	var font: Font = UITheme.app_font(800, 0)
	var px: int = roundi(side * ((0.40 if place else 0.46) if number < 10 else 0.36))
	var pale: bool = not on or place and number > 3
	var mid: float = size.y * 0.5 + side * (0.11 if place else -0.07 if on else -0.02)      # środek pola, nie całego obrazka
	var at := Vector2(0, mid + (font.get_ascent(px) - font.get_descent(px)) * 0.5 - px * 0.05)
	if not pale:
		draw_string_outline(font, at, str(number), HORIZONTAL_ALIGNMENT_CENTER, size.x, px, maxi(roundi(side * 0.11), 3), UITheme.INK)
	draw_string(font, at, str(number), HORIZONTAL_ALIGNMENT_CENTER, size.x, px, PALE if pale else CREAM)
