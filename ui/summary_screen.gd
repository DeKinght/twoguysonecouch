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

## Odstęp między kolejnymi kartami nagród [s].
const CARD_INTERVAL: float = 0.4

var data: Dictionary = {}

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
	center.theme = UITheme.get_theme()
	add_child(center)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	center.add_child(columns)

	var panel := PanelContainer.new()
	columns.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	_build_awards_panel(columns)

	if data.has("lines"):
		_build_review_panel(columns)
		_build_result(box)
		return

	var early: bool = data["early"]
	_label(box, "ZLECENIE ZAKOŃCZONE" if early else "CZAS MINĄŁ", 28, Color.WHITE, true)
	_label(box, "W busie: %d / %d przedmiotów" % [data["loaded"], data["total"]], 18, Color.WHITE, true)
	box.add_child(HSeparator.new())

	var base_pay: int = data["base_pay"]
	var damage: int = Ledger.total_lost()
	var missing_value: int = data["missing_value"]
	var missing_count: int = data["missing_count"]
	var result: int = base_pay - damage - missing_value

	_label(box, "Zapłata od klienta: %d zł" % base_pay)
	_label(box, "Szkody: −%d zł" % damage, 18, Color(1.0, 0.6, 0.5))
	if missing_count > 0:
		_label(box, "Niedowiezione (%d szt.): −%d zł" % [missing_count, missing_value], 18, Color(1.0, 0.6, 0.5))
	box.add_child(HSeparator.new())

	_label(box, "Straty wg graczy:", 18, Color(0.8, 0.8, 0.8))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 170)
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	_fill_damage_list(list)

	box.add_child(HSeparator.new())
	var color: Color = Color(0.5, 1.0, 0.5) if result >= 0 else Color(1.0, 0.4, 0.4)
	_label(box, "WYNIK: %d zł" % result, 30, color, true)

	_add_button(box)


## Rozliczenie zlecenia z miasta (JobCatalog.compute_result).
func _build_result(box: VBoxContainer) -> void:
	_label(box, "ZLECENIE ZAKOŃCZONE" + ("  (PO CZASIE)" if data.get("late", false) else ""), 28, Color.WHITE, true)
	_label(box, data.get("title", ""), 20, Color(0.85, 0.85, 0.85), true)
	var clip: Control = HelmetCam.make_player()  # kask z kamerką: wpadka dnia
	if clip != null:
		box.add_child(clip)
	_label(box, "Dowiezione: %d / %d    •    Na swoim miejscu: %d / %d" % [data.get("delivered", 0),
			data.get("total", 0), data.get("placed", 0), data.get("total", 0)], 18, Color.WHITE, true)
	box.add_child(HSeparator.new())
	for line: Array in data["lines"]:
		var amount: int = line[1]
		_label(box, "%s:  %s%d zł" % [line[0], "+" if amount >= 0 else "−", absi(amount)], 18,
				Color.WHITE if amount >= 0 else Color(1.0, 0.6, 0.5))
	box.add_child(HSeparator.new())
	_label(box, "Straty wg graczy:", 18, Color(0.8, 0.8, 0.8))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 130)
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	_fill_damage_list(list)
	box.add_child(HSeparator.new())
	var total: int = data["total_pay"]
	_label(box, "WYPŁATA: %d zł" % total, 30, Color(0.5, 1.0, 0.5) if total >= 0 else Color(1.0, 0.4, 0.4), true)
	_label(box, "Trafia na konto firmy (stan: %d zł)" % Company.money, 14, Color(0.7, 0.7, 0.7), true)
	if Company.debt > 0:
		_label(box, "Dzień %d, zlecenie %d z %d   •   rata %s %s" % [Company.day, Company.day_jobs, Company.JOBS_PER_DAY,
				ComputerScreen._money(Company.rate_due()), Company.when_text(Company.days_to_rate())], 16, Color(1.0, 0.82, 0.35), true)
	_build_theft(box)
	var close := Button.new()
	close.text = "Zamknij"
	close.pressed.connect(func() -> void:
		Net.input_locked = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		queue_free())
	box.add_child(close)


## Lepkie ręce (LootTracker.outcome): co się "przykleiło" i nie wyszło na jaw - brudna gotówka
## i fanty do kryjówki (paser na darkwebie). Kara za odkryte braki jest już w liniach wyżej.
func _build_theft(box: VBoxContainer) -> void:
	var theft: Dictionary = data.get("theft", {})
	var cash: int = int(theft.get("cash", 0))
	var hideout: Array = theft.get("hideout", [])
	if cash <= 0 and hideout.is_empty():
		if int(theft.get("caught", 0)) > 0 and int(theft.get("taken", 0)) == 0:
			_label(box, "Lepkie ręce: przyłapani, nic nie wynieśliście", 15, Color(1.0, 0.6, 0.5), true)
		return
	var parts: PackedStringArray = []
	if cash > 0:
		parts.append("brudna gotówka +%d zł" % cash)
	if not hideout.is_empty():
		var names: PackedStringArray = []
		for it: Dictionary in hideout:
			names.append(String(it.get("name", "?")).to_lower())
		parts.append("do kryjówki: " + ", ".join(names))
	_label(box, "Lepkie ręce: " + "  •  ".join(parts), 15, Color(1.0, 0.82, 0.35), true)


