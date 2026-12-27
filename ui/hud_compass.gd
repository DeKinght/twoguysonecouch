class_name HudCompass
extends Control
## Kompas u góry ekranu: pozioma kreska, po której przesuwają się ikonki celów (Siedziba,
## punkt odbioru, miejsce dostawy, bus). Środek kreski = kierunek patrzenia kamery.
##
## Cel w zasięgu (+/- RANGE_DEG od kierunku patrzenia) leży na kreszce proporcjonalnie do kąta.
## Cel dalej leży na końcu kreski po swojej stronie, pomniejszony (EDGE_SCALE). Bez liczb i napisów.
##
## W nocy (włamanie) dom do obrobienia ma ikonkę złodzieja zamiast paczki.
##
## Ikony: assets/ui/hud/icon_compass_<hq|pickup|delivery|van>.png (z Gemini). Jeśli pliku nie ma,
## rysujemy prosty zastępczy znaczek.

const RANGE_DEG: float = 60.0
const ICON: float = 50.0
const EDGE_SCALE: float = 0.66
const BAR_HEIGHT: float = 58.0
const TOP_MARGIN: float = 12.0
## Ułamek szerokości ekranu (środkowa 1/3) i granice w pikselach.
const WIDTH_FRACTION: float = 1.0 / 3.0
const MIN_WIDTH: float = 320.0
const MAX_WIDTH: float = 760.0
## Bliżej niż tyle metrów (w poziomie) kierunek nic nie mówi - ikonka znika.
const HIDE_NEAR: Dictionary = {"hq": 0.0, "pickup": 7.0, "delivery": 7.0, "delivery2": 7.0, "van": 3.0, "thief": 0.0, "rival": 9.0, "call": 4.0, "casino": 12.0}
## Kolejność rysowania (później = na wierzchu, gdy ikonki na siebie wchodzą).
const KINDS: Array[String] = ["casino", "hq", "pickup", "delivery", "delivery2", "van", "rival", "thief", "call"]
const COLORS: Dictionary = {
	"hq": Color("f2a541"),        # karton / firma
	"pickup": Color("5fa8ff"),    # dom klienta
	"delivery": Color("5fd068"),  # cel
	"delivery2": Color("5fa8ff"), # drugi adres (rozwód: jego rzeczy)
	"van": Color("ffd23f"),       # bus
	"thief": Color("e8352b"),     # złodziej z łupem (PedThief)
	"rival": Color("e8352b"),     # bus konkurencji (RivalCrew)
	"casino": Color("d8344a"),    # Złota Kanapa, gdy ekipa już ją znalazła (CasinoDesk.found)
	"call": Color("ff7ac8"),      # cel telefonu (JobCalls)
}

var player: Node   ## lokalny Player (do sprawdzania, czy siedzi w busie)

var _icons: Dictionary = {}    ## kind -> Texture2D albo null
## kind -> {x: float (-1..1), scale: float, alpha: float}
var _state: Dictionary = {}
var _split: bool = false       ## dwa adresy: ikonki podpisane "JEJ" / "JEGO"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.5
	anchor_right = 0.5
	offset_top = TOP_MARGIN
	offset_bottom = TOP_MARGIN + BAR_HEIGHT
	for kind: String in KINDS:
		_icons[kind] = load("res://assets/ui/telefon/cel.svg") if kind == "call" else UITheme.hud_icon("compass_" + kind.trim_suffix("2"))
		_state[kind] = {"x": 0.0, "scale": 1.0, "alpha": 0.0}
	_icons["casino"] = load("res://assets/ui/hud/icon_compass_casino.svg")
	_icons["heist"] = load("res://assets/ui/hud/icon_compass_heist.svg")
	get_viewport().size_changed.connect(_fit_width)
	_fit_width()


func _fit_width() -> void:
	var w: float = clampf(get_viewport_rect().size.x * WIDTH_FRACTION, MIN_WIDTH, MAX_WIDTH)
	offset_left = -w * 0.5
	offset_right = w * 0.5


## Czy kompas ma coś do pokazania (HUD przesuwa wtedy pasek zlecenia niżej).
func is_showing() -> bool:
	for kind: String in KINDS:
		if float(_state[kind]["alpha"]) > 0.01:
			return true
	return false


