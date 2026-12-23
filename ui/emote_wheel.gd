class_name EmoteWheel
extends Control
## Koło emotek: trzymasz H, ruchem myszy wskazujesz kawałek, puszczasz H (albo LPM) = emotka.
## Mysz zostaje przechwycona - kierunek liczymy z sumy ruchów (aim), jak w kołach broni.
## Emotki bez efektów (jeszcze nie zrobione) są wyszarzone z dopiskiem "wkrótce".

const R_OUTER: float = 250.0
const R_INNER: float = 92.0
## Od jakiego wychylenia myszy [px] wybór się liczy.
const DEADZONE: float = 34.0
const AIM_LIMIT: float = 140.0

var items: Array[Dictionary] = []
var title: String = "Emotki"     ## środek koła, gdy nic nie wybrane
var _aim: Vector2 = Vector2.ZERO
var _selected: int = -1
var _pop: float = 0.0
var _font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_font = UITheme.hud_font(800)


func open() -> void:
	_aim = Vector2.ZERO
	_selected = -1
	_pop = 0.0
	visible = true
	queue_redraw()


func close() -> void:
	visible = false


func aim(relative: Vector2) -> void:
	_aim = (_aim + relative).limit_length(AIM_LIMIT)
	var sel: int = -1
	if _aim.length() > DEADZONE and not items.is_empty():
		# 0 = góra, dalej zgodnie z ruchem wskazówek
		var a: float = fposmod(atan2(_aim.x, -_aim.y), TAU)
		sel = int(round(a / (TAU / items.size()))) % items.size()
	if sel != _selected:
		_selected = sel
		queue_redraw()


func selected_id() -> String:
	return items[_selected]["id"] if _selected >= 0 else ""


func _process(delta: float) -> void:
	if visible and _pop < 1.0:
		_pop = minf(1.0, _pop + delta * 7.0)
		modulate.a = 1.0 - pow(1.0 - _pop, 3.0)
		queue_redraw()


func _draw() -> void:
	var c: Vector2 = get_viewport_rect().size * 0.5
	var ease_k: float = 1.0 - pow(1.0 - _pop, 3.0)
	var s: float = 0.85 + 0.15 * ease_k
	var n: int = items.size()
	if n == 0:
		return
	var step: float = TAU / n
	draw_circle(c, R_OUTER * s + 10.0, Color(UITheme.INK, 0.55))
	for i in n:
		var mid: float = i * step - PI * 0.5
		var ready: bool = items[i].has("fx")
		var sel: bool = i == _selected
		var r_out: float = (R_OUTER + (14.0 if sel else 0.0)) * s
		var fill: Color = UITheme.HUD_YELLOW if sel and ready else (Color(0.42, 0.4, 0.46) if sel else Color.WHITE)
		if not ready and not sel:
			fill = Color(0.78, 0.76, 0.8)
		var pts := PackedVector2Array()
		var segs: int = 14
		var gap: float = 0.025
		for k in segs + 1:
			var a: float = mid - step * 0.5 + gap + (step - gap * 2.0) * k / segs
			pts.append(c + Vector2(cos(a), sin(a)) * r_out)
		for k in range(segs, -1, -1):
			var a: float = mid - step * 0.5 + gap * 2.2 + (step - gap * 4.4) * k / segs
			pts.append(c + Vector2(cos(a), sin(a)) * R_INNER * s)
		var shadow := PackedVector2Array()
		for p: Vector2 in pts:
			shadow.append(p + Vector2(4, 5))
		draw_colored_polygon(shadow, Color(UITheme.INK, 0.6))
		draw_colored_polygon(pts, fill)
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, UITheme.INK, 4.0, true)
		var label_pos: Vector2 = c + Vector2(cos(mid), sin(mid)) * (R_INNER + R_OUTER) * 0.5 * s
		var label: String = items[i]["name"]
		var fs: int = 24 if sel else 21
		var w: float = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		var text_col: Color = UITheme.INK if ready else Color(UITheme.INK, 0.45)
		draw_string(_font, label_pos + Vector2(-w * 0.5, 6), label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs, text_col)
		if not ready:
			var soon: String = "wkrótce"
			var ws: float = _font.get_string_size(soon, HORIZONTAL_ALIGNMENT_CENTER, -1, 15).x
			draw_string(_font, label_pos + Vector2(-ws * 0.5, 26), soon, HORIZONTAL_ALIGNMENT_CENTER, -1, 15, Color(UITheme.INK, 0.4))
	# Środek: nazwa wybranej albo podpowiedź.
	draw_circle(c, (R_INNER - 10.0) * s, UITheme.INK)
	var center_text: String = title
	if _selected >= 0:
		center_text = items[_selected]["name"] if items[_selected].has("fx") else "wkrótce"
	var cw: float = _font.get_string_size(center_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 22).x
	draw_string(_font, c + Vector2(-cw * 0.5, 8), center_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 22, Color.WHITE)
	# Wskaźnik kierunku myszy.
	if _aim.length() > 4.0:
		draw_circle(c + _aim.limit_length(R_INNER - 22.0) * s, 7.0, UITheme.HUD_YELLOW)
