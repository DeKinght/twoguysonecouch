extends ComputerApp
## Aplikacja "Opinie": co klienci piszą o firmie po zleceniach (Company.reviews, najnowsze pierwsze).
## Po lewej ocena firmy (średnia ze wszystkich opinii), rozkład gwiazdek (klik = tylko takie opinie) i ile brakuje
## do zleceń VIP. Po prawej karty opinii (ReviewCard) w dwóch kolumnach. Wygląd wspólny z JobsApp.

const HEAD: Color = Color(0.42, 0.1, 0.15)
const SHOWN: int = 20
const SIDE_W: float = 430.0
const MOODS: Array[String] = ["All of them", "The good ones", "The bad ones"]      ## dobre = 4 i 5 gwiazdek
const GOOD: int = 4

var _avg: Label
var _count: Label
var _stars: ReviewCard.Stars
var _rows: Array[StarLine] = []      ## od 5 do 1 gwiazdki
var _vip: Label
var _vip_bar: ProgressBar
var _recent: Label
var _columns: Array[VBoxContainer] = []
var _scroll: ScrollContainer
var _empty: Control
var _empty_text: Label
var _only: int = 0                   ## pokazuj tylko opinie z tyloma gwiazdkami, 0 = wszystkie
var _mood: int = 0                   ## MOODS; wybrana liczba gwiazdek (_only) go zeruje
var _chips: Array[Button] = []
var _key: String = "-"


func build() -> void:
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.offset_top = HEAD_H * 0.5                       # pod paskiem: nie wystaje z jego zaokrąglonych rogów
	bg.add_theme_stylebox_override("panel", ComputerScreen.box(JobsApp.BG, 0, 0))
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 0)
	add_child(page)

	var head := header(page, HEAD, "Client Reviews")
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(space)
	for i in MOODS.size():
		var b := _chip(MOODS[i])
		b.pressed.connect(func() -> void: _filter(0, i))
		head.add_child(b)
		_chips.append(b)
	close_box(head)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	var pad := MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "top"]:
		pad.add_theme_constant_override("margin_" + side, 24)
	pad.add_child(body)
	page.add_child(pad)
	body.add_child(_build_side())

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	var inner := MarginContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("margin_left", 14)  # miejsce na cień kart
	inner.add_theme_constant_override("margin_right", 24)
	inner.add_theme_constant_override("margin_bottom", 24)
	_scroll.add_child(inner)
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 20)
	inner.add_child(two)
	for i in 2:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 20)
		two.add_child(col)
		_columns.append(col)
	var none := VBoxContainer.new()
	none.alignment = BoxContainer.ALIGNMENT_CENTER
	none.add_theme_constant_override("separation", 8)
	none.add_child(JobsApp._center("Nothing yet", 34, JobsApp.INK, true))
	_empty_text = JobsApp._center("", 20, JobsApp.GREY)
	none.add_child(_empty_text)
	inner.add_child(none)
	_empty = none
	refresh()


func _build_side() -> Control:
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = SIDE_W
	side.add_theme_constant_override("separation", 20)

	var card := JobsApp._panel(JobsApp.CARD, 24)
	side.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	card.add_child(ComputerScreen.padded(col, 28, 22))
	_avg = JobsApp._center("", 92, JobsApp.INK, true)
	col.add_child(_avg)
	_stars = ReviewCard.Stars.new()
	_stars.star = 40.0
	_stars.color = ReviewCard.GOLD
	_stars.empty = JobsApp.LINE
	_stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_stars)
	_count = JobsApp._center("", 19, JobsApp.GREY)
	col.add_child(_count)
	col.add_child(JobsApp._gap_y(8))
	for s in range(5, 0, -1):
		var row := StarLine.new()
		row.stars = s
		row.picked.connect(func() -> void:
			_filter(0 if _only == s else s, 0))
		col.add_child(row)
		_rows.append(row)

	var vip := JobsApp._panel(JobsApp.CARD, 24)
	side.add_child(vip)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	vip.add_child(ComputerScreen.padded(box, 28, 20))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	head.add_child(JobsApp.level_pill(JobBoard.Level.VIP, 17))
	head.add_child(JobsApp._text("Rating %s★ and up" % RivalCatalog.fmt(JobBoard.VIP_REP), 21, JobsApp.INK, true))
	_vip_bar = ProgressBar.new()
	_vip_bar.show_percentage = false
	_vip_bar.min_value = 1.0
	_vip_bar.max_value = JobBoard.VIP_REP
	_vip_bar.step = 0.01
	_vip_bar.custom_minimum_size.y = 18
	_vip_bar.add_theme_stylebox_override("background", ComputerScreen.box(JobsApp.LINE, 9, 0))
	_vip_bar.add_theme_stylebox_override("fill", ComputerScreen.box(JobsApp.LEVELS[JobBoard.Level.VIP], 9, 0))
	box.add_child(_vip_bar)
	_vip = JobsApp._wrap(JobsApp._text("", 18, JobsApp.GREY))
	box.add_child(_vip)
	_recent = JobsApp._wrap(JobsApp._text("", 18, JobsApp.GREY))
	box.add_child(_recent)
	return side


func _filter(stars: int, mood: int) -> void:
	_only = stars
	_mood = mood
	_key = "-"
	_scroll.scroll_vertical = 0
	refresh()


