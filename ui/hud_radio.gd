class_name HudRadio
extends Control
## Radio busa na ekranie (VanRadio): kaseciak w lewym dolnym rogu ze stacją i skaczącymi słupkami, a gdy mówi
## spiker - jego kwestia w dymku.

var player: Player

var _show: float = 0.0
var _fresh: float = 0.0            ## [s] duży panel po zmianie stacji
var _station: int = -1
var _t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _process(delta: float) -> void:
	_t += delta
	_fresh = maxf(_fresh - delta, 0.0)
	var radio: VanRadio = _radio()
	_show = move_toward(_show, 1.0 if radio != null else 0.0, delta * 5.0)
	if radio != null and radio.van.net_radio.x != _station:
		_station = radio.van.net_radio.x
		_fresh = 4.0
	visible = _show > 0.0 and radio != null
	if visible:
		queue_redraw()


func _radio() -> VanRadio:
	if player == null or not is_instance_valid(player.vehicle) or player.vehicle is Forklift or Settings.menu_open:
		return null
	return player.vehicle.radio


func _draw() -> void:
	var radio: VanRadio = _radio()
	if radio == null:
		return
	var s: Dictionary = radio.station()
	var font: Font = UITheme.hud_font(800)
	var color: Color = s.get("color", Color("9aa0ab"))
	var title: String = s.get("name", "RADIO OFF")
	var w: float = maxf(font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 96.0, 250.0)
	var box := Rect2(40.0 - 60.0 * (1.0 - _show), size.y - 128.0, w, 58.0)
	_panel(box, Color("2a2633"), 14)
	draw_rect(Rect2(box.position + Vector2(8, 8), Vector2(7, 42)), color)
	for k in 5:   # słupki tańczą tylko do muzyki
		var h: float = 6.0 + (16.0 * absf(sin(_t * (5.1 + k * 1.7) + k)) if not s.is_empty() and radio.line == "" else 0.0)
		draw_rect(Rect2(box.position + Vector2(24 + k * 9, 40 - h), Vector2(6, h)), color)
	draw_string(font, box.position + Vector2(78, 29), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color.WHITE)
	var under: String = s.get("tag", "Silence is also a genre") if _fresh > 0.0 else "[%s] change station" % Settings.event_text("rotate")
	draw_string(UITheme.hud_font(600), box.position + Vector2(78, 48), under, HORIZONTAL_ALIGNMENT_LEFT, w - 88.0, 15, Color("c9c4d4"))
	if radio.line == "":
		return
	var tw: float = 430.0
	var lines: Vector2 = font.get_multiline_string_size(radio.line, HORIZONTAL_ALIGNMENT_LEFT, tw, 21)
	var bubble := Rect2(Vector2(box.position.x, box.position.y - lines.y - 38.0), Vector2(minf(lines.x, tw) + 34.0, lines.y + 22.0))
	_panel(bubble, Color("fff6e2"), 14)
	var tip := PackedVector2Array([Vector2(bubble.position.x + 34, bubble.end.y - 1), Vector2(bubble.position.x + 58, bubble.end.y - 1), Vector2(bubble.position.x + 38, bubble.end.y + 14)])
	draw_colored_polygon(tip, Color("fff6e2"))
	draw_polyline(PackedVector2Array([tip[0], tip[2], tip[1]]), UITheme.INK, 4.0, true)
	draw_multiline_string(font, bubble.position + Vector2(17, 11 + font.get_ascent(21)), radio.line, HORIZONTAL_ALIGNMENT_LEFT, tw, 21, -1, UITheme.INK)


func _panel(r: Rect2, color: Color, radius: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.set_border_width_all(4)
	box.border_color = UITheme.INK
	box.anti_aliasing_size = 0.8
	draw_style_box(box, r)
