class_name SummaryScreen
extends CanvasLayer
## Ekran podsumowania zlecenia: zapłata, straty per gracz, wynik końcowy.
## Dwa rodzaje danych w `data`:
##  - z JobCatalog.compute_result (zlecenie w mieście, kończone przy komputerze): pozycje
##    "lines" i "total_pay" - po zamknięciu gra toczy się dalej w Siedzibie;
##  - stary JobManager (mapa testowa): base_pay, missing_value... - powrót do menu/lobby.
## Szkody per gracz z lokalnego Ledgera.
## Obok: "Wyróżnienia zmiany" - nagrody po imprezie (AwardTracker / AwardCatalog). Host rozsyła je
## chwilę po podsumowaniu (zbiera statystyki od klientów), więc kolumna czeka na results_ready.
## Karty wjeżdżają po kolei z krótkim "pyk".
## Wygląd: rachunek na podkładce (Clipboard) z pieczątką, wyróżnienia i opinia na kartkach (BossNote), wszystko z renderów.

## Odstęp między kolejnymi kartami nagród [s].
const CARD_INTERVAL: float = 0.4

var data: Dictionary = {}

var _sheet: Clipboard
var _verdict: Array = []      ## pieczątka na rachunku: [napis, kolor]
var _awards_box: VBoxContainer
var _team_box: VBoxContainer  ## nagrody zespołowe - pod kartami, poza przewijaniem
var _pyk: AudioStreamPlayer
var _review_box: VBoxContainer
static var _pyk_stream: AudioStreamWAV


func _ready() -> void:
	layer = 20
	add_to_group("summary")
	Net.input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.theme = UITheme.paper_theme()
	ComputerScreen.set_cursor(true)
	var clicks := ClickSounds.new()
	clicks.cursor = true
	add_child(clicks)
	add_child(center)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	center.add_child(columns)

	var heist: bool = data.get("heist", false)
	var early: bool = data.get("early", true)
	_sheet = Clipboard.new(String(data["title"]) if data.has("title") else ("Job Complete" if early else "Time's Up"), 620.0,
			"FORM 13   NOBODY SAW ANYTHING" if heist else "FORM 7-B   JOB DONE, BACKS GONE")
	_sheet.stain = not heist
	_sheet.title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sheet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	columns.add_child(_sheet)
	var box: VBoxContainer = _sheet.body
	box.add_theme_constant_override("separation", 7)
	if not heist:
		_build_awards_panel(columns)

	if data.has("lines"):
		if not heist:
			_build_review_panel(columns)
		_build_result(box)
		return

	_label(box, "In the van: %d of %d items" % [data["loaded"], data["total"]], 22, FADED)
	_rule(box)
	var damage: int = Ledger.total_lost()
	_row(box, "Client's payment", int(data["base_pay"]))
	_row(box, "Damage", -damage)
	if int(data["missing_count"]) > 0:
		_row(box, "Not delivered (%d items)" % data["missing_count"], -int(data["missing_value"]))
	_damage_section(box, 170)
	_total(box, int(data["base_pay"]) - damage - int(data["missing_value"]))
	_add_button(box)


## Rozliczenie zlecenia z miasta (JobCatalog.compute_result).
func _build_result(box: VBoxContainer) -> void:
	if data.get("heist", false):
		_build_heist(box)
		return
	var delivered: int = data.get("delivered", 0)
	var total_items: int = data.get("total", 0)
	var facts: PackedStringArray = ["delivered %d of %d" % [delivered, total_items], "in place %d" % int(data.get("placed", 0))]
	if data.get("late", false):
		facts.append("overtime")
	_label(box, "   •   ".join(facts), 21, RED if data.get("late", false) or delivered < total_items else FADED)
	_verdict = ["OVERTIME", Color("b02a1f")] if data.get("late", false) else ["PAID", Color("1f6a2c")] if int(data["total_pay"]) >= 0 else ["YOU OWE", RED]
	_rule(box)
	for line: Array in data["lines"]:
		_row(box, line[0], int(line[1]))
	_build_ride(box)
	_damage_section(box, 120)
	_total(box, int(data["total_pay"]))
	_label(box, "Company account: %s" % ComputerScreen._money(Company.money), 20, FADED, true)
	if Company.debt > 0:
		_label(box, "Day %d, job %d of %d   •   payment of %s due %s" % [Company.day, Company.day_jobs, Company.JOBS_PER_DAY,
				ComputerScreen._money(Company.rate_due()), Company.when_text(Company.days_to_rate())], 19, FADED, true)
	_build_theft(box)
	_add_close(box)


