extends ComputerApp
## Aplikacja "Darkweb": strona "Cicha Noc" w przeglądarce Tor.
##
## Pod przyszły system włamań (nocą zamiast przeprowadzek - okradanie domów):
##   Nocne zlecenia - DarkwebCatalog.contracts(ziarno tablicy); przyjmowanie: wkrótce
##   Sklep          - nielegalne narzędzia (DarkwebCatalog.ITEMS), płatne brudną gotówką
##                    (Company.cash) - kupno przez Company.request_black_buy
##   Paser          - stawki (DarkwebCatalog.FENCE), kryjówka z łupami ze zleceń (Company.loot,
##                    "lepkie ręce") - sprzedaż: Company.request_fence; pralnia brudnej gotówki
##                    (Company.request_launder) - wraca na konto jako faktura za "doradztwo"
## Przyjęta robota (JobComputer.request_heist) robi z miasta noc i zaczyna włamanie (HeistSession).

const BG: Color = Color(0.03, 0.04, 0.035)
const PANEL: Color = Color(0.05, 0.075, 0.06)
const GREEN: Color = Color(0.3, 1.0, 0.45)
const GREEN_DIM: Color = Color(0.16, 0.5, 0.24)
const GREEN_FAINT: Color = Color(0.1, 0.25, 0.14)
const AMBER: Color = Color(1.0, 0.72, 0.25)
const RED: Color = Color(1.0, 0.33, 0.3)
const TEXT: Color = Color(0.78, 0.9, 0.8)
const ONION_URL: String = "silentnight4x7qbj2fzk3.onion"
const TABS: Array = [["rivals", "Competition", "/competition"], ["jobs", "Night Jobs", "/nightjobs"],
		["shop", "Shop", "/shop"], ["fence", "Fence", "/fence"]]
const SPLASH: Array[String] = [
	"> starting onion browser...",
	"> entry node ............ [ok]",
	"> relay node ............ [ok]",
	"> exit node ............. [ok]",
	"> connected to " + ONION_URL,
	"> welcome to Silent Night.",
]
const SPLASH_STEP: float = 0.2

static var _mono: Font = null

var _url: Label
var _wallet: Label
var _tab_buttons: Dictionary = {}
var _pages: Dictionary = {}
var _tab: String = "rivals"
var _rivals_list: VBoxContainer
var _rivals_key: String = "-"
var _to_add: Array = []              ## roboty, których karty jeszcze nie stoją (catch_up)
var _jobs_list: VBoxContainer
var _shown_seed: int = -1
var _shop_cards: Array = []  ## [item_id, Button, Label "w schowku"]
var _hideout_list: VBoxContainer
var _hideout_total: Label
var _fence_btn: Button
var _launder_info: Label
var _launder_btn: Button
var _hideout_key: String = "-"
var _splash: Control
var _splash_text: Label
var _splash_time: float = 0.0
var _splash_fading: bool = false


static func mono() -> Font:
	if _mono == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["JetBrains Mono", "DejaVu Sans Mono", "Consolas", "Liberation Mono",
				"Courier New", "monospace"])
		_mono = f
	return _mono


static func mlabel(text: String, font_size: int, color: Color) -> Label:
	return ComputerScreen.label(text, font_size, color, mono())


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
	column.add_child(_build_browser_bar())

	var site := VBoxContainer.new()
	site.add_theme_constant_override("separation", 14)
	var margin := ComputerScreen.padded(site, 34, 18)
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(margin)
	site.add_child(_build_site_header())
	site.add_child(_build_tabs())

	var pages := Control.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	site.add_child(pages)
	_pages["rivals"] = _build_rivals_page()
	_pages["jobs"] = _build_jobs_page()
	_pages["shop"] = _build_shop_page()
	_pages["fence"] = _build_fence_page()
	for key: String in _pages:
		pages.add_child(_pages[key])

	var scan := Scanlines.new()
	add_child(scan)
	_build_splash()
	_select(_tab)
	refresh()


func on_open() -> void:
	refresh()
	# Ekran łączenia przy każdym otwarciu (krótki, Esc dalej zamyka okno).
	_splash_time = 0.0
	_splash_fading = false
	_splash.visible = true
	_splash.modulate.a = 1.0
	_splash_text.text = ""