## Pigułka filtra na ciemnym pasku: wybrana jest jasna.
static func _chip(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", UITheme.app_font(800, -2))
	b.add_theme_font_size_override("font_size", 20)
	for state: Array in [["normal", Color(1, 1, 1, 0.1)], ["hover", Color(1, 1, 1, 0.2)], ["pressed", JobsApp.CARD], ["hover_pressed", JobsApp.CARD]]:
		var s := ComputerScreen.box(state[1], 18, 0)
		s.content_margin_left = 20
		s.content_margin_right = 20
		s.content_margin_top = 8
		s.content_margin_bottom = 8
		b.add_theme_stylebox_override(state[0], s)
	for c: String in ["font_color", "font_hover_color"]:
		b.add_theme_color_override(c, Color(1.0, 0.95, 0.86))
	for c: String in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, HEAD)
	return b


func refresh() -> void:
	if _columns.is_empty():
		return
	var key: String = "%d:%d:%d" % [Company.rank(), Company.review_total(),
			int((Company.reviews[0] as Dictionary).get("t", 0)) if not Company.reviews.is_empty() else 0]
	if key == _key:
		return
	_key = key

	var n: int = Company.review_total()
	var rep: float = Company.rating()
	_avg.text = RivalCatalog.fmt(rep)
	_stars.filled = rep
	_stars.queue_redraw()
	_count.text = "%d %s" % [n, ReviewCard.opinions_word(n)] if n > 0 else "That's what a new company starts with"
	for row: StarLine in _rows:
		row.show_state(int(Company.stars_hist[row.stars - 1]), n, _only == row.stars)
	_vip_bar.value = rep
	_vip.text = "The rating's fine, but VIPs also want a company of rank %d and up. You're at %d." % [ProgressCatalog.rank_for("rule:vip"), Company.rank()] if not Company.is_open("rule:vip") \
			else "VIP clients are already calling you." if rep >= JobBoard.VIP_REP \
			else fives_text(Company.fives_to(JobBoard.VIP_REP))
	_recent.text = _trend(rep)
	_recent.visible = _recent.text != ""

	for i in _chips.size():
		_chips[i].set_pressed_no_signal(i == _mood and _only == 0)
	for col: VBoxContainer in _columns:
		for c in col.get_children():
			col.remove_child(c)
			c.queue_free()
	var heights: Array[float] = [0.0, 0.0]
	var shown: int = 0
	for r: Dictionary in Company.reviews:
		var got: int = int(r.get("stars", 0))
		if _only > 0 and got != _only or _mood == 1 and got < GOOD or _mood == 2 and got >= GOOD:
			continue
		var i: int = 0 if heights[0] <= heights[1] else 1  # do krótszej kolumny
		var card := ReviewCard.new()
		card.review = r
		_columns[i].add_child(card)
		heights[i] += 210.0 + ceilf(String(r.get("text", "")).length() / 62.0) * 27.0
		shown += 1
		if shown >= SHOWN:
			break
	_empty.visible = shown == 0
	_empty_text.text = "Do your first job, the client's bound to have an opinion." if n == 0 \
			else "None of your recent clients gave you %d★." % _only if _only > 0 \
			else "No good ones lately. Try not dropping things." if _mood == 1 else "No bad ones. Suspicious, but nice."


static func fives_text(need: int) -> String:
	return "One 5★ review will do it." if need <= 1 else "You need %d more 5★ reviews." % need


## Czy ostatnie opinie są lepsze, czy gorsze od średniej.
func _trend(rep: float) -> String:
	if Company.reviews.size() < 6:
		return ""
	var sum: float = 0.0
	for i in 5:
		sum += int(Company.reviews[i].get("stars", 1))
	var last: float = sum / 5.0
	if absf(last - rep) < 0.15:
		return "Your last 5 reviews are holding steady."
	return "Your last 5 reviews average %s★, so it's going %s." % [RivalCatalog.fmt(last), "up" if last > rep else "down"]


## Wiersz rozkładu: ile gwiazdek, pasek, liczba opinii. Klik = pokaż tylko takie.
class StarLine extends PanelContainer:
	signal picked

	var stars: int = 5
	var _style: StyleBoxFlat
	var _bar: ProgressBar
	var _num: Label
	var _on: bool = false

	func _ready() -> void:
		_style = ComputerScreen.box(Color.TRANSPARENT, 12, 0)
		add_theme_stylebox_override("panel", _style)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		add_child(ComputerScreen.padded(row, 10, 5))
		var l := JobsApp._text("%d★" % stars, 20, JobsApp.INK, true)
		l.custom_minimum_size.x = 40
		row.add_child(l)
		_bar = ProgressBar.new()
		_bar.show_percentage = false
		_bar.custom_minimum_size.y = 16
		_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_bar.add_theme_stylebox_override("background", ComputerScreen.box(JobsApp.LINE, 8, 0))
		_bar.add_theme_stylebox_override("fill", ComputerScreen.box(ReviewCard.GOLD, 8, 0))
		row.add_child(_bar)
		_num = JobsApp._text("", 20, JobsApp.GREY, true)
		_num.custom_minimum_size.x = 34
		_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(_num)
		UITheme.ignore_mouse(self)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func() -> void: _tint(true))
		mouse_exited.connect(func() -> void: _tint(false))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and (_on or _bar.value > 0.0):
			picked.emit()

	func show_state(count: int, total: int, on: bool) -> void:
		_on = on
		_bar.max_value = maxi(total, 1)
		_bar.value = count
		_num.text = str(count)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if count > 0 or on else Control.CURSOR_ARROW
		_tint(false)

	func _tint(hover: bool) -> void:
		_style.bg_color = Color(0.98, 0.87, 0.66) if _on else (JobsApp.BG if hover and _bar.value > 0.0 else Color.TRANSPARENT)