## Nocna robota: poranna gazeta z nagłówkiem i rozliczenie w brudnej gotówce.
func _build_heist(box: VBoxContainer) -> void:
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", RenderBox.make("karta", Color("ece2ca"), 20.0, 12.0))
	box.add_child(paper)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	paper.add_child(col)
	_label(col, "THE MORNING BOX   •   day %d   •   price: $2 or a potato" % Company.day, 15, FADED, true)
	_rule(col)
	var head := _label(col, String(data["headline"]), 27, INK, true)
	head.add_theme_font_override("font", UITheme.print_font())
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size.x = 540
	_rule(box)
	for line: Array in data["lines"]:
		_row(box, line[0], int(line[1]))
	_total(box, int(data["total_pay"]))
	_label(box, "The goods are waiting for the fence (Dark Web). Dirty cash: %s" % ComputerScreen._money(Company.cash), 18, FADED, true)
	if Company.heat > 0:
		_label(box, "The police are sniffing around: for %d %s traffic cops will be watching your van" % [Company.heat, "job" if Company.heat == 1 else "jobs"], 18, RED, true)
	_add_close(box)


func _add_close(box: VBoxContainer) -> void:
	var close := Button.new()
	close.text = "Next"
	close.theme_type_variation = "PrimaryButton"
	close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close.pressed.connect(func() -> void:
		Net.input_locked = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		queue_free())
	UITheme.juice(close)
	box.add_child(close)


## Trasa: liczby z jazdy na kafelkach, pobite rekordy firmy na żółto.
func _build_ride(box: VBoxContainer) -> void:
	var ride: Dictionary = data.get("ride", {})
	if ride.is_empty():
		return
	_rule(box)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	var fresh: Array = ride.get("new", [])
	for t: Array in [["chain", "%d" % ride["chain"], "best streak"], ["drift", "%.1f s" % ride["drift"], "drift"], ["air", "%.1f s" % ride["air"], "airtime"],
			["near", "%d" % ride["near"], "by the inch"], ["top", "%d km/h" % roundi(ride["top"]), "top speed"], ["shortcuts", "%d" % ride["shortcuts"], "shortcuts"],
			["mail", "%d" % ride["mail"], "flyers in mailboxes"], ["whole", "%d%%" % roundi(float(ride["whole"]) * 100.0), "cargo in one piece"]]:
		var record: bool = t[0] in fresh
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", RenderBox.make("karta", Color("ffd05c") if record else Color("fffaf0"), 8.0, 5.0))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", -4)
		card.add_child(col)
		for l: Label in [_label(col, t[1], 25, INK), _label(col, "RECORD!" if record else t[2], 14, RED if record else FADED)]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Lepkie ręce (LootTracker.outcome): co się "przykleiło" i nie wyszło na jaw - brudna gotówka
## i fanty do kryjówki (paser na darkwebie). Kara za odkryte braki jest już w liniach wyżej.
func _build_theft(box: VBoxContainer) -> void:
	var theft: Dictionary = data.get("theft", {})
	var cash: int = int(theft.get("cash", 0))
	var hideout: Array = theft.get("hideout", [])
	if cash <= 0 and hideout.is_empty():
		if int(theft.get("caught", 0)) > 0 and int(theft.get("taken", 0)) == 0:
			_label(box, "Sticky fingers: caught, you got away with nothing", 19, RED, true)
		return
	var parts: PackedStringArray = []
	if cash > 0:
		parts.append("dirty cash +$%s" % CasinoCatalog.money(cash))
	if not hideout.is_empty():
		var names: PackedStringArray = []
		for it: Dictionary in hideout:
			names.append(ClientLines.lower_name(String(it.get("name", "?"))))
		parts.append("to the hideout: " + ", ".join(names))
	_label(box, "Sticky fingers: " + "  •  ".join(parts), 19, Color("9a6a00"), true)


## Kto ile zepsuł: gracz i jego rzeczy, przewijane, gdy jest tego dużo.
func _damage_section(box: VBoxContainer, max_height: float) -> void:
	_rule(box)
	var totals: Dictionary = Ledger.totals_by_peer()
	if totals.is_empty():
		_label(box, "No damage. The client checked twice.", 21, GREEN, true)
		return
	_label(box, "Who Broke What", 21, FADED)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 1)
	scroll.add_child(list)
	var ids: Array = totals.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return totals[a] > totals[b])
	for id: int in ids:
		_row(list, Ledger.display_name(id), -int(totals[id]), 22)
		for d: Dictionary in Ledger.breakdown():
			if d["peer"] == id:
				_row(list, "      %s%s" % [d["item"], " (%d×)" % d["hits"] if int(d["hits"]) > 1 else ""], -int(d["loss"]), 18, true)
	list.resized.connect(func() -> void: scroll.custom_minimum_size.y = minf(list.get_combined_minimum_size().y, max_height))


