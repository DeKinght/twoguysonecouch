extends ComputerApp
## Aplikacja "Konto bankowe": rachunek firmy, kredyt na start (cel gry: spłacić go do zera)
## i historia operacji. Wszystkie dane z autoloadu Company.
## Spłata działa przez Company.request_repay (decyduje host); dopóki REPAY_ENABLED = false,
## przyciski są wyszarzone z podpowiedzią.

const BG: Color = Color(0.93, 0.945, 0.95)
const CARD: Color = Color(1, 1, 1)
const NAVY: Color = Color(0.09, 0.15, 0.24)
const TEAL: Color = Color(0.1, 0.56, 0.53)
const TEAL_DARK: Color = Color(0.06, 0.38, 0.37)
const GREY: Color = Color(0.45, 0.5, 0.56)
const LINE: Color = Color(0.86, 0.88, 0.9)
const RED: Color = Color(0.8, 0.22, 0.22)
const GREEN: Color = Color(0.13, 0.6, 0.3)
const REPAY_STEPS: Array[int] = [1000, 10000]
const ACCOUNT_NO: String = "PL 61 1090 1014 0000 0712 1981 2874"

var _balance: Label
var _debt: Label
var _debt_sub: Label
var _progress: LoanBar
var _repay_buttons: Array[Button] = []
var _repay_note: Label
var _history: VBoxContainer
var _history_key: String = "-"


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

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 22)
	var margin := ComputerScreen.padded(body, 30, 22)
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(margin)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.25
	left.add_theme_constant_override("separation", 20)
	body.add_child(left)
	left.add_child(_build_account_card())
	left.add_child(_build_loan_card())
	left.add_child(_build_services_card())

	body.add_child(_build_history_card())
	refresh()


func refresh() -> void:
	if _balance == null:
		return
	_balance.text = ComputerScreen._money(Company.money)
	_balance.add_theme_color_override("font_color", NAVY if Company.money >= 0 else RED)
	var paid: int = Company.LOAN_TOTAL - Company.debt
	if Company.debt <= 0:
		_debt.text = "Kredyt spłacony!"
		_debt.add_theme_color_override("font_color", GREEN)
		_debt_sub.text = "Firma jest wolna od długów. Siedziba i dostawczak są wasze."
	else:
		_debt.text = ComputerScreen._money(Company.debt)
		_debt.add_theme_color_override("font_color", RED)
		_debt_sub.text = "pozostało do spłaty z %s  •  spłacono %s (%d%%)" % [
			ComputerScreen._money(Company.LOAN_TOTAL), ComputerScreen._money(paid), floori(Company.loan_progress() * 100.0)]
	_progress.value = Company.loan_progress()
	_progress.queue_redraw()

	var amounts: Array[int] = []
	amounts.append_array(REPAY_STEPS)
	amounts.append(Company.debt)
	var reason: String = ""
	for i in _repay_buttons.size():
		var b: Button = _repay_buttons[i]
		var blocker: String = Company.repay_blocker(amounts[i])
		b.disabled = blocker != ""
		b.tooltip_text = blocker
		if blocker != "" and reason == "":
			reason = blocker
	_repay_note.text = reason if not Company.REPAY_ENABLED else "Nadpłata nie przepada - spłacasz tyle, ile zostało."

	var key: String = "%d|%s" % [Company.history.size(), str(Company.history[0]) if not Company.history.is_empty() else ""]
	if key != _history_key:
		_history_key = key
		_rebuild_history()


# --- Nagłówek banku ----------------------------------------------------------------------

func _build_header() -> Control:
	var bar := PanelContainer.new()
	var style := ComputerScreen.box(NAVY, 0, 0)
	bar.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	bar.add_child(ComputerScreen.padded(row, 30, 12))

	var logo := BankLogo.new()
	logo.custom_minimum_size = Vector2(46, 46)
	row.add_child(logo)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -4)
	row.add_child(names)
	names.add_child(ComputerScreen.label("KartonBank", 28, Color.WHITE, UITheme.title_font()))
	names.add_child(ComputerScreen.label("bankowość firmowa", 15, Color(0.7, 0.85, 0.85)))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var who := VBoxContainer.new()
	who.add_theme_constant_override("separation", -2)
	row.add_child(who)
	var company := ComputerScreen.label("Two Guys One Couch sp. z o.o.", 19, Color.WHITE)
	company.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	who.add_child(company)
	var t: Dictionary = Time.get_datetime_dict_from_system()
	var session := ComputerScreen.label("Zalogowano: %02d.%02d.%d, %02d:%02d  •  połączenie szyfrowane" % [
			t["day"], t["month"], t["year"], t["hour"], t["minute"]], 14, Color(0.7, 0.78, 0.85))
	session.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	who.add_child(session)
	return bar


