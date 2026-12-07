extends ComputerApp
## Aplikacja "Opinie": co klienci piszą o firmie po zleceniach (Company.reviews, najnowsze
## pierwsze). Nagłówek: średnia ocena firmy (Company.reputation - ostatnie opinie), liczba opinii
## i rozkład gwiazdek. Niżej karty opinii (ReviewCard) z selfie klientów, w dwóch kolumnach.

const BG: Color = Color(0.12, 0.1, 0.11)
const HEADER: Color = Color(0.6, 0.16, 0.22)
const GOLD: Color = Color(1.0, 0.85, 0.3)
const SHOWN: int = 20

var _avg: Label
var _count: Label
var _stars: ReviewCard.Stars
var _bars: Array[ProgressBar] = []
var _grid: GridContainer
var _empty: Label
var _key: String = "-"


func build() -> void:
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_theme_stylebox_override("panel", ComputerScreen.box(BG, 0, 0))
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	column.add_child(_build_header())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(ComputerScreen.padded(body, 30, 22))
	(body.get_parent() as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_empty = ComputerScreen.label("Na razie nikt nic nie napisał. Zróbcie jakieś zlecenie, to klienci się wypowiedzą.",
			20, UITheme.MUTED)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_empty)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 20)
	_grid.add_theme_constant_override("v_separation", 18)
	body.add_child(_grid)
	refresh()


func _build_header() -> Control:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", ComputerScreen.box(HEADER, 0, 0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	bar.add_child(ComputerScreen.padded(row, 30, 14))

	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -4)
	row.add_child(names)
	names.add_child(ComputerScreen.label("Opinie o firmie", 30, Color.WHITE, UITheme.title_font()))
	names.add_child(ComputerScreen.label("Two Guys One Couch  •  przeprowadzki i transport", 15,
			Color(1.0, 0.82, 0.84)))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	# Rozkład ocen: 5..1 gwiazdek, paski.
	var dist := VBoxContainer.new()
	dist.add_theme_constant_override("separation", 1)
	dist.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(dist)
	for s in range(5, 0, -1):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		dist.add_child(line)
		line.add_child(ComputerScreen.label("%d★" % s, 13, Color(1.0, 0.85, 0.86)))
		var bar_s := ProgressBar.new()
		bar_s.show_percentage = false
		bar_s.custom_minimum_size = Vector2(150, 9)
		bar_s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar_s.add_theme_stylebox_override("background", ComputerScreen.box(Color(0, 0, 0, 0.3), 4, 0))
		bar_s.add_theme_stylebox_override("fill", ComputerScreen.box(GOLD, 4, 0))
		line.add_child(bar_s)
		_bars.append(bar_s)

	var score := VBoxContainer.new()
	score.add_theme_constant_override("separation", 0)
	score.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(score)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	score.add_child(top)
	_avg = ComputerScreen.label("-", 44, Color.WHITE, UITheme.title_font())
	top.add_child(_avg)
	_stars = ReviewCard.Stars.new()
	_stars.star = 28.0
	_stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_stars)
	_count = ComputerScreen.label("", 14, Color(1.0, 0.82, 0.84))
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score.add_child(_count)
	return bar


func refresh() -> void:
	if _grid == null:
		return
	var key: String = "%d:%d" % [Company.reviews.size(),
			int((Company.reviews[0] as Dictionary).get("t", 0)) if not Company.reviews.is_empty() else 0]
	if key == _key:
		return
	_key = key

	var n: int = Company.reviews.size()
	var rep: float = Company.reputation()
	_avg.text = ("%.1f" % rep).replace(".", ",") if n > 0 else "-"
	_stars.filled = roundi(rep)
	_stars.queue_redraw()
	_count.text = "%d %s  •  średnia z ostatnich %d" % [n, ReviewCard.opinions_word(n),
			mini(n, Company.REPUTATION_FROM)] if n > 0 else "brak opinii"
	var hist: Array[int] = [0, 0, 0, 0, 0]
	for r: Dictionary in Company.reviews:
		var s: int = clampi(int(r.get("stars", 1)), 1, 5)
		hist[s - 1] += 1
	for i in 5:
		_bars[i].max_value = maxi(n, 1)
		_bars[i].value = hist[4 - i]

	_empty.visible = n == 0
	for child in _grid.get_children():
		child.queue_free()
	for i in mini(n, SHOWN):
		var card := ReviewCard.new()
		card.review = Company.reviews[i]
		card.photo_size = 120.0
		card.text_width = 300.0
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grid.add_child(card)