func _process(delta: float) -> void:
	visible = player == null or player.minigame == null
	var cam: Camera3D = get_viewport().get_camera_3d()
	var targets: Dictionary = _find_targets()
	for kind: String in KINDS:
		var st: Dictionary = _state[kind]
		var want_alpha: float = 0.0
		if cam != null and targets.has(kind):
			var to: Vector3 = (targets[kind] as Vector3) - cam.global_position
			to.y = 0.0
			if to.length() >= float(HIDE_NEAR[kind]) and to.length() > 0.01:
				want_alpha = 1.0
				var right: Vector3 = cam.global_basis.x
				right.y = 0.0
				right = right.normalized()
				var forward: Vector3 = Vector3.UP.cross(right)
				var angle: float = rad_to_deg(atan2(to.dot(right), to.dot(forward)))
				var inside: bool = absf(angle) <= RANGE_DEG
				var x: float = clampf(angle / RANGE_DEG, -1.0, 1.0)
				# Świeżo pokazana ikonka od razu na swoim miejscu, potem bez wygładzania (kompas ma
				# nadążać za myszą); wygładzana jest tylko zmiana rozmiaru przy przejściu przez krawędź.
				st["x"] = x
				st["scale"] = move_toward(float(st["scale"]), 1.0 if inside else EDGE_SCALE, delta * 4.0)
		st["alpha"] = move_toward(float(st["alpha"]), want_alpha, delta * 3.0)
	queue_redraw()


## Pozycje celów w świecie (tylko te, które teraz istnieją).
func _find_targets() -> Dictionary:
	var out: Dictionary = {}
	var level: Node = get_tree().current_scene
	if level == null:
		return out
	var cam: Camera3D = get_viewport().get_camera_3d()
	if level.has_method("_is_inside_hq") and level is Node3D:
		var lvl := level as Node3D
		var inside: bool = cam != null and level._is_inside_hq(lvl.to_local(cam.global_position))
		if not inside:
			var c: Vector2 = WorldGenerator.HQ_CENTER
			out["hq"] = lvl.to_global(Vector3(c.x, 0.0, c.y))
	var world := level.get("world") as WorldGenerator if "world" in level else null
	if world != null and is_instance_valid(world):
		if world.casino != null and world.casino.desk != null and world.casino.desk.found and HeistSession.live == null:
			out["casino"] = world.casino.global_position
		if world.pickup_house != null:
			out["pickup"] = world.pickup_house.global_position
		elif world.target_position != Vector3.ZERO:
			out["pickup"] = world.to_global(world.target_position)
		var dest: JobHouse = world.destination_house
		if dest != null:
			if dest.delivery_zone != null and is_instance_valid(dest.delivery_zone):
				out["delivery"] = dest.delivery_zone.global_position
			else:
				out["delivery"] = dest.global_position
		var second: JobHouse = world.second_house
		if second != null:
			out["delivery2"] = second.delivery_zone.global_position if second.delivery_zone != null else second.global_position
	_split = out.has("delivery2")
	var in_van: Van = player.get("vehicle") as Van if player != null and "vehicle" in player else null
	var van: Van = null
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		if v is Van and (v as Van).is_company_van():
			van = v
			break
	if van != null and van != in_van:
		out["van"] = van.global_position
	var calls := JobCalls.of(get_tree())
	if calls != null and calls.spot != Vector3.INF:
		out["call"] = calls.spot
	var peds := PedestrianManager.instance
	if peds != null and is_instance_valid(peds) and peds.thief != null:
		var t: Variant = peds.thief.target_position()
		if t != null:
			out["thief"] = t
	var crew: RivalCrew = RivalCrew.of(get_tree())
	var bus: Variant = crew.target_position() if crew != null else null
	if bus != null:
		out["rival"] = bus
	return out


