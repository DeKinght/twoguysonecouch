extends ComputerApp
## Aplikacja "Konto bankowe" (KartonBank). Zakładki:
##   Pulpit   - stan konta z wykresem, najbliższa rata, ostatnie operacje,
##   Kredyt   - kalendarz rat i wpłata przed terminem (suwak),
##   Usługi   - lokata, polisa na zlecenie, odroczenie raty,
##   Historia - wszystkie operacje z filtrem i stanem konta po każdej.
## Dane i zasady trzyma autoload Company; o wszystkim decyduje host (request_repay, request_service).
## Obrazki 3D: assets/ui/bank (tools/ui/bank_art.py); mina świnki zależy od tego, czy jest na ratę.
## Raty bank ściąga sam, gdy ekipa idzie spać (Company.server_sleep).

const BG: Color = Color(0.88, 0.935, 0.925)
const CARD: Color = Color(1, 1, 1)
const NAVY: Color = Color(0.075, 0.13, 0.21)
const NAVY_SOFT: Color = Color(0.08, 0.17, 0.29)
const HEAD: Color = Color(0.025, 0.25, 0.26)
const HEAD_ON: Color = Color(0.05, 0.37, 0.37)
const ART: String = "res://assets/ui/bank/%s.png"
const TEAL: Color = Color(0.07, 0.53, 0.5)
const TEAL_DARK: Color = Color(0.04, 0.36, 0.35)
const MINT: Color = Color(0.42, 0.88, 0.78)
const PALE: Color = Color(0.9, 0.965, 0.955)
const GREY: Color = Color(0.39, 0.45, 0.52)
const LINE: Color = Color(0.86, 0.885, 0.905)
const RED: Color = Color(0.78, 0.18, 0.18)
const GREEN: Color = Color(0.08, 0.54, 0.27)
const AMBER: Color = Color(0.72, 0.45, 0.03)
const ACCOUNT_NO: String = "Account 0000 0002 0001 (not a typo)"
const PAGES: Array[String] = ["Dashboard", "Loan", "Services", "History"]
const FILTERS: Array[String] = ["All", "Money In", "Money Out"]
const RECENT: int = 7

var _tabs: Array[Button] = []
var _pages: Array[Control] = []
var _page: int = 0
var _toast: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
## Co powiedzieć, gdy host potwierdzi operację (historia się zmieni).
var _pending: String = ""
var _history_key: String = "-"

# Pulpit
var _balance: Label
var _today: Label
var _chart: BalanceChart
var _next_title: Label
var _pigs: Array[Picture] = []
## Liczby, które dojeżdżają do nowej wartości: Label -> [pokazana, docelowa, wzór tekstu]
var _counters: Dictionary = {}
var _next_sum: Label
var _next_when: Label
var _next_bar: Bar
var _next_note: Label
var _next_pay: Button
var _recent: VBoxContainer
var _day: Array = []                  ## podsumowanie dnia: [podpis, kwota, wiersz]
# Kredyt
var _debt: Label
var _debt_sub: Label
var _debt_bar: Bar
var _rates: HBoxContainer
var _pay_box: VBoxContainer
var _slider: HSlider
var _amount: int = 0
var _pay: Button
var _pay_note: Label
var _pay_after: Label
# Usługi: id -> {status: Label, buttons: [[Button, id usługi, kwota]]}
var _services: Dictionary = {}
# Historia
var _filter: int = 0
var _filter_buttons: Array[Button] = []
var _history: VBoxContainer


func build() -> void:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.offset_top = HEAD_H * 0.5                       # pod paskiem: nie wystaje z jego zaokrąglonych rogów
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	_build_header(column)
	var host := MarginContainer.new()
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		host.add_theme_constant_override("margin_" + side, 28 if side in ["left", "right"] else 24)
	column.add_child(host)
	_pages = [_build_home(), _build_loan(), _build_services(), _build_history()]
	for p in _pages:
		host.add_child(p)
	_build_toast()
	_open_page(0)
	refresh()


func on_open() -> void:
	_open_page(0)
	refresh()


## Esc na podstronie wraca na pulpit banku.
func handle_cancel() -> bool:
	if _page == 0:
		return false
	_open_page(0)
	return true


func _open_page(index: int) -> void:
	if index != _page or not _pages[index].visible:
		var page: Control = _pages[index]
		page.modulate.a = 0.0
		page.create_tween().tween_property(page, "modulate:a", 1.0, 0.18)
	_page = index
	for i in _pages.size():
		_pages[i].visible = i == index
		_tabs[i].set_pressed_no_signal(i == index)


func refresh() -> void:
	if _history == null:
		return
	_refresh_home()
	_refresh_loan()
	_refresh_services()
	var key: String = "%d|%s|%d" % [Company.history.size(), str(Company.history.slice(0, 2)), Company.money]
	if key != _history_key:
		var first: bool = _history_key == "-"
		_history_key = key
		_fill_history(_recent, RECENT, 0)
		_fill_history(_history, Company.HISTORY_MAX, _filter)
		if not first and _pending != "":
			_show_toast(_pending)
			_pending = ""


func tick(delta: float) -> void:
	for label: Label in _counters:
		var c: Array = _counters[label]
		if c[0] != c[1]:
			c[0] = move_toward(lerpf(c[0], c[1], minf(delta * 9.0, 1.0)), c[1], delta * 60.0)
			label.text = String(c[2]) % _money(roundi(c[0]))


