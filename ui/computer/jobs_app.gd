class_name JobsApp
extends ComputerApp
## Aplikacja "Zlecenia": sześć ofert na dziś (JobBoard, zasady: PLAN_ZLECEN.md). Po lewej karty, po prawej szczegóły
## wybranej i przycisk. W trakcie zlecenia ten sam ekran pokazuje postęp, stan każdej rzeczy i czego brakuje, żeby
## zakończyć. Wszystko rozstrzyga host (JobComputer), tu są tylko prośby. Obrazki: tools/preview/job_art.gd.

const BG: Color = Color(0.955, 0.915, 0.85)
const CARD: Color = Color(1.0, 0.992, 0.975)
const HEAD: Color = Color(0.29, 0.155, 0.06)
const INK: Color = Color(0.19, 0.115, 0.07)
const GREY: Color = Color(0.46, 0.385, 0.32)
const LINE: Color = Color(0.89, 0.845, 0.775)
const ORANGE: Color = Color(0.86, 0.43, 0.07)
const GREEN: Color = Color(0.13, 0.5, 0.24)
const RED: Color = Color(0.77, 0.17, 0.13)
const LEVELS: Array[Color] = [Color(0.17, 0.55, 0.29), Color(0.85, 0.47, 0.05), Color(0.76, 0.19, 0.16), Color(0.42, 0.22, 0.62)]
const SKIES: Array[Color] = [Color(0.6, 0.81, 0.92), Color(0.96, 0.75, 0.52), Color(0.62, 0.8, 0.76)]
const DISTRICTS: Array[String] = ["Suburbs", "Downtown", "Industrial & Port"]
const HOUSE_ART: String = "res://assets/ui/zlecenia/domy/%s.webp"
const ITEM_ART: String = "res://assets/ui/zlecenia/rzeczy/%s.webp"
const DETAIL_W: float = 610.0
## Rzecz tłucze się łatwo, gdy ma mniejszą wytrzymałość.
const FRAGILE: float = 30.0

var _day: Label
var _track: DayTrack
var _rank: RankBar
var _rate: Label
var _rep: Label
var _board: HBoxContainer
var _grid: GridContainer
var _cards: Dictionary = {}          ## id oferty -> OfferCard
var _shown_key: String = "-"
var _to_add: Array = []              ## oferty, których karty jeszcze nie stoją (catch_up)
var _picked: String = ""
var _side: PanelContainer            ## szczegóły wybranej oferty albo wieczór
var _side_key: String = ""
var _accept: Button
var _work: HBoxContainer             ## trwające zlecenie
var _work_key: String = ""
var _live: Dictionary = {}           ## kontrolki odświeżane w trakcie zlecenia
var _toast: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _timer: float = 0.0
var _chips: Array[Button] = []       ## tryb kreatywny: oferty na dziś albo dowolny budynek
var _houses: Dictionary = {}         ## budynek -> HouseTile

## Wybór zostaje między kolejnymi siadaniami do komputera, żeby to samo zlecenie dało się puścić jeszcze raz.
static var _any: bool = false
static var _house: String = ""
static var _seed: int = 1


func build() -> void:
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.offset_top = HEAD_H * 0.5                       # pod paskiem: nie wystaje z jego zaokrąglonych rogów
	bg.add_theme_stylebox_override("panel", ComputerScreen.box(BG, 0, 0))
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 0)
	add_child(page)
	_build_header(page)
	var body := MarginContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		body.add_theme_constant_override("margin_" + side, 24)
	page.add_child(body)

	_board = HBoxContainer.new()
	_board.add_theme_constant_override("separation", 22)
	body.add_child(_board)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 18)
	_grid.add_theme_constant_override("v_separation", 18)
	_board.add_child(_grid)
	_side = _panel(CARD, 24)
	_side.custom_minimum_size.x = DETAIL_W
	_board.add_child(_side)

	_work = HBoxContainer.new()
	_work.add_theme_constant_override("separation", 22)
	body.add_child(_work)
	_build_toast()
	computer.market_notice.connect(_show_notice)
	refresh()


func _build_header(into: Control) -> void:
	var box := _icon(UITheme.hud_icon("box"), 50)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := header(into, HEAD, "Job Board", box)
	for i in 2:
		var tab := chip(["Today's Jobs", "Pick a Building"][i], HEAD)
		tab.pressed.connect(func() -> void:
			_any = i == 1
			refresh())
		row.add_child(tab)
		_chips.append(tab)
	row.add_child(_gap(26))
	_day = _text("", 24, UITheme.TAPE, true)
	row.add_child(_day)
	_track = DayTrack.new()
	row.add_child(_track)
	row.add_child(_gap(26))
	_rank = RankBar.new()
	row.add_child(_rank)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(space)
	_rate = _text("", 20, Color(1.0, 0.95, 0.86))
	row.add_child(_rate)
	row.add_child(_gap(18))
	_rep = _text("", 20, UITheme.TAPE, true)
	row.add_child(_rep)
	close_box(row)


func on_open() -> void:
	refresh()


