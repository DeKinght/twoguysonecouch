extends ComputerApp
## Aplikacja "Zlecenia": legalne przeprowadzki z tablicy (JobBoard) i trwające zlecenie
## ("Zakończ zlecenie"). Przyjęcie zgłasza JobComputer - zlecenie widzą wszyscy gracze.
## Konkurencja (JobComputer.market, RivalCatalog): każda oferta ma licznik - po czasie zgarnia ją
## inna firma; przetarg (zamiast "Przyjmij" - "Złóż ofertę") wygrywa firma z lepszą oceną.

var _list: VBoxContainer
var _accept_buttons: Dictionary = {}  ## id zlecenia -> Button
## id zlecenia -> {card, timer: Label, bar: ProgressBar, total: float}
var _cards: Dictionary = {}
var _shown_key: String = "-"
var _sub: Label
var _notice: Label
var _notice_tween: Tween
## Panel trwającego zlecenia (postęp, wypłata, "Zakończ zlecenie").
var _active: PanelContainer
var _active_title: Label
var _active_status: Label
var _active_blocker: Label
var _finish: Button
var _active_timer: float = 0.0


func build() -> void:
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_theme_stylebox_override("panel", ComputerScreen.box(UITheme.BG_DARK, 0, 0))
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var body := MarginContainer.new()
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		body.add_theme_constant_override("margin_" + side, 34 if side != "top" else 22)
	add_child(body)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	body.add_child(content)

	var head := HBoxContainer.new()
	content.add_child(head)
	var header := ComputerScreen.label("Dostępne zlecenia", 34, UITheme.TEXT, UITheme.title_font())
	header.theme_type_variation = "HeadingLabel"
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(header)
	_sub = ComputerScreen.label("", 18, UITheme.MUTED)
	_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_sub)
	_notice = ComputerScreen.label("", 22, UITheme.TEXT, UITheme.title_font())
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.modulate.a = 0.0
	content.add_child(_notice)
	computer.market_notice.connect(_show_notice)
	content.add_child(_build_active_panel())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 16)
	scroll.add_child(_list)
	refresh()


func tick(delta: float) -> void:
	_active_timer -= delta
	if _active_timer <= 0.0:
		_active_timer = 0.25
		_refresh_active()
		_refresh_timers()


## Komunikat rynku (konkurencja zabrała ofertę / wynik przetargu) nad listą.
func _show_notice(text: String, style: String) -> void:
	if _notice == null:
		return
	_notice.text = text
	_notice.add_theme_color_override("font_color", UITheme.DANGER_HOVER if style == "CartoonRed" else Color(0.5, 1.0, 0.55))
	if _notice_tween != null:
		_notice_tween.kill()
	_notice.modulate.a = 1.0
	_notice_tween = create_tween()
	_notice_tween.tween_interval(6.0)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.6)


## Liczniki ofert i stan "przejęte przez konkurencję".
func _refresh_timers() -> void:
	for job_id: String in _cards:
		var e: Dictionary = computer.market_entry(job_id)
		if e.is_empty():
			continue
		var c: Dictionary = _cards[job_id]
		var timer: Label = c["timer"]
		var bar: ProgressBar = c["bar"]
		var taken: String = String(e["taken"])
		if taken != "":
			(c["card"] as Control).modulate = Color(0.6, 0.6, 0.6)
			timer.text = "Zgarnęła je firma %s  •  nowa oferta za %s" % [RivalCatalog.display_name(taken),
					JobSession.format_time(float(e["back"]))]
			timer.add_theme_color_override("font_color", UITheme.DANGER_HOVER)
			bar.value = 0.0
			continue
		(c["card"] as Control).modulate = Color.WHITE
		var left: float = float(e["left"])
		if computer.accepted_job != "":
			timer.text = "Oferta czeka - trwa zlecenie"
			timer.add_theme_color_override("font_color", UITheme.MUTED)
		elif Company.day_over():
			timer.text = "Oferta czeka do rana"
			timer.add_theme_color_override("font_color", UITheme.MUTED)
		else:
			timer.text = "Oferta ważna jeszcze: %s" % JobSession.format_time(left)
			timer.add_theme_color_override("font_color", UITheme.DANGER_HOVER if left < 60.0 else UITheme.TEXT)
		bar.value = left / maxf(float(c["total"]), 1.0)