func _add_button(box: VBoxContainer) -> void:
	var offline: bool = multiplayer.multiplayer_peer is OfflineMultiplayerPeer
	if offline or multiplayer.is_server():
		var button := Button.new()
		button.text = "Back to Menu" if offline else "Back to Lobby"
		button.theme_type_variation = "PrimaryButton"
		button.pressed.connect(_on_back_pressed)
		box.add_child(button)
	else:
		_label(box, "Wait for the host to return to the lobby...", 20, FADED, true)


func _exit_tree() -> void:
	ComputerScreen.set_cursor(false)


func _on_back_pressed() -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		Net.input_locked = false
		get_tree().change_scene_to_file(Net.MENU_SCENE)
	else:
		Net.return_to_lobby()


const PAPER := Color("fff6e2")
const INK := Color("2b1a10")
const FADED := Color("7a6652")
const RED := Color("c23b2e")
const GREEN := Color("2f8f3e")


func _label(parent: Control, text: String, size: int = 21, color: Color = INK, centered: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UITheme.app_font(800 if size >= 30 else 600, -3))
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


## Pozycja rachunku: opis po lewej, kwota po prawej (minus na czerwono).
func _row(parent: Control, text: String, amount: int, size: int = 22, small: bool = false) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var name_label := _label(row, text, size, FADED if small else INK)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var money := _label(row, ("+" if amount > 0 else "") + ComputerScreen._money(amount), size, INK if amount >= 0 else RED)
	money.add_theme_font_override("font", UITheme.app_font(600 if small else 800, -3))
	money.size_flags_vertical = Control.SIZE_SHRINK_BEGIN


func _rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = Color(INK, 0.22)
	line.custom_minimum_size.y = 3
	parent.add_child(line)


## Wypłata: duża kwota, która się nalicza.
func _total(box: VBoxContainer, amount: int) -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", RenderBox.make("etykieta", Color("a9dc92") if amount >= 0 else Color("f0a396"), 22.0, 4.0))
	box.add_child(bar)
	var row := HBoxContainer.new()
	bar.add_child(row)
	var what := _label(row, "Payout" if amount >= 0 else "You owe", 34, INK)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var money := _label(row, ComputerScreen._money(0), 44, Color("1f6a2c") if amount >= 0 else Color("8f241a"))
	var count := func(v: float) -> void: money.text = ComputerScreen._money(roundi(v))
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_method(count, 0.0, float(amount), 1.1).set_delay(0.35)
	if not _verdict.is_empty():
		_stamp(bar)


