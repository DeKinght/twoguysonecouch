extends ComputerApp
## Aplikacja "Ranking firm": firmy przeprowadzkowe w mieście (my + RivalCatalog) według oceny klientów.
## Po lewej tabela z autami firm, po prawej szczegóły wybranej: ile podebrała nam zleceń, szansa w przetargu, stosunki
## (Darkweb -> Konkurencja) i ile opinii brakuje, żeby ją wyprzedzić. Wygląd wspólny z JobsApp.
## Obrazki aut: tools/preview/rank_art.gd.

const HEAD: Color = Color(0.13, 0.2, 0.36)
const US: String = "my"
const US_COLOR: Color = Color(0.93, 0.64, 0.2)
const ART: String = "res://assets/ui/ranking/auto_%s.webp"
const LOGO: String = "res://assets/ui/ranking/logo_%s.svg"
const SIDE_W: float = 610.0
const MEDALS: Array[Color] = [Color(0.93, 0.68, 0.12), Color(0.6, 0.63, 0.68), Color(0.74, 0.46, 0.24)]
const MILD: Color = Color(0.82, 0.48, 0.06)

var _rows: VBoxContainer
var _side: PanelContainer
var _place: Label
var _picked: String = ""     ## firma w szczegółach, pusto = najbliższa do wyprzedzenia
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
	var title := JobsApp._text("Ranking firm", 34, Color(1.0, 0.95, 0.86), true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_place = JobsApp._text("", 22, Color(1.0, 0.85, 0.42), true)
	head.add_child(_place)
	bar.add_child(ComputerScreen.padded(head, 28, 0))
	page.add_child(bar)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 24)
	var pad := ComputerScreen.padded(body, 24, 24)
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(pad)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 18)
	body.add_child(_rows)
	_side = JobsApp._panel(JobsApp.CARD, 24)
	_side.custom_minimum_size.x = SIDE_W
	body.add_child(_side)
	refresh()


## Firmy od najlepszej oceny: {id, name, slogan, rep, rated, jobs, taken, color, us, anger, truce, slow, fix}.
static func standings() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({"id": US, "name": "Two Guys One Couch", "slogan": "Dwóch typów, jedna kanapa.",
			"rep": Company.rating(), "rated": Company.review_total() > 0, "jobs": Company.jobs_done,
			"taken": 0, "color": US_COLOR, "us": true})
	for info: Dictionary in RivalCatalog.RIVALS:
		var id: String = info["id"]
		var st: Dictionary = Company.rival_state(id)
		var f: Dictionary = {"id": id, "name": info["name"], "slogan": info["slogan"], "rep": float(st["rep"]), "rated": true,
				"jobs": int(st["jobs"]), "taken": int(st["taken"]), "color": info["color"], "us": false}
		for k: String in ["anger", "truce", "slow", "fix"]:
			f[k] = Company.rival_value(id, k)
		out.append(f)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(float(a["rep"]), float(b["rep"])):
			return float(a["rep"]) > float(b["rep"])
		return int(a["jobs"]) > int(b["jobs"]))
	return out


func refresh() -> void:
	if _rows == null:
		return
	var list: Array[Dictionary] = standings()
	var key: String = str(list) + _picked + str(Company.review_total())
	if key == _key:
		return
	_key = key
	var ours: int = 0
	for i in list.size():
		if list[i]["us"]:
			ours = i
	_place.text = "Jesteście na %d. miejscu" % (ours + 1)
	var shown: int = maxi(ours - 1, 0)
	for i in list.size():
		if list[i]["id"] == _picked:
			shown = i
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	for i in list.size():
		var row := FirmRow.new()
		row.firm = list[i]
		row.place = i + 1
		row.on = i == shown
		row.picked.connect(func() -> void:
			_picked = list[i]["id"]
			refresh.call_deferred())
		_rows.add_child(row)
	for c in _side.get_children():
		_side.remove_child(c)
		c.queue_free()
	_side.add_child(_details(list, shown, ours))