## Stan przycisków "Przyjmij" (przyjęte zlecenie widzą wszyscy).
func refresh() -> void:
	if _list == null:
		return
	var key: String = ",".join(computer.market.map(func(e: Dictionary) -> String: return e["id"]))
	if _shown_key != key:
		_rebuild_list(key)
	var today: String = "Dzień %d, zlecenia %d z %d" % [Company.day, Company.day_jobs, Company.JOBS_PER_DAY] if Company.debt > 0 \
			else "Giełda zleceń przeprowadzkowych"
	_sub.text = today + "  •  wasza ocena: %s" % (
			"%s★" % RivalCatalog.fmt(Company.reputation()) if not Company.reviews.is_empty() else "brak (nowa firma)")
	_refresh_active()
	_refresh_timers()
	for job_id: String in _accept_buttons:
		var button: Button = _accept_buttons[job_id]
		var tender: bool = JobBoard.get_offer(job_id).get("tender", false)
		if String(computer.market_entry(job_id).get("taken", "")) != "":
			button.disabled = true
			button.text = "Przejęte"
			button.tooltip_text = ""
		elif Company.day_over() and computer.accepted_job == "":
			button.disabled = true
			button.text = "Na dziś koniec"
			button.tooltip_text = "Najpierw prześpijcie się w łóżku"
		elif computer.accepted_job == "":
			button.disabled = false
			button.text = "Złóż ofertę" if tender else "Przyjmij"
			button.tooltip_text = "Klient wybierze firmę z lepszą oceną" if tender else ""
		elif computer.is_free_roam():
			button.disabled = true
			button.text = "Trwa wolna jazda"
		elif computer.accepted_job == job_id:
			button.disabled = true
			button.text = "Przyjęte ✓"
			button.tooltip_text = "Przyjął: %s" % Net.get_player_name(computer.accepted_by)
		else:
			button.disabled = true
			button.text = "Niedostępne"


## Karty ofert z aktualnej tablicy (JobBoard - nowa po każdym zakończonym zleceniu).
func _rebuild_list(key: String) -> void:
	_shown_key = key
	_accept_buttons.clear()
	_cards.clear()
	for c in _list.get_children():
		c.queue_free()
	for e: Dictionary in computer.market:
		var job: Dictionary = JobBoard.get_offer(e["id"])
		if not job.is_empty():
			_list.add_child(_build_job_card(job))
	var more := Label.new()
	more.text = "Nie śpijcie - konkurencja też przegląda tę giełdę. Zabrane oferty po chwili zastąpią nowe." \
			if not computer.market.is_empty() else "Brak zleceń - nie ma domów w scenes/houses."
	more.theme_type_variation = "MutedLabel"
	more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_list.add_child(more)