func _count_to(label: Label, value: int, pattern: String = "%s") -> void:
	if not _counters.has(label):
		_counters[label] = [float(value), float(value), pattern]
	var c: Array = _counters[label]
	c[1] = float(value)
	c[2] = pattern
	label.text = pattern % _money(roundi(c[0]))


# --- Nagłówek ------------------------------------------------------------------------------

func _build_header(into: Control) -> void:
	var logo := _picture("logo", Vector2(56, 56))
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := header(into, HEAD, "CardboardBank", logo)
	var gap := Control.new()
	gap.custom_minimum_size.x = 26
	row.add_child(gap)
	for i in PAGES.size():
		var b := Button.new()
		b.text = PAGES[i]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(130, HEAD_H)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_size_override("font_size", 23)
		b.add_theme_font_override("font", UITheme.hud_font(700))
		var on := ComputerScreen.box(HEAD_ON, 0, 0)
		on.border_width_bottom = 5
		on.border_color = MINT
		b.add_theme_stylebox_override("normal", ComputerScreen.box(HEAD, 0, 0))
		b.add_theme_stylebox_override("hover", ComputerScreen.box(HEAD.lerp(HEAD_ON, 0.6), 0, 0))
		b.add_theme_stylebox_override("pressed", on)
		b.add_theme_stylebox_override("hover_pressed", on)
		b.add_theme_color_override("font_color", Color(0.76, 0.83, 0.89))
		for key in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(key, Color.WHITE)
		b.pressed.connect(_open_page.bind(i))
		row.add_child(b)
		_tabs.append(b)
	var company := _text("Two Guys One Couch LLC", 19, Color(0.76, 0.83, 0.89))
	company.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	company.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	company.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(company)
	close_box(row)


# --- Pulpit --------------------------------------------------------------------------------

func _build_home() -> Control:
	var page := HBoxContainer.new()
	page.add_theme_constant_override("separation", 22)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.3
	left.add_theme_constant_override("separation", 22)
	page.add_child(left)

	# Konto: granatowa karta z wykresem w tle.
	var account := PanelContainer.new()
	account.size_flags_vertical = Control.SIZE_EXPAND_FILL
	account.add_theme_stylebox_override("panel", _shadowed(ComputerScreen.box(NAVY_SOFT, 24, 0)))
	left.add_child(account)
	account.add_child(Glow.new())
	var acc := VBoxContainer.new()
	acc.add_theme_constant_override("separation", 0)
	account.add_child(ComputerScreen.padded(acc, 32, 22))
	var top := HBoxContainer.new()
	acc.add_child(top)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(words)
	words.add_child(_text("Business Account", 23, Color(0.86, 0.95, 0.95), true))
	words.add_child(_text(ACCOUNT_NO, 19, Color(0.68, 0.82, 0.84)))
	_balance = _text("", 84, Color.WHITE, true)
	words.add_child(_balance)
	_today = _text("", 21, MINT)
	words.add_child(_today)
	top.add_child(_picture("bank", Vector2(230, 216)))
	_chart = BalanceChart.new()
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chart.custom_minimum_size.y = 150
	acc.add_child(_chart)

	# Najbliższa rata.
	var rate_row := HBoxContainer.new()
	rate_row.add_theme_constant_override("separation", 24)
	_card(left).add_child(rate_row)
	_pigs.append(_picture("swinka_happy", Vector2(196, 190)))
	rate_row.add_child(_pigs[0])
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rate_row.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	_next_title = _text("", 24, NAVY, true)
	_next_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_next_title)
	_next_when = _text("", 20, NAVY)
	head.add_child(_next_when)
	var sums := HBoxContainer.new()
	sums.add_theme_constant_override("separation", 20)
	col.add_child(sums)
	_next_sum = _text("", 54, NAVY, true)
	_next_sum.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sums.add_child(_next_sum)
	var more := _button("Payment Calendar", CARD, NAVY)
	more.pressed.connect(_open_page.bind(1))
	sums.add_child(more)
	_next_pay = _button("Pay Now", TEAL)
	_next_pay.pressed.connect(func() -> void: _repay(Company.rate_due()))
	sums.add_child(_next_pay)
	_next_bar = Bar.new()
	_next_bar.custom_minimum_size.y = 24
	col.add_child(_next_bar)
	_next_note = _wrap(_text("", 20, GREY))
	col.add_child(_next_note)

	var right := _card(page, true)
	var right_head := HBoxContainer.new()
	right.add_child(right_head)
	var recent_title := _text("Recent Transactions", 24, NAVY, true)
	recent_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_head.add_child(recent_title)
	var all := _button("Full History", CARD, NAVY)
	all.pressed.connect(_open_page.bind(3))
	right_head.add_child(all)
	_recent = VBoxContainer.new()
	_recent.add_theme_constant_override("separation", 0)
	right.add_child(_recent)
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(push)
	# Podsumowanie dnia: zarobione, wydane i czy starcza na ratę.
	var sum := PanelContainer.new()
	sum.add_theme_stylebox_override("panel", ComputerScreen.box(PALE, 18, 0))
	right.add_child(sum)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	sum.add_child(ComputerScreen.padded(rows, 20, 14))
	for i in 3:
		var line := HBoxContainer.new()
		rows.add_child(line)
		var what := _text("", 21, NAVY)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(what)
		var much := _text("", 23, NAVY, true)
		line.add_child(much)
		_day.append([what, much, line])
	return page


