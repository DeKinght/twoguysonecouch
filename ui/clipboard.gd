class_name Clipboard
extends PanelContainer
## Podkładka z klipsem i formularzem (rendery z tools/ui/menu_render.py): tło wszystkich stron menu (firmy, ekipa, ustawienia, stan roboty). Treść dokłada się do `body`.

const INK := Color("2b1a10")
const RULE := Color("d8c6a2")
const RIM: float = 15.0              ## tyle deski widać wokół kartki
const TOP: float = 34.0              ## i nad nią, pod klipsem (tyle samo ma render podkladka)
const DROP: float = 9.0

var body: VBoxContainer
var side: HBoxContainer              ## prawa strona nagłówka
var title: Label
var form: String = ""                ## drobny druk w stopce formularza (po angielsku)
var stain: bool = false              ## ślad po kubku
var _board: RenderBox = RenderBox.make("podkladka")
var _clip: Texture2D = RenderBox.texture("klips")


func _init(caption: String, width: float, p_form: String = "") -> void:
	form = p_form
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = RIM + 30.0
	pad.content_margin_right = RIM + 30.0
	pad.content_margin_top = TOP + 38.0
	pad.content_margin_bottom = RIM + DROP + (44.0 if form != "" else 24.0)
	add_theme_stylebox_override("panel", pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.custom_minimum_size.x = width
	add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	title = Label.new()
	title.text = caption
	title.theme_type_variation = "TitleLabel"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	side = HBoxContainer.new()
	side.add_theme_constant_override("separation", 10)
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(side)
	var line := ColorRect.new()
	line.color = Color(INK, 0.75)
	line.custom_minimum_size.y = 2.0
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(line)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	resized.connect(queue_redraw)
	minimum_size_changed.connect(reset_size, CONNECT_DEFERRED)      # wysokość zawijanego tekstu znana jest dopiero po ułożeniu


## Wiersz formularza: podpis, kropki i wartość po prawej. Zwraca wartość.
func field(caption: String, value: String = "", into: Control = null) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	(into if into != null else body).add_child(row)
	var l := Label.new()
	l.text = caption
	l.theme_type_variation = "MutedLabel"
	row.add_child(l)
	row.add_child(Dots.new())
	var v := Label.new()
	v.text = value
	v.add_theme_font_override("font", UITheme.app_font(800, -2))
	v.add_theme_font_size_override("font_size", 22)
	row.add_child(v)
	return v


func _draw() -> void:
	draw_style_box(_board, Rect2(Vector2.ZERO, size - Vector2(0, DROP)))
	if stain:
		draw_texture_rect(RenderBox.texture("slad_kubka"), Rect2(size.x - RIM - 172.0, TOP - 4.0, 150.0, 150.0), false)
	if form != "":
		draw_string(UITheme.print_font(), Vector2(RIM + 30.0, size.y - DROP - RIM - 17.0), Lang.t(form), HORIZONTAL_ALIGNMENT_LEFT, size.x - RIM * 2.0 - 60.0, 14, Color("8d7452"))
	draw_texture_rect(_clip, Rect2(size.x * 0.5 - 130.0, -45.0, 260.0, 120.0), false)


## Kropki między podpisem a wartością.
class Dots extends Control:
	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var x: float = size.x
		while x > 2.0:
			draw_circle(Vector2(x - 2.0, size.y * 0.5 + 6.0), 1.5, Color("b79f78"), true, -1.0, true)
			x -= 8.0
