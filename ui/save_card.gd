class_name SaveCard
extends PanelContainer
## Jeden slot zapisu w menu: tablica rejestracyjna firmy, dzień, konto, ocena i spłata kredytu. Pusty slot = nowa firma.
## Kosz pyta o zgodę na tej samej karcie. Pusty slot po kliknięciu pyta, jak gramy: kariera (rangi) czy wszystko otwarte.
## Tryb kreatywny (Company.CREATIVE) ma własną kartę: inny kolor i pudło zamiast tablicy.

signal chosen
signal deleted

const INK := Color("2b1a10")
const CREAM := Color("fff7e8")
const HOVER := Color("ffe9b8")
const ORANGE := Color("f5a83a")
const FADED := Color("806a55")
const CREATIVE_TINT := Color("dcebc4")
const CREATIVE_HOVER := Color("c8e29d")
const HEIGHT: float = 126.0

var index: int = 0
var info: Dictionary = {}
## W lobby karta tylko pokazuje wybraną firmę i nie da się jej skasować.
var passive: bool = false
var _box: RenderBox
var _asking: bool = false
var _choosing: bool = false
## Tryb wybrany dla nowej firmy (czyta go menu po sygnale chosen).
var career: bool = true


func _ready() -> void:
	info = Company.slot_info(index)
	custom_minimum_size.y = HEIGHT
	var creative: bool = index == Company.CREATIVE
	_box = RenderBox.make("karta", CREATIVE_TINT if creative else CREAM, 18.0, 9.0)
	add_theme_stylebox_override("panel", _box)
	if not passive:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(_paint.bind(CREATIVE_HOVER if creative else HOVER))
		mouse_exited.connect(_paint.bind(_box.tint))
	_fill()


func _paint(color: Color) -> void:
	_box.tint = color
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not passive and not _asking and not _choosing and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed \
			and Rect2(Vector2.ZERO, size).has_point(event.position):
		accept_event()
		if info.is_empty() and index != Company.CREATIVE:
			_set_choosing(true)
		elif not _choosing:
			chosen.emit()


func _fill() -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	add_child(row)
	if _asking:
		_ask(row)
	elif _choosing:
		_choose(row)
	else:
		_show(row)
	_pass_mouse(row)


## Kliknięcia w napisy trafiają w kartę.
func _pass_mouse(node: Node) -> void:
	if node is Control and not node is BaseButton:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c: Node in node.get_children():
		_pass_mouse(c)


func _show(row: HBoxContainer) -> void:
	if index == Company.CREATIVE:
		_show_creative(row)
		return
	var plate := Plate.new()
	plate.text = info.get("plate", "")
	plate.number = index + 1
	row.add_child(plate)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	if info.is_empty():
		col.add_child(_label("Nowa firma", 32, 800, INK))
		var mode: String = "Kariera: budynki i sprzęt otwierają się z rangami." if Company.career else "Wszystko otwarte od początku."
		col.add_child(_label(mode if passive else "Pusty slot. Zaczynacie od długu i starego dostawczaka.", 20, 600, FADED))
		return
	var head := HBoxContainer.new()
	col.add_child(head)
	var day := _label("Firma upadła" if info["bankrupt"] else "Dzień %d" % info["day"], 32, 800, Color("c23b2e") if info["bankrupt"] else INK)
	day.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(day)
	head.add_child(_label(_when(info["time"]), 19, 600, FADED))
	var stamps: int = int(info.get("stamps", 0))      # po ostatniej randze ciekawsze niż liczba zleceń, a obie się nie mieszczą
	var facts: PackedStringArray = [ComputerScreen._money(info["money"]),
			"%d/%d pieczątek" % [stamps, ProgressCatalog.HOUSES.size() * 3] if stamps > 0 else "%d %s" % [info["jobs"], _jobs_word(info["jobs"])]]
	if info["rating"] > 0.0:
		facts.append("%s ★" % RivalCatalog.fmt(info["rating"]))
	var line := _label("   ".join(facts), 22, 700, INK)
	line.clip_text = true
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(line)
	if info.get("career", false) and not info["bankrupt"]:
		day.text += ", ranga %d" % ProgressCatalog.rank_of(info["renoma"])
		day.tooltip_text = ProgressCatalog.title(info["renoma"])
	var loan := LoanBar.new()
	loan.part = 1.0 - float(info["debt"]) / Company.LOAN_TOTAL
	col.add_child(loan)
	_add_bin(row)