# --- Karty -----------------------------------------------------------------------------

func _card(title: String) -> Array:
	var card := PanelContainer.new()
	var style := ComputerScreen.box(CARD, 14, 1)
	style.border_color = LINE
	style.shadow_color = Color(0.1, 0.15, 0.2, 0.08)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 3)
	card.add_theme_stylebox_override("panel", style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(ComputerScreen.padded(col, 24, 18))
	col.add_child(ComputerScreen.label(title.to_upper(), 15, GREY))
	return [card, col]


func _build_account_card() -> Control:
	var parts: Array = _card("Rachunek firmowy")
	var col: VBoxContainer = parts[1]
	col.add_child(ComputerScreen.label(ACCOUNT_NO, 17, GREY))
	var row := HBoxContainer.new()
	col.add_child(row)
	_balance = ComputerScreen.label("", 54, NAVY, UITheme.title_font())
	_balance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_balance)
	var avail := ComputerScreen.label("dostępne środki", 17, GREY)
	avail.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(avail)
	col.add_child(ComputerScreen.label("Tu wpływają wypłaty za zlecenia; stąd płacicie za części w warsztacie.", 16, GREY))
	return parts[0]


func _build_loan_card() -> Control:
	var parts: Array = _card("Kredyt na start firmy  •  " + Company.LOAN_BANK)
	var card: PanelContainer = parts[0]
	var col: VBoxContainer = parts[1]

	_debt = ComputerScreen.label("", 46, RED, UITheme.title_font())
	col.add_child(_debt)
	_debt_sub = ComputerScreen.label("", 17, GREY)
	col.add_child(_debt_sub)
	_progress = LoanBar.new()
	_progress.custom_minimum_size = Vector2(0, 22)
	col.add_child(_progress)

	# Na co poszły pieniądze.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 4)
	col.add_child(grid)
	for part: Array in Company.LOAN_PARTS:
		var name_l := ComputerScreen.label("•  " + String(part[0]), 18, NAVY)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name_l)
		var amount := ComputerScreen.label(ComputerScreen._money(int(part[1])), 18, NAVY)
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(amount)
	col.add_child(ComputerScreen.label("Oprocentowanie %.1f%% w skali roku  •  rata ok. %s / mies." % [
			Company.LOAN_RATE * 100.0, ComputerScreen._money(Company.LOAN_INSTALLMENT)], 16, GREY))

	var goal := PanelContainer.new()
	var goal_style := ComputerScreen.box(Color(0.92, 0.97, 0.96), 10, 0)
	goal_style.border_width_left = 4
	goal_style.border_color = TEAL
	goal.add_theme_stylebox_override("panel", goal_style)
	var goal_l := ComputerScreen.label("Cel firmy: spłacić kredyt do zera. Każde zlecenie przybliża was do wolności.", 17, TEAL_DARK)
	goal_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal.add_child(ComputerScreen.padded(goal_l, 14, 8))
	col.add_child(goal)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	col.add_child(buttons)
	var labels: Array[String] = []
	for step: int in REPAY_STEPS:
		labels.append("Spłać " + ComputerScreen._money(step))
	labels.append("Spłać całość")
	for i in labels.size():
		var b := Button.new()
		b.text = labels[i]
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_size_override("font_size", 19)
		_style_button(b, TEAL if i < labels.size() - 1 else NAVY)
		var amount_index: int = i
		b.pressed.connect(func() -> void:
			var amount: int = REPAY_STEPS[amount_index] if amount_index < REPAY_STEPS.size() else Company.debt
			Company.request_repay(amount))
		buttons.add_child(b)
		_repay_buttons.append(b)
	_repay_note = ComputerScreen.label("", 15, GREY)
	col.add_child(_repay_note)
	return card


## Pozostałe usługi banku - kafelki pod przyszłe mechaniki (na razie zablokowane).
const SERVICES: Array = [
	["Lokata firmowa", "Odłóż nadwyżkę na procent."],
	["Leasing auta", "Większy dostawczak bez gotówki."],
	["Ubezpieczenie ładunku", "Szkody w transporcie pokrywa bank."],
	["Karta firmowa", "Płatności w warsztacie i sklepach."],
]