func tick(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.25
		_refresh_work()


func refresh() -> void:
	if _grid == null:
		return
	var debt: bool = Company.debt > 0
	_day.text = "Day %d" % Company.day
	_track.visible = debt
	_track.done = Company.day_jobs
	_track.queue_redraw()
	_rank.refresh()
	var due: int = Company.rate_due()
	var lack: int = maxi(due - Company.funds(), 0)
	_rate.text = "" if not debt or due <= 0 else "Payment due %s, %s%s" % [ComputerScreen._money(due), Company.when_text(Company.days_to_rate()),
			", %s short" % ComputerScreen._money(lack) if lack > 0 else ", covered"]
	_rep.text = "Rating %s★" % RivalCatalog.fmt(Company.rating()) if not Company.reviews.is_empty() else "New company, 3.0★ rating"

	var busy: bool = computer.accepted_job != "" and not computer.is_heist()      # włamanie kończy się na darkwebie
	var any: bool = _any and Company.creative
	for i in _chips.size():
		_chips[i].visible = Company.creative and not busy
		_chips[i].set_pressed_no_signal(any == (i == 1))
	_board.visible = not busy
	_work.visible = busy
	if busy:
		_build_work()
		_refresh_work()
		return
	_work_key = ""
	if any:
		if _shown_key != "budynki":
			_rebuild_houses()
		for id: String in _houses:
			(_houses[id] as HouseTile).show_state(id == _house)
		_picked = JobBoard.test_id(_seed, _house)
		_refresh_side()
		return
	var key: String = ",".join(computer.market.map(func(e: Dictionary) -> String: return e["id"]))
	if _shown_key != key:
		_clear_cards(key)
	while not _to_add.is_empty():
		_add_card()
	for id: String in _cards:
		(_cards[id] as OfferCard).show_state(computer.market_entry(id), computer.offer_blocker(id), id == _picked)
	_refresh_side()


# --- Karty -----------------------------------------------------------------------------------

func catch_up() -> void:
	var key: String = ",".join(computer.market.map(func(e: Dictionary) -> String: return e["id"]))
	if computer.accepted_job == "" and not (_any and Company.creative) and _shown_key != key:
		_clear_cards(key)
		while not _to_add.is_empty():
			_add_card()
			await get_tree().process_frame
	refresh()


func _clear_cards(key: String) -> void:
	_shown_key = key
	_to_add = computer.market.duplicate()
	_cards.clear()
	_houses.clear()
	_picked = ""
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_grid.columns = 3 if computer.market.size() > 4 else 2      # młoda firma ma mniej ofert


func _add_card() -> void:
	var e: Dictionary = _to_add.pop_front()
	var job: Dictionary = JobBoard.get_offer(e["id"])
	if not job.is_empty():
		var card := OfferCard.new()
		card.job = job
		card.picked.connect(_pick)
		_grid.add_child(card)
		_cards[job["id"]] = card
		if _picked == "" and computer.offer_blocker(job["id"]) == "":
			_picked = job["id"]
	if _to_add.is_empty() and _picked == "" and not _cards.is_empty():
		_picked = _cards.keys()[0]


## Tryb kreatywny: wszystkie budynki, każdy da się odpalić od razu.
func _rebuild_houses() -> void:
	_shown_key = "budynki"
	_to_add.clear()
	_cards.clear()
	_houses.clear()
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_grid.columns = 6
	for h: Dictionary in JobBoard.test_houses():
		var tile := HouseTile.new()
		tile.info = h
		tile.picked.connect(func(id: String) -> void:
			_house = id
			refresh())
		_grid.add_child(tile)
		_houses[JobBoard.house_id(h["path"])] = tile
	if not _houses.has(_house):
		_house = _houses.keys()[0]


func _pick(id: String) -> void:
	_picked = id
	refresh()


# --- Szczegóły -------------------------------------------------------------------------------

func _refresh_side() -> void:
	var night: bool = Company.day_over()
	var key: String = "noc%d_%d" % [Company.day, Company.money] if night else "%s_%s_%.2f" % [_picked,
			computer.market_entry(_picked), Company.rating()]
	if _side_key == key:
		return
	_side_key = key
	for c in _side.get_children():
		_side.remove_child(c)
		c.queue_free()
	_accept = null
	if night:
		_side.add_child(_build_night())
	elif _picked != "":
		_side.add_child(_build_detail(JobBoard.get_offer(_picked)))


func _build_detail(job: Dictionary) -> Control:
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 0)
	all.add_child(_hero(job, 104.0, 28))  # reszta miejsca dla zdjęcia - długi opis je ścieśnia
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	all.add_child(ComputerScreen.padded(col, 24, 14))
	col.add_child(_route(job))
	col.add_child(_line())
	col.add_child(_client_row(job))
	col.add_child(_line())

	var required: Array = JobCatalog.required_items(job)
	var heaviest: float = 0.0
	for it: Dictionary in required:
		heaviest = maxf(heaviest, float(it["mass"]))
	var floors: int = _top_floor(required)
	var facts := HBoxContainer.new()
	facts.add_theme_constant_override("separation", 10)
	col.add_child(facts)
	for f: Array in [["%d min" % roundi(JobCatalog.time_limit(job) / 60.0), "for everything"],
			[str(required.size()), JobBoard._plural(required.size(), "item", "items")],
			["%d kg" % roundi(heaviest), "heaviest item"],
			["ground" if floors == 0 else "floor %d" % floors, "no stairs" if floors == 0 else "highest"]]:
		facts.add_child(_fact(f[0], f[1]))
	col.add_child(_cargo(required))

	var note: Array = _note(job)
	col.add_child(_wrap(_text(note[0], 18, note[1])))
	var foot := HBoxContainer.new()
	col.add_child(foot)
	var money := VBoxContainer.new()
	money.add_theme_constant_override("separation", -2)
	money.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(money)
	var entry: Dictionary = computer.market_entry(job["id"])
	var renown: int = roundi(float(job.get("renown", 0.0)) * 100.0)
	money.add_child(_text("Payout" if entry["done"] else ("Earnings" + (", incl. +%d%% for reputation" % renown if renown > 0 else "")), 17, GREY))
	money.add_child(_text(ComputerScreen._money(int(entry["pay"]) if entry["done"] else JobCatalog.perfect_pay(job)), 42, INK, true))
	var why: String = computer.offer_blocker(job["id"])
	_accept = _button((why if why != "" else ("Place Bid" if job["tender"] else "We'll Take It")), func() -> void:
		computer.request_accept(job["id"]))
	_accept.disabled = why != ""
	_accept.custom_minimum_size = Vector2(230, 62)
	_accept.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if JobBoard.is_test(job["id"]):
		var again := _button("Reroll", func() -> void:
			_seed = randi_range(1, 2147483646)
			refresh())
		again.tooltip_text = "Same building, different stuff and a different second address."
		for state: String in ["normal", "hover", "pressed"]:
			(again.get_theme_stylebox(state) as StyleBoxFlat).bg_color = GREY.lightened(0.12 if state == "hover" else 0.0)
			(again.get_theme_stylebox(state) as StyleBoxFlat).border_color = GREY.darkened(0.3)
		again.custom_minimum_size = Vector2(150, 62)
		again.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		foot.add_theme_constant_override("separation", 12)
		foot.add_child(again)
	foot.add_child(_accept)
	return all