## Pieczątka na środku paska wypłaty, gdy kwota już się naliczy.
func _stamp(bar: Control) -> void:
	await get_tree().create_timer(1.55).timeout
	var stamp := LoanScreen.Stamp.new()
	stamp.text = _verdict[0]
	stamp.color = _verdict[1]
	var wide: float = UITheme.hud_font(800).get_string_size(Lang.t(stamp.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 58).x
	stamp.size = Vector2(wide + 80.0, 110)                    # Stamp rysuje napis przy prawej krawędzi, 40 px od niej
	stamp.pivot_offset = stamp.size * 0.5
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder := Control.new()               # podkładka układa dzieci, więc pieczątka leży nad nią osobno
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	holder.add_child(stamp)
	stamp.position = bar.global_position + Vector2(bar.size.x * 0.5, bar.size.y * 0.5 - 6.0) - stamp.pivot_offset
	stamp.scale = Vector2.ONE * 1.4
	stamp.modulate.a = 0.0
	var tw := stamp.create_tween()
	tw.tween_property(stamp, "modulate:a", 0.8, 0.05)
	tw.parallel().tween_property(stamp, "scale", Vector2.ONE * 0.52, 0.13).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


# --- Wyróżnienia zmiany (nagrody) --------------------------------------------------------

func _build_awards_panel(parent: Control) -> void:
	var panel := BossNote.new("Shift Awards")
	panel.width = 440.0
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(panel)
	var col: VBoxContainer = panel.body
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_awards_box = VBoxContainer.new()
	_awards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_awards_box.add_theme_constant_override("separation", 10)
	var room := MarginContainer.new()               # miejsce na cienie kart, które inaczej obcina przewijanie
	for side: String in ["left", "right", "top", "bottom"]:
		room.add_theme_constant_override("margin_" + side, 8)
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(room)
	room.add_child(_awards_box)
	_awards_box.resized.connect(func() -> void: scroll.custom_minimum_size.y = minf(_awards_box.get_combined_minimum_size().y + 16.0, 560.0))
	_team_box = VBoxContainer.new()
	col.add_child(_team_box)

	_pyk = AudioStreamPlayer.new()
	_pyk.stream = _make_pyk()
	_pyk.volume_db = -8.0
	add_child(_pyk)

	if AwardTracker.has_results:
		_show_awards.call_deferred()
	else:
		var wait := Label.new()
		wait.theme_type_variation = "MutedLabel"
		wait.text = "The manager's working out who was slacking..."
		wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_awards_box.add_child(wait)
		AwardTracker.results_ready.connect(_show_awards, CONNECT_ONE_SHOT)


func _show_awards() -> void:
	if not is_instance_valid(_awards_box):
		return
	for child in _awards_box.get_children():
		child.queue_free()
	var res: Dictionary = AwardTracker.results
	var names: Dictionary = res.get("names", {})
	var cards: Array[Control] = []
	for entry: Dictionary in res.get("awards", []):
		var award: Dictionary = AwardCatalog.find(entry["id"])
		if award.is_empty():
			continue
		var peer: int = entry["peer"]
		cards.append(_award_card(peer, names.get(peer, Net.get_player_name(peer)), award, float(entry["value"])))
	var team_from: int = cards.size()
	for id: String in res.get("team", []):
		cards.append(_team_line(AwardCatalog.find(id)))
	for i in cards.size():
		var card: Control = cards[i]
		card.modulate.a = 0.0
		card.scale = Vector2(0.7, 0.7)
		(_awards_box if i < team_from else _team_box).add_child(card)
		card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)
		var tween := card.create_tween()
		tween.tween_interval(0.3 + i * CARD_INTERVAL)
		tween.tween_callback(func() -> void:
			_pyk.pitch_scale = randf_range(0.9, 1.25)
			_pyk.play())
		tween.set_parallel(true)
		tween.tween_property(card, "modulate:a", 1.0, 0.15)
		tween.tween_property(card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Opinia klienta (ReviewWriter / Company.reviews) ---------------------------------------

## Host pisze opinię po results_ready, więc może być gotowa jeszcze przed tym ekranem
## (Company.reviews[0] z tym samym zleceniem) albo przyjść chwilę później (review_added).
func _build_review_panel(parent: Control) -> void:
	var panel := BossNote.new("Client's Review", "telefon")
	panel.width = 470.0
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 20)
	parent.add_child(column)
	column.add_child(panel)
	var clip: Control = HelmetCam.make_player()      # kask z kamerką: wpadka dnia, pod opinią
	if clip != null:
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", RenderBox.make("karta", Color("fffaf0"), 16.0, 10.0))
		frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		frame.add_child(clip)
		column.add_child(frame)
	var col: VBoxContainer = panel.body
	_review_box = VBoxContainer.new()
	_review_box.add_theme_constant_override("separation", 12)
	col.add_child(_review_box)
	var recent: Dictionary = Company.reviews[0] if not Company.reviews.is_empty() else {}
	if not recent.is_empty() and _is_this_job(recent):
		_show_review.call_deferred(recent)
	else:
		var wait := Label.new()
		wait.theme_type_variation = "MutedLabel"
		wait.text = "The client's typing..."
		wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_review_box.add_child(wait)
		Company.review_added.connect(_show_review, CONNECT_ONE_SHOT)


func _is_this_job(review: Dictionary) -> bool:
	return String(review.get("title", "")) == String(data.get("title", "")) \
			and int(review.get("pay", 0)) == int(data.get("total_pay", 0)) \
			and absi(int(Time.get_unix_time_from_system()) - int(review.get("t", 0))) < 600