func _build_services_card() -> Control:
	var parts: Array = _card("Inne usługi")
	var card: PanelContainer = parts[0]
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var col: VBoxContainer = parts[1]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)
	for service: Array in SERVICES:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := ComputerScreen.box(Color(0.96, 0.97, 0.975), 10, 1)
		style.border_color = LINE
		tile.add_theme_stylebox_override("panel", style)
		tile.tooltip_text = "Wkrótce"
		tile.mouse_filter = Control.MOUSE_FILTER_PASS
		var box_col := VBoxContainer.new()
		box_col.add_theme_constant_override("separation", 2)
		tile.add_child(ComputerScreen.padded(box_col, 14, 10))
		var head := HBoxContainer.new()
		box_col.add_child(head)
		var name_l := ComputerScreen.label(service[0], 18, NAVY)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(name_l)
		var soon := PanelContainer.new()
		soon.add_theme_stylebox_override("panel", ComputerScreen.box(Color(0.88, 0.9, 0.92), 8, 0))
		soon.add_child(ComputerScreen.padded(ComputerScreen.label("wkrótce", 13, GREY), 8, 1))
		head.add_child(soon)
		box_col.add_child(ComputerScreen.label(service[1], 15, GREY))
		grid.add_child(tile)
	return card


func _build_history_card() -> Control:
	var parts: Array = _card("Historia operacji")
	var card: PanelContainer = parts[0]
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col: VBoxContainer = parts[1]
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_history = VBoxContainer.new()
	_history.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history.add_theme_constant_override("separation", 0)
	scroll.add_child(_history)
	return card


func _rebuild_history() -> void:
	for c in _history.get_children():
		c.queue_free()
	if Company.history.is_empty():
		var empty := ComputerScreen.label("Brak operacji. Pierwsza wypłata pojawi się tu po zakończonym zleceniu.", 17, GREY)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_history.add_child(empty)
		return
	for entry: Dictionary in Company.history:
		var amount: int = int(entry.get("amount", 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var when: Dictionary = Time.get_datetime_dict_from_unix_time(int(entry.get("t", 0)))
		var date := ComputerScreen.label("%02d.%02d\n%02d:%02d" % [when["day"], when["month"], when["hour"], when["minute"]], 14, GREY)
		date.custom_minimum_size = Vector2(52, 0)
		row.add_child(date)
		var what := ComputerScreen.label(String(entry.get("label", "")), 18, NAVY)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		what.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(what)
		var sum := ComputerScreen.label(("+" if amount > 0 else "") + ComputerScreen._money(amount), 19, GREEN if amount >= 0 else RED)
		sum.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(sum)
		_history.add_child(ComputerScreen.padded(row, 0, 8))
		var line := ColorRect.new()
		line.color = LINE
		line.custom_minimum_size = Vector2(0, 1)
		_history.add_child(line)


func _style_button(b: Button, color: Color) -> void:
	for state: Array in [["normal", color], ["hover", color.lightened(0.12)], ["pressed", color.darkened(0.15)],
			["focus", color], ["disabled", Color(0.8, 0.82, 0.85)]]:
		var s := ComputerScreen.box(state[1], 10, 0)
		s.content_margin_left = 20
		s.content_margin_right = 20
		s.content_margin_top = 10
		s.content_margin_bottom = 10
		b.add_theme_stylebox_override(state[0], s)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.58, 0.62))


## Pasek spłaty kredytu.
class LoanBar extends Control:
	var value: float = 0.0

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(ComputerScreen.box(Color(0.88, 0.9, 0.92), int(size.y * 0.5), 0), r)
		if value > 0.001:
			var fill := Rect2(Vector2.ZERO, Vector2(maxf(size.y, size.x * clampf(value, 0.0, 1.0)), size.y))
			draw_style_box(ComputerScreen.box(Color(0.1, 0.56, 0.53), int(size.y * 0.5), 0), fill)
		# Kreski co 25%.
		for k in range(1, 4):
			var x: float = size.x * k * 0.25
			draw_line(Vector2(x, 4), Vector2(x, size.y - 4), Color(1, 1, 1, 0.7), 2.0)


## Logo banku: turkusowy kwadrat z kartonem.
class BankLogo extends Control:
	func _draw() -> void:
		var s: float = minf(size.x, size.y)
		draw_style_box(ComputerScreen.box(Color(0.1, 0.56, 0.53), int(s * 0.25), 0), Rect2(Vector2.ZERO, Vector2(s, s)))
		var crate := Rect2(Vector2(s * 0.22, s * 0.34), Vector2(s * 0.56, s * 0.42))
		draw_rect(crate, Color.WHITE)
		draw_colored_polygon(PackedVector2Array([crate.position, crate.position + Vector2(crate.size.x, 0),
				crate.position + Vector2(crate.size.x * 0.8, -s * 0.12), crate.position + Vector2(crate.size.x * 0.2, -s * 0.12)]),
				Color(1, 1, 1, 0.75))
		draw_rect(Rect2(crate.position + Vector2(crate.size.x * 0.42, 0), Vector2(crate.size.x * 0.16, crate.size.y)), Color(0.1, 0.56, 0.53, 0.6))
