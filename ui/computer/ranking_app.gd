extends ComputerApp
## Aplikacja "Ranking firm": przeprowadzkowe firmy w mieście (my + RivalCatalog) według oceny.
## Przy każdej: ocena (gwiazdki), liczba zleceń i ile ofert podebrała nam z giełdy. Nasza firma
## wyróżniona; bez opinii liczymy się jak nowa firma (RivalCatalog.NEW_COMPANY_REP).

const BG: Color = Color(0.1, 0.11, 0.14)
const HEADER: Color = Color(0.16, 0.22, 0.36)
const US_COLOR: Color = Color(0.949, 0.647, 0.255)
const MEDALS: Array[Color] = [Color(1.0, 0.82, 0.25), Color(0.78, 0.8, 0.85), Color(0.85, 0.55, 0.3)]

var _rows: VBoxContainer
var _place: Label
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

	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", ComputerScreen.box(HEADER, 0, 0))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	bar.add_child(ComputerScreen.padded(head, 30, 14))
	column.add_child(bar)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -4)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	names.add_child(ComputerScreen.label("Ranking firm przeprowadzkowych", 30, Color.WHITE, UITheme.title_font()))
	names.add_child(ComputerScreen.label("Według ocen klientów  •  dane z giełdy zleceń", 15, Color(0.75, 0.82, 0.95)))
	_place = ComputerScreen.label("", 28, US_COLOR, UITheme.title_font())
	_place.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_place)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 12)
	var pad := ComputerScreen.padded(_rows, 30, 22)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pad)
	refresh()


## Firmy od najlepszej oceny: {name, slogan, rep, rated, jobs, taken, color, us}.
static func standings() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({"name": "Two Guys One Couch", "slogan": "Wasza firma. Dwóch typów, jedna kanapa.",
			"rep": Company.rating(), "rated": not Company.reviews.is_empty(), "jobs": Company.jobs_done,
			"taken": -1, "color": US_COLOR, "us": true})
	for info: Dictionary in RivalCatalog.RIVALS:
		var st: Dictionary = Company.rival_state(info["id"])
		out.append({"name": info["name"], "slogan": info["slogan"], "rep": float(st["rep"]), "rated": true,
				"jobs": int(st["jobs"]), "taken": int(st["taken"]), "color": info["color"], "us": false,
				"anger": Company.rival_value(info["id"], "anger"), "truce": Company.rival_value(info["id"], "truce")})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(float(a["rep"]), float(b["rep"])):
			return float(a["rep"]) > float(b["rep"])
		return int(a["jobs"]) > int(b["jobs"]))
	return out


func refresh() -> void:
	if _rows == null:
		return
	var list: Array[Dictionary] = standings()
	var key: String = str(list)
	if key == _key:
		return
	_key = key
	for child in _rows.get_children():
		child.queue_free()
	for i in list.size():
		_rows.add_child(_row(i, list[i]))
		if list[i]["us"]:
			_place.text = "Wasze miejsce: %d / %d" % [i + 1, list.size()]


func _row(index: int, f: Dictionary) -> Control:
	var card := PanelContainer.new()
	var style := ComputerScreen.box(Color(0.16, 0.17, 0.21) if not f["us"] else Color(0.26, 0.2, 0.12), 14, 2)
	style.border_color = Color(0.25, 0.27, 0.33) if not f["us"] else US_COLOR
	card.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(ComputerScreen.padded(row, 18, 12))

	var place := ComputerScreen.label("%d." % (index + 1), 38,
			MEDALS[index] if index < MEDALS.size() else UITheme.MUTED, UITheme.title_font())
	place.custom_minimum_size.x = 58
	place.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(place)

	# Logo: kafelek w kolorze firmy z inicjałami.
	var logo := PanelContainer.new()
	logo.add_theme_stylebox_override("panel", ComputerScreen.box(f["color"], 12, 0))
	logo.custom_minimum_size = Vector2(64, 64)
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var initials := ComputerScreen.label(_initials(f["name"]), 26, Color.WHITE, UITheme.title_font())
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	logo.add_child(initials)
	row.add_child(logo)

	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", 0)
	row.add_child(names)
	names.add_child(ComputerScreen.label(f["name"] + ("  (wy)" if f["us"] else ""), 26,
			US_COLOR if f["us"] else UITheme.TEXT, UITheme.title_font()))
	names.add_child(ComputerScreen.label("„%s”" % f["slogan"], 16, UITheme.MUTED))
	var anger: int = int(f.get("anger", 0))
	if anger > 0 or int(f.get("truce", 0)) > 0:
		# Wojna firm (Darkweb -> Konkurencja): jak bardzo są na was wkurzeni.
		var war: bool = anger >= SabotageCatalog.WAR_AT
		var text: String = "%s z wami" % SabotageCatalog.mood_name(anger).to_upper() if war \
				else ("Wkurzeni na was" if anger > 0 else "Rozejm z wami")
		names.add_child(ComputerScreen.label(text, 16, UITheme.DANGER_HOVER if war else
				(Color(1.0, 0.72, 0.25) if anger > 0 else Color(0.5, 0.85, 0.55)), UITheme.title_font()))

	var score := VBoxContainer.new()
	score.alignment = BoxContainer.ALIGNMENT_CENTER
	score.custom_minimum_size.x = 230
	row.add_child(score)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	score.add_child(top)
	top.add_child(ComputerScreen.label(RivalCatalog.fmt(f["rep"]) if f["rated"] else "-", 28, UITheme.TEXT,
			UITheme.title_font()))
	var stars := ReviewCard.Stars.new()
	stars.filled = roundi(f["rep"]) if f["rated"] else 0
	stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(stars)
	score.add_child(ComputerScreen.label("brak opinii - liczy się jak nowa firma (%s★)" % RivalCatalog.fmt(f["rep"])
			if not f["rated"] else "ocena klientów", 13, UITheme.MUTED))

	var stats := VBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.custom_minimum_size.x = 210
	row.add_child(stats)
	stats.add_child(ComputerScreen.label("Zleceń: %d" % f["jobs"], 19, UITheme.TEXT))
	if int(f["taken"]) >= 0:
		stats.add_child(ComputerScreen.label("Podebrali wam: %d" % f["taken"], 16,
				UITheme.DANGER_HOVER if int(f["taken"]) > 0 else UITheme.MUTED))
	else:
		stats.add_child(ComputerScreen.label("Opinii: %d" % Company.review_total(), 16, UITheme.MUTED))
	return card


static func _initials(firm: String) -> String:
	var out: String = ""
	for word: String in firm.replace(".", " ").split(" ", false):
		var first: String = word[0]
		if first != first.to_lower() and word.length() > 1 and out.length() < 2:
			out += first
	return out if out != "" else firm.left(2).to_upper()