func _draw() -> void:
	var w: float = size.x
	var y: float = size.y * 0.5
	var ink: Color = UITheme.INK
	var shadow := Vector2(0, 3)
	var a := Vector2(0, y)
	var b := Vector2(w, y)
	# Kreska: twardy cień, gruby obrys, jasny środek.
	draw_line(a + shadow, b + shadow, ink, 9.0, true)
	draw_line(a, b, ink, 9.0, true)
	draw_line(a + Vector2(2, 0), b - Vector2(2, 0), UITheme.TEXT, 4.0, true)
	for end: Vector2 in [a, b]:
		draw_circle(end + shadow, 6.0, ink)
		draw_circle(end, 6.0, ink)
		draw_circle(end, 3.0, UITheme.TEXT)
	# Środek (kierunek patrzenia): mały trójkąt od góry.
	var tip := Vector2(w * 0.5, y - 7.0)
	var tri := PackedVector2Array([tip + Vector2(-7, -9), tip + Vector2(7, -9), tip])
	# Cienka biała obwódka - trójkąt widać też na ciemnym tle.
	var rim := PackedVector2Array([tip + Vector2(-9.5, -10.5), tip + Vector2(9.5, -10.5), tip + Vector2(0, 2.0)])
	draw_colored_polygon(rim, UITheme.TEXT)
	draw_colored_polygon(tri, ink)

	var half: float = w * 0.5 - ICON * 0.5
	for kind: String in KINDS:
		var st: Dictionary = _state[kind]
		var alpha: float = float(st["alpha"])
		if alpha <= 0.01:
			continue
		var side: float = ICON * float(st["scale"])
		var center := Vector2(w * 0.5 + float(st["x"]) * half, y)
		var tex: Texture2D = _icons["heist" if kind == "pickup" and HeistSession.live != null else kind]
		if tex != null:
			var k: float = side / maxf(tex.get_width(), tex.get_height())
			var sz := Vector2(tex.get_width(), tex.get_height()) * k
			draw_texture_rect(tex, Rect2(center - sz * 0.5, sz), false, Color(1, 1, 1, alpha))
		else:
			_draw_placeholder(kind, center, side, alpha)
		if _split and kind.begins_with("delivery"):
			var text: String = "JEGO" if kind == "delivery2" else "JEJ"
			var font: Font = get_theme_default_font()
			var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			var at := center + Vector2(-tw * 0.5, side * 0.5 + 6.0)
			draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 7, Color(ink, alpha))
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(Color("8fd0ff") if kind == "delivery2" else Color("ffb3d1"), alpha))


## Zastępczy znaczek (kółko z kształtem), dopóki nie ma ikon z Gemini.
func _draw_placeholder(kind: String, c: Vector2, side: float, alpha: float) -> void:
	var ink := Color(UITheme.INK, alpha)
	var fill := Color(COLORS[kind], alpha)
	var white := Color(1, 1, 1, alpha)
	var r: float = side * 0.5
	draw_circle(c + Vector2(0, 2), r, ink)
	draw_circle(c, r, ink)
	draw_circle(c, r - 3.0, fill)
	var s: float = r * 0.5
	match kind:
		"hq":  # domek
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s, 0), c + Vector2(0, -s), c + Vector2(s, 0)]), white)
			draw_rect(Rect2(c + Vector2(-s * 0.7, 0), Vector2(s * 1.4, s * 0.8)), white)
		"pickup":  # paczka
			draw_rect(Rect2(c - Vector2(s, s * 0.8), Vector2(s * 2, s * 1.6)), white)
			draw_line(c + Vector2(0, -s * 0.8), c + Vector2(0, s * 0.8), ink, 2.0)
		"delivery":  # chorągiewka
			draw_line(c + Vector2(-s * 0.6, s), c + Vector2(-s * 0.6, -s), white, 2.5)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.6, -s), c + Vector2(s, -s * 0.5),
					c + Vector2(-s * 0.6, 0)]), white)
		"thief":  # wykrzyknik
			draw_line(c + Vector2(0, -s * 1.1), c + Vector2(0, s * 0.3), white, 4.0)
			draw_circle(c + Vector2(0, s * 0.85), 2.6, white)
		"van", "rival":  # bus z boku
			draw_rect(Rect2(c + Vector2(-s, -s * 0.6), Vector2(s * 2, s)), white)
			draw_circle(c + Vector2(-s * 0.5, s * 0.5), s * 0.3, ink)
			draw_circle(c + Vector2(s * 0.5, s * 0.5), s * 0.3, ink)