func _details(list: Array[Dictionary], index: int, ours: int) -> Control:
	var f: Dictionary = list[index]
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	var sky := _sky(f["color"], 24, true)
	sky.custom_minimum_size.y = 300
	sky.add_child(ComputerScreen.padded(_pic(ART % f["id"]), 20, 14))
	col.add_child(sky)

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 14)
	var pad := ComputerScreen.padded(info, 24, 18)
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(pad)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	info.add_child(head)
	var logo := _pic(LOGO % f["id"])
	logo.custom_minimum_size = Vector2(72, 72)
	head.add_child(logo)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", 2)
	names.add_child(JobsApp._text(f["name"], 30, JobsApp.INK, true))
	names.add_child(JobsApp._text(f["slogan"], 18, JobsApp.GREY))
	head.add_child(names)

	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 10)
	info.add_child(tiles)
	tiles.add_child(_tile(RivalCatalog.fmt(f["rep"]) + "★", "ocena" if f["rated"] else "na start"))
	tiles.add_child(_tile(str(f["jobs"]), "zrobione zlecenia"))
	tiles.add_child(_tile(str(Company.review_total()), "opinie") if f["us"] else _tile(str(f["taken"]), "zabrane wam",
			JobsApp.RED if int(f["taken"]) > 0 else JobsApp.INK))
	info.add_child(JobsApp._line())

	if f["us"]:
		if index == 0:
			info.add_child(_note("Jesteście najlepsi w mieście", "%s depcze wam po piętach z oceną %s★." % [
					list[1]["name"], RivalCatalog.fmt(list[1]["rep"])], JobsApp.GREEN))
		else:
			info.add_child(_note("Następny cel: %s" % list[index - 1]["name"], _to_beat(list[index - 1]), JobsApp.INK))
		if index < list.size() - 1 and index > 0:
			info.add_child(_note("Za wami: %s" % list[index + 1]["name"],
					"Ich ocena to %s★." % RivalCatalog.fmt(list[index + 1]["rep"]), JobsApp.INK))
		return col

	var chance: float = 1.0 if int(f["fix"]) > 0 else RivalCatalog.tender_chance(list[ours]["rep"], f["rep"])
	var pct: int = roundi(chance * 100.0)
	info.add_child(_meter("Szansa na wygranie z nimi przetargu", "%d%%" % pct, chance,
			JobsApp.GREEN if pct >= 60 else (MILD if pct >= 40 else JobsApp.RED)))
	var anger: int = int(f["anger"])
	var mood: Array = _mood(f)
	info.add_child(_meter("Wkurzenie na was", mood[0], anger / 100.0, mood[1]))
	if ours > index:
		info.add_child(_note("Jak ich wyprzedzić", _to_beat(f), JobsApp.INK))
	else:
		info.add_child(_note("Są za wami", "Pilnujcie ocen, żeby tak zostało.", JobsApp.GREEN))
	return col


## Ile opinii po 5 gwiazdek brakuje, żeby mieć lepszą ocenę niż ta firma.
static func _to_beat(f: Dictionary) -> String:
	return "Mają %s★. %s" % [RivalCatalog.fmt(f["rep"]), preload("res://ui/computer/reviews_app.gd").fives_text(
			Company.fives_to(minf(float(f["rep"]) + 0.01, 4.95)))]


## [nazwa, kolor] stosunków z firmą.
static func _mood(f: Dictionary) -> Array:
	var anger: int = int(f["anger"])
	if anger <= 0:
		return ["Rozejm" if int(f["truce"]) > 0 else "Spokój", JobsApp.GREEN]
	var text: String = SabotageCatalog.mood_name(anger)
	return [text.left(1).to_upper() + text.substr(1), JobsApp.RED if anger >= SabotageCatalog.WAR_AT else MILD]


## Etykieta przy firmie w tabeli: [tekst, kolor], pusta gdy nic się nie dzieje.
static func _badge(f: Dictionary) -> Array:
	if f["us"]:
		return ["Wy", JobsApp.ORANGE]
	if int(f["anger"]) >= SabotageCatalog.WAR_AT:
		return _mood(f)
	if int(f["fix"]) > 0:
		return ["Kontrola skarbowa", JobsApp.GREEN]
	if int(f["slow"]) > 0:
		return ["Przebite opony", JobsApp.GREEN]
	return _mood(f) if int(f["anger"]) > 0 or int(f["truce"]) > 0 else []


static func _note(title: String, text: String, color: Color) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.add_child(JobsApp._text(title, 21, color, true))
	box.add_child(JobsApp._wrap(JobsApp._text(text, 18, JobsApp.GREY)))
	return box