func _refresh_home() -> void:
	_count_to(_balance, Company.money)
	_balance.add_theme_color_override("font_color", Color.WHITE if Company.money >= 0 else Color(1.0, 0.6, 0.56))
	var plus: int = 0
	var minus: int = 0
	for h: Dictionary in Company.history:
		if int(h.get("day", 0)) == Company.day:
			plus += maxi(int(h["amount"]), 0)
			minus += mini(int(h["amount"]), 0)
	_today.text = "Nothing today" if plus == 0 and minus == 0 else "Today  +%s   %s" % [_money(plus), _money(minus) if minus < 0 else ""]
	if not Company.deposit.is_empty():
		_today.text += "   •   %s in a deposit" % _money(int(Company.deposit["amount"]))
	_chart.queue_redraw()

	var due: int = Company.rate_due()
	var have: int = Company.funds()
	var days: int = Company.days_to_rate()
	_day_row(0, "Earned today", _money(plus), GREEN if plus > 0 else GREY)
	_day_row(1, "Spent today", _money(-minus), NAVY if minus < 0 else GREY)
	_day_row(2, "Still short for the payment" if have < due else "Left after the payment", _money(absi(due - have)), RED if have < due else GREEN)
	(_day[2][2] as Control).visible = Company.debt > 0 and due > 0
	for pig in _pigs:
		pig.show_art(_pig_mood())
	_next_pay.visible = due > 0
	_next_bar.visible = due > 0
	if Company.debt <= 0:
		_next_title.text = "Creative Mode" if Company.creative else "Loan Paid Off"
		_next_when.text = ""
		_next_sum.text = "$0 debt"
		_next_sum.add_theme_color_override("font_color", GREEN)
		_next_note.text = "No loan, no payments. The account refills itself." if Company.creative else "The HQ and the van are yours. The bank wants nothing more from you. It hurts them to say it."
		return
	_next_title.text = "Payment %d of %d" % [Company.rate_no + 1, Company.LOAN_RATES.size()]
	_next_when.text = "due tonight" if days == 0 else ("due tomorrow night" if days == 1 else "due in %d days" % days)
	_next_when.visible = due > 0
	_next_when.add_theme_color_override("font_color", RED if days == 0 and due > have else GREY)
	_next_sum.text = _money(due) if due > 0 else "Paid"
	_next_sum.add_theme_color_override("font_color", NAVY if due > 0 else GREEN)
	_next_bar.value = clampf(float(have) / maxf(due, 1.0), 0.0, 1.0)
	_next_bar.color = GREEN if have >= due else (RED if days == 0 else TEAL)
	_next_bar.queue_redraw()
	_next_pay.disabled = Company.repay_blocker(due) != ""
	_next_pay.tooltip_text = Company.repay_blocker(due)
	if due <= 0:
		_next_note.text = "You can sleep easy. The bank takes the next payment after day %d." % (Company.rate_day + Company.DAYS_PER_RATE)
	elif have >= due:
		_next_note.text = "You've got the money. The bank will help itself the night after day %d." % Company.rate_day
	else:
		_next_note.text = "You're %s short. The bank collects the night after day %d, and if it's not there, they send the repo man." % [_money(due - have), Company.rate_day]


func _day_row(i: int, what: String, much: String, color: Color) -> void:
	(_day[i][0] as Label).text = what
	(_day[i][1] as Label).text = much
	(_day[i][1] as Label).add_theme_color_override("font_color", color)


## Luz po spłacie, uśmiech, gdy na ratę starcza, panika w dniu raty bez pieniędzy.
func _pig_mood() -> String:
	if Company.debt <= 0:
		return "swinka_luz"
	if Company.rate_due() <= Company.funds():
		return "swinka_happy"
	return "swinka_panika" if Company.days_to_rate() == 0 or Company.money < 0 else "swinka_nerwowa"


# --- Kredyt --------------------------------------------------------------------------------