func _show_review(review: Dictionary) -> void:
	if not is_instance_valid(_review_box):
		return
	for child in _review_box.get_children():
		child.queue_free()
	var card := ReviewCard.new()
	card.review = review
	card.compact = true
	card.photo_size = 120.0
	card.modulate.a = 0.0
	card.scale = Vector2(0.7, 0.7)
	_review_box.add_child(card)
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)
	var tween := card.create_tween()
	tween.tween_interval(0.6)
	tween.tween_callback(func() -> void:
		if is_instance_valid(_pyk):
			_pyk.pitch_scale = 0.8
			_pyk.play())
	tween.set_parallel(true)
	tween.tween_property(card, "modulate:a", 1.0, 0.2)
	tween.tween_property(card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var rep := Label.new()
	rep.theme_type_variation = "MutedLabel"
	rep.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rep.text = "Company rating: %s ★  (%d %s)" % [("%.1f" % Company.reputation()),
			Company.review_total(), ReviewCard.opinions_word(Company.review_total())]
	_review_box.add_child(rep)
	_build_renown()


## Renoma za to zlecenie: ile, za co i jak daleko do następnej rangi (kanapa jedzie po miarce od starego miejsca do nowego).
func _build_renown() -> void:
	var gained: Dictionary = Company.last_gain
	if gained.is_empty():
		return
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", RenderBox.make("karta", Color("fffaf0"), 20.0, 12.0))
	_review_box.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	card.add_child(col)
	var up: bool = ProgressCatalog.title(gained["to"]) != ProgressCatalog.title(gained["from"])
	var head := HBoxContainer.new()
	col.add_child(head)
	var what := _label(head, "Reputation +%d" % gained["sum"], 30, INK)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var span: Vector2i = ProgressCatalog.stretch(gained["from"])
	var left := _label(head, "PROMOTION!" if up else "%d of %d" % [gained["to"], span.y], 26 if up else 21, GREEN if up else FADED)
	left.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var bar := TapeBar.new()
	bar.part = clampf(float(int(gained["from"]) - span.x) / float(span.y - span.x), 0.0, 1.0)
	bar._now = bar.part
	col.add_child(bar)
	bar.create_tween().tween_property(bar, "part", clampf(float(int(gained["to"]) - span.x) / float(span.y - span.x), 0.0, 1.0), 0.05).set_delay(1.2)
	var parts: PackedStringArray = []
	for l: Array in gained["lines"]:
		parts.append("%s +%d" % l)
	var why := _label(col, ",  ".join(parts) if not parts.is_empty() else "Nothing arrived, nobody's talking about you.", 17, FADED)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(col, "Rank %d: %s" % [ProgressCatalog.rank_of(gained["to"]), ProgressCatalog.title(gained["to"])], 19, INK)


## Karta: kotylion w kolorze nagrody, gracz (metka w jego kolorze) i wartość, nazwa nagrody, żart.
func _award_card(peer: int, player_name: String, award: Dictionary, value: float) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", RenderBox.make("karta", Color("fffaf0"), 14.0, 10.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	row.add_child(_picture("kotylion", Vector2(72, 88), (award.get("color", UITheme.HUD_YELLOW) as Color).lightened(0.12)))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	row.add_child(v)

	var top := HBoxContainer.new()
	v.add_child(top)
	var who: PanelContainer = RenderBox.tag(top, 17, UITheme.player_color(peer).lerp(PAPER, 0.35))
	(who.get_child(0) as Label).text = player_name.left(16)
	who.visible = true
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	var value_str: String = AwardCatalog.value_text(award, value)
	if value_str != "":
		_label(top, value_str, 17, FADED).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var name_label := _label(v, award["name"], 26, INK)
	name_label.add_theme_font_override("font", UITheme.app_font(800, -4))
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(v, "\"%s\"" % award["joke"], 18, FADED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return card


## Nagroda zespołowa: jedna żółta karteczka pod kartami.
func _team_line(award: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", RenderBox.make("karta", Color("ffd98a"), 16.0, 8.0))
	var label := _label(card, "The whole crew: %s. \"%s\"" % [award.get("name", "?"), award.get("joke", "")], 18, INK, true)
	label.custom_minimum_size.x = 400.0  # zawijanie potrzebuje szerokości
	return card


func _picture(picture: String, side: Vector2, tint: Color) -> TextureRect:
	var t := TextureRect.new()
	t.texture = RenderBox.texture(picture)
	t.modulate = tint
	t.custom_minimum_size = side
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Krótkie "pyk" generowane w kodzie (opadający sinus, ~70 ms) - bez pliku dźwiękowego.
static func _make_pyk() -> AudioStreamWAV:
	if _pyk_stream != null:
		return _pyk_stream
	var rate: int = 22050
	var count: int = int(rate * 0.07)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase: float = 0.0
	for i in count:
		var t: float = float(i) / float(rate)
		var freq: float = lerpf(1500.0, 500.0, t / 0.07)
		phase += TAU * freq / float(rate)
		var env: float = exp(-t * 60.0) * minf(1.0, t * 2000.0)
		bytes.encode_s16(i * 2, int(sin(phase) * env * 26000.0))
	_pyk_stream = AudioStreamWAV.new()
	_pyk_stream.format = AudioStreamWAV.FORMAT_16_BITS
	_pyk_stream.mix_rate = rate
	_pyk_stream.data = bytes
	return _pyk_stream
