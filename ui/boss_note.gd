class_name BossNote
extends PanelContainer
## Kartka od szefa: gładki papier z grubym obrysem, zagięty róg, taśma, okrągłe zdjęcie szefa i tytuł pisany odręcznie.
## Wspólny wygląd zakładów (HudStunts) i przewodnika (HudGuide). Szerokość jest stała, treść dokłada się do `body`.

const PAPER := Color("fffaf0")
const LINE := Color("e9dcc0")            ## linie na papierze
const SOFT := Color("6f6779")            ## dopiski
const MARKER := Color("ffc861")          ## zakreślacz pod tytułem
const DONE := Color("2a8a3e")
const FACE: float = 62.0
const FOLD: float = 26.0
const SHADOW: float = 6.0

var body: VBoxContainer
var title: Label
var side: HBoxContainer          ## prawa strona nagłówka
var width: float = 392.0         ## szerokość treści

var _spot: Control


func _init(caption: String = "") -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxEmpty.new()       # papier rysuje _draw (ścięty róg)
	box.content_margin_left = 24.0
	box.content_margin_right = 24.0
	box.content_margin_top = 16.0
	box.content_margin_bottom = 26.0
	add_theme_stylebox_override("panel", box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 46.0
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	_spot = Control.new()                 # zdjęcie rysuje się w _draw, tu tylko miejsce
	_spot.custom_minimum_size = Vector2(FACE - 6.0, 10.0)
	head.add_child(_spot)
	title = Label.new()
	title.text = caption
	title.add_theme_font_override("font", hand_font())
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", UITheme.INK)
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
	pic.texture = load("res://assets/ui/telefon/szef.svg")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.size = Vector2(FACE, FACE) + Vector2(12, 12)
	pic.position = Vector2(-14, -24)
	pic.rotation_degrees = -4.0
	pic.pivot_offset = pic.size * 0.5
	_spot.add_child(pic)


func _ready() -> void:
	body.custom_minimum_size.x = width
	resized.connect(queue_redraw)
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


## Obrys kartki: trzy zaokrąglone rogi, a prawy dolny ścięty pod zagięcie.
func _sheet(drop: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var r: float = 12.0
	var w := Rect2(2.0, 2.0 + drop, size.x - 4.0, size.y - 4.0 - SHADOW)
	for k: Array in [[w.position + Vector2(r, r), PI], [Vector2(w.end.x - r, w.position.y + r), PI * 1.5]]:
		for i in 7:
			pts.append(k[0] + Vector2.from_angle(k[1] + PI * 0.5 * i / 6.0) * r)
	pts.append(Vector2(w.end.x, w.end.y - FOLD))
	pts.append(Vector2(w.end.x - FOLD, w.end.y))
	for i in 7:
		pts.append(Vector2(w.position.x + r, w.end.y - r) + Vector2.from_angle(PI * 0.5 + PI * 0.5 * i / 6.0) * r)
	return pts


func _outline(pts: PackedVector2Array, width_: float) -> void:
	var line: PackedVector2Array = pts.duplicate()
	line.append(pts[0])
	line.append(pts[1])
	draw_polyline(line, UITheme.INK, width_, true)


func _draw() -> void:
	var drop: PackedVector2Array = _sheet(SHADOW)
	draw_colored_polygon(drop, UITheme.INK)
	_outline(drop, 4.0)
	var sheet: PackedVector2Array = _sheet(0.0)
	draw_colored_polygon(sheet, PAPER)
	_outline(sheet, 4.0)
	# Zagięcie: trójkąt odwinięty do środka.
	var c := Vector2(size.x - 2.0, size.y - 2.0 - SHADOW)
	var flap := PackedVector2Array([c + Vector2(0, -FOLD), c + Vector2(-FOLD, -FOLD), c + Vector2(-FOLD, 0)])
	draw_colored_polygon(flap, Color("f0dfba"))
	draw_polyline(PackedVector2Array([flap[0], flap[1], flap[2], flap[0]]), UITheme.INK, 3.0, true)
	# Zakreślacz pod tytułem: jedno pociągnięcie, trochę krzywe.
	var at: Vector2 = get_global_transform().affine_inverse() * title.global_position
	var words: float = minf(hand_font().get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x, title.size.x)
	var y: float = at.y + title.size.y * 0.5 + 6.0
	draw_colored_polygon(PackedVector2Array([Vector2(at.x - 4, y + 2), Vector2(at.x + words + 6, y - 2), Vector2(at.x + words + 3, y + 11), Vector2(at.x - 1, y + 14)]), Color(MARKER, 0.75))
	# Taśma u góry.
	draw_set_transform(Vector2(size.x * 0.66, 2.0), deg_to_rad(3.0))
	draw_rect(Rect2(-40, -13, 80, 24), Color(UITheme.TAPE, 0.94))
	for x: float in [-40.0, 40.0]:
		draw_line(Vector2(x, -13), Vector2(x, 11), Color(UITheme.INK, 0.30), 2.0)
	draw_set_transform(Vector2.ZERO)


func text(line: String, font_size: int = 21, color: Color = UITheme.INK, into: Control = null, weight: int = 700) -> Label:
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
		s.set_border_width_all(3)
		s.set_corner_radius_all(7)
		draw_style_box(s, Rect2(2, 2, 26, 26))
		if on:
			var tick := PackedVector2Array([Vector2(8, 15), Vector2(14, 21), Vector2(28, 3)])
			draw_polyline(tick, UITheme.INK, 10.0, true)
			for p: Vector2 in tick:
				draw_circle(p, 5.0, UITheme.INK)
			draw_polyline(tick, Color.WHITE, 5.0, true)
			for p: Vector2 in tick:
				draw_circle(p, 2.5, Color.WHITE)


## Pasek z równych odcinków: ile z ilu; `live` = odcinek, nad którym właśnie trwa praca.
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
