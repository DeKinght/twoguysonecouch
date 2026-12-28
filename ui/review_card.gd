class_name ReviewCard
extends PanelContainer
## Opinia klienta (Company.reviews): zdjęcie, ksywka, gwiazdki, zlecenie i wypłata, tekst.
## W podsumowaniu zlecenia (`compact`) i w aplikacji "Opinie", gdzie dochodzi makieta budynku.

const GOLD: Color = Color(0.95, 0.63, 0.08)

var review: Dictionary = {}
var photo_size: float = 92.0
var text_width: float = 260.0
var compact: bool = false


func _ready() -> void:
	add_theme_stylebox_override("panel", RenderBox.make("karta", Color("fffaf0"), 0.0, 0.0) if compact else JobsApp._shadowed(ComputerScreen.box(JobsApp.CARD, 22, 0)))
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 12)
	add_child(ComputerScreen.padded(all, 18, 16))

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	all.add_child(head)
	var persona: Dictionary = ClientPersona.trait_info(review["trait"]) if review.has("trait") else {}
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", ComputerScreen.box(JobsApp.LINE, 18, 0))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.custom_minimum_size = Vector2(photo_size, photo_size)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var photo := ClientPhoto.new()
	photo.variant = int(review.get("variant", 0))
	photo.look = int(review.get("look", 1))
	photo.tint = persona.get("color", Color.TRANSPARENT)
	frame.add_child(photo)
	head.add_child(frame)

	var who := VBoxContainer.new()
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.add_theme_constant_override("separation", 4)
	who.custom_minimum_size.x = text_width if compact else 0.0
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(who)
	var name_l := JobsApp._text(String(review.get("name", "Klient")), 23, JobsApp.INK, true)
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	who.add_child(name_l)
	var stars := Stars.new()
	stars.filled = int(review.get("stars", 0))
	stars.star = 25.0
	stars.empty = JobsApp.LINE
	stars.color = GOLD
	who.add_child(stars)
	if review.has("day"):
		who.add_child(JobsApp._text("Dzień %d" % int(review["day"]), 16, JobsApp.GREY))

	var house: String = review.get("house", "")
	if not compact and house != "":
		var sky := JobsApp._backdrop(int(review.get("district", 0)), photo_size, 16)
		sky.add_theme_stylebox_override("panel", ComputerScreen.box(JobsApp.LINE, 16, 0))
		sky.custom_minimum_size.x = photo_size * 1.5
		sky.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		sky.add_child(ComputerScreen.padded(JobsApp._model(house), 6, 5))
		head.add_child(sky)

	all.add_child(JobsApp._wrap(JobsApp._text(String(review.get("text", "")), 18, JobsApp.INK)))
	all.add_child(JobsApp._line())
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	all.add_child(foot)
	var fake: bool = review.has("sub")  # troll konkurencji, świadek wpadki
	var title := JobsApp._text(String(review.get("title", "")), 17, JobsApp.GREY)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(title)
	var pay: int = int(review.get("pay", 0))
	foot.add_child(JobsApp._text("Bez zlecenia" if fake else ComputerScreen._money(pay), 19,
			JobsApp.GREY if fake else (JobsApp.RED if pay < 0 else JobsApp.GREEN), true))
	UITheme.ignore_mouse(self)


## "opinia" / "opinie" / "opinii" do liczby.
static func opinions_word(n: int) -> String:
	if n == 1:
		return "opinia"
	if n % 10 in [2, 3, 4] and not (n % 100 in [12, 13, 14]):
		return "opinie"
	return "opinii"


## Rząd gwiazdek (wypełnione = ocena, też ułamkowa). `empty` = kolor pustych, przezroczysty = sam obrys.
class Stars extends Control:
	var filled: float = 0.0
	var star: float = 22.0
	var color: Color = UITheme.TAPE
	var empty: Color = Color.TRANSPARENT
	const GAP: float = 4.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		custom_minimum_size = Vector2(5 * (star + GAP), star)

	func _draw() -> void:
		for i in 5:
			var pts := PackedVector2Array()
			for k in 10:
				pts.append(Vector2(i * (star + GAP) + star * 0.5, star * 0.5)
						+ Vector2.from_angle(-PI / 2.0 + k * PI / 5.0) * star * (0.5 if k % 2 == 0 else 0.25))
			if empty.a > 0.0:
				_shape(pts, empty)
			var part: float = clampf(filled - i, 0.0, 1.0)
			if part >= 1.0:
				_shape(pts, color)
			elif part > 0.0:
				var x: float = i * (star + GAP)
				for piece: PackedVector2Array in Geometry2D.intersect_polygons(pts, PackedVector2Array([Vector2(x, 0),
						Vector2(x + star * part, 0), Vector2(x + star * part, star), Vector2(x, star)])):
					_shape(piece, color)
			if empty.a == 0.0:
				var closed := pts.duplicate()
				closed.append(pts[0])
				draw_polyline(closed, color, 2.0, true)

	func _shape(pts: PackedVector2Array, c: Color) -> void:
		draw_colored_polygon(pts, c)
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, c, 1.5, true)