static func _meter(title: String, value: String, part: float, color: Color) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(JobsApp._row(title, value, 19, color))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = part
	bar.custom_minimum_size.y = 16
	bar.add_theme_stylebox_override("background", ComputerScreen.box(JobsApp.LINE, 8, 0))
	bar.add_theme_stylebox_override("fill", ComputerScreen.box(color, 8, 0))
	box.add_child(bar)
	return box


static func _tile(value: String, what: String, color: Color = JobsApp.INK) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = 1.0
	p.custom_minimum_size.x = 100
	p.add_theme_stylebox_override("panel", ComputerScreen.box(JobsApp.BG, 14, 0))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -2)
	box.add_child(JobsApp._center(value, 26, color, true))
	box.add_child(JobsApp._center(what, 16, JobsApp.GREY))
	p.add_child(ComputerScreen.padded(box, 4, 8))
	return p


static func _pic(path: String) -> TextureRect:
	var pic := JobsApp._icon(load(path) as Texture2D, 0.0)
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return pic


## Tło za autem w kolorze firmy, jaśniejsze w środku.
static func _sky(color: Color, radius: int, top_only: bool) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", ComputerScreen.box(JobsApp.LINE, radius, 0, top_only))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gradient.new()
	g.colors = PackedColorArray([color.lerp(Color.WHITE, 0.82), color.lerp(Color.WHITE, 0.45)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.55)
	gt.fill_to = Vector2(1.05, 1.05)
	var sky := TextureRect.new()
	sky.texture = gt
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(sky)
	return frame


## Wiersz tabeli: miejsce, auto, nazwa z gwiazdkami i ocena. Klik = szczegóły.
class FirmRow extends PanelContainer:
	signal picked

	const App := preload("res://ui/computer/ranking_app.gd")

	var firm: Dictionary = {}
	var place: int = 1
	var on: bool = false
	var _style: StyleBoxFlat

	func _ready() -> void:
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		_style = JobsApp._shadowed(ComputerScreen.box(Color(1.0, 0.95, 0.83) if firm["us"] else JobsApp.CARD, 22, 4))
		_style.border_color = JobsApp.ORANGE if on else _style.bg_color
		add_theme_stylebox_override("panel", _style)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		add_child(ComputerScreen.padded(row, 14, 8))

		var medal := PanelContainer.new()
		var top: bool = place <= App.MEDALS.size()
		medal.add_theme_stylebox_override("panel", ComputerScreen.box(App.MEDALS[place - 1] if top else JobsApp.LINE, 30, 0))
		medal.custom_minimum_size = Vector2(60, 60)
		medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		medal.add_child(JobsApp._center(str(place), 32, Color.WHITE if top else JobsApp.GREY, true))
		row.add_child(medal)

		var sky := App._sky(firm["color"], 16, false)
		sky.custom_minimum_size.x = 186
		sky.add_child(ComputerScreen.padded(App._pic(App.ART % firm["id"]), 8, 5))
		row.add_child(sky)

		var names := VBoxContainer.new()
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		names.alignment = BoxContainer.ALIGNMENT_CENTER
		names.add_theme_constant_override("separation", 6)
		row.add_child(names)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		names.add_child(line)
		line.add_child(JobsApp._text(firm["name"], 27, JobsApp.INK, true))
		var badge: Array = App._badge(firm)
		if not badge.is_empty():
			line.add_child(JobsApp.pill(badge[0], badge[1], 16))
		names.add_child(JobsApp._text(firm["slogan"], 18, JobsApp.GREY))

		var score := VBoxContainer.new()
		score.alignment = BoxContainer.ALIGNMENT_CENTER
		score.add_theme_constant_override("separation", 2)
		row.add_child(score)
		score.add_child(JobsApp._center(RivalCatalog.fmt(firm["rep"]), 40, JobsApp.INK, true))
		var stars := ReviewCard.Stars.new()
		stars.filled = firm["rep"]
		stars.star = 24.0
		stars.color = ReviewCard.GOLD
		stars.empty = JobsApp.LINE
		score.add_child(stars)
		row.add_child(JobsApp._gap(4))
		UITheme.ignore_mouse(self)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void:
			if not on:
				_style.border_color = JobsApp.LINE)
		mouse_exited.connect(func() -> void:
			if not on:
				_style.border_color = _style.bg_color)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			picked.emit()
