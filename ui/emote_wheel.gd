class_name EmoteWheel
extends Control
## Koło emotek: trzymasz H, ruchem myszy wskazujesz kawałek, puszczasz H (albo LPM) = emotka.
## Mysz zostaje przechwycona - kierunek liczymy z sumy ruchów (aim), jak w kołach broni.
## Emotki bez efektów (jeszcze nie zrobione) są wyszarzone z dopiskiem "wkrótce".

const R_OUTER: float = 292.0
const R_INNER: float = 104.0
const GAP: float = 7.0          ## odstęp między kawałkami [px]
const ICONS: String = "res://assets/ui/emotki/%s.svg"
const CREAM: Color = Color("fff6e2")
const CREAM_2: Color = Color("f6e6c6")
const PRIMARY: Color = Color("f5a83a")
## Od jakiego wychylenia myszy [px] wybór się liczy.
const DEADZONE: float = 34.0
const AIM_LIMIT: float = 140.0

static var _icons: Dictionary = {}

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
	_font = UITheme.app_font(800, -3)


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
	var ink: Color = UITheme.MENU_INK
	var step: float = TAU / n
	draw_circle(c + Vector2(0, 8) * s, R_OUTER * s + 12.0, Color(ink, 0.45))
	draw_circle(c, R_OUTER * s + 10.0, ink)
	for i in n:
		var mid: float = i * step - PI * 0.5
		var ready: bool = items[i].has("fx")
		var sel: bool = i == _selected
		var dir := Vector2(cos(mid), sin(mid))
		var r_out: float = (R_OUTER + (20.0 if sel else 0.0)) * s
		var fill: Color = PRIMARY if sel else (CREAM if i % 2 == 0 else CREAM_2)
		if not ready:
			fill = Color("b8aea6") if sel else Color("cfc6bb")
		var pts: PackedVector2Array = _slice(c, mid, step, R_INNER * s, r_out)
		draw_colored_polygon(pts, fill)
		if sel:
			# jaśniejszy pas przy brzegu, jak na przyciskach
			draw_arc(c, r_out - 9.0, mid - step * 0.36, mid + step * 0.36, 16, Color(1, 1, 1, 0.5), 5.0, true)
			pts.append(pts[0])
			draw_polyline(pts, ink, 6.0, true)
		var icon: Texture2D = _icon(items[i]["id"])
		var at: Vector2 = c + dir * (R_INNER + (R_OUTER - R_INNER) * 0.56 + (8.0 if sel else 0.0)) * s
		if icon != null:
			var side: float = (136.0 if sel else 108.0) * s
			draw_texture_rect(icon, Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color.WHITE if ready else Color(1, 1, 1, 0.35))
		else:
			_text(at, items[i]["name"], 20, ink)
	# Środek: nazwa wybranej albo podpowiedź.
	draw_circle(c, R_INNER * s, ink)
	draw_circle(c, (R_INNER - 7.0) * s, CREAM)
	var center: String = title
	if _selected >= 0:
		center = items[_selected]["name"] if items[_selected].has("fx") else "wkrótce"
	_text(c + Vector2(0, -2), center, 30, ink)


## Kawałek koła z równym odstępem od sąsiadów.
static func _slice(c: Vector2, mid: float, step: float, r_in: float, r_out: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for ring: float in [r_out, r_in]:
		var half: float = step * 0.5 - GAP * 0.5 / ring
		for k in 17:
			var t: float = k / 16.0 if ring == r_out else 1.0 - k / 16.0
			pts.append(c + Vector2.from_angle(mid - half + 2.0 * half * t) * ring)
	return pts


func _text(at: Vector2, text: String, font_size: int, color: Color) -> void:
	var w: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(_font, at + Vector2(-w * 0.5, font_size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## Ikona emotki (assets/ui/emotki/<id>.svg z tools/ui/emote_icons.py); bez pliku zostaje napis.
static func _icon(id: String) -> Texture2D:
	if not _icons.has(id):
		var path: String = ICONS % id
		_icons[id] = load(path) if ResourceLoader.exists(path) else null
	return _icons[id]