func _build_loan() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 22)
	var debt_row := HBoxContainer.new()
	debt_row.add_theme_constant_override("separation", 30)
	_card(page).add_child(debt_row)
	_pigs.append(_picture("swinka_happy", Vector2(150, 140)))
	debt_row.add_child(_pigs[1])
	var top := VBoxContainer.new()
	top.add_theme_constant_override("separation", 0)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	debt_row.add_child(top)
	_debt = _text("", 60, NAVY, true)
	top.add_child(_debt)
	_debt_sub = _text("", 20, GREY)
	top.add_child(_debt_sub)
	_debt_bar = Bar.new()
	_debt_bar.custom_minimum_size.y = 26
	top.add_child(_debt_bar)

	_rates = HBoxContainer.new()
	_rates.add_theme_constant_override("separation", 16)
	page.add_child(_rates)
	for i in Company.LOAN_RATES.size():
		var card := RateCard.new()
		card.index = i
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size.y = 190
		_rates.add_child(card)

	var bottom := HBoxContainer.new()
	bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom.add_theme_constant_override("separation", 22)
	page.add_child(bottom)

	_pay_box = _card(bottom, true)
	(_pay_box.get_meta("card") as Control).size_flags_stretch_ratio = 1.7
	_pay_box.add_theme_constant_override("separation", 14)
	_pay_box.add_child(_text("Pay Early", 24, NAVY, true))
	_pay_box.add_child(_wrap(_text("Goes straight toward your next payments. The faster you pay it all off, the faster you're done with the bank.", 20, GREY)))
	_slider = HSlider.new()
	_slider.step = 1
	_slider.custom_minimum_size.y = 40
	_slider.focus_mode = Control.FOCUS_NONE
	var track := ComputerScreen.box(LINE, 6, 0)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = TEAL
	_slider.add_theme_stylebox_override("slider", track)
	_slider.add_theme_stylebox_override("grabber_area", fill)
	_slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	var knob: Texture2D = _knob(TEAL_DARK)
	_slider.add_theme_icon_override("grabber", knob)
	_slider.add_theme_icon_override("grabber_highlight", _knob(TEAL))
	_slider.add_theme_icon_override("grabber_disabled", _knob(Color(0.7, 0.74, 0.78)))
	_slider.value_changed.connect(func(v: float) -> void:
		_set_amount(int(v) if v >= _slider.max_value else int(snappedf(v, 100.0))))
	_pay_box.add_child(_slider)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_pay_box.add_child(row)
	for quick: Array in [["Next payment", func() -> int: return Company.rate_due()],
			["Half the account", func() -> int: return floori(Company.money * 0.5)], ["All we've got", func() -> int: return _pay_max()]]:
		var b := _button(quick[0], CARD, NAVY)
		var how: Callable = quick[1]
		b.pressed.connect(func() -> void: _set_amount(how.call()))
		row.add_child(b)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_pay = _button("", TEAL)
	_pay.custom_minimum_size.x = 240
	_pay.pressed.connect(func() -> void: _repay(_amount))
	row.add_child(_pay)
	_pay_after = _text("", 20, NAVY)
	_pay_box.add_child(_pay_after)
	_pay_note = _text("", 20, RED)
	_pay_box.add_child(_pay_note)

	var bought := _card(bottom, true)
	bought.add_child(_text("Where the loan went", 24, NAVY, true))
	for part: Array in Company.LOAN_PARTS:
		var line := HBoxContainer.new()
		bought.add_child(ComputerScreen.padded(line, 0, 5))
		var name_l := _text(part[0], 21, NAVY)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_l)
		line.add_child(_text(_money(int(part[1])), 21, NAVY))
		bought.add_child(_rule())
	bought.add_child(_wrap(_text("The bank takes each payment itself, the night after it's due. If the account's short, it breaks your deposit first.", 20, GREY)))
	return page


func _pay_max() -> int:
	return clampi(Company.money, 0, Company.debt)


func _set_amount(v: int) -> void:
	_amount = clampi(v, 0, _pay_max())
	_slider.set_value_no_signal(_amount)
	_refresh_pay()


func _refresh_loan() -> void:
	var paid: int = Company.LOAN_TOTAL - Company.debt
	if Company.debt <= 0:
		_counters.erase(_debt)
		_debt.text = "No loan" if Company.creative else "Loan Paid Off"
		_debt.add_theme_color_override("font_color", GREEN)
		_debt_sub.text = "Nothing to pay off in creative mode." if Company.creative else "You gave the bank back all %s." % _money(Company.LOAN_TOTAL)
	else:
		_count_to(_debt, Company.debt, "%s to go")
		_debt_sub.text = "%s of %s paid off" % [_money(paid), _money(Company.LOAN_TOTAL)]
	_debt_bar.value = Company.loan_progress()
	_debt_bar.color = GREEN if Company.debt <= 0 else TEAL
	_debt_bar.queue_redraw()
	for c in _rates.get_children():
		(c as Control).queue_redraw()
	_slider.max_value = maxi(_pay_max(), 1)
	_slider.editable = _pay_max() > 0
	if _amount <= 0 or _amount > _pay_max():
		_amount = mini(Company.rate_due(), _pay_max())
	_slider.set_value_no_signal(_amount)
	_refresh_pay()


func _refresh_pay() -> void:
	var why: String = Company.repay_blocker(_amount)
	if why == "Enter an amount" and _pay_max() <= 0:
		why = "The account's empty, go earn something first"
	_pay.disabled = why != ""
	_pay.text = "Pay %s" % _money(_amount)
	_pay_note.text = why if Company.debt > 0 else ""
	_pay_after.text = "That leaves %s in the account and %s to pay off." % [_money(Company.money - _amount), _money(Company.debt - _amount)]
	_pay_after.visible = why == ""


func _repay(amount: int) -> void:
	_pending = "%s paid toward the loan" % _money(mini(amount, Company.debt))
	_amount = 0
	Company.request_repay(amount)


# --- Usługi --------------------------------------------------------------------------------

func _build_services() -> Control:
	var page := HBoxContainer.new()
	page.add_theme_constant_override("separation", 22)
	var gain: int = roundi(Company.DEPOSIT_RATE * 100.0)
	var steps: Array = []
	for amount: int in Company.DEPOSIT_STEPS:
		steps.append(["Put in %s, get back %s" % [_money(amount), _money(Company.deposit_payout(amount))], "deposit", amount, "Deposit opened"])
	steps.append(["Break Deposit", "break", 0, "Deposit broken, the money's back in the account"])
	_service(page, "deposit", "Business Deposit", "lokata", Color(0.80, 0.93, 0.83),
			"Put money away for %d nights and it comes back with %d%% interest. Break it early and you only get back what you put in." % [Company.DEPOSIT_DAYS, gain], steps)
	_service(page, "policy", "Job Insurance", "polisa", Color(1.0, 0.89, 0.74),
			"Covers one job, the next one. Pays back %d%% of the damage that would've been on you. Good for galleries, fish tanks, and clumsy friends." % roundi(
			Company.POLICY_PART * 100.0), [["Buy for %s" % _money(Company.POLICY_PRICE), "policy", 0, "Insurance bought"]])
	_service(page, "delay", "Payment Extension", "odroczenie", Color(0.84, 0.87, 0.98),
			"One more day on your next payment, which means three more jobs. Costs %d%% of the payment, can put you in the red, and only works once." % roundi(
			Company.DELAY_FEE * 100.0), [["", "delay", 0, "Payment pushed back a day"]])
	return page