static func _top_floor(required: Array) -> int:
	return required.reduce(func(most: int, it: Dictionary) -> int: return maxi(most, maxi(int(it["floor_from"]), int(it["floor_to"]))), 0)


## Nagłówek: tytuł i poziom na tle dzielnicy, obok makieta budynku.
func _hero(job: Dictionary, height: float, title_px: int) -> Control:
	var frame := _backdrop(_district_of(job), height, 24)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 6)
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 8)
	tags.add_child(level_pill(job["level"], 17))
	if job["tender"]:
		tags.add_child(pill("Bidding", HEAD, 17))
	words.add_child(tags)
	var title := _wrap(_text(job["title"], title_px, INK, true))
	words.add_child(title)
	row.add_child(words)
	var pic := _model(_house_of(job))
	pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pic.size_flags_stretch_ratio = 1.25
	row.add_child(pic)
	frame.add_child(ComputerScreen.padded(row, 24, 8))
	return frame


func _route(job: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var ends: Array = [job["pickup"], job["dropoff"]]
	if job.has("dropoff2"):
		ends.append(job["dropoff2"])
	for i in ends.size():
		if i > 0:
			row.add_child(_text("→" if i == 1 else "+", 24, ORANGE, true))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", -2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_: String = ends[i]["name"]
		if ends.size() > 2:
			col.size_flags_stretch_ratio = name_.length()
		var title := _text(name_.left(1).to_upper() + name_.substr(1), 20 if ends.size() == 2 else 17, INK, true)
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(title)
		col.add_child(_text(DISTRICTS[ends[i]["district"]], 16, GREY))
		row.add_child(col)
	return row


func _client_row(job: Dictionary) -> Control:
	var client: Dictionary = ClientPersona.of(job)
	var info: Dictionary = ClientPersona.trait_info(ClientPersona.trait_of(job))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var face := ClientPhoto.new()
	face.variant = int(client.get("variant", 0))
	face.look = int(client.get("look", 1))
	face.tint = info["color"]
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", ComputerScreen.box(UITheme.TAPE, 18, 0))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.custom_minimum_size = Vector2(112, 112)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	frame.add_child(face)
	row.add_child(frame)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	var who := squeeze(_text(client["name"], 21, INK, true), 14)      # ksywki bywają długie, a charakter ma zostać na karcie
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.tooltip_text = client["name"]
	head.add_child(who)
	head.add_child(pill(info["name"], (info["color"] as Color).darkened(0.25), 15))
	col.add_child(_wrap(_text(job["pitch"], 16, GREY)))
	col.add_child(_wrap(_text("+ " + String(info["plus"]).trim_prefix("+"), 16, GREEN)))
	col.add_child(_wrap(_text("− " + info["minus"], 16, RED)))
	return row


func _fact(value: String, what: String) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", ComputerScreen.box(BG, 14, 0))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -3)
	p.add_child(ComputerScreen.padded(col, 6, 7))
	for l: Label in [_text(value, 22, INK, true), _text(what, 15, GREY)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	return p


## Miniatury wszystkich rzeczy do zabrania; po najechaniu nazwa, waga i wartość, kruche mają czerwoną ramkę.
## Rzeczy o tej samej nazwie, a różnej wartości (kosz z galerii i zwykły śmietnik) wyglądają tu identycznie - to zagadka.
func _cargo(required: Array) -> Control:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 7)
	flow.add_theme_constant_override("v_separation", 7)
	var per_row: int = required.size() if required.size() <= 10 else ceili(required.size() / 2.0)  # najwyżej dwa rzędy
	var side: float = clampf(floorf((DETAIL_W - 48.0 - 7.0 * (per_row - 1)) / per_row), 30.0, 82.0)
	if per_row < required.size():
		side = minf(side, 50.0)
	for it: Dictionary in required:
		var same: Array = required.filter(func(o: Dictionary) -> bool: return o["name"] == it["name"])
		var riddle: bool = same.any(func(o: Dictionary) -> bool: return o["value"] != it["value"] or o["durability"] != it["durability"])
		var fragile: bool = same.any(func(o: Dictionary) -> bool: return float(o["durability"]) < FRAGILE)
		var tile := _item_tile(it["model"], side, RED if fragile else Color.TRANSPARENT)
		tile.tooltip_text = String(it["name"])
		if not riddle:
			tile.tooltip_text += "\n%d kg, worth %s" % [roundi(float(it["mass"])), ComputerScreen._money(int(it["value"]))]
		if fragile:
			tile.tooltip_text += "\nBreaks if you look at it wrong"
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		flow.add_child(tile)
	return flow


## Jedno zdanie nad przyciskiem: co z konkurencją, przetargiem albo wymaganą oceną. [tekst, kolor]
func _note(job: Dictionary) -> Array:
	var e: Dictionary = computer.market_entry(job["id"])
	var rival: String = RivalCatalog.display_name(job["rival"])
	if JobBoard.is_test(job["id"]):
		return ["Creative mode: run it as many times as you like. The board stays the way it was.", GREEN]
	if e["done"]:
		return ["Job done and settled.", GREEN]
	if e["taken"] != "":
		return ["%s is already doing this job." % RivalCatalog.display_name(e["taken"]), GREY]
	if Company.rank() < int(job["min_rank"]):
		return ["This VIP client only takes companies of rank %d and up: \"%s.\" You're rank %d." % [job["min_rank"], ProgressCatalog.rank_name(job["min_rank"]), Company.rank()], LEVELS[JobBoard.Level.VIP]]
	if not Company.good_enough(float(job["min_rep"])):
		return ["This VIP client only takes companies rated %s★ and up. You're at %s★." % [RivalCatalog.fmt(job["min_rep"]), RivalCatalog.fmt(Company.rating())], LEVELS[JobBoard.Level.VIP]]
	if job["tender"]:
		var theirs: float = float(Company.rival_state(job["rival"])["rep"])
		var sure: bool = Company.creative or Company.rival_value(job["rival"], "fix") > 0
		return ["You're up against %s (%s★). Chance the client picks you: %d%%. Lose the bid, lose the job." % [rival, RivalCatalog.fmt(theirs),
				100 if sure else roundi(RivalCatalog.tender_chance(Company.rating(), theirs) * 100.0)], ORANGE]
	var left: int = e["left"]
	if job["fresh"] and Company.career:
		return ["A new address on your list, waiting till evening. The first time pays %d extra reputation." % ProgressCatalog.FIRST_GAIN, GREEN]
	if Company.debt > 0 and left >= Company.jobs_left():
		return ["It'll wait for you till the end of the day.", GREY]
	if left == 1:
		return ["%s takes it after your next job." % rival, RED]
	return ["%s takes it after %d of your jobs." % [rival, left], GREY]


## Po trzech zleceniach: co dziś zarobione i co z ratą.
func _build_night() -> Control:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	col.add_child(_center("That's It for Today", 44, INK, true))
	col.add_child(_center("Get some sleep in the room upstairs.\nThere'll be new jobs in the morning.", 21, GREY))
	col.add_child(_gap_y(14))
	var sum: int = 0
	for e: Dictionary in computer.market:
		if e["done"]:
			var job: Dictionary = JobBoard.get_offer(e["id"])
			col.add_child(_row(job.get("title", "Job"), ComputerScreen._money(int(e["pay"])), 20, INK))
			col.add_child(_line())
			sum += int(e["pay"])
	col.add_child(_row("Earned today", ComputerScreen._money(sum), 26, GREEN if sum >= 0 else RED))
	col.add_child(_gap_y(14))
	var due: int = Company.rate_due()
	var lack: int = maxi(due - Company.funds(), 0)
	if due <= 0:
		col.add_child(_center("The next loan payment's already covered.", 20, GREEN))
	else:
		col.add_child(_center("Payment of %s due %s" % [ComputerScreen._money(due), Company.when_text(Company.days_to_rate())], 22, INK, true))
		col.add_child(_center("You're %s short." % ComputerScreen._money(lack) if lack > 0 else "You've got the money for it.", 20, RED if lack > 0 else GREEN))
	if Company.rate_short() > 0:
		col.add_child(_center(Bed.warning(), 19, RED))
	return ComputerScreen.padded(col, 44, 30)


# --- Trwające zlecenie -----------------------------------------------------------------------

func _build_work() -> void:
	var s: JobSession = _session()
	var key: String = "%s_%s" % [computer.accepted_job, s != null]
	if _work_key == key:
		return
	_work_key = key
	_live.clear()
	for c in _work.get_children():
		_work.remove_child(c)
		c.queue_free()
	var left := _panel(CARD, 24)
	left.custom_minimum_size.x = 760
	_work.add_child(left)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 0)
	left.add_child(all)
	var free: bool = computer.is_free_roam()
	var job: Dictionary = computer.get_job(computer.accepted_job)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pad := ComputerScreen.padded(col, 30, 22)
	if free:
		pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
		all.add_child(pad)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_child(_center("Free Roam", 44, INK, true))
		col.add_child(_center("No job and no pay. When you get bored, drive back to HQ.", 21, GREY))
	else:
		all.add_child(_hero(job, 220.0, 38))
		all.add_child(pad)
		col.add_child(_route(job))
		col.add_child(_line())
		var numbers := HBoxContainer.new()
		numbers.add_theme_constant_override("separation", 14)
		col.add_child(numbers)
		for n: Array in [["clock", "time left"], ["pay", "payout right now"]]:
			var box := VBoxContainer.new()
			box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			box.add_theme_constant_override("separation", -4)
			_live[n[0]] = _text("", 54, INK, true)
			box.add_child(_live[n[0]])
			box.add_child(_text(n[1], 18, GREY))
			numbers.add_child(box)
		for n: Array in [["delivered", ORANGE], ["placed", GREEN]]:
			_live[n[0]] = _text("", 19, INK)
			col.add_child(_live[n[0]])
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.max_value = 1.0
			bar.custom_minimum_size.y = 20
			bar.add_theme_stylebox_override("background", ComputerScreen.box(LINE, 10, 0))
			bar.add_theme_stylebox_override("fill", ComputerScreen.box(n[1], 10, 0))
			_live[n[0] + "_bar"] = bar
			col.add_child(bar)

	var right := _panel(CARD, 24)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_work.add_child(right)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	right.add_child(ComputerScreen.padded(list, 28, 22))
	if not free:
		list.add_child(_text("Things to Move", 26, INK, true))
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		list.add_child(scroll)
		var items := GridContainer.new()
		var few: bool = JobCatalog.required_items(job).size() <= 5
		items.columns = 1 if few else 2
		items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		items.add_theme_constant_override("h_separation", 16)
		items.add_theme_constant_override("v_separation", 10)
		scroll.add_child(items)
		var states: Dictionary = {}
		for it: Dictionary in JobCatalog.required_items(job):
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(_item_tile(it["model"], 84.0 if few else 56.0, Color.TRANSPARENT))
			var words := VBoxContainer.new()
			words.alignment = BoxContainer.ALIGNMENT_CENTER
			words.add_theme_constant_override("separation", -2)
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var name_: Label = squeeze(_text(it["name"], 24 if few else 19, INK, true), 14)
			name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			words.add_child(name_)
			var state := _text("", 19 if few else 16, GREY)
			words.add_child(state)
			states[it["node"]] = state
			row.add_child(words)
			items.add_child(row)
		_live["states"] = states
	else:
		var space := Control.new()
		space.size_flags_vertical = Control.SIZE_EXPAND_FILL
		list.add_child(space)
	list.add_child(_line())
	for n: String in ["gate", "crew"]:
		_live[n] = _wrap(_text("", 19, INK))
		list.add_child(_live[n])
	var finish := _button("End Free Roam" if free else "Finish Job", func() -> void: computer.request_finish())
	finish.custom_minimum_size.y = 62
	list.add_child(finish)
	_live["finish"] = finish


