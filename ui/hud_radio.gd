class_name HudRadio
extends Control
## Radio busa na ekranie (VanRadio): kaseciak w lewym dolnym rogu ze stacją i skaczącymi słupkami, a gdy mówi
## spiker - jego kwestia w dymku.

var player: Player

var _show: float = 0.0
var _fresh: float = 0.0            ## [s] duży panel po zmianie stacji
var _station: int = -1
var _t: float = 0.0
const DRAW_EVERY: float = 1.0 / 25.0      ## słupki tańczą płynnie i tak, a rysunek (tekst, ramki) jest drogi
var _draw_t: float = 0.0
var _card: RenderBox = RenderBox.make("karta", Color("fff6e2"))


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
	_draw_t -= delta
	if visible and (_draw_t <= 0.0 or _show < 1.0):
		_draw_t = DRAW_EVERY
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
	var ink: Color = UITheme.MENU_INK
	var under: String = s.get("tag", "Silence is also a genre") if _fresh > 0.0 else "[%s] change station" % Settings.event_text("radio")
	var w: float = maxf(maxf(font.get_string_size(Lang.t(title), HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x, UITheme.hud_font(700).get_string_size(Lang.t(under), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x) + 162.0, 330.0)
	var box := Rect2(64.0 - 80.0 * (1.0 - _show), size.y - 134.0, w, 64.0)
	draw_style_box(_card, box)
	var bob: float = 2.0 * absf(sin(_t * 5.1)) if not s.is_empty() and radio.line == "" else 0.0      # kaseciak podskakuje w rytm muzyki
	draw_texture_rect(GearCatalog.icon("magnetofon"), Rect2(box.position + Vector2(-34.0, -26.0 - bob), Vector2(104, 104)), false)
	draw_string(font, box.position + Vector2(78, 31), Lang.t(title), HORIZONTAL_ALIGNMENT_LEFT, -1, 25, ink)
	draw_string(UITheme.hud_font(700), box.position + Vector2(78, 51), Lang.t(under), HORIZONTAL_ALIGNMENT_LEFT, w - 140.0, 15, BossNote.SOFT)
	for k in 5:   # słupki w kolorze stacji tańczą tylko do muzyki
		var h: float = 7.0 + (24.0 * absf(sin(_t * (5.1 + k * 1.7) + k)) if not s.is_empty() and radio.line == "" else 0.0)
		draw_rect(Rect2(box.end.x - 60.0 + k * 9, box.end.y - 14.0 - h, 6, h), color)
	if radio.line == "":
		return
	var tw: float = 430.0
	var lines: Vector2 = font.get_multiline_string_size(Lang.t(radio.line), HORIZONTAL_ALIGNMENT_LEFT, tw, 21)
	var bubble := Rect2(Vector2(box.position.x, box.position.y - lines.y - 62.0), Vector2(minf(lines.x, tw) + 36.0, lines.y + 26.0))
	draw_style_box(_card, bubble)
	draw_colored_polygon(PackedVector2Array([Vector2(bubble.position.x + 34, bubble.end.y - 5), Vector2(bubble.position.x + 60, bubble.end.y - 5), Vector2(bubble.position.x + 38, bubble.end.y + 14)]), Color("f3e9d2"))
	draw_multiline_string(font, bubble.position + Vector2(18, 12 + font.get_ascent(21)), Lang.t(radio.line), HORIZONTAL_ALIGNMENT_LEFT, tw, 21, -1, ink)
