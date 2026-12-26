class_name LoanScreen
extends CanvasLayer
## Trzy chwile związane z kredytem (pokazuje je hq_level u każdego gracza):
##   "night"    - krótkie zaciemnienie między dniami: który dzień i co z ratą; samo znika,
##   "bankrupt" - pismo od komornika: koniec gry, host zakłada nową firmę,
##   "won"      - pismo z banku: kredyt spłacony, gra toczy się dalej bez rat.

const BANK_APP := preload("res://ui/computer/bank_app.gd")
const PAPER: Color = Color(0.97, 0.955, 0.915)
const INK: Color = Color(0.13, 0.14, 0.2)
const FADED: Color = Color(0.42, 0.42, 0.46)
const RED: Color = Color(0.76, 0.13, 0.12)
const GREEN: Color = Color(0.1, 0.5, 0.26)
const SHEET := Vector2(720, 0)

var kind: String = "night"
var paid: int = 0


func _ready() -> void:
	layer = 22  # nad podsumowaniem zlecenia
	if kind == "night":
		_night()
		return
	add_to_group("loan_screen")
	Net.input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_letter()


# --- Noc -----------------------------------------------------------------------------------

func _night() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.modulate.a = 0.0
	add_child(root)
	var dark := ColorRect.new()
	dark.color = Color(0.03, 0.025, 0.06)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dark)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	root.add_child(col)
	var short: bool = Company.rate_due() > Company.funds()
	var pig := BANK_APP.Picture.new()
	pig.custom_minimum_size.y = 250
	pig.show_art("swinka_happy" if not short else ("swinka_panika" if Company.days_to_rate() == 0 else "swinka_nerwowa"))
	col.add_child(pig)
	_text(col, "Dzień %d" % Company.day, 92, UITheme.TAPE, UITheme.hud_font(800))
	if paid > 0:
		_text(col, "Rata zapłacona: %s" % ComputerScreen._money(paid), 32, UITheme.SUCCESS)
		_sound("res://assets/audio/sprzet/banknoty.wav")
	var due: int = Company.rate_due()
	_text(col, "Tryb kreatywny, bez kredytu i rat" if Company.creative else "Kredyt spłacony, bank was nie goni" if Company.debt <= 0 else "Najbliższa rata z głowy" if due <= 0 else "Rata %s %s" % [ComputerScreen._money(due),
			Company.when_text(Company.days_to_rate())], 28,
			UITheme.DANGER_HOVER if due > Company.funds() and Company.days_to_rate() == 0 else UITheme.TEXT)
	var fresh: PackedStringArray = _fresh_jobs()
	if not fresh.is_empty():
		_text(col, "Od dziś na giełdzie: %s" % " i ".join(fresh), 30, UITheme.HUD_GREEN, UITheme.hud_font(800))
	UITheme.ignore_mouse(root)
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 1.0, 0.4)
	tw.tween_interval(2.4 if fresh.is_empty() else 3.6)
	tw.tween_property(root, "modulate:a", 0.0, 0.8)
	tw.tween_callback(queue_free)


## Zlecenia z budynków, które otworzył ostatni awans (dzisiejsza tablica jest już wylosowana i rozesłana).
func _fresh_jobs() -> PackedStringArray:
	var out: PackedStringArray = []
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	if pc != null and Company.career:
		for e: Dictionary in pc.market:
			var job: Dictionary = JobBoard.get_offer(e["id"])
			if job.get("fresh", false):
				out.append("„%s”" % job["title"])
	return out


# --- Pisma ---------------------------------------------------------------------------------