func tick(delta: float) -> void:
	if not _splash.visible:
		return
	_splash_time += delta
	var lines: int = mini(SPLASH.size(), int(_splash_time / SPLASH_STEP) + 1)
	_splash_text.text = "\n".join(SPLASH.slice(0, lines)) + ("_" if fmod(_splash_time, 0.5) < 0.25 else " ")
	if _splash_time > SPLASH.size() * SPLASH_STEP + 0.3 and not _splash_fading:
		_splash_fading = true
		var tw := _splash.create_tween()
		tw.tween_property(_splash, "modulate:a", 0.0, 0.25)
		tw.tween_callback(func() -> void: _splash.visible = false)


func refresh() -> void:
	if _wallet == null:
		return
	var items: int = 0
	for id: String in Company.stash:
		items += int(Company.stash[id])
	_wallet.text = "cash: %s\ntrust: %s\nstash: %d pcs • hideout: %d" % [
		ComputerScreen._money(Company.cash), DarkwebCatalog.reputation_name(Company.heist_rep), items, Company.loot.size()]
	_refresh_hideout()
	var key: int = _jobs_key()
	if _shown_seed != key:
		_clear_jobs()
	while not _to_add.is_empty():
		_jobs_list.add_child(_build_contract(_to_add.pop_front()))
	_refresh_rivals()
	for entry: Array in _shop_cards:
		var item: Dictionary = DarkwebCatalog.item(entry[0])
		var blocker: String = Company.black_buy_blocker(entry[0])
		(entry[1] as Button).disabled = blocker != ""
		(entry[1] as Button).tooltip_text = blocker
		(entry[2] as Label).text = "in the stash: %d/%d" % [Company.stash_count(entry[0]), int(item.get("max", 1))]


# --- Przeglądarka ------------------------------------------------------------------------

func _build_browser_bar() -> Control:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", ComputerScreen.box(Color(0.1, 0.1, 0.12), 0, 0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	bar.add_child(ComputerScreen.padded(row, 18, 8))
	for arrow: String in ["◀", "▶", "↻"]:
		row.add_child(mlabel(arrow, 20, Color(0.5, 0.5, 0.55)))
	var field := PanelContainer.new()
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_stylebox_override("panel", ComputerScreen.box(Color(0.05, 0.05, 0.06), 16, 0))
	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 10)
	field.add_child(ComputerScreen.padded(frow, 14, 4))
	frow.add_child(ComputerGlyph.make("onion", Color(0.75, 0.5, 1.0), 24))
	_url = mlabel("", 17, Color(0.85, 0.85, 0.9))
	_url.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	frow.add_child(_url)
	row.add_child(field)
	var tor := mlabel("● Onion: 3 nodes", 16, Color(0.75, 0.5, 1.0))
	tor.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(tor)
	return bar


func _build_site_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.add_child(ComputerGlyph.make("onion", GREEN, 78))
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 0)
	row.add_child(names)
	var title := mlabel("S I L E N T   N I G H T", 44, GREEN)
	title.add_theme_color_override("font_shadow_color", Color(GREEN, 0.35))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 0)
	title.add_theme_constant_override("shadow_outline_size", 10)
	names.add_child(title)
	names.add_child(mlabel("a market for people who work after dark  //  no names, no questions", 17, GREEN_DIM))
	var wallet := PanelContainer.new()
	var style := ComputerScreen.box(PANEL, 6, 1)
	style.border_color = GREEN_DIM
	wallet.add_theme_stylebox_override("panel", style)
	_wallet = mlabel("", 17, GREEN)
	wallet.add_child(ComputerScreen.padded(_wallet, 16, 8))
	row.add_child(wallet)
	return row


func _build_tabs() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for tab: Array in TABS:
		var b := Button.new()
		b.text = "[ %s ]" % tab[1]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", mono())
		b.add_theme_font_size_override("font_size", 19)
		var normal := ComputerScreen.box(Color(0, 0, 0, 0), 4, 0)
		var active := ComputerScreen.box(GREEN_FAINT, 4, 0)
		active.border_width_bottom = 2
		active.border_color = GREEN
		for s: StyleBoxFlat in [normal, active]:
			s.content_margin_left = 10
			s.content_margin_right = 10
			s.content_margin_top = 4
			s.content_margin_bottom = 4
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", active)
		b.add_theme_stylebox_override("pressed", active)
		b.add_theme_stylebox_override("hover_pressed", active)
		b.add_theme_color_override("font_color", GREEN_DIM)
		b.add_theme_color_override("font_hover_color", GREEN)
		b.add_theme_color_override("font_pressed_color", GREEN)
		b.add_theme_color_override("font_hover_pressed_color", GREEN)
		b.pressed.connect(_select.bind(tab[0]))
		row.add_child(b)
		_tab_buttons[tab[0]] = b
	var line := ColorRect.new()
	line.color = GREEN_FAINT
	line.custom_minimum_size = Vector2(0, 2)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.add_child(row)
	col.add_child(line)
	return col