func _refresh_work() -> void:
	if _live.is_empty() or computer.accepted_job == "":
		return
	if _session() != null and _work_key.ends_with("false"):
		_build_work()
	var gate_open: bool = computer.gate != null and computer.gate.is_open
	var door_open: bool = computer.front_door != null and computer.front_door.is_open
	var open: bool = gate_open or door_open
	var away: PackedStringArray = computer.outside_names()
	_check(_live["gate"], not open, "Gate and office door closed", "Close these: " + " and ".join(PackedStringArray((["garage gate"] if gate_open else []) + (["office door"] if door_open else []))))
	_check(_live["crew"], away.is_empty(), "Whole crew at HQ", "Not at HQ: %s" % ", ".join(away))
	(_live["finish"] as Button).disabled = computer.finish_blocker() != ""
	var s: JobSession = _session()
	if s == null or not _live.has("clock"):
		return
	var clock: Label = _live["clock"]
	clock.text = JobSession.format_time(s.time_left) if s.time_left > 0.0 else "Overtime"
	clock.add_theme_color_override("font_color", RED if s.time_left < 120.0 else INK)
	var pay: int = s.projected_pay()
	(_live["pay"] as Label).text = ComputerScreen._money(pay)
	(_live["pay"] as Label).add_theme_color_override("font_color", RED if pay < 0 else INK)
	var total: int = maxi(s.total_count, 1)
	(_live["delivered"] as Label).text = "Crushed %d of %d" % [s.delivered_count, s.total_count] if s.is_scrap() \
			else "Delivered %d of %d" % [s.delivered_count, s.total_count]
	(_live["placed"] as Label).text = "In place %d of %d" % [s.placed_count, s.total_count]
	(_live["delivered_bar"] as ProgressBar).value = float(s.delivered_count) / total
	(_live["placed_bar"] as ProgressBar).value = float(s.placed_count) / total
	(_live["placed"] as Label).visible = not s.is_scrap()
	(_live["placed_bar"] as ProgressBar).visible = not s.is_scrap()
	for st: Dictionary in s.item_states():
		var l: Label = (_live["states"] as Dictionary).get(st["node"])
		if l == null:
			continue
		var look: Array = ["Destroyed", RED] if st["destroyed"] else (["Crushed", GREEN] if s.is_scrap() and st["delivered"] else (
				["In place", GREEN] if st["placed"] else (["Delivered, not in place", ORANGE] if st["delivered"] else ["Still to move", GREY])))
		l.text = look[0]
		l.add_theme_color_override("font_color", look[1])