func _fill_damage_list(list: VBoxContainer) -> void:
	var totals: Dictionary = Ledger.totals_by_peer()
	if totals.is_empty():
		_label(list, "Brak szkód - brawo!", 16, Color(0.6, 1.0, 0.6))
		return
	var ids: Array = totals.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return totals[a] > totals[b])
	var details: Array[Dictionary] = Ledger.breakdown()
	for id: int in ids:
		_label(list, "%s: −%d zł" % [Ledger.display_name(id), totals[id]], 18)
		for d in details:
			if d["peer"] == id:
				_label(list, "      %s (%d×)  −%d zł" % [d["item"], d["hits"], d["loss"]], 15, Color(0.8, 0.8, 0.8))


func _add_button(box: VBoxContainer) -> void:
	var offline: bool = multiplayer.multiplayer_peer is OfflineMultiplayerPeer
	if offline or multiplayer.is_server():
		var button := Button.new()
		button.text = "Wróć do menu" if offline else "Wróć do lobby"
		button.pressed.connect(_on_back_pressed)
		box.add_child(button)
	else:
		_label(box, "Czekaj, aż host wróci do lobby...", 16, Color(0.8, 0.8, 0.8), true)


func _on_back_pressed() -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		Net.input_locked = false
		get_tree().change_scene_to_file(Net.MENU_SCENE)
	else:
		Net.return_to_lobby()


func _label(parent: Control, text: String, size: int = 18, color: Color = Color.WHITE,
		centered: bool = false) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)


# --- Wyróżnienia zmiany (nagrody) --------------------------------------------------------

func _build_awards_panel(parent: Control) -> void:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(440, 0)
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var title := Label.new()
	title.theme_type_variation = "HeadingLabel"
	title.text = "Wyróżnienia zmiany"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_awards_box = VBoxContainer.new()
	_awards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_awards_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_awards_box)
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
		wait.text = "Kierownik liczy, kto się obijał..."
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
	var panel := PanelContainer.new()
	parent.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(470, 0)
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var title := Label.new()
	title.theme_type_variation = "HeadingLabel"
	title.text = "Opinia klienta"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	_review_box = VBoxContainer.new()
	_review_box.add_theme_constant_override("separation", 12)
	col.add_child(_review_box)
	var recent: Dictionary = Company.reviews[0] if not Company.reviews.is_empty() else {}
	if not recent.is_empty() and _is_this_job(recent):
		_show_review.call_deferred(recent)
	else:
		var wait := Label.new()
		wait.theme_type_variation = "MutedLabel"
		wait.text = "Klient pisze opinię..."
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
	card.photo_size = 130.0
	card.text_width = 290.0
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
	rep.text = "Ocena firmy: %s ★  (%d %s)" % [("%.1f" % Company.reputation()).replace(".", ","),
			Company.review_total(), ReviewCard.opinions_word(Company.review_total())]
	_review_box.add_child(rep)


## Karta: gracz (jego kolor) i wartość, nazwa nagrody (duża, kolorowa), żart.
func _award_card(peer: int, player_name: String, award: Dictionary, value: float) -> Control:
	var color: Color = award.get("color", UITheme.HUD_YELLOW)
	var style := StyleBoxFlat.new()
	style.bg_color = UITheme.SECONDARY
	style.set_corner_radius_all(14)
	style.border_color = color
	style.border_width_left = 8
	style.content_margin_left = 18
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 10
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", style)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	card.add_child(v)

	var top := HBoxContainer.new()
	v.add_child(top)
	var who := Label.new()
	who.text = player_name
	who.add_theme_font_size_override("font_size", 17)
	who.add_theme_color_override("font_color", UITheme.player_color(peer))
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.clip_text = true
	top.add_child(who)
	var value_str: String = AwardCatalog.value_text(award, value)
	if value_str != "":
		var val := Label.new()
		val.text = value_str
		val.add_theme_font_size_override("font_size", 16)
		val.add_theme_color_override("font_color", UITheme.TAPE)
		top.add_child(val)

	var name_label := Label.new()
	name_label.text = award["name"]
	name_label.add_theme_font_override("font", UITheme.title_font())
	name_label.add_theme_font_size_override("font_size", 26)
	name_label.add_theme_color_override("font_color", color)
	name_label.add_theme_color_override("font_outline_color", UITheme.TEXT_DARK)
	name_label.add_theme_constant_override("outline_size", 6)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(name_label)

	var joke := Label.new()
	joke.theme_type_variation = "MutedLabel"
	joke.text = "„%s”" % award["joke"]
	joke.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(joke)
	return card


## Nagroda zespołowa: jedna linia pod kartami.
func _team_line(award: Dictionary) -> Control:
	var label := Label.new()
	label.text = "★ CAŁA EKIPA: %s - „%s”" % [award.get("name", "?"), award.get("joke", "")]
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", UITheme.TAPE)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = 440.0  # zawijanie potrzebuje szerokości
	return label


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
