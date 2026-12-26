class_name TapeBar
extends Control
## Kanapa wyciąga miarkę z rowka: pasek postępu w samouczku, a w ustawieniach suwak (SettingsPanel.CouchSlider rysuje się tym samym).

const COUCH: float = 60.0

var part: float = 0.0                ## 0..1, dokąd ma dojechać
var _now: float = 0.0


func _init() -> void:
	custom_minimum_size.y = 44.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if not is_equal_approx(_now, part):
		_now = move_toward(lerpf(_now, part, 1.0 - exp(-delta * 5.0)), part, delta * 0.02)
		queue_redraw()


func _draw() -> void:
	paint(self, size, 24.0 + (size.x - 48.0) * _now, COUCH, false)


## Rowek na całą szerokość, miarka do punktu x i kanapa na jej końcu.
static func paint(on: Control, area: Vector2, x: float, couch: float, lit: bool) -> void:
	var mid: float = area.y * 0.5
	on.draw_style_box(_groove(), Rect2(8.0, mid - 11.0, area.x - 16.0, 22.0))
	var long: float = maxf(x - 13.0, 0.0)
	on.draw_rect(Rect2(13.0, mid + 6.0, long, 3.0), Color(0.2, 0.1, 0.02, 0.28))
	on.draw_texture_rect_region(RenderBox.texture("miarka"), Rect2(13.0, mid - 7.0, long, 14.0), Rect2(0, 0, long * 2.0, 28))
	var side: float = couch * (1.06 if lit else 1.0)
	on.draw_texture_rect(RenderBox.texture("suwak"), Rect2(x - side * 0.5, mid - side * 0.5 - 3.0, side, side), false, Color(1.08, 1.06, 1.03) if lit else Color.WHITE)


static var _slot: RenderBox = null


static func _groove() -> RenderBox:
	if _slot == null:
		_slot = RenderBox.make("rowek", Color("dfcba2"))
	return _slot