func _check(l: Label, ok: bool, good: String, bad: String) -> void:
	l.text = ("✓  " + good) if ok else ("✗  " + bad)
	l.add_theme_color_override("font_color", GREEN if ok else RED)


func _session() -> JobSession:
	return computer.session if is_instance_valid(computer.session) else null


# --- Komunikaty ------------------------------------------------------------------------------

func _build_toast() -> void:
	_toast = PanelContainer.new()
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 84
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label = _text("", 21, Color.WHITE, true)
	_toast.add_child(ComputerScreen.padded(_toast_label, 26, 12))
	_toast.modulate.a = 0.0
	add_child(_toast)


func _show_notice(text: String, style: String) -> void:
	if _toast == null or screen != null and not screen.live:
		return
	_toast_label.text = text
	_toast.add_theme_stylebox_override("panel", _shadowed(ComputerScreen.box(RED if style == "CartoonRed" else GREEN, 18, 0)))
	_toast.reset_size()
	if _toast_tween != null:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(6.0)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)


# --- Klocki ----------------------------------------------------------------------------------

static func _text(text: String, size_px: int, color: Color, bold: bool = false) -> Label:
	var l := ComputerScreen.label(text, size_px, color, UITheme.app_font(800 if bold else 600, -roundi(size_px * 0.13)))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