func _show_creative(row: HBoxContainer) -> void:
	var box := TextureRect.new()
	box.texture = RenderBox.texture("pudelko")
	box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	box.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.custom_minimum_size = Vector2(176, 100)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(box)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := _label("Tryb kreatywny", 32, 800, INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if not info.is_empty():
		head.add_child(_label(_when(info["time"]), 19, 600, FADED))
		col.add_child(_label("Dzień %d   %d %s" % [info["day"], info["jobs"], _jobs_word(info["jobs"])], 22, 700, INK))
	col.add_child(_label("Latanie, meble z listy i kasa bez dna.", 20, 600, FADED))
	if not info.is_empty():
		_add_bin(row)


func _add_bin(row: HBoxContainer) -> void:
	if passive:
		return
	var bin := TextureButton.new()
	bin.texture_normal = RenderBox.texture("kosz")
	bin.ignore_texture_size = true
	bin.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	bin.custom_minimum_size = Vector2(76, 76)
	bin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bin.focus_mode = Control.FOCUS_NONE
	bin.tooltip_text = "Skasuj zapis"
	bin.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bin.pressed.connect(_set_asking.bind(true))
	UITheme.juice(bin)
	row.add_child(bin)


func _ask(row: HBoxContainer) -> void:
	var text := _label("Skasować zapis trybu kreatywnego?" if index == Company.CREATIVE else "Skasować tę firmę na zawsze?", 27, 800, INK)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(text)
	for b: Array in [["SKASUJ", "DangerButton", _delete], ["ZOSTAW", "", _set_asking.bind(false)]]:
		var button := Button.new()
		button.text = b[0]
		button.theme_type_variation = b[1]
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(b[2])
		row.add_child(button)


## Nowa firma: dwa tryby.
func _choose(row: HBoxContainer) -> void:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	col.add_child(_label("Jak gramy?", 27, 800, INK))
	var hint := _label("W karierze gra otwiera się z rangami firmy.", 18, 600, FADED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)
	for b: Array in [["KARIERA", "PrimaryButton", true], ["WSZYSTKO\nOTWARTE", "SmallButton", false]]:
		var button := Button.new()
		button.text = b[0]
		button.theme_type_variation = b[1]
		button.custom_minimum_size.y = 64.0
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(func() -> void:
			career = b[2]
			chosen.emit())
		row.add_child(button)


func _set_choosing(on: bool) -> void:
	_choosing = on
	_fill.call_deferred()


func _set_asking(on: bool) -> void:
	_asking = on
	_fill.call_deferred()


func _delete() -> void:
	Company.delete_slot(index)
	info = {}
	_set_asking(false)
	deleted.emit()


static func _jobs_word(n: int) -> String:
	if n == 1:
		return "zlecenie"
	return "zlecenia" if n % 10 in [2, 3, 4] and not n % 100 in [12, 13, 14] else "zleceń"


## Kiedy ostatnio grano: "dziś 14:20", "wczoraj" albo data.
static func _when(unix: int) -> String:
	var shift: int = int(Time.get_time_zone_from_system()["bias"]) * 60
	var then: int = unix + shift
	var days: int = floori((Time.get_unix_time_from_system() + shift) / 86400.0) - floori(then / 86400.0)
	var t: Dictionary = Time.get_datetime_dict_from_unix_time(then)
	if days <= 0:
		return "dziś %02d:%02d" % [t["hour"], t["minute"]]
	return "wczoraj" if days == 1 else "%02d.%02d.%d" % [t["day"], t["month"], t["year"]]


func _label(text: String, font_size: int, weight: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UITheme.app_font(weight, -3))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


## Tablica rejestracyjna auta firmy; w pustym slocie sam plus.
class Plate extends Control:
	var text: String = ""
	var number: int = 1

	func _init() -> void:
		custom_minimum_size = Vector2(176, 76)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var r := Rect2(0, size.y * 0.5 - 28.0, 176, 56)
		if text == "":                       # wolne miejsce na tablicę
			draw_style_box(RenderBox.make("rowek", Color("eedbb4")), r)
			var c: Vector2 = r.get_center()
			for v: Vector2 in [Vector2(13, 0), Vector2(0, 13)]:
				draw_line(c - v, c + v, Color("b98a4e"), 7.0, true)
			return
		draw_texture_rect(RenderBox.texture("tablica"), r.grow(12.0), false)
		var font: Font = UITheme.app_font(800, 0)
		draw_string(font, r.position + Vector2(6, 48), str(number), HORIZONTAL_ALIGNMENT_CENTER, 30, 17, Color.WHITE)
		var px: int = 30
		while px > 14 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 126.0:
			px -= 1
		for shift: Array in [[Vector2(0, 1.5), Color(1, 1, 1, 0.9)], [Vector2(0, -1.0), Color(0, 0, 0, 0.35)], [Vector2.ZERO, Color("2a2422")]]:      # tłoczenie
			draw_string(font, r.position + Vector2(37, 28 + px * 0.34) + shift[0], text, HORIZONTAL_ALIGNMENT_CENTER, 132, px, shift[1])


## Ile kredytu już spłacone.
class LoanBar extends Control:
	var part: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 27)

	func _draw() -> void:
		var text: String = "Kredyt spłacony" if part >= 1.0 else "spłacone %d%%" % floori(part * 100.0)
		var w: float = size.x - 160.0
		draw_style_box(RenderBox.make("rowek", Color("ecdcb9")), Rect2(0, 4, w, 18))
		if part > 0.0:
			var long: float = maxf((w - 6.0) * part, 12.0)
			for k: Array in [[Rect2(3, 7, long, 12), Color("4b9c46")], [Rect2(5, 8.5, long - 4.0, 4), Color("8fd07f")]]:
				var box := StyleBoxFlat.new()
				box.bg_color = k[1]
				box.set_corner_radius_all(6)
				draw_style_box(box, k[0])
		draw_string(UITheme.app_font(700, 0), Vector2(w + 12.0, 19), text, HORIZONTAL_ALIGNMENT_LEFT, 150, 18, FADED)
