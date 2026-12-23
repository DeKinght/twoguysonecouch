class_name BossNote
extends PanelContainer
## Kartka od szefa: papier z grubym obrysem, pomarańczowy nagłówek z jego portretem i taśma u góry.
## Wspólny wygląd zakładów (HudStunts) i przewodnika (HudGuide). Treść dokłada się do `body`.

const PAPER := Color("fff6e2")
const BAND := Color("f5a83a")
const HEAD: float = 66.0

var body: VBoxContainer
var title: Label
var side: HBoxContainer          ## prawa strona nagłówka
var width: float = 408.0


func _init(caption: String = "") -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", CartoonBox.make(PAPER, 18, 5, 8.0, 18.0, 10.0))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = HEAD - 12.0
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	var spot := Control.new()       # portret wystaje ponad kartkę
	spot.custom_minimum_size = Vector2(74, 10)
	head.add_child(spot)
	var pic := TextureRect.new()
	pic.texture = load("res://assets/ui/telefon/szef.svg")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.size = Vector2(88, 88)
	pic.position = Vector2(-12, -34)
	pic.rotation_degrees = -5.0
	pic.pivot_offset = pic.size * 0.5
	spot.add_child(pic)
	title = Label.new()
	title.text = caption
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", UITheme.INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(title)
	side = HBoxContainer.new()
	side.add_theme_constant_override("separation", 4)
	head.add_child(side)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	col.add_child(body)


func _ready() -> void:
	body.custom_minimum_size.x = width


func _draw() -> void:
	var band := StyleBoxFlat.new()
	band.bg_color = BAND
	band.corner_radius_top_left = 13
	band.corner_radius_top_right = 13
	draw_style_box(band, Rect2(5, 5, size.x - 10, HEAD - 5))
	draw_line(Vector2(5, HEAD), Vector2(size.x - 5, HEAD), UITheme.INK, 5.0)
	draw_line(Vector2(112, 13), Vector2(size.x - 24, 13), Color(1, 1, 1, 0.35), 4.0, true)
	draw_set_transform(Vector2(size.x * 0.62, -2.0), deg_to_rad(4.0))
	draw_rect(Rect2(-42, -13, 84, 26), Color(UITheme.TAPE, 0.88))
	draw_rect(Rect2(-42, -13, 84, 26), Color(UITheme.INK, 0.25), false, 2.0)
	draw_set_transform(Vector2.ZERO)


func text(line: String, font_size: int = 21, color: Color = UITheme.INK, into: Control = null) -> Label:
	var l := Label.new()
	l.text = line
	l.add_theme_font_override("font", UITheme.app_font(800, -3))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(into if into != null else body).add_child(l)
	return l


## Naklejka z kwotą.
static func chip(line: String, color: Color, font_size: int = 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", CartoonBox.make(color, 10, 3, 3.0, 9.0, 0.0))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = line
	l.add_theme_font_override("font", UITheme.app_font(800, -2))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", UITheme.INK)
	p.add_child(l)
	return p


## Kratka z ptaszkiem, który wychodzi poza ramkę.
class Check extends Control:
	var on: bool = false

	func _init(done: bool = false) -> void:
		on = done
		custom_minimum_size = Vector2(30, 30)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := StyleBoxFlat.new()
		s.bg_color = UITheme.HUD_GREEN if on else Color.WHITE
		s.border_color = UITheme.INK
		s.set_border_width_all(4)
		s.set_corner_radius_all(8)
		draw_style_box(s, Rect2(1, 1, 28, 28))
		if on:
			var tick := PackedVector2Array([Vector2(8, 15), Vector2(14, 22), Vector2(29, 1)])
			draw_polyline(tick, UITheme.INK, 11.0, true)
			for p: Vector2 in tick:
				draw_circle(p, 5.5, UITheme.INK)
			draw_polyline(tick, Color.WHITE, 5.0, true)
			for p: Vector2 in tick:
				draw_circle(p, 2.5, Color.WHITE)


## Kropki postępu: ile z ilu.
class Pips extends Control:
	var now: int = 0
	var of: int = 3
	var color: Color = UITheme.HUD_GREEN

	func _init(done: int, all: int, tint: Color = UITheme.HUD_GREEN) -> void:
		now = done
		of = all
		color = tint
		custom_minimum_size = Vector2(all * 19.0, 18.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in of:
			var c := Vector2(9.5 + i * 19.0, 9.0)
			draw_circle(c, 8.5, UITheme.INK)
			draw_circle(c, 5.5, color if i < now else Color.WHITE)