func _select(tab_id: String) -> void:
	_tab = tab_id
	for key: String in _pages:
		(_pages[key] as Control).visible = key == tab_id
		(_tab_buttons[key] as Button).set_pressed_no_signal(key == tab_id)
	for tab: Array in TABS:
		if tab[0] == tab_id:
			_url.text = "http://" + ONION_URL + tab[2]


func _page() -> Array:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 12)
	scroll.add_child(col)
	return [scroll, col]


func _panel(border: Color, bg: Color = PANEL) -> PanelContainer:
	var p := PanelContainer.new()
	var style := ComputerScreen.box(bg, 6, 1)
	style.border_color = border
	p.add_theme_stylebox_override("panel", style)
	return p


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", mono())
	b.add_theme_font_size_override("font_size", 18)
	for state: Array in [["normal", GREEN_FAINT, GREEN], ["hover", GREEN_DIM, GREEN], ["pressed", GREEN_DIM, GREEN],
			["focus", GREEN_FAINT, GREEN], ["disabled", Color(0.06, 0.08, 0.07), Color(0.2, 0.28, 0.22)]]:
		var s := ComputerScreen.box(state[1], 4, 1)
		s.border_color = state[2]
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 8
		s.content_margin_bottom = 8
		b.add_theme_stylebox_override(state[0], s)
	b.add_theme_color_override("font_color", GREEN)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.3, 0.42, 0.33))
	return b


# --- Konkurencja (sabotaż i wojna firm, SabotageCatalog) ---------------------------------

func _build_rivals_page() -> Control:
	var parts: Array = _page()
	var col: VBoxContainer = parts[1]
	var intro := mlabel("Competition stealing your jobs? Return the favor. You pay from the company account, through a middleman. " \
			+ "The bank shows an innocent invoice. Any job can go wrong. Then it's a fine, a bad review, " \
			+ "and an angry company that likes to hit back.", 17, TEXT)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(intro)
	# Cennik usług.
	var menu := _panel(GREEN_FAINT)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	menu.add_child(ComputerScreen.padded(rows, 18, 12))
	col.add_child(menu)
	rows.add_child(mlabel("// PRICES", 19, GREEN))
	for sv: Dictionary in SabotageCatalog.SERVICES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		rows.add_child(row)
		var icon := ComputerGlyph.make(sv["glyph"], GREEN, 40)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		row.add_child(info)
		info.add_child(mlabel(sv["name"], 19, GREEN))
		var desc := mlabel(sv["desc"], 15, TEXT)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(desc)
		info.add_child(mlabel("effect: " + SabotageCatalog.effect_text(sv), 15, GREEN_DIM))
		var price := VBoxContainer.new()
		price.alignment = BoxContainer.ALIGNMENT_CENTER
		price.custom_minimum_size.x = 170
		row.add_child(price)
		price.add_child(mlabel(ComputerScreen._money(int(sv["price"])), 19, AMBER))
		price.add_child(mlabel("risk: %d%%" % roundi(float(sv["bust"]) * 100.0), 15, RED))
	_rivals_list = VBoxContainer.new()
	_rivals_list.add_theme_constant_override("separation", 12)
	col.add_child(_rivals_list)
	return parts[0]


