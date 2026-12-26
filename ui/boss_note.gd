class_name BossNote
extends PanelContainer
## Kartka od szefa: render papieru z odwiniętym rogiem, taśma, zdjęcie szefa na spinaczu i tytuł pisany odręcznie, zakreślony flamastrem.
## Wspólny wygląd zakładów (HudStunts) i przewodnika (HudGuide). Szerokość jest stała, treść dokłada się do `body`.
## Obrazki robi tools/ui/menu_render.py (notatka, tasma, szef, flamaster).

const LINE := Color("dccaa6")            ## linie na papierze
const SOFT := Color("7a6552")            ## dopiski
const INK := Color("2b1a10")
const DONE := Color("2a8a3e")
const PHOTO := Vector2(120, 142)         ## zdjęcie razem ze spinaczem i cieniem
const TITLE_SIZE: int = 42

var body: VBoxContainer
var title: Label
var side: HBoxContainer          ## prawa strona nagłówka
var width: float = 392.0         ## szerokość treści

var _paper: RenderBox = RenderBox.make("notatka")


func _init(caption: String = "") -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := StyleBoxEmpty.new()       # papier rysuje _draw
	pad.content_margin_left = 28.0
	pad.content_margin_right = 28.0
	pad.content_margin_top = 24.0
	pad.content_margin_bottom = 38.0
	add_theme_stylebox_override("panel", pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 58.0
	head.add_theme_constant_override("separation", 16)
	col.add_child(head)
	var spot := Control.new()             # zdjęcie wystaje za kartkę, tu tylko miejsce
	spot.custom_minimum_size = Vector2(66.0, 10.0)
	head.add_child(spot)
	title = Label.new()
	title.text = caption
	title.add_theme_font_override("font", hand_font())
	title.add_theme_font_size_override("font_size", TITLE_SIZE)
	title.add_theme_color_override("font_color", INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(title)
	side = HBoxContainer.new()
	side.add_theme_constant_override("separation", 4)
	head.add_child(side)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	col.add_child(body)
	var pic := TextureRect.new()
	pic.texture = RenderBox.texture("szef")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.size = PHOTO * 0.92
	pic.position = Vector2(-40, -56)
	pic.rotation_degrees = -5.0
	pic.pivot_offset = pic.size * 0.5
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spot.add_child(pic)


func _ready() -> void:
	body.custom_minimum_size.x = width
	resized.connect(queue_redraw)
	title.item_rect_changed.connect(queue_redraw)      # zakreślacz idzie za tytułem
	minimum_size_changed.connect(reset_size, CONNECT_DEFERRED)      # wysokość zawijanego tekstu znana jest dopiero po ułożeniu


static var _hand: Font = null


## Pismo szefa (to samo, co w notesie).
static func hand_font() -> Font:
	if _hand == null:
		var v := FontVariation.new()
		v.base_font = load(Notebook.FONT_PATH) as Font
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("weight"): 700}
		v.spacing_top = -6
		v.spacing_bottom = -6
		_hand = v
	return _hand


func _draw() -> void:
	draw_style_box(_paper, Rect2(Vector2.ZERO, size))
	# Zakreślacz pod tytułem.
	var at: Vector2 = get_global_transform().affine_inverse() * title.global_position
	var words: float = minf(hand_font().get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x, title.size.x)
	draw_texture_rect(RenderBox.texture("zakreslacz"), Rect2(at.x - 12.0, at.y + title.size.y * 0.5 - 2.0, words + 24.0, 27.0), false, Color(1, 1, 1, 0.85))
	# Taśma u góry.
	draw_set_transform(Vector2(size.x * 0.68, 1.0), deg_to_rad(3.5))
	draw_texture_rect(RenderBox.texture("tasma"), Rect2(-60.0, -24.0, 120.0, 47.0), false)
	draw_set_transform(Vector2.ZERO)


func text(line: String, font_size: int = 21, color: Color = INK, into: Control = null, weight: int = 700) -> Label:
	var l := Label.new()
	l.text = line
	l.add_theme_font_override("font", UITheme.app_font(weight, -4))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(into if into != null else body).add_child(l)
	return l


static var _short: RegEx = null


## Krótkie słowa (i, w, na, do...) i liczby trzymają się następnego wyrazu, żeby nie wisiały na końcu wiersza.
static func glue(line: String) -> String:
	if _short == null:
		_short = RegEx.create_from_string("(?<![\\p{L}\\d])(\\p{L}{1,2}|\\d+) (?=\\S)")
	return _short.sub(line, "$1\u00a0", true)


## Cienka linia między punktami.
func rule() -> void:
	var r := ColorRect.new()
	r.color = LINE
	r.custom_minimum_size.y = 2.0
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(r)


## Karteczka z kwotą: barwiony render.
static func tag(line: String, color: Color, font_size: int = 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", RenderBox.make("etykieta", color, 11.0, 1.0))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = line
	l.add_theme_font_override("font", UITheme.app_font(800, -2))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", INK)
	p.add_child(l)
	return p


## Naklejka z kwotą w stylu HUD-a (telefon).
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


## Kratka narysowana długopisem, a w niej ptaszek flamastrem, który wychodzi poza ramkę.
class Check extends Control:
	var on: bool = false

	func _init(done: bool = false) -> void:
		on = done
		custom_minimum_size = Vector2(32, 32)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_texture_rect(RenderBox.texture("kratka"), Rect2(-2, -1, 34, 34), false)
		if on:
			draw_texture_rect(RenderBox.texture("ptaszek"), Rect2(-1, -10, 48, 42), false)


## Pasek z równych odcinków (telefon): ile z ilu; `live` = odcinek, nad którym właśnie trwa praca.
class Steps extends Control:
	const PARTS: int = 16
	var now: int = 0
	var of: int = 3
	var live: bool = false
	var color: Color = UITheme.HUD_GREEN

	func _init(done: int, all: int, busy: bool = false, tint: Color = UITheme.HUD_GREEN) -> void:
		custom_minimum_size = Vector2(all * 16.0 if all <= PARTS else 60.0, 12.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		color = tint
		put(done, all, busy)

	func put(done: int, all: int, busy: bool = false) -> void:
		now = done
		of = maxi(all, 1)
		live = busy
		queue_redraw()

	func _draw() -> void:
		var empty := Color("e4d8c0")
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(4)
		if of > PARTS:                                   # za dużo na odcinki: jeden ciągły pasek
			box.bg_color = empty
			draw_style_box(box, Rect2(0.0, 2.0, size.x, size.y - 4.0))
			if now > 0:
				box.bg_color = color
				draw_style_box(box, Rect2(0.0, 2.0, maxf(size.x * minf(float(now) / of, 1.0), 8.0), size.y - 4.0))
			return
		var w: float = (size.x - 5.0 * (of - 1)) / of
		for i in of:
			box.bg_color = color if i < now else (UITheme.HUD_YELLOW if live and i == now else empty)
			draw_style_box(box, Rect2(i * (w + 5.0), 2.0, w, size.y - 4.0))
