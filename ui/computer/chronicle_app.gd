extends ComputerApp
## Aplikacja "Kronika": cała progresja w jednym miejscu (PLAN_PROGRESJI.md). Po lewej drabinka rang i co otworzą, pośrodku 18 budynków z najlepszą
## opinią i złotymi pieczątkami, po prawej wyczyny, za które są okleiny. W trybie "Wszystko otwarte" zostają same budynki.
## Wygląd wspólny z JobsApp.

const HEAD: Color = Color(0.36, 0.2, 0.42)
const RANK_W: float = 440.0
const DEED_W: float = 470.0
const GOLD := Color("f0ac1c")
## Trzy pieczątki budynku: [id w kronice, za co].
const STAMPS: Array = [["stars", "opinia 5★"], ["dares", "all of the boss's wagers"], ["clean", "everything delivered, damage up to 5%"]]

var _sum: Label
var _ranks: VBoxContainer
var _houses: GridContainer
var _houses_head: Label
var _legend: Label
var _deeds: VBoxContainer
var _deeds_head: Label
var _left: Control
var _right: Control
var _key: String = "-"


func build() -> void:
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_theme_stylebox_override("panel", ComputerScreen.box(JobsApp.BG, 0, 0))
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 0)
	add_child(page)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", ComputerScreen.box(HEAD, 0, 0))
	bar.custom_minimum_size.y = 72
	var head := HBoxContainer.new()
	var title := JobsApp._text("Company Chronicle", 34, Color(1.0, 0.95, 0.86), true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_sum = JobsApp._text("", 22, UITheme.TAPE, true)
	head.add_child(_sum)
	bar.add_child(ComputerScreen.padded(head, 28, 0))
	page.add_child(bar)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	var pad := ComputerScreen.padded(body, 24, 20)
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(pad)
	var one: Array = _column(body, "Ranks", RANK_W)
	_left = one[0]
	_ranks = one[2]
	_ranks.add_theme_constant_override("separation", 3)
	var two: Array = _column(body, "", 0.0)
	_houses_head = two[1]
	_houses = GridContainer.new()
	_houses.columns = 4
	_houses.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_houses.add_theme_constant_override("h_separation", 12)
	_houses.add_theme_constant_override("v_separation", 12)
	(two[2] as VBoxContainer).add_child(_houses)
	_legend = JobsApp._wrap(JobsApp._text("Stamps: %s." % ", ".join(STAMPS.map(func(s: Array) -> String: return s[1])), 17, JobsApp.GREY))
	(two[2] as VBoxContainer).add_child(_legend)
	var three: Array = _column(body, "", DEED_W)
	_right = three[0]
	_deeds_head = three[1]
	_deeds = three[2]
	_deeds.add_theme_constant_override("separation", 6)
	refresh()


## Karta z nagłówkiem i przewijaną treścią: [karta, nagłówek, treść].
func _column(body: HBoxContainer, title: String, width: float) -> Array:
	var card := JobsApp._panel(JobsApp.CARD, 24)
	card.custom_minimum_size.x = width
	if width <= 0.0:
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(ComputerScreen.padded(col, 20, 14))
	var head := JobsApp._text(title, 25, JobsApp.INK, true)
	col.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return [card, head, list]


func on_open() -> void:
	refresh()


func refresh() -> void:
	if _houses == null:
		return
	var key: String = str([Company.renoma, Company.career, Company.chronicle, Company.owned.get("livery", [])])
	if key == _key:
		return
	_key = key
	for box: Control in [_ranks, _houses, _deeds]:
		for c: Node in box.get_children():
			box.remove_child(c)
			c.queue_free()
	_left.visible = Company.career
	_right.visible = Company.career
	_sum.text = "Rank %d, %s   •   reputation %d of %d" % [Company.rank(), ProgressCatalog.title(Company.renoma), Company.renoma, ProgressCatalog.stretch(Company.renoma).y] \
			if Company.career else "Everything open from the start"
	if Company.career:
		for r in range(1, ProgressCatalog.MAX_RANK + 1):
			_ranks.add_child(_rank_row(r))
		var done: int = 0
		for d: Dictionary in DeedCatalog.DEEDS:
			var ok: bool = Company.owns("livery", d["livery"])
			done += int(ok)
			_deeds.add_child(_deed_row(d, ok))
		_deeds_head.text = "Feats: %d of %d" % [done, DeedCatalog.DEEDS.size()]
	var been: int = 0
	var stamps: int = 0
	for t: Array in TrophyShelf.TROPHIES:
		var e: Dictionary = Company.house_log(t[0])
		been += int(int(e["jobs"]) > 0)
		stamps += (e["stamps"] as Array).size()
		_houses.add_child(_house_tile(t[0], e))
	_legend.visible = Company.is_open("rule:stamps")
	_houses_head.text = "Addresses: %d of %d" % [been, TrophyShelf.TROPHIES.size()] \
			+ ("   •   gold stamps: %d of %d" % [stamps, TrophyShelf.TROPHIES.size() * STAMPS.size()] if Company.is_open("rule:stamps") else "")


func _rank_row(r: int) -> Control:
	var now: bool = r == Company.rank()
	var ahead: bool = r > Company.rank()
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", ComputerScreen.box(Color("ffe3ae") if now else Color(0, 0, 0, 0), 12, 0))
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(ComputerScreen.padded(row, 8, 4))
	var no := Medal.new()
	no.number = r
	no.on = not ahead
	row.add_child(no)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", -3)
	row.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var name_l := JobsApp._text(ProgressCatalog.rank_name(r), 19, JobsApp.GREY if ahead else JobsApp.INK, true)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	head.add_child(JobsApp._text("rank %d" % ProgressCatalog.need(r) if ahead else ("teraz" if now else ""), 16, JobsApp.GREY if ahead else JobsApp.ORANGE, now))
	var news: Array[String] = RankScreen.news(r - 1, r)
	var short: PackedStringArray = []
	for key: String in news.slice(0, 3):
		short.append(ProgressCatalog.label(key))
	var what := JobsApp._text(", ".join(short) if r > 1 else "Five addresses, a shop, a mod shop and a bank", 15, JobsApp.GREY)
	what.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(what)
	card.tooltip_text = RankScreen._rest(news).replace(". W ", ".\nW ") if r > 1 else ""
	return card


func _house_tile(house: String, e: Dictionary) -> Control:
	var open: bool = Company.is_open("house:" + house)
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel", ComputerScreen.box(Color("f3e8d3"), 14, 0))
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	tile.add_child(ComputerScreen.padded(col, 8, 6))
	var pic := JobsApp._model(house)
	pic.custom_minimum_size = Vector2(0, 74)
	pic.modulate = Color.WHITE if open else Color(0.16, 0.12, 0.1, 0.55)
	col.add_child(pic)
	var name_l := JobsApp._center(ProgressCatalog.HOUSES[house] if open else "Rank %d and up" % ProgressCatalog.rank_for("house:" + house), 16, JobsApp.INK if open else JobsApp.GREY, true)
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_l.clip_text = true
	col.add_child(name_l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	var stars := ReviewCard.Stars.new()
	stars.star = 17.0
	stars.color = ReviewCard.GOLD
	stars.empty = Color("d9c8a8")
	stars.filled = float(e["stars"])
	stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(stars)
	var tip: PackedStringArray = [ProgressCatalog.HOUSES[house] if open else "Address still unknown"]
	if int(e["jobs"]) > 0:
		tip.append("Jobs: %d, best review: %d★" % [e["jobs"], e["stars"]])
	if Company.is_open("rule:stamps"):
		var marks := Marks.new()
		marks.have = STAMPS.map(func(s: Array) -> bool: return s[0] in (e["stamps"] as Array))
		row.add_child(marks)
		for s: Array in STAMPS:
			tip.append("%s stamp: %s" % ["✔" if s[0] in (e["stamps"] as Array) else "✘", s[1]])
	tile.tooltip_text = "\n".join(tip)
	return tile


func _deed_row(d: Dictionary, done: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var pic := RankScreen.picture(ProgressCatalog.part("livery", d["livery"])) as TextureRect
	pic.custom_minimum_size = Vector2(86, 54)
	pic.modulate = Color.WHITE if done else Color(0.35, 0.3, 0.28, 0.5)
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", -3)
	row.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var name_l := JobsApp._text(DeedCatalog.livery_name(d), 18, JobsApp.INK if done else JobsApp.GREY, true)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	head.add_child(JobsApp._text("wasza" if done else DeedCatalog.progress(d, Company.deed_count(d["id"])), 16, JobsApp.GREEN if done else JobsApp.ORANGE, true))
	col.add_child(JobsApp._wrap(JobsApp._text(d["text"], 16, JobsApp.GREY)))
	return row


## Numer rangi w kółku.
class Medal extends Control:
	var number: int = 1
	var on: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(42, 42)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var mid := size * 0.5
		draw_circle(mid, 20.0, UITheme.INK if on else Color("cdbb9c"))
		draw_circle(mid, 17.0, Color("f7a92f") if on else Color("eadcc2"))
		draw_string(UITheme.app_font(800, -3), Vector2(0, mid.y + 8.0), str(number), HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, UITheme.INK if on else Color("a08d70"))


## Trzy pieczątki obok gwiazdek.
class Marks extends Control:
	var have: Array = [false, false, false]

	func _init() -> void:
		custom_minimum_size = Vector2(57, 18)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in have.size():
			var at := Vector2(9.0 + i * 19.0, size.y * 0.5)
			draw_circle(at, 8.0, Color("9a6508") if have[i] else Color("d9c8a8"))
			draw_circle(at, 6.0, GOLD if have[i] else Color("f3e8d3"))