func _letter() -> void:
	var won: bool = kind == "won"
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.03, 0.78) if won else Color(0.06, 0.01, 0.01, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.theme = UITheme.menu_theme()
	ComputerScreen.set_cursor(true)
	var clicks := ClickSounds.new()
	clicks.cursor = true
	add_child(clicks)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	center.add_child(column)

	var sheet := PanelContainer.new()
	var style := ComputerScreen.box(PAPER, 4, 0)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 22
	style.shadow_offset = Vector2(0, 10)
	sheet.add_theme_stylebox_override("panel", style)
	sheet.custom_minimum_size = SHEET
	column.add_child(sheet)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	sheet.add_child(ComputerScreen.padded(box, 54, 40))

	var head := HBoxContainer.new()
	box.add_child(head)
	var from := _text(head, Company.LOAN_BANK if won else "Kancelaria Komornicza B. Zlitości", 20, FADED, null, HORIZONTAL_ALIGNMENT_LEFT)
	from.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text(head, "Dzień %d" % Company.day, 20, FADED, null, HORIZONTAL_ALIGNMENT_RIGHT)
	_line(box)
	_text(box, "Kredyt spłacony!" if won else "Firma upadła", 60, GREEN if won else RED, UITheme.hud_font(800), HORIZONTAL_ALIGNMENT_LEFT)
	var body: String = "Two Guys One Couch nie jest już nic winna. Siedziba, dostawczak i kanapa z odzysku należą do was." if won \
			else "W dniu raty na koncie zabrakło %s. Siedziba, dostawczak i kanapa z odzysku jadą na licytację. Tym razem wynosi je ktoś inny." % \
			ComputerScreen._money(Company.rate_short())
	var text := _text(box, body, 23, INK, null, HORIZONTAL_ALIGNMENT_LEFT)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = SHEET.x - 108
	if not won and Company.career:
		var hope := _text(box, "Nie wszystko stracone: ludzie was pamiętają. W nowej firmie renoma rośnie o połowę szybciej, aż do rangi %d." % maxi(Settings.best_rank, Company.rank()) if maxi(Settings.best_rank, Company.rank()) > 1 \
				else "Następna firma zaczyna z czystą kartą i tym samym busem.", 21, GREEN, null, HORIZONTAL_ALIGNMENT_LEFT)
		hope.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hope.custom_minimum_size.x = SHEET.x - 108
	_line(box)
	var facts: Array = [["Przepracowane dni", str(Company.day - (1 if won and Company.day_jobs == 0 else 0))],
			["Zrobione zlecenia", str(Company.jobs_done)],
			["Spłacony kredyt", "%s z %s" % [ComputerScreen._money(Company.LOAN_TOTAL - Company.debt), ComputerScreen._money(Company.LOAN_TOTAL)]]]
	if Company.career:
		facts.append(["Ranga", "%d, %s" % [Company.rank(), ProgressCatalog.title(Company.renoma)]])
	if not Company.reviews.is_empty():
		facts.append(["Ocena klientów", "%s ★" % RivalCatalog.fmt(Company.reputation())])
	for f: Array in facts:
		var row := HBoxContainer.new()
		box.add_child(row)
		var name_l := _text(row, f[0], 21, FADED, null, HORIZONTAL_ALIGNMENT_LEFT)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_text(row, f[1], 23, INK, null, HORIZONTAL_ALIGNMENT_RIGHT)
	var gap := Control.new()
	gap.custom_minimum_size.y = 180  # miejsce na pieczątkę
	box.add_child(gap)
	var pig := BANK_APP.Picture.new()
	pig.show_art("swinka_luz" if won else "swinka_panika")
	pig.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	pig.offset_right = 230.0
	gap.add_child(pig)
	var stamp := Stamp.new()
	stamp.text = "SPŁACONE" if won else "ZAJĘTE"
	stamp.color = GREEN if won else RED
	stamp.set_anchors_preset(Control.PRESET_FULL_RECT)
	gap.add_child(stamp)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	column.add_child(buttons)
	if won:
		_button(buttons, "GRAMY DALEJ", "PrimaryButton", _close)
		_sound("res://assets/audio/sprzet/konfetti.wav")
	elif multiplayer.is_server():
		_button(buttons, "NOWA FIRMA", "PrimaryButton", Company.server_new_company)
	else:
		_text(buttons, "Host zakłada nową firmę...", 24, UITheme.TEXT)
	if not won:
		_button(buttons, "WYJDŹ DO MENU", "", _leave)

	# Kartka wjeżdża, a potem wali w nią pieczątka.
	column.modulate.a = 0.0
	stamp.modulate.a = 0.0
	stamp.scale = Vector2.ONE * 2.6
	var tw := create_tween()
	tw.tween_property(column, "modulate:a", 1.0, 0.35)
	tw.tween_interval(0.5)
	tw.tween_callback(func() -> void: stamp.pivot_offset = stamp.size * 0.5)
	tw.tween_property(stamp, "modulate:a", 1.0, 0.05)
	tw.parallel().tween_property(stamp, "scale", Vector2.ONE, 0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void: _sound("res://assets/audio/sprzet/bonk.wav"))


func _exit_tree() -> void:
	if kind != "night":
		ComputerScreen.set_cursor(get_tree().get_first_node_in_group("summary") != null)


func _close() -> void:
	if get_tree().get_first_node_in_group("summary") == null:  # pod spodem może czekać podsumowanie zlecenia
		Net.input_locked = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()


func _leave() -> void:
	Net.input_locked = false
	Net.leave()
	get_tree().change_scene_to_file(Net.MENU_SCENE)


# --- Klocki --------------------------------------------------------------------------------

func _text(parent: Control, text: String, size: int, color: Color, font: Font = null,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var label := ComputerScreen.label(text, size, color, font if font != null else UITheme.hud_font(600))
	label.horizontal_alignment = align
	parent.add_child(label)
	return label


func _line(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = Color(INK, 0.18)
	line.custom_minimum_size.y = 2
	parent.add_child(line)


func _button(parent: Control, text: String, variation: String, on_pressed: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.x = 260
	if variation != "":
		b.theme_type_variation = variation
	b.pressed.connect(on_pressed)
	UITheme.juice(b)
	parent.add_child(b)


func _sound(path: String) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load(path) as AudioStream
	p.volume_db = -6.0
	add_child(p)
	p.play()


## Przekrzywiona pieczątka z ramką.
class Stamp extends Control:
	var text: String = ""
	var color: Color = Color.RED

	func _draw() -> void:
		var font: Font = UITheme.hud_font(800)
		var fs: int = 58
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var c := Color(color, 0.86)
		draw_set_transform(Vector2(size.x - w * 0.5 - 40.0, size.y * 0.5 + 10.0), deg_to_rad(-8.0))
		draw_rect(Rect2(-w * 0.5 - 24, -44, w + 48, 88), c, false, 6.0)
		draw_rect(Rect2(-w * 0.5 - 15, -35, w + 30, 70), c, false, 2.0)
		draw_string(font, Vector2(-w * 0.5, (font.get_ascent(fs) - font.get_descent(fs)) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