func _service(parent: Control, id: String, title: String, art: String, tint: Color, text: String, actions: Array) -> void:
	var col := _card(parent, true)
	col.add_theme_constant_override("separation", 14)
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel", ComputerScreen.box(tint, 20, 0))
	stage.add_child(ComputerScreen.padded(_picture(art, Vector2(0, 200)), 10, 10))
	col.add_child(stage)
	col.add_child(_text(title, 30, NAVY, true))
	col.add_child(_wrap(_text(text, 21, GREY)))
	var example := VBoxContainer.new()
	example.add_theme_constant_override("separation", 6)
	col.add_child(example)
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(push)
	var status := _wrap(_text("", 19, TEAL_DARK))
	col.add_child(status)
	var buttons: Array = []
	for a: Array in actions:
		var b := _button(a[0], TEAL)
		b.custom_minimum_size.y = 54
		b.pressed.connect(func() -> void:
			_pending = a[3]
			Company.request_service(a[1], a[2]))
		col.add_child(b)
		buttons.append([b, a[1], a[2]])
	_services[id] = {"example": example, "status": status, "buttons": buttons}


func _refresh_services() -> void:
	for id: String in _services:
		var status: Label = _services[id]["status"]
		var why: String = ""
		for b: Array in _services[id]["buttons"]:
			var button: Button = b[0]
			var blocker: String = Company.service_blocker(b[1], b[2])
			button.disabled = blocker != ""
			button.tooltip_text = blocker
			if b[1] == id and why == "":
				why = blocker
			if id == "deposit":  # albo kwoty do wpłacenia, albo zerwanie
				button.visible = (b[1] == "break") == not Company.deposit.is_empty()
			elif id == "delay":
				button.text = "Extend for %s" % _money(Company.delay_fee()) if blocker == "" else "Extend"
		_fill_example(_services[id]["example"], _example(id))
		status.text = why
		status.add_theme_color_override("font_color", GREY)
		if id == "deposit" and not Company.deposit.is_empty():
			var amount: int = int(Company.deposit["amount"])
			status.text = "%s in the deposit. On the morning of day %d you get back %s." % [_money(amount), int(Company.deposit["day"]), _money(Company.deposit_payout(amount))]
			status.add_theme_color_override("font_color", GREEN)
		elif id == "policy" and Company.policy:
			status.text = "Insurance covers your next job." if computer.accepted_job == "" or computer.is_free_roam() else "Insurance covers this job."
			status.add_theme_color_override("font_color", GREEN)
		elif id == "delay" and Company.delay_used and Company.debt > 0:
			status.text = "Used up. Next payment due after day %d." % Company.rate_day


## Wyliczenie pod opisem usługi: [podpis, wartość].
func _example(id: String) -> Array:
	match id:
		"deposit":
			return [["Profit on %s" % _money(Company.DEPOSIT_STEPS[-1]), "+%s" % _money(Company.deposit_payout(Company.DEPOSIT_STEPS[-1]) - Company.DEPOSIT_STEPS[-1])],
					["Opened today, back", "morning of day %d" % (Company.day + Company.DEPOSIT_DAYS)]]
		"policy":
			return [["$2,000 of damage, no insurance", _money(-2000)], ["$2,000 of damage, insured", _money(-roundi(2000 * (1.0 - Company.POLICY_PART)))]]
		"delay":
			if Company.debt > 0 and not Company.delay_used and Company.rate_due() > 0:
				return [["Due now", "after day %d" % Company.rate_day], ["Due after extension", "after day %d" % (Company.rate_day + 1)]]
	return []


func _fill_example(box: VBoxContainer, rows: Array) -> void:
	for c in box.get_children():
		c.queue_free()
	for r: Array in rows:
		box.add_child(_rule())
		var line := HBoxContainer.new()
		box.add_child(ComputerScreen.padded(line, 0, 4))
		var name_l := _text(r[0], 20, NAVY)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_l)
		line.add_child(_text(r[1], 21, NAVY, true))


# --- Historia ------------------------------------------------------------------------------

