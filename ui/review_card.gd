class_name ReviewCard
extends PanelContainer
## Opinia klienta (Company.reviews): zdjęcie, ksywka, gwiazdki, zlecenie i wypłata, tekst.
## W podsumowaniu zlecenia i w aplikacji "Opinie" na komputerze.

var review: Dictionary = {}
var photo_size: float = 110.0
var text_width: float = 300.0


func _ready() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = UITheme.SECONDARY
	style.border_color = UITheme.PANEL_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(12)
	add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	add_child(row)

	var frame := PanelContainer.new()
	var fstyle := StyleBoxFlat.new()
	fstyle.bg_color = Color.WHITE
	fstyle.set_corner_radius_all(10)
	frame.add_theme_stylebox_override("panel", fstyle)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.custom_minimum_size = Vector2(photo_size, photo_size)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var photo := ClientPhoto.new()
	photo.variant = int(review.get("variant", 0))
	photo.look = int(review.get("look", 1))
	photo.custom_minimum_size = Vector2(photo_size, photo_size)
	frame.add_child(photo)
	row.add_child(frame)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.custom_minimum_size.x = text_width
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var name_l := Label.new()
	name_l.text = String(review.get("name", "Klient"))
	name_l.add_theme_font_override("font", UITheme.title_font())
	name_l.add_theme_font_size_override("font_size", 24)
	name_l.add_theme_color_override("font_color", UITheme.TEXT)
	col.add_child(name_l)
	var stars := Stars.new()
	stars.filled = int(review.get("stars", 0))
	col.add_child(stars)
	var sub := Label.new()
	sub.text = String(review["sub"]) if review.has("sub") else "%s  •  wypłata %d zł" % [review.get("title", ""), int(review.get("pay", 0))]
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", UITheme.MUTED)
	col.add_child(sub)
	var text := Label.new()
	text.text = "„%s”" % review.get("text", "")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 17)
	text.add_theme_color_override("font_color", UITheme.TEXT)
	col.add_child(text)
	UITheme.ignore_mouse(self)


## "opinia" / "opinie" / "opinii" do liczby.
static func opinions_word(n: int) -> String:
	if n == 1:
		return "opinia"
	if n % 10 in [2, 3, 4] and not (n % 100 in [12, 13, 14]):
		return "opinie"
	return "opinii"


## Rząd gwiazdek (wypełnione = ocena).
class Stars extends Control:
	var filled: int = 0
	var star: float = 22.0
	const GAP: float = 4.0

	func _init() -> void:
		custom_minimum_size = Vector2(5 * (22.0 + GAP), 22.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		custom_minimum_size = Vector2(5 * (star + GAP), star)

	func _draw() -> void:
		for i in 5:
			var center := Vector2(i * (star + GAP) + star * 0.5, star * 0.5)
			var pts := PackedVector2Array()
			for k in 10:
				var r: float = star * (0.5 if k % 2 == 0 else 0.22)
				var a: float = -PI / 2.0 + k * PI / 5.0
				pts.append(center + Vector2(cos(a), sin(a)) * r)
			if i < filled:
				draw_colored_polygon(pts, UITheme.TAPE)
			var closed := pts.duplicate()
			closed.append(pts[0])
			draw_polyline(closed, UITheme.TAPE, 2.0, true)