func _refresh_rivals() -> void:
	if _rivals_list == null:
		return
	var key: String = str([Company.rivals, Company.money, Company.jobs_done, Company.rank(), Company.war_log, Company.hired_thief, Company.hired_crew])
	if key == _rivals_key:
		return
	_rivals_key = key
	for c in _rivals_list.get_children():
		c.queue_free()
	_rivals_list.add_child(mlabel("company account: %s" % ComputerScreen._money(Company.money), 18, AMBER))
	if not Company.is_open("rule:sabotage"):
		_rivals_list.add_child(mlabel("// we only work for known companies: %s" % Company.lock_text("rule:sabotage").to_lower(), 18, RED))
	for info: Dictionary in RivalCatalog.RIVALS:
		_rivals_list.add_child(_build_rival(info))
	_rivals_list.add_child(mlabel("// WHAT'S BEEN GOING ON", 19, GREEN))
	if Company.war_log.is_empty():
		_rivals_list.add_child(mlabel("quiet... for now.", 16, GREEN_DIM))
	for ev: Dictionary in Company.war_log:
		var line := mlabel("%s  %s" % [Time.get_datetime_string_from_unix_time(int(ev["t"])).substr(11, 5), ev["text"]],
				16, RED if ev.get("bad", false) else GREEN)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_rivals_list.add_child(line)


func _build_rival(info: Dictionary) -> Control:
	var id: String = info["id"]
	var st: Dictionary = Company.rival_state(id)
	var anger: int = Company.rival_value(id, "anger")
	var war: bool = anger >= SabotageCatalog.WAR_AT
	var card := _panel(RED if war else GREEN_FAINT)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(ComputerScreen.padded(col, 18, 12))

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	col.add_child(head)
	var tile := ColorRect.new()
	tile.color = info["color"]
	tile.custom_minimum_size = Vector2(14, 30)
	head.add_child(tile)
	var name_l := mlabel("%s  //  %s★" % [info["name"], RivalCatalog.fmt(float(st["rep"]))], 22, GREEN)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	head.add_child(mlabel("mood: %s" % SabotageCatalog.mood_name(anger), 17, RED if war else (AMBER if anger > 0 else GREEN_DIM)))
	var meter := FenceBar.new()
	meter.value = anger / 100.0
	meter.bar_color = RED if war else AMBER
	meter.custom_minimum_size = Vector2(150, 12)
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meter.tooltip_text = "Grudge: %d/100 (at %d it's war, and payback after jobs gets more and more likely)" % [anger, SabotageCatalog.WAR_AT]
	head.add_child(meter)

	var status: Array[String] = []
	if Company.rival_value(id, "slow") > 0:
		status.append("slashed tires: %d more jobs" % Company.rival_value(id, "slow"))
	if Company.rival_value(id, "fix") > 0:
		status.append("tax audit: the bid's yours")
	if Company.rival_value(id, "truce") > 0:
		status.append("truce: %d more jobs" % Company.rival_value(id, "truce"))
	if Company.hired_thief == id:
		status.append("RUMOR: they're sending a thief to your next job")
	if Company.hired_crew == id:
		status.append("RUMOR: they're bringing a van to your next job")
	if not status.is_empty():
		var st_l := mlabel("  •  ".join(status), 15, AMBER)
		st_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(st_l)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	for sv: Dictionary in SabotageCatalog.SERVICES:
		var b := _button("%s  %s" % [sv["name"], ComputerScreen._money(int(sv["price"]))])
		b.add_theme_font_size_override("font_size", 15)
		var blocker: String = Company.sabotage_blocker(id, sv["id"])
		b.disabled = blocker != ""
		b.tooltip_text = blocker if blocker != "" else "%s\nrisk: %d%%" % [SabotageCatalog.effect_text(sv), roundi(float(sv["bust"]) * 100.0)]
		var sid: String = sv["id"]
		b.pressed.connect(func() -> void: Company.request_sabotage(id, sid))
		row.add_child(b)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var truce := _button("Truce  %s" % ComputerScreen._money(SabotageCatalog.truce_price(anger)) if anger > 0 else "Truce")
	truce.add_theme_font_size_override("font_size", 15)
	var tb: String = Company.truce_blocker(id)
	truce.disabled = tb != ""
	truce.tooltip_text = tb if tb != "" else "A bottle and an envelope. Grudge down to zero, peace for %d jobs" % SabotageCatalog.TRUCE_JOBS
	truce.pressed.connect(func() -> void: Company.request_truce(id))
	row.add_child(truce)
	return card


# --- Nocne zlecenia ----------------------------------------------------------------------