func _build_history() -> Control:
	var page := VBoxContainer.new()
	var col := _card(page, true)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	var title := _text("Transaction History", 28, NAVY, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	for i in FILTERS.size():
		var b := _button(FILTERS[i], CARD, NAVY)
		b.toggle_mode = true
		b.button_pressed = i == 0
		b.pressed.connect(func() -> void:
			_filter = i
			for k in _filter_buttons.size():
				_filter_buttons[k].set_pressed_no_signal(k == i)
			_fill_history(_history, Company.HISTORY_MAX, _filter))
		head.add_child(b)
		_filter_buttons.append(b)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_history = VBoxContainer.new()
	_history.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history.add_theme_constant_override("separation", 0)
	scroll.add_child(_history)
	return page


## Wpisy, najnowszy na górze; stan konta po operacji liczy się wstecz od obecnego.
func _fill_history(list: VBoxContainer, limit: int, filter: int) -> void:
	for c in list.get_children():
		c.queue_free()
	var after: int = Company.money
	var shown: int = 0
	var full: bool = list == _history
	for h: Dictionary in Company.history:
		var amount: int = int(h.get("amount", 0))
		var balance: int = after
		after -= amount
		if shown >= limit or (filter == 1 and amount < 0) or (filter == 2 and amount > 0):
			continue
		shown += 1
		list.add_child(_history_row(h, amount, balance, full))
		list.add_child(_rule())
	if shown == 0:
		list.add_child(ComputerScreen.padded(_wrap(_text("The bank keeps no records in creative mode." if Company.creative else "Nothing here yet. Your first paycheck shows up after a job.", 19, GREY)), 0, 14))


func _history_row(h: Dictionary, amount: int, balance: int, full: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var icon := EntryIcon.new()
	icon.label = String(h.get("label", ""))
	icon.income = amount > 0
	icon.custom_minimum_size = Vector2(48, 48)
	row.add_child(icon)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -2)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(names)
	var what := _text(icon.label, 20, NAVY)
	what.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	what.clip_text = true
	what.tooltip_text = icon.label
	names.add_child(what)
	names.add_child(_text("Day %d" % int(h["day"]) if h.has("day") else "Earlier", 17, GREY))
	var sum := _text(("+" if amount > 0 else "") + _money(amount), 22, GREEN if amount >= 0 else NAVY, true)
	sum.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(sum)
	if full:
		var left := _text(_money(balance), 20, GREY)
		left.custom_minimum_size.x = 170
		left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		left.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		left.tooltip_text = "Balance after transaction"
		row.add_child(left)
	return ComputerScreen.padded(row, 2, 7)


# --- Klocki --------------------------------------------------------------------------------

static func _money(amount: int) -> String:
	return ComputerScreen._money(amount)


func _text(text: String, size_px: int, color: Color, title: bool = false) -> Label:
	var l := ComputerScreen.label(text, size_px, color, UITheme.app_font(800 if title else 600, -roundi(size_px * 0.13)))
	return l


func _wrap(l: Label) -> Label:
	l.add_theme_constant_override("line_spacing", 1)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _rule() -> Control:
	var line := ColorRect.new()
	line.color = LINE
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _shadowed(s: StyleBoxFlat) -> StyleBoxFlat:
	s.shadow_color = Color(0.02, 0.2, 0.2, 0.13)
	s.shadow_size = 12
	s.shadow_offset = Vector2(0, 5)
	return s


func _picture(art: String, side: Vector2) -> Picture:
	var p := Picture.new()
	p.custom_minimum_size = side
	p.show_art(art)
	return p


## Biała karta; zwraca kolumnę na treść (sama karta w meta "card").
func _card(parent: Control, fill: bool = false) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _shadowed(ComputerScreen.box(CARD, 24, 0)))
	if fill:
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(ComputerScreen.padded(col, 28, 22))
	col.set_meta("card", card)
	return col


## Przycisk pełny (kolor) albo z samą ramką (color == CARD).
func _button(text: String, color: Color, ink: Color = Color.WHITE) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_font_override("font", UITheme.app_font(700, -3))
	var outline: bool = color == CARD
	for state: Array in [["normal", color], ["hover", PALE if outline else color.lightened(0.1)], ["pressed", PALE if outline else color.darkened(0.15)],
			["hover_pressed", PALE], ["disabled", Color(0.89, 0.905, 0.92)]]:
		var s := ComputerScreen.box(state[1], 14, 2 if outline else 0)
		s.border_color = TEAL if outline and state[0] in ["pressed", "hover_pressed"] else Color(0.76, 0.81, 0.85)
		s.content_margin_left = 20
		s.content_margin_right = 20
		s.content_margin_top = 10
		s.content_margin_bottom = 10
		if not outline and state[0] != "disabled":  # gruby spód jak na naklejkach w grze
			s.border_width_bottom = 5 if state[0] != "pressed" else 2
			s.border_color = color.darkened(0.3)
		b.add_theme_stylebox_override(state[0], s)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, ink)
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.5, 0.56))
	return b