## Zmniejsza napis w jednej linii, aż zmieści się w szerokości, którą dostał (najwyżej do `least`, potem już wielokropek).
static func squeeze(l: Label, least: int) -> Label:
	var most: int = l.get_theme_font_size("font_size")
	var fit := func() -> void:
		var px: int = most
		while px > least and l.get_theme_font("font").get_string_size(Lang.t(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > l.size.x:
			px -= 1
		if px != l.get_theme_font_size("font_size") and l.size.x > 1.0:
			l.add_theme_font_size_override("font_size", px)
	l.resized.connect(fit)
	return l


static func _wrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_constant_override("line_spacing", 0)
	return l


static func _center(text: String, size_px: int, color: Color, bold: bool = false) -> Label:
	var l := _wrap(_text(text, size_px, color, bold))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func _row(what: String, value: String, size_px: int, color: Color) -> Control:
	var row := HBoxContainer.new()
	var l := _text(what, size_px, INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(_text(value, size_px, color, true))
	return row


static func _gap(w: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = w
	return c


static func _gap_y(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c


static func _line() -> Control:
	var line := ColorRect.new()
	line.color = LINE
	line.custom_minimum_size.y = 2
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func _shadowed(s: StyleBoxFlat) -> StyleBoxFlat:
	s.shadow_color = Color(0.3, 0.15, 0.02, 0.16)
	s.shadow_size = 12
	s.shadow_offset = Vector2(0, 5)
	return s


static func _panel(color: Color, radius: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _shadowed(ComputerScreen.box(color, radius, 0)))
	return p


static func _icon(tex: Texture2D, side: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(side, side)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func pill(text: String, color: Color, size_px: int) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", ComputerScreen.box(color, 10, 0))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(ComputerScreen.padded(_text(text, size_px, Color.WHITE, true), 11, 4))
	return p


static func level_pill(level: int, size_px: int) -> Control:
	return pill(JobBoard.LEVEL_NAMES[level], LEVELS[level], size_px)


## Scena budynku, który nadaje ton zleceniu.
static func _house_of(job: Dictionary) -> String:
	return JobBoard._place(job).get_file().get_basename() if job.has("pickup") else ""


## Ramka z zaokrąglonymi górnymi rogami i kolorem dzielnicy: jaśniej w środku, ciemniej na brzegach.
static func _backdrop(district: int, height: float, radius: int) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", ComputerScreen.box(LINE, radius, 0, true))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.custom_minimum_size.y = height
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color: Color = SKIES[district]
	var g := Gradient.new()
	g.colors = PackedColorArray([color.lerp(Color.WHITE, 0.6), color])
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


## Dzielnica budynku ze zdjęcia.
static func _district_of(job: Dictionary) -> int:
	return int(job.get("dropoff" if job.get("scrap", false) else "pickup", {}).get("district", 0))


## Makieta budynku (tools/preview/job_art.gd), zawsze w całości.
static func _model(house: String) -> TextureRect:
	var path: String = HOUSE_ART % house
	var pic := _icon(load(path) as Texture2D if ResourceLoader.exists(path) else null, 0.0)
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return pic


static func _item_tile(model: String, side: float, edge: Color) -> Control:
	var p := PanelContainer.new()
	var style := ComputerScreen.box(Color(0.93, 0.875, 0.79), 12, 3 if edge.a > 0.0 else 0)
	style.border_color = edge
	p.add_theme_stylebox_override("panel", style)
	p.custom_minimum_size = Vector2(side, side)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var gap: int = 5 if edge.a == 0.0 else 2  # ramka nie powiększa kafelka
	var pic := _icon(load(ITEM_ART % model) as Texture2D if ResourceLoader.exists(ITEM_ART % model) else null, side - 10.0)
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	p.add_child(ComputerScreen.padded(pic, gap, gap))
	return p


## Pigułka filtra na ciemnym pasku: wybrana jest jasna, z napisem w kolorze paska.
static func chip(text: String, ink: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", UITheme.app_font(800, -2))
	b.add_theme_font_size_override("font_size", 20)
	for state: Array in [["normal", Color(1, 1, 1, 0.1)], ["hover", Color(1, 1, 1, 0.2)], ["pressed", CARD], ["hover_pressed", CARD]]:
		var s := ComputerScreen.box(state[1], 18, 0)
		s.content_margin_left = 20
		s.content_margin_right = 20
		s.content_margin_top = 8
		s.content_margin_bottom = 8
		b.add_theme_stylebox_override(state[0], s)
	for c: String in ["font_color", "font_hover_color"]:
		b.add_theme_color_override(c, Color(1.0, 0.95, 0.86))
	for c: String in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, ink)
	return b


static func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", UITheme.app_font(800, -3))
	b.add_theme_font_size_override("font_size", 26)
	for state: Array in [["normal", ORANGE], ["hover", ORANGE.lightened(0.12)], ["pressed", ORANGE.darkened(0.12)], ["disabled", Color(0.87, 0.835, 0.78)]]:
		var s := ComputerScreen.box(state[1], 16, 0)
		if state[0] != "disabled":
			s.border_width_bottom = 5 if state[0] != "pressed" else 2
			s.border_color = ORANGE.darkened(0.35)
		b.add_theme_stylebox_override(state[0], s)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", GREY)
	b.pressed.connect(on_press)
	UITheme.juice(b)
	return b


## Karta oferty: zdjęcie, poziom, tytuł, stawka i kiedy zniknie. Zrobione i zabrane dostają pieczątkę.
class OfferCard extends PanelContainer:
	signal picked(id: String)

	var job: Dictionary
	var _style: StyleBoxFlat
	var _foot: Label
	var _pay: Label
	var _photo_frame: PanelContainer
	var _stamp: Stamp
	var _on: bool = false

	func _ready() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_style = JobsApp._shadowed(ComputerScreen.box(CARD, 22, 4))
		_style.border_color = CARD
		add_theme_stylebox_override("panel", _style)
		var all := VBoxContainer.new()
		all.add_theme_constant_override("separation", 0)
		all.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(all)
		_photo_frame = JobsApp._backdrop(JobsApp._district_of(job), 150.0, 18)
		_photo_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var pic := ComputerScreen.padded(JobsApp._model(JobsApp._house_of(job)), 10, 8)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_photo_frame.add_child(pic)
		all.add_child(_photo_frame)
		var tags := HBoxContainer.new()
		tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tags.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		tags.add_theme_constant_override("separation", 6)
		tags.add_child(JobsApp.level_pill(job["level"], 17))
		if job["tender"]:
			tags.add_child(JobsApp.pill("Bidding", HEAD, 17))
		if job["fresh"]:
			tags.add_child(JobsApp.pill("New", Color("d1307e"), 17))
		var tag_pad := ComputerScreen.padded(tags, 12, 12)
		tag_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_photo_frame.add_child(tag_pad)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pad := ComputerScreen.padded(col, 16, 10)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		all.add_child(pad)
		var title: Label = JobsApp.squeeze(JobsApp._text(job["title"], 22, INK, true), 16)
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(title)
		_pay = JobsApp._text(ComputerScreen._money(JobCatalog.perfect_pay(job)), 36, ORANGE, true)
		col.add_child(_pay)
		# To, po czym się wybiera, bez klikania: czas, ile rzeczy i na które piętro.
		var required: Array = JobCatalog.required_items(job)
		var floors: int = JobsApp._top_floor(required)
		var facts := HBoxContainer.new()
		facts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		facts.add_theme_constant_override("separation", 6)
		col.add_child(facts)
		for f: Array in [["clock", "%d min" % roundi(JobCatalog.time_limit(job) / 60.0)], ["box", str(required.size())], ["", "ground" if floors == 0 else "floor %d" % floors]]:
			if f[0] != "":
				facts.add_child(JobsApp._icon(UITheme.hud_icon(f[0]), 26))
			facts.add_child(JobsApp._text(f[1], 18, INK, true))
			facts.add_child(JobsApp._gap(6))
		_foot = JobsApp.squeeze(JobsApp._text("", 17, GREY), 13)
		_foot.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(_foot)
		_stamp = Stamp.new()
		add_child(_stamp)
		mouse_entered.connect(func() -> void: _edge(true))
		mouse_exited.connect(func() -> void: _edge(false))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			picked.emit(job["id"])

	func _edge(hover: bool) -> void:
		_style.border_color = ORANGE if _on else (Color(0.96, 0.76, 0.48) if hover else CARD)

	func show_state(entry: Dictionary, blocker: String, on: bool) -> void:
		_on = on and not Company.day_over()
		_edge(false)
		var gone: bool = entry["done"] or entry["taken"] != ""
		_photo_frame.modulate = Color(0.62, 0.58, 0.55) if gone or Company.day_over() or Company.offer_blocker(job) != "" else Color.WHITE
		_pay.add_theme_color_override("font_color", GREY if gone else ORANGE)
		_stamp.text = "DONE" if entry["done"] else ("TAKEN" if entry["taken"] != "" else "")
		_stamp.color = GREEN if entry["done"] else RED
		_stamp.lock = not gone and Company.offer_blocker(job) != ""
		_stamp.queue_redraw()
		var left: int = entry["left"]
		var color: Color = GREY
		if entry["done"]:
			_pay.text = ComputerScreen._money(int(entry["pay"]))
			_foot.text = "Settled"
		elif entry["taken"] != "":
			_foot.text = "%s is on it" % RivalCatalog.display_name(entry["taken"])
		elif Company.rank() < int(job["min_rank"]):
			_foot.text = "Rank %d and up" % job["min_rank"]
			color = LEVELS[JobBoard.Level.VIP]
		elif not Company.good_enough(float(job["min_rep"])):
			_foot.text = "Rating %s★ and up" % RivalCatalog.fmt(job["min_rep"])
			color = LEVELS[JobBoard.Level.VIP]
		elif blocker != "":
			_foot.text = blocker
		elif Company.debt > 0 and left >= Company.jobs_left():
			_foot.text = "Waits till the end of the day"
		elif left == 1:
			_foot.text = "Gone after your next job"
			color = RED
		else:
			_foot.text = "Gone after %d jobs" % left
		_foot.add_theme_color_override("font_color", color)


## Mały kafelek budynku na liście trybu kreatywnego.
class HouseTile extends PanelContainer:
	signal picked(id: String)

	var info: Dictionary
	var _style: StyleBoxFlat
	var _on: bool = false

	func _ready() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_style = JobsApp._shadowed(ComputerScreen.box(CARD, 18, 4))
		_style.border_color = CARD
		add_theme_stylebox_override("panel", _style)
		var all := VBoxContainer.new()
		all.add_theme_constant_override("separation", 0)
		all.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(all)
		var photo: PanelContainer = JobsApp._backdrop(int(info["district"]), 90.0, 14)
		photo.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var pic := ComputerScreen.padded(JobsApp._model(JobBoard.house_id(info["path"])), 6, 6)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		photo.add_child(pic)
		all.add_child(photo)
		var title: Label = JobsApp._wrap(JobsApp._text(info["mission"] if info["mission"] != "" else info["name"], 17, INK, true))
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.custom_minimum_size.y = 52
		var pad := ComputerScreen.padded(title, 6, 4)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		all.add_child(pad)
		mouse_entered.connect(func() -> void: _edge(true))
		mouse_exited.connect(func() -> void: _edge(false))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			picked.emit(JobBoard.house_id(info["path"]))

	func _edge(hover: bool) -> void:
		_style.border_color = ORANGE if _on else (Color(0.96, 0.76, 0.48) if hover else CARD)

	func show_state(on: bool) -> void:
		_on = on
		_edge(false)


## Pieczątka w poprzek zdjęcia.
class Stamp extends Control:
	var text: String = ""
	var color: Color = Color.RED
	var lock: bool = false             ## oferta nie dla nas (ranga albo ocena): kłódka zamiast pieczątki

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		if lock:
			draw_texture_rect(RenderBox.texture("klodka"), Rect2(Vector2(size.x * 0.5, size.y * 0.3) - Vector2(48, 48), Vector2(96, 96)), false)
		if text == "":
			return
		var font: Font = UITheme.hud_font(800)
		var w: float = font.get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
		draw_set_transform(Vector2(size.x * 0.5, size.y * 0.3), deg_to_rad(-8.0))
		var frame := ComputerScreen.box(Color(CARD, 0.93), 10, 5)
		frame.border_color = color
		draw_style_box(frame, Rect2(-w * 0.5 - 20, -31, w + 40, 62))
		draw_string(font, Vector2(-w * 0.5, 14), Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 38, color)


## Trzy zlecenia dnia: zrobione pudełka są pełne, reszta to puste miejsca.
class DayTrack extends Control:
	var done: int = 0

	func _init() -> void:
		custom_minimum_size = Vector2(Company.JOBS_PER_DAY * 44.0, 40.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_PASS
		tooltip_text = "Three jobs a day, then you have to sleep"

	func _draw() -> void:
		var icon: Texture2D = UITheme.hud_icon("box")
		for i in Company.JOBS_PER_DAY:
			var r := Rect2(i * 44.0, 0, 38, 40)
			var slot := ComputerScreen.box(Color(1, 1, 1, 0.1), 10, 2)
			slot.border_color = Color(1, 1, 1, 0.28)
			draw_style_box(slot, r)
			if i < done and icon != null:
				draw_texture_rect(icon, Rect2(r.position + Vector2(3, 4), Vector2(32, 32)), false)