func _build_jobs_page() -> Control:
	var parts: Array = _page()
	var col: VBoxContainer = parts[1]
	var banner := _panel(AMBER, Color(0.12, 0.09, 0.03))
	var text := mlabel("◐  By day you're a respectable moving company. We take night jobs at night (%02d:00-%02d:00).\n" \
			% [DarkwebCatalog.NIGHT_START, DarkwebCatalog.NIGHT_END] \
			+ "   Take a job and the day is over. Night falls, and after that there's only bed.", 17, AMBER)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner.add_child(ComputerScreen.padded(text, 16, 10))
	col.add_child(banner)
	_jobs_list = VBoxContainer.new()
	_jobs_list.add_theme_constant_override("separation", 12)
	col.add_child(_jobs_list)
	return parts[0]


## Zmiana czegokolwiek, od czego zależą karty (przyjęta robota, sprzęt, zaufanie).
func _jobs_key() -> int:
	return hash([computer.board_seed, computer.accepted_job, computer.finish_blocker() if computer.is_heist() else "", Company.night_done, Company.heist_rep,
			DarkwebCatalog.ITEMS.map(func(i: Dictionary) -> int: return Company.stash_count(i["id"]))])


func catch_up() -> void:
	if _shown_seed != _jobs_key():
		for i in HeistCatalog.TARGETS.size():          # wylosowanie roboty wczytuje jej dom
			HeistCatalog.get_job("%s%d_%d" % [HeistCatalog.PREFIX, maxi(1, computer.board_seed), i])
			await get_tree().process_frame
		_clear_jobs()
		while not _to_add.is_empty():
			_jobs_list.add_child(_build_contract(_to_add.pop_front()))
			await get_tree().process_frame
	refresh()


func _clear_jobs() -> void:
	_shown_seed = _jobs_key()
	for c in _jobs_list.get_children():
		c.queue_free()
	_to_add = HeistCatalog.contracts(maxi(1, computer.board_seed)).duplicate()


func _build_contract(job: Dictionary) -> Control:
	var card := _panel(GREEN_FAINT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	card.add_child(ComputerScreen.padded(row, 18, 14))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 5)
	row.add_child(info)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	info.add_child(head)
	head.add_child(mlabel("%s  //  %s" % [job["title"], job["address"]], 22, GREEN))
	var risk := HBoxContainer.new()
	risk.add_theme_constant_override("separation", 2)
	risk.tooltip_text = "Risk: %d/5" % job["risk"]
	risk.mouse_filter = Control.MOUSE_FILTER_PASS
	for i in 5:
		risk.add_child(ComputerGlyph.make("skull", RED if i < int(job["risk"]) else Color(0.2, 0.22, 0.2), 22))
	head.add_child(risk)

	var note := mlabel("\"%s\"\n// word is: %s" % [job["note"], job["hint"]], 17, TEXT)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(note)
	info.add_child(mlabel("order: %s    asleep: %s" % [job["prize"]["text"], ", ".join((HeistCatalog.target(job)["owners"] as Array).map(func(o: Dictionary) -> String: return o["name"]))], 17, GREEN_DIM))
	info.add_child(mlabel("estimated loot: ~%s    client's cut: %s    until dawn: %d min" % [
			ComputerScreen._money(job["value"]), ComputerScreen._money(job["fee"]), roundi(HeistCatalog.night_time(job) / 60.0)], 17, GREEN_DIM))
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	info.add_child(tools)
	tools.add_child(mlabel("you'll need:", 16, GREEN_DIM))
	for tool_id: String in job["tools"]:
		var have: bool = Company.stash_count(tool_id) > 0
		var chip := _panel(GREEN if have else Color(0.5, 0.2, 0.18), Color(0, 0, 0, 0))
		var item: Dictionary = DarkwebCatalog.item(tool_id)
		var chip_row := HBoxContainer.new()
		chip_row.add_theme_constant_override("separation", 6)
		chip_row.add_child(ComputerGlyph.make(item.get("glyph", ""), GREEN if have else RED, 18))
		chip_row.add_child(mlabel(item.get("name", tool_id), 15, GREEN if have else Color(0.85, 0.45, 0.4)))
		chip.add_child(ComputerScreen.padded(chip_row, 8, 2))
		chip.tooltip_text = "You've got one stashed" if have else "Missing. Buy it in the Shop"
		tools.add_child(chip)
	if int(job["rep"]) > 0:
		info.add_child(mlabel("requires trust: %s" % DarkwebCatalog.reputation_name(int(job["rep"])), 15, AMBER))

	var take := _button("Take the Job")
	take.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var blocker: String = computer.heist_blocker(job)
	var current: bool = computer.accepted_job == String(job["id"])
	if current:
		take.text = "Call It a Night"
		blocker = computer.finish_blocker()
	take.disabled = blocker != ""
	take.tooltip_text = blocker
	take.pressed.connect(func() -> void:
		if current:
			computer.request_finish()
		else:
			computer.request_heist(job["id"]))
	row.add_child(take)
	return card