static func _knob(color: Color) -> Texture2D:
	var im := Image.create_empty(30, 30, false, Image.FORMAT_RGBA8)
	for y in 30:
		for x in 30:
			var d: float = Vector2(x - 14.5, y - 14.5).length()
			var c: Color = Color.WHITE if d < 6.0 else color
			im.set_pixel(x, y, Color(c, clampf(14.5 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(im)


func _build_toast() -> void:
	_toast = PanelContainer.new()
	var s := ComputerScreen.box(GREEN, 12, 0)
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 12
	_toast.add_theme_stylebox_override("panel", s)
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast.offset_bottom = -36
	_toast_label = _text("", 22, Color.WHITE)
	_toast.add_child(ComputerScreen.padded(_toast_label, 28, 14))
	add_child(_toast)
	UITheme.ignore_mouse(_toast)
	_toast.modulate.a = 0.0


func _show_toast(text: String) -> void:
	_toast_label.text = text
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.15)
	_toast_tween.tween_interval(2.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)


# --- Rysunki -------------------------------------------------------------------------------

## Pasek postępu.
class Bar extends Control:
	var value: float = 0.0
	var shown: float = -1.0
	var color: Color = TEAL

	func _process(delta: float) -> void:
		if shown != value:
			shown = move_toward(lerpf(shown, value, minf(delta * 7.0, 1.0)), value, delta * 0.1) if shown >= 0.0 else value
			queue_redraw()

	func _draw() -> void:
		var r: int = int(size.y * 0.5)
		draw_style_box(ComputerScreen.box(Color(0.82, 0.88, 0.885), r, 0), Rect2(Vector2.ZERO, size))
		if shown > 0.001:
			var w: float = maxf(size.y, size.x * shown)
			draw_style_box(ComputerScreen.box(color, r, 0), Rect2(Vector2.ZERO, Vector2(w, size.y)))
			if w > size.y * 1.5:  # połysk
				draw_style_box(ComputerScreen.box(Color(1, 1, 1, 0.28), 3, 0), Rect2(Vector2(r, size.y * 0.2), Vector2(w - size.y, size.y * 0.2)))


## Stan konta w czasie, odtworzony z historii operacji.
class BalanceChart extends Control:
	func _draw() -> void:
		var v: Array[float] = [float(Company.money)]
		for h: Dictionary in Company.history.slice(0, 24):
			v.push_front(v[0] - float(h.get("amount", 0)))
		if v.size() == 1:
			v.push_front(v[0])
		var lo: float = minf(v.min(), 0.0)
		var hi: float = maxf(v.max(), 1000.0)
		var area := Rect2(0, 22, size.x - 8, size.y - 34)
		var at := func(k: float) -> float: return area.end.y - area.size.y * (k - lo) / (hi - lo)
		var pts := PackedVector2Array()
		for i in v.size() - 1:  # gładko między operacjami, bez wyskakiwania ponad wartości
			for k in 12:
				pts.append(Vector2(area.size.x * (i + k / 12.0) / (v.size() - 1), at.call(lerpf(v[i], v[i + 1], smoothstep(0.0, 1.0, k / 12.0)))))
		pts.append(Vector2(area.size.x, at.call(v[-1])))
		var zero: float = at.call(0.0)
		for i in range(1, 4):
			var y: float = area.position.y + area.size.y * i / 4.0
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.07), 1.5)
		var bottom: float = size.y
		var top_c := Color(MINT, 0.42)
		for i in pts.size() - 1:
			draw_polygon(PackedVector2Array([pts[i], pts[i + 1], Vector2(pts[i + 1].x, bottom), Vector2(pts[i].x, bottom)]),
					PackedColorArray([top_c, top_c, Color(MINT, 0.0), Color(MINT, 0.0)]))
		if lo < 0.0:
			draw_dashed_line(Vector2(0, zero), Vector2(size.x, zero), Color(1.0, 0.6, 0.56, 0.8), 2.0, 8.0)
		draw_polyline(pts, MINT, 4.5, true)
		for i in v.size() - 1:
			draw_circle(Vector2(area.size.x * i / (v.size() - 1), at.call(v[i])), 4.5, NAVY_SOFT, true, -1.0, true)
			draw_circle(Vector2(area.size.x * i / (v.size() - 1), at.call(v[i])), 4.5, MINT, false, 2.5, true)
		draw_circle(pts[-1], 13.0, Color(MINT, 0.3), true, -1.0, true)
		draw_circle(pts[-1], 7.5, Color.WHITE, true, -1.0, true)


## Jedna rata w kalendarzu.
class RateCard extends Control:
	var index: int = 0

	func _draw() -> void:
		var rate: int = Company.LOAN_RATES[index]
		var before: int = 0
		for i in index:
			before += Company.LOAN_RATES[i]
		var part: float = clampf(float(Company.LOAN_TOTAL - Company.debt - before) / rate, 0.0, 1.0)
		var now: bool = index == Company.rate_no and Company.debt > 0
		var done: bool = part >= 1.0
		var late: bool = now and not done and Company.days_to_rate() == 0
		var bold: Font = UITheme.hud_font(800)
		var font: Font = UITheme.hud_font(600)
		var tone: Color = GREEN if done else (RED if late else (TEAL if now else Color(0.55, 0.66, 0.68)))
		var bg := ComputerScreen.box(CARD, 20, 0)
		bg.shadow_color = Color(0.02, 0.2, 0.2, 0.16)
		bg.shadow_size = 10
		bg.shadow_offset = Vector2(0, 5)
		draw_style_box(bg, Rect2(Vector2.ZERO, size))
		draw_style_box(ComputerScreen.box(tone, 20, 0, true), Rect2(0, 0, size.x, 50))
		for x: float in [0.25, 0.75]:  # kółka kalendarza
			var hole := Vector2(size.x * x, 12)
			draw_circle(hole, 7, tone.darkened(0.45), true, -1.0, true)
			draw_style_box(ComputerScreen.box(Color(0.93, 0.95, 0.96), 4, 0), Rect2(hole + Vector2(-4, -20), Vector2(8, 22)))
		draw_string(bold, Vector2(0, 36), Lang.t("Payment %d" % (index + 1)), HORIZONTAL_ALIGNMENT_CENTER, size.x, 23, Color.WHITE)
		draw_string(bold, Vector2(0, 102), Lang.t(ComputerScreen._money(rate)), HORIZONTAL_ALIGNMENT_CENTER, size.x, 40, Color(NAVY, 0.35) if done else NAVY)
		var bar := Rect2(26, size.y - 34, size.x - 52, 14)
		if done:
			draw_set_transform(Vector2(size.x * 0.5, size.y - 44), deg_to_rad(-6.0))
			var frame := ComputerScreen.box(Color(CARD, 0.9), 8, 4)
			frame.border_color = GREEN
			draw_style_box(frame, Rect2(-92, -23, 184, 46))
			draw_string(bold, Vector2(-92, 10), Lang.t("PAID"), HORIZONTAL_ALIGNMENT_CENTER, 184, 27, GREEN)
			draw_set_transform(Vector2.ZERO)
			return
		var when: String = "after day %d" % (Company.rate_day + (index - Company.rate_no) * Company.DAYS_PER_RATE)
		if now:
			when += ", " + Company.when_text(Company.days_to_rate())
		draw_string(font, Vector2(0, 136), Lang.t(when), HORIZONTAL_ALIGNMENT_CENTER, size.x, 21, RED if late else GREY)
		draw_style_box(ComputerScreen.box(Color(0.82, 0.88, 0.885), 7, 0), bar)
		if part > 0.0:
			draw_style_box(ComputerScreen.box(TEAL, 7, 0), Rect2(bar.position, Vector2(maxf(bar.size.x * part, 14), 14)))


