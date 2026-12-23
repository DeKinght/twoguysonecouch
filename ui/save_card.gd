class_name SaveCard
extends PanelContainer
## Jeden slot zapisu w menu: tablica rejestracyjna firmy, dzień, konto, ocena i spłata kredytu. Pusty slot = nowa firma.
## Kosz pyta o zgodę na tej samej karcie.

signal chosen
signal deleted

const INK := Color("2b1a10")
const CREAM := Color("fff6e2")
const HOVER := Color("ffe9b8")
const ORANGE := Color("f5a83a")
const FADED := Color("806a55")
const TRASH: Texture2D = preload("res://assets/ui/menu/kosz.svg")
const HEIGHT: float = 122.0

var index: int = 0
var info: Dictionary = {}
## W lobby karta tylko pokazuje wybraną firmę i nie da się jej skasować.
var passive: bool = false
var _box: CartoonBox
var _asking: bool = false


func _ready() -> void:
	info = Company.slot_info(index)
	custom_minimum_size.y = HEIGHT
	_box = CartoonBox.make(CREAM, 22, 5, 7.0, 18.0, 10.0)
	_box.ink = INK
	add_theme_stylebox_override("panel", _box)
	if not passive:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(_paint.bind(HOVER))
		mouse_exited.connect(_paint.bind(CREAM))
	_fill()


func _paint(color: Color) -> void:
	_box.fill = color
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not passive and not _asking and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed \
			and Rect2(Vector2.ZERO, size).has_point(event.position):
		accept_event()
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
		col.add_child(_label("Pusty slot. Zaczynacie od długu i starego dostawczaka.", 20, 600, FADED))
		return
	var head := HBoxContainer.new()
	col.add_child(head)
	var day := _label("Firma upadła" if info["bankrupt"] else "Dzień %d" % info["day"], 32, 800, Color("c23b2e") if info["bankrupt"] else INK)
	day.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(day)
	head.add_child(_label(_when(info["time"]), 19, 600, FADED))
	var facts: PackedStringArray = [ComputerScreen._money(info["money"]), "%d %s" % [info["jobs"], _jobs_word(info["jobs"])]]
	if info["rating"] > 0.0:
		facts.append("%s ★" % RivalCatalog.fmt(info["rating"]))
	col.add_child(_label("   ".join(facts), 22, 700, INK))
	var loan := LoanBar.new()
	loan.part = 1.0 - float(info["debt"]) / Company.LOAN_TOTAL
	col.add_child(loan)
	if not passive:
		var bin := TextureButton.new()
		bin.texture_normal = TRASH
		bin.ignore_texture_size = true
		bin.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		bin.custom_minimum_size = Vector2(52, 52)
		bin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bin.focus_mode = Control.FOCUS_NONE
		bin.tooltip_text = "Skasuj zapis"
		bin.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		bin.pressed.connect(_set_asking.bind(true))
		UITheme.juice(bin)
		row.add_child(bin)


func _ask(row: HBoxContainer) -> void:
	var text := _label("Skasować tę firmę na zawsze?", 27, 800, INK)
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
		var r := Rect2(0, size.y * 0.5 - 29.0, 176, 58)
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(11)
		box.border_color = INK
		box.set_border_width_all(4)
		if text == "":
			box.bg_color = Color("f0dcb4")
			draw_style_box(box, r)
			var c: Vector2 = r.get_center()
			for v: Vector2 in [Vector2(15, 0), Vector2(0, 15)]:
				draw_line(c - v * 1.25, c + v * 1.25, INK, 15.0, true)
			for v: Vector2 in [Vector2(15, 0), Vector2(0, 15)]:
				draw_line(c - v, c + v, ORANGE, 7.0, true)
			return
		box.bg_color = Color.WHITE
		draw_style_box(box, r)
		box.bg_color = Color("2b5fc0")
		box.set_border_width_all(0)
		box.set_corner_radius_all(0)
		box.corner_radius_top_left = 7
		box.corner_radius_bottom_left = 7
		draw_style_box(box, Rect2(r.position + Vector2(4, 4), Vector2(26, 50)))
		var font: Font = UITheme.app_font(800, 0)
		draw_string(font, r.position + Vector2(4, 48), str(number), HORIZONTAL_ALIGNMENT_CENTER, 26, 19, Color.WHITE)
		for i in 8:
			draw_circle(r.position + Vector2(17, 19) + Vector2.from_angle(i * TAU / 8.0) * 7.0, 1.6, Color("ffcb45"), true, -1.0, true)
		var px: int = 31
		while px > 14 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 132.0:
			px -= 1
		draw_string(font, r.position + Vector2(32, 29 + px * 0.34), text, HORIZONTAL_ALIGNMENT_CENTER, 140, px, INK)


## Ile kredytu już spłacone.
class LoanBar extends Control:
	var part: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 24)

	func _draw() -> void:
		var text: String = "Kredyt spłacony" if part >= 1.0 else "spłacone %d%%" % floori(part * 100.0)
		var w: float = size.x - 160.0
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(9)
		box.bg_color = Color("e2cda2")
		box.border_color = INK
		box.set_border_width_all(3)
		draw_style_box(box, Rect2(0, 4, w, 18))
		if part > 0.0:
			box.bg_color = Color("4fae4a")
			draw_style_box(box, Rect2(0, 4, maxf(w * part, 18.0), 18))
		draw_string(UITheme.app_font(700, 0), Vector2(w + 12.0, 19), text, HORIZONTAL_ALIGNMENT_LEFT, 150, 18, FADED)