func _build_job_card(job: Dictionary) -> Control:
	var card := PanelContainer.new()
	var style := ComputerScreen.box(UITheme.PANEL, 16, 2)
	style.border_color = UITheme.PANEL_BORDER
	card.add_theme_stylebox_override("panel", style)
	# Najechanie na kartę: lekko jaśniejsze tło i obramowanie w kolorze kartonu.
	card.mouse_entered.connect(func() -> void: ComputerScreen.tween_style(card, style, UITheme.SECONDARY, UITheme.PRIMARY))
	card.mouse_exited.connect(func() -> void: ComputerScreen.tween_style(card, style, UITheme.PANEL, UITheme.PANEL_BORDER))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	card.add_child(ComputerScreen.padded(row, 16, 16))

	# Fotka klienta w mieszkaniu, gest zależny od zlecenia (ClientPersona.job_mood).
	var client: Dictionary = ClientPersona.of(job)
	var mood: Dictionary = ClientPersona.job_mood(job)
	var picture := SelfiePhoto.new()
	picture.variant = int(client.get("variant", 0))
	picture.look = int(client.get("look", 1))
	picture.pose = mood["pose"]
	picture.room = true
	picture.boxes = mood["boxes"]
	picture.render_size = Vector2i(400, 256)
	picture.custom_minimum_size = Vector2(250, 160)
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", ComputerScreen.box(UITheme.TAPE, 10, 0))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	frame.custom_minimum_size = Vector2(250, 160)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(picture)
	frame.add_child(holder)
	row.add_child(frame)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	info.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(info)

	info.add_child(ComputerScreen.label(job["title"], 40, UITheme.TEXT, UITheme.title_font()))
	var stars := StarRow.new()
	stars.filled = job.get("stars", 0)
	info.add_child(stars)

	# Najważniejsze liczby: czas, wartość mienia (do pilnowania) i wynagrodzenie firmy.
	var facts := HBoxContainer.new()
	facts.add_theme_constant_override("separation", 26)
	facts.mouse_filter = Control.MOUSE_FILTER_PASS
	info.add_child(facts)
	for fact: Array in [["Czas", "%d min" % roundi(JobCatalog.time_limit(job) / 60.0), UITheme.TEXT],
			["Do przewiezienia", "%d %s" % [JobCatalog.required_items(job).size(), "rzeczy"], UITheme.TEXT],
			["Wartość", ComputerScreen._money(JobCatalog.cargo_value(job)), UITheme.TEXT],
			["Wynagrodzenie", ComputerScreen._money(JobCatalog.perfect_pay(job)), UITheme.PRIMARY]]:
		facts.add_child(ComputerScreen.label("%s: %s" % [fact[0], fact[1]], 20, fact[2]))

	# Konkurencja: przetarg (kto startuje, szansa) albo kto czyha na ofertę + licznik.
	var rival: String = String(job.get("rival", ""))
	if job.get("tender", false):
		var theirs: float = float(Company.rival_state(rival)["rep"])
		var chance: float = RivalCatalog.tender_chance(Company.rating(), theirs)
		info.add_child(ComputerScreen.label("PRZETARG (płaci więcej)  •  startuje też %s (%s★)  •  wasza szansa: ok. %d%%" % [
				RivalCatalog.display_name(rival), RivalCatalog.fmt(theirs), roundi(chance * 100.0)], 19, UITheme.TAPE))
	elif rival != "":
		info.add_child(ComputerScreen.label("Na to zlecenie czyha też: %s" % RivalCatalog.display_name(rival), 18,
				UITheme.MUTED))
	info.add_child(trait_row(job))
	var timer_row := HBoxContainer.new()
	timer_row.add_theme_constant_override("separation", 14)
	timer_row.mouse_filter = Control.MOUSE_FILTER_PASS
	info.add_child(timer_row)
	var timer := ComputerScreen.label("", 19, UITheme.TEXT)
	timer_row.add_child(timer)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.custom_minimum_size = Vector2(220, 10)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", ComputerScreen.box(Color(0, 0, 0, 0.35), 5, 0))
	bar.add_theme_stylebox_override("fill", ComputerScreen.box(UITheme.PRIMARY, 5, 0))
	timer_row.add_child(bar)
	_cards[job["id"]] = {"card": card, "timer": timer, "bar": bar,
			"total": float(job.get("offer_time", JobBoard.OFFER_TIME.y))}

	var desc := ComputerScreen.label(job["description"], 18, UITheme.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(desc)

	var accept := Button.new()
	accept.text = "Przyjmij"
	accept.theme_type_variation = "PrimaryButton"  # kolor kartonu, jaśnieje po najechaniu
	accept.custom_minimum_size = Vector2(190, 0)
	accept.size_flags_vertical = Control.SIZE_SHRINK_END
	accept.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accept.pressed.connect(func() -> void: computer.request_accept(job["id"]))
	UITheme.juice(accept)
	row.add_child(accept)
	_accept_buttons[job["id"]] = accept
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	return card


## Panel nad listą: trwające zlecenie i jego zakończenie.
func _build_active_panel() -> Control:
	_active = PanelContainer.new()
	var style := ComputerScreen.box(UITheme.PANEL, 16, 3)
	style.border_color = UITheme.PRIMARY
	_active.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	_active.add_child(ComputerScreen.padded(row, 18, 14))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	row.add_child(col)
	_active_title = ComputerScreen.label("", 28, UITheme.TAPE, UITheme.title_font())
	col.add_child(_active_title)
	_active_status = ComputerScreen.label("", 20, UITheme.TEXT)
	col.add_child(_active_status)
	_active_blocker = ComputerScreen.label("", 18, UITheme.DANGER_HOVER)
	col.add_child(_active_blocker)
	_finish = Button.new()
	_finish.text = "Zakończ zlecenie"
	_finish.theme_type_variation = "PrimaryButton"
	_finish.custom_minimum_size = Vector2(240, 0)
	_finish.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_finish.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_finish.pressed.connect(_on_finish)
	UITheme.juice(_finish)
	row.add_child(_finish)
	_active.visible = false
	return _active


func _on_finish() -> void:
	if computer.accepted_job != "":
		computer.request_finish()


func _refresh_active() -> void:
	if _active == null:
		return
	var night: bool = computer.accepted_job == "" and Company.day_over()
	_active.visible = computer.accepted_job != "" or night
	if not _active.visible:
		return
	if night:
		var due: int = Company.rate_due()
		var short: int = Company.rate_short()
		_active_title.text = "Dzień %d: trzy zlecenia zrobione. Prześpijcie się, w pokoju na piętrze są łóżka" % Company.day
		_active_status.text = "Najbliższa rata z głowy." if due <= 0 else "Rata %s %s, na koncie %s." % [ComputerScreen._money(due),
				Company.when_text(Company.days_to_rate()), ComputerScreen._money(Company.money)]
		_active_blocker.text = Bed.warning() if short > 0 else ""
		_active_blocker.visible = short > 0
		_finish.visible = false
		return
	_finish.visible = true
	var job: Dictionary = computer.get_job(computer.accepted_job)
	_finish.text = "Zakończ jazdę" if computer.is_free_roam() else "Zakończ zlecenie"
	if computer.is_free_roam():
		_active_title.text = "Trwa: wolna jazda po mieście"
		_active_status.text = "Bez zlecenia i wypłaty. Wróćcie do Siedziby i zamknijcie bramę, żeby zakończyć."
		var free_blocker: String = computer.finish_blocker()
		_active_blocker.text = free_blocker
		_active_blocker.visible = free_blocker != ""
		_finish.disabled = free_blocker != ""
		_finish.tooltip_text = free_blocker
		return
	_active_title.text = "Trwa: %s" % job.get("title", "zlecenie")
	var s: JobSession = computer.session if is_instance_valid(computer.session) else null
	if s != null:
		var clock: String = JobSession.format_time(s.time_left) if s.time_left > 0.0 else "po czasie!"
		_active_status.text = "Pozostało: %s    •    Dowiezione: %d / %d    •    Na miejscu: %d / %d    •    Wypłata teraz: %s" % [
			clock, s.delivered_count, s.total_count, s.placed_count, s.total_count, ComputerScreen._money(s.projected_pay())]
	else:
		_active_status.text = "Wynagrodzenie: %s" % ComputerScreen._money(JobCatalog.perfect_pay(job))
	var blocker: String = computer.finish_blocker()
	_active_blocker.text = blocker
	_active_blocker.visible = blocker != ""
	_finish.disabled = blocker != ""
	_finish.tooltip_text = blocker


## Pięć gwiazdek (obrys = pusta, wypełnienie = zdobyta). Bez podpisu.
class StarRow extends Control:
	var filled: int = 0
	const COUNT: int = 5
	const STAR: float = 30.0
	const GAP: float = 6.0

	func _init() -> void:
		custom_minimum_size = Vector2(COUNT * (STAR + GAP), STAR)
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		for i in COUNT:
			var center := Vector2(i * (STAR + GAP) + STAR * 0.5, STAR * 0.5)
			var pts := PackedVector2Array()
			for k in 10:
				var r: float = STAR * (0.5 if k % 2 == 0 else 0.22)
				var a: float = -PI / 2.0 + k * PI / 5.0
				pts.append(center + Vector2(cos(a), sin(a)) * r)
			if i < filled:
				draw_colored_polygon(pts, UITheme.TAPE)
			var closed_pts := pts.duplicate()
			closed_pts.append(pts[0])
			draw_polyline(closed_pts, UITheme.TAPE, 2.0, true)


## Charakter klienta (ClientPersona.TRAITS): plakietka z nazwą, opis, zaleta i wada.
static func trait_row(job: Dictionary) -> Control:
	var info: Dictionary = ClientPersona.trait_info(ClientPersona.trait_of(job))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", ComputerScreen.box(info["color"], 8, 0))
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.add_child(ComputerScreen.padded(ComputerScreen.label(String(info["name"]).to_upper(), 16, Color.WHITE,
			UITheme.title_font()), 10, 2))
	row.add_child(pill)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var short := ComputerScreen.label(info["short"], 17, UITheme.TEXT)
	short.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(short)
	text.add_child(ComputerScreen.label("+ %s    − %s" % [info["plus"], info["minus"]], 15, UITheme.MUTED))
	return row