# --- Sklep -------------------------------------------------------------------------------

func _build_shop_page() -> Control:
	var parts: Array = _page()
	var col: VBoxContainer = parts[1]
	col.add_child(mlabel("cash only • delivered to the drop box by HQ • no returns", 16, GREEN_DIM))
	for cat: Array in DarkwebCatalog.CATEGORIES:
		col.add_child(mlabel("// " + String(cat[1]).to_upper(), 20, GREEN))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		col.add_child(grid)
		for item: Dictionary in DarkwebCatalog.items_in(cat[0]):
			grid.add_child(_build_item_card(item))
	return parts[0]


func _build_item_card(item: Dictionary) -> Control:
	var card := _panel(GREEN_FAINT)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style: StyleBoxFlat = card.get_theme_stylebox("panel")
	card.mouse_entered.connect(func() -> void: ComputerScreen.tween_style(card, style, Color(0.07, 0.11, 0.08), GREEN_DIM))
	card.mouse_exited.connect(func() -> void: ComputerScreen.tween_style(card, style, PANEL, GREEN_FAINT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(ComputerScreen.padded(row, 14, 12))
	var icon := PanelContainer.new()
	icon.add_theme_stylebox_override("panel", ComputerScreen.box(Color(0.02, 0.03, 0.025), 6, 0))
	icon.add_child(ComputerScreen.padded(ComputerGlyph.make(item["glyph"], GREEN, 62), 8, 8))
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	info.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(info)
	info.add_child(mlabel(item["name"], 19, GREEN))
	var desc := mlabel(item["desc"], 15, TEXT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(200, 0)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(desc)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	info.add_child(bottom)
	var price := mlabel(ComputerScreen._money(int(item["price"])), 19, AMBER)
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(price)
	var owned := mlabel("", 14, GREEN_DIM)
	owned.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(owned)
	var buy := _button("Buy")
	var item_id: String = item["id"]
	buy.pressed.connect(func() -> void: Company.request_black_buy(item_id))
	bottom.add_child(buy)
	_shop_cards.append([item_id, buy, owned])
	return card


# --- Paser -------------------------------------------------------------------------------

func _build_fence_page() -> Control:
	var parts: Array = _page()
	var col: VBoxContainer = parts[1]
	var intro := mlabel("Whatever \"stuck to your fingers\" at a client's and made it back to HQ ends up in the hideout. " \
			+ "The fence takes it and pays cash. No invoices, no trace on the company account. The cash " \
			+ "goes on gear from the Shop, or in the laundry.", 17, TEXT)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(intro)
	var table := _panel(GREEN_FAINT)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	table.add_child(ComputerScreen.padded(rows, 18, 14))
	col.add_child(table)
	var head := HBoxContainer.new()
	rows.add_child(head)
	var h1 := mlabel("kind of loot", 15, GREEN_DIM)
	h1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(h1)
	head.add_child(mlabel("fence pays", 15, GREEN_DIM))
	for entry: Array in DarkwebCatalog.FENCE:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		rows.add_child(row)
		var name_l := mlabel(entry[0], 18, GREEN)
		name_l.custom_minimum_size = Vector2(340, 0)
		row.add_child(name_l)
		var bar := FenceBar.new()
		bar.value = entry[1]
		bar.custom_minimum_size = Vector2(0, 14)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		var pct := mlabel("%3d%% of value" % roundi(float(entry[1]) * 100.0), 18, AMBER)
		pct.custom_minimum_size = Vector2(190, 0)
		pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(pct)
	# Kryjówka: łupy przywiezione ze zleceń (lepkie ręce) - paser bierze wszystko naraz.
	col.add_child(mlabel("// HIDEOUT", 20, GREEN))
	var hide := _panel(GREEN_FAINT)
	var hide_col := VBoxContainer.new()
	hide_col.add_theme_constant_override("separation", 8)
	hide.add_child(ComputerScreen.padded(hide_col, 18, 14))
	col.add_child(hide)
	_hideout_list = VBoxContainer.new()
	_hideout_list.add_theme_constant_override("separation", 6)
	hide_col.add_child(_hideout_list)
	var sell := HBoxContainer.new()
	sell.add_theme_constant_override("separation", 14)
	hide_col.add_child(sell)
	_hideout_total = mlabel("", 18, AMBER)
	_hideout_total.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hideout_total.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sell.add_child(_hideout_total)
	_fence_btn = _button("Sell Everything")
	_fence_btn.pressed.connect(func() -> void: Company.request_fence())
	sell.add_child(_fence_btn)
	# Pralnia: brudna gotówka -> konto firmy (faktura "za doradztwo"), pralnia bierze swoje.
	col.add_child(mlabel("// LAUNDRY", 20, GREEN))
	var wash := _panel(GREEN_FAINT)
	var wash_col := VBoxContainer.new()
	wash_col.add_theme_constant_override("separation", 8)
	wash.add_child(ComputerScreen.padded(wash_col, 18, 14))
	col.add_child(wash)
	var wash_intro := mlabel("Golden Handshake Consulting will bill the company for \"consulting services\". " \
			+ "The cash disappears, and the money comes back to the account, clean as a whistle. Fee: %d%%." \
			% roundi((1.0 - LootCatalog.LAUNDER_KEEP) * 100.0), 16, TEXT)
	wash_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wash_col.add_child(wash_intro)
	var wash_row := HBoxContainer.new()
	wash_row.add_theme_constant_override("separation", 14)
	wash_col.add_child(wash_row)
	_launder_info = mlabel("", 18, AMBER)
	_launder_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_launder_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wash_row.add_child(_launder_info)
	_launder_btn = _button("Launder the Cash")
	_launder_btn.pressed.connect(func() -> void: Company.request_launder())
	wash_row.add_child(_launder_btn)
	return parts[0]


func _refresh_hideout() -> void:
	if _hideout_list == null:
		return
	var blocker: String = Company.fence_blocker()
	_fence_btn.disabled = blocker != ""
	_fence_btn.tooltip_text = blocker
	_hideout_total.text = "the fence gives you: %s" % ComputerScreen._money(Company.fence_total())
	var wash: String = Company.launder_blocker()
	_launder_btn.disabled = wash != ""
	_launder_btn.tooltip_text = wash
	_launder_info.text = "%s cash -> %s in the account" % [ComputerScreen._money(Company.cash),
			ComputerScreen._money(Company.launder_amount())]
	var key: String = str(Company.loot)
	if key == _hideout_key:
		return
	_hideout_key = key
	for c in _hideout_list.get_children():
		c.queue_free()
	if Company.loot.is_empty():
		_hideout_list.add_child(mlabel("empty. something lying around on a client's dresser? small things fall right into your pockets...",
				16, GREEN_DIM))
		return
	for it: Dictionary in Company.loot:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_hideout_list.add_child(row)
		var n := mlabel("• " + String(it.get("name", "?")), 17, GREEN)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(n)
		var worth := mlabel("worth %s" % ComputerScreen._money(int(it.get("value", 0))), 15, GREEN_DIM)
		worth.custom_minimum_size = Vector2(190, 0)
		worth.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(worth)
		var price := mlabel(ComputerScreen._money(int(it.get("price", 0))), 17, AMBER)
		price.custom_minimum_size = Vector2(140, 0)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(price)


# --- Ekran łączenia ----------------------------------------------------------------------

func _build_splash() -> void:
	_splash = Panel.new()
	_splash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash.add_theme_stylebox_override("panel", ComputerScreen.box(BG, 0, 0))
	_splash.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_splash)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splash.add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	center.add_child(col)
	var onion := ComputerGlyph.make("onion", GREEN, 110)
	onion.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(onion)
	_splash_text = mlabel("", 20, GREEN)
	_splash_text.custom_minimum_size = Vector2(560, 190)
	col.add_child(_splash_text)
	_splash.visible = false


## Delikatne linie jak na starym monitorze.
class Scanlines extends Control:
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var y: float = 0.0
		while y < size.y:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(0, 0, 0, 0.16), 1.0)
			y += 3.0


class FenceBar extends Control:
	var value: float = 0.0
	var bar_color: Color = Color(0.3, 1.0, 0.45, 0.8)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.25, 0.14, 0.6))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * value, size.y)), bar_color)
