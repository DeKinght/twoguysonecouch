class_name ParcelRow
extends Control
## Rząd zaklejonych pudełek: zrobione w kolorze, reszta jako blade odbitki. Przy długiej liście zachodzą na siebie.

const SIDE: float = 50.0

var _have: int = 0
var _of: int = 1


func _init() -> void:
	custom_minimum_size.y = 46.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func put(have: int, of: int) -> void:
	if have != _have or of != _of:
		_have = have
		_of = maxi(of, 1)
		queue_redraw()


func _draw() -> void:
	var picture: Texture2D = RenderBox.texture("pudelko")
	var gap: float = minf(SIDE - 2.0, (size.x - SIDE + 8.0) / maxf(_of - 1, 1.0))
	for i in _of:
		draw_texture_rect(picture, Rect2(-4.0 + i * gap, -2.0, SIDE, SIDE), false, Color.WHITE if i < _have else Color(0.62, 0.52, 0.42, 0.26))