## Kółko z obrazkiem operacji: karton za zlecenie, kupiony sprzęt, kogut przy mandatach...
class EntryIcon extends Control:
	const RENDER: String = "res://assets/ui/menu/render/%s.webp"
	const GEAR: String = "res://assets/ui/sprzet/%s.png"
	const WARM := Color(1.0, 0.89, 0.7)
	const ROSE := Color(0.98, 0.84, 0.82)
	const MINTY := Color(0.8, 0.94, 0.9)
	const LILAC := Color(0.9, 0.86, 0.97)
	## [początek opisu, obrazek, kolor kółka]
	const KINDS: Array = [["Job Insurance", ART % "polisa", MINTY], ["Job", RENDER % "pudelko", WARM], ["Mod shop", RENDER % "narzedzia", Color(0.82, 0.88, 0.98)],
			["Gear", RENDER % "rekawice", LILAC], ["Courier", RENDER % "pudelko", ROSE], ["Casino", RENDER % "zetony", LILAC],
			["Loan payment", ART % "bank", ROSE], ["Loan Prepayment", ART % "bank", MINTY], ["One-day payment extension", ART % "odroczenie", ROSE],
			["Deposit", ART % "lokata", MINTY], ["Broken Deposit", ART % "lokata", ROSE],
			["Fine", ART % "kogut", ROSE], ["Bail", ART % "kogut", ROSE],
			["HQ break-in", GEAR % "balaclava", ROSE], ["Business entertainment", GEAR % "napoj", LILAC], ["Invoice", GEAR % "banknoty", MINTY],
			["Marketing services", RENDER % "telefon", LILAC], ["Tax consulting", RENDER % "telefon", LILAC], ["Tire Service", RENDER % "kolo", LILAC]]
	static var _small: Dictionary = {}     ## ścieżka -> zmniejszony obrazek (trzymany, bo rysowanie samo go nie zatrzyma)
	var label: String = ""
	var income: bool = false

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	## Obrazek zmniejszony raz a dobrze: rendery mają po kilkaset pikseli i ściśnięte do kółka by się strzępiły.
	static func small(path: String) -> Texture2D:
		if not _small.has(path):
			var t := load(path) as Texture2D
			var img: Image = t.get_image() if t != null else null
			if img != null and not img.is_empty():
				if img.is_compressed():
					img.decompress()
				img.clear_mipmaps()
				img.convert(Image.FORMAT_RGBA8)
				img = img.get_region(img.get_used_rect())
				var k: float = 88.0 / maxi(img.get_width(), img.get_height())
				img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
				img.generate_mipmaps()
				t = ImageTexture.create_from_image(img)
			_small[path] = t
		return _small[path]

	func _draw() -> void:
		var art: String = ART % "monety"
		var color: Color = Color(0.86, 0.94, 0.88) if income else Color(0.9, 0.915, 0.93)
		for k: Array in KINDS:
			if label.begins_with(k[0]):
				art = k[1]
				color = k[2]
				break
		if label.begins_with("Gear: "):
			for id: String in GearCatalog.ITEMS:
				if label.ends_with(": " + GearCatalog.label(id)) and GearCatalog.icon(id) != null:
					art = GEAR % id
		var s: float = minf(size.x, size.y)
		var mid: Vector2 = size * 0.5
		draw_circle(mid, s * 0.5, color, true, -1.0, true)
		var t: Texture2D = small(art)
		if t != null:
			var fit: Vector2 = t.get_size() * s * 0.84 / maxf(t.get_width(), t.get_height())
			draw_texture_rect(t, Rect2(mid - fit * 0.5, fit), false)


## Obrazek 3D, który lekko się buja, a przy zmianie (mina świnki) podskakuje.
class Picture extends Control:
	var _tex: TextureRect = TextureRect.new()
	var _name: String = ""
	var _t: float = randf() * 6.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_tex)

	func show_art(art: String) -> void:
		if art == _name:
			return
		var first: bool = _name == ""
		_name = art
		_tex.texture = load(ART % art) as Texture2D
		if not first and is_inside_tree():
			_tex.scale = Vector2(1.18, 0.84)
			_tex.create_tween().tween_property(_tex, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	func _process(delta: float) -> void:
		_t += delta * (9.0 if _name == "swinka_panika" else 1.7)
		_tex.pivot_offset = Vector2(size.x * 0.5, size.y)
		_tex.rotation = sin(_t) * (0.022 if _name == "swinka_panika" else 0.014)


## Turkusowa poświata w rogu granatowej karty konta.
class Glow extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r: float = 24.0
		var pts := PackedVector2Array()
		for c: Array in [[Vector2(r, r), PI], [Vector2(size.x - r, r), PI * 1.5], [Vector2(size.x - r, size.y - r), 0.0], [Vector2(r, size.y - r), PI * 0.5]]:
			for k in 9:
				pts.append(c[0] + Vector2.from_angle(float(c[1]) + k / 8.0 * PI * 0.5) * r)
		var colors := PackedColorArray()
		for p in pts:
			colors.append(Color(0.06, 0.5, 0.47, clampf(0.95 - p.y / size.y * 0.8 - (1.0 - p.x / size.x) * 0.45, 0.0, 1.0)))
		draw_polygon(pts, colors)
