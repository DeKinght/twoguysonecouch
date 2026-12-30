class_name EmoteWheel
extends Control
## Koło emotek: trzymasz H, ruchem myszy wskazujesz kawałek, puszczasz H (albo LPM) = emotka.
## Mysz zostaje przechwycona - kierunek liczymy z sumy ruchów (aim), jak w kołach broni.
## Emotki bez efektów (jeszcze nie zrobione) są wyszarzone z dopiskiem "wkrótce".
## Wygląd: kawałki grubego papieru z cieniem, ikony z renderów (emotka_<id>, tools/ui/menu_render.py), w środku zegar z auta.

const R_OUTER: float = 292.0
const R_INNER: float = 104.0
const GAP: float = 10.0         ## odstęp między kawałkami [px]
const ROUND: float = 13.0       ## zaokrąglenie rogów kawałka [px]
const THICK: float = 7.0        ## grubość papieru widoczna od dołu [px]
const HUB: float = 90.0         ## promień zegara w środku [px]
const CREAM: Color = Color("fff6e2")
const CREAM_2: Color = Color("f6e6c6")
const PRIMARY: Color = Color("ffb545")
const DIAL_RIM: float = 126.0   ## promień chromowanego brzegu w obrazku zegara [px]
## Od jakiego wychylenia myszy [px] wybór się liczy.
const DEADZONE: float = 34.0
const AIM_LIMIT: float = 140.0

static var _icons: Dictionary = {}

var items: Array[Dictionary] = []
var title: String = "Emotes"     ## środek koła, gdy nic nie wybrane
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
	for i in 14:                                       # miękkie przyciemnienie pod kołem
		draw_circle(c, (R_OUTER + 96.0 - i * 7.0) * s, Color(0.10, 0.05, 0.03, 0.028), true, -1.0, true)
	var order: Array = range(n)
	if _selected >= 0:                                 # wybrany kawałek wystaje, więc rysuje się na wierzchu
		order.erase(_selected)
		order.append(_selected)
	for i: int in order:
		var mid: float = i * step - PI * 0.5
		var ready: bool = items[i].has("fx")
		var sel: bool = i == _selected
		var out: Vector2 = Vector2.from_angle(mid) * (16.0 if sel else 0.0) * s
		var fill: Color = PRIMARY if sel else (CREAM if i % 2 == 0 else CREAM_2)
		if not ready:
			fill = Color("b8aea6") if sel else Color("cfc6bb")
		var pts: PackedVector2Array = _slice(c + out, mid, step, R_INNER * s, (R_OUTER + (10.0 if sel else 0.0)) * s)
		_paper(pts, fill, sel)
		var icon: Texture2D = _icon(items[i]["id"])
		var at: Vector2 = c + out + Vector2.from_angle(mid) * (R_INNER + (R_OUTER - R_INNER) * 0.53) * s
		if icon != null:
			var side: float = (134.0 if sel else 112.0) * s
			var full: Vector2 = icon.get_size()
			full *= side / maxf(full.x, full.y)
			draw_texture_rect(icon, Rect2(at - full * 0.5, full), false, Color.WHITE if ready else Color(1, 1, 1, 0.35))
		else:
			_label(at, items[i]["name"], ink, (R_OUTER - R_INNER) * s - 24.0)
	# Środek: nazwa wybranej albo podpowiedź, na tarczy zegara.
	var dial: Texture2D = RenderBox.texture("zegar")
	var k: float = HUB * s / DIAL_RIM
	draw_texture_rect(dial, Rect2(c - Vector2.ONE * 142.0 * k, Vector2.ONE * 284.0 * k), false)
	var center: String = title
	if _selected >= 0:
		center = items[_selected]["name"] if items[_selected].has("fx") else "coming soon"
	_label(c, center, ink, HUB * 1.5 * s, 27)


## Kawałek papieru: miękki cień, ciemniejsza krawędź od dołu, wierzch z fakturą i jaśniejszy brzeg.
func _paper(pts: PackedVector2Array, fill: Color, lifted: bool) -> void:
	for q: Array in [[14.0, 0.10], [10.0, 0.14], [6.0, 0.16]]:
		draw_colored_polygon(_moved(pts, Vector2(2.0, THICK + (q[0] as float) * (1.3 if lifted else 0.8))), Color(0.10, 0.05, 0.03, q[1]))
	var side: Color = fill.darkened(0.30)
	var low: PackedVector2Array = _moved(pts, Vector2(0, THICK))
	draw_colored_polygon(low, side)
	_edge(low, side, 1.5)
	draw_colored_polygon(pts, fill)
	var grain: Texture2D = RenderBox.texture("karta")          # faktura ze środka renderu kartki
	var uvs := PackedVector2Array()
	var big: Vector2 = grain.get_size()
	for p: Vector2 in pts:
		uvs.append(Vector2(0.5, 0.5) + (p - get_viewport_rect().size * 0.5) / (R_OUTER * 2.4) * (Vector2.ONE - Vector2(130, 130) / big))
	draw_colored_polygon(pts, fill, uvs, grain)
	_edge(pts, fill.lightened(0.35), 2.0)


func _edge(pts: PackedVector2Array, color: Color, w: float) -> void:
	var loop: PackedVector2Array = pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, color, w, true)


static func _moved(pts: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * pts


## Kawałek koła z równym odstępem od sąsiadów i okrągłymi rogami.
static func _slice(c: Vector2, mid: float, step: float, r_in: float, r_out: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for ring: float in [r_out - ROUND, r_in + ROUND]:
		var half: float = step * 0.5 - (GAP * 0.5 + ROUND) / ring
		for k in 25:
			var t: float = k / 24.0 if ring == r_out - ROUND else 1.0 - k / 24.0
			pts.append(c + Vector2.from_angle(mid - half + 2.0 * half * t) * ring)
	var grown: Array[PackedVector2Array] = Geometry2D.offset_polygon(pts, ROUND, Geometry2D.JOIN_ROUND)
	return grown[0] if not grown.is_empty() else pts


## Napis na środku, najwyżej w trzech linijkach; maleje dopiero, gdy i tak nie mieści się w `wide`.
func _label(at: Vector2, text: String, color: Color, wide: float, px: int = 21) -> void:
	text = Lang.t(text)
	var lines: PackedStringArray = _wrap(text, wide, px)
	while lines.is_empty() and px > 13:
		px -= 1
		lines = _wrap(text, wide, px)
	if lines.is_empty():
		lines = [text]
	for i in lines.size():
		_text(at + Vector2(0, (i - (lines.size() - 1) * 0.5) * px * 1.12), lines[i], px, color)


## Linijki nie szersze niż `wide`; puste, gdy słowo jest za długie albo linijek wychodzi więcej niż trzy.
func _wrap(text: String, wide: float, px: int) -> PackedStringArray:
	var out: PackedStringArray = [""]
	for word: String in text.split(" "):
		if _font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
			return []
		var longer: String = (out[-1] + " " + word).strip_edges()
		if _font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= wide:
			out[-1] = longer
		else:
			out.append(word)
	return out if out.size() <= 3 else PackedStringArray()


func _text(at: Vector2, text: String, font_size: int, color: Color) -> void:
	var w: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(_font, at + Vector2(-w * 0.5, font_size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


## Render emotki; bez pliku zostaje napis.
static func _icon(id: String) -> Texture2D:
	if not _icons.has(id):
		_icons[id] = RenderBox.texture("emotka_" + id) if ResourceLoader.exists(RenderBox.DIR + "emotka_%s.webp" % id) else null
	return _icons[id]
