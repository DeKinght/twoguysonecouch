@tool
class_name CartoonBox
extends StyleBox
## Tło "naklejki" z kreskówki: płaski kolor, gruby ciemny obrys i twardy cień przesunięty
## w dół (bez rozmycia - StyleBoxFlat potrafi tylko rozmyty). Używa go motyw HUD-a.

var fill: Color = Color.WHITE
var ink: Color = Color("1d1a24")
var outline: int = 4
var radius: int = 14
var shadow: float = 5.0

var _face: StyleBoxFlat
var _drop: StyleBoxFlat


static func make(p_fill: Color, p_radius: int = 14, p_outline: int = 4, p_shadow: float = 5.0,
		pad_x: float = 14.0, pad_y: float = 4.0) -> CartoonBox:
	var box := CartoonBox.new()
	box.fill = p_fill
	box.radius = p_radius
	box.outline = p_outline
	box.shadow = p_shadow
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y + p_shadow * 0.5
	return box


func _build() -> void:
	_face = StyleBoxFlat.new()
	_face.bg_color = fill
	_face.border_color = ink
	_face.set_border_width_all(outline)
	_face.set_corner_radius_all(radius)
	_face.anti_aliasing = true
	_drop = StyleBoxFlat.new()
	_drop.bg_color = ink
	_drop.set_corner_radius_all(radius)
	_drop.anti_aliasing = true


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if _face == null or _face.bg_color != fill:
		_build()
	var face := Rect2(rect.position, rect.size - Vector2(0, shadow))
	_drop.draw(to_canvas_item, Rect2(face.position + Vector2(0, shadow), face.size))
	_face.draw(to_canvas_item, face)
