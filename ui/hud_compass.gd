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
## Znaczniki to rendery cel_* (UITheme.HUD_RENDERS, tools/ui/menu_render.py), a kreska to miarka, która przewija się z obrotem kamery.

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
var player: Node   ## lokalny Player (do sprawdzania, czy siedzi w busie)

var _icons: Dictionary = {}    ## kind -> Texture2D albo null
## kind -> {x: float (-1..1), scale: float, alpha: float}
var _state: Dictionary = {}
var _yaw: float = 0.0          ## dokąd patrzy kamera [°]
const FIND_EVERY: float = 0.1  ## tak często szukamy celów [s]; kierunek do nich liczy się co klatkę
var _find_t: float = 0.0
var _targets: Dictionary = {}
var _card: RenderBox = RenderBox.make("karta", Color("fff6e2"))
var _groove: RenderBox = RenderBox.make("rowek", Color("dfcba2"))
var _drawn: Array = []         ## to, co teraz narysowane
var _split: bool = false       ## dwa adresy: ikonki podpisane "JEJ" / "JEGO"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.5
	anchor_right = 0.5
	offset_top = TOP_MARGIN
	offset_bottom = TOP_MARGIN + BAR_HEIGHT
	for kind: String in KINDS:
		_icons[kind] = UITheme.hud_icon("compass_" + kind.trim_suffix("2"))
		_state[kind] = {"x": 0.0, "scale": 1.0, "alpha": 0.0}
	_icons["heist"] = UITheme.hud_icon("compass_heist")
	get_viewport().size_changed.connect(_fit_width)
	_fit_width()


func _fit_width() -> void:
	if not is_inside_tree():
		return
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
	if cam != null:
		_yaw = -rad_to_deg(cam.global_rotation.y)
	_find_t -= delta
	if _find_t <= 0.0:
		_find_t = FIND_EVERY
		_targets = _find_targets()
	var targets: Dictionary = _targets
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
	modulate.a = move_toward(modulate.a, 1.0 if is_showing() else 0.0, delta * 4.0)      # bez celów miarka znika
	# Nic się nie przesunęło nawet o ułamek piksela: zostaje poprzedni rysunek.
	var look: Array = [snappedf(_yaw, 0.05), size.x, _split, HeistSession.live != null]
	for kind: String in KINDS:
		if float(_state[kind]["alpha"]) > 0.01:
			look.append_array([kind, snappedf(_state[kind]["x"], 0.001), _state[kind]["scale"], _state[kind]["alpha"]])
	if look != _drawn and modulate.a > 0.0:
		_drawn = look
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
	# Miarka w rowku: przesuwa się razem z kamerą, więc widać, w którą stronę się obracasz.
	draw_style_box(_card, Rect2(-10.0, y - 15.0, w + 20.0, 30.0))
	draw_style_box(_groove, Rect2(-4.0, y - 10.0, w + 8.0, 20.0))
	var tape: Texture2D = RenderBox.texture("miarka")
	var long: float = tape.get_width() * RenderBox.SCALE
	var x: float = 0.0
	var from: float = fposmod(_yaw / RANGE_DEG * w * 0.5, long)
	while x < w:
		var part: float = minf(long - from, w - x)
		draw_texture_rect_region(tape, Rect2(x, y - 7.0, part, 14.0), Rect2(from / RenderBox.SCALE, 0.0, part / RenderBox.SCALE, tape.get_height()))
		x += part
		from = 0.0
	var beak: Texture2D = RenderBox.texture("dziob")
	draw_texture_rect(beak, Rect2(w * 0.5 - 18.0, y - 36.0, 36.0, 38.0), false)

	var half: float = w * 0.5 - ICON * 0.5
	for kind: String in KINDS:
		var st: Dictionary = _state[kind]
		var alpha: float = float(st["alpha"])
		if alpha <= 0.01:
			continue
		var side: float = ICON * float(st["scale"])
		var center := Vector2(w * 0.5 + float(st["x"]) * half, y)
		var tex: Texture2D = _icons["heist" if kind == "pickup" and HeistSession.live != null else kind]
		var full: Vector2 = tex.get_size() * RenderBox.SCALE * side / 60.0      # krążek na obrazku ma 60 pikseli
		draw_texture_rect(tex, Rect2(center - full * 0.5, full), false, Color(1, 1, 1, alpha))
		if _split and kind.begins_with("delivery"):
			RenderBox.sticker(self, "HIS" if kind == "delivery2" else "HERS", center + Vector2(0, side * 0.5 + 9.0), 14, Color("8fd0ff") if kind == "delivery2" else Color("ffb3d1"), 0.0, 1.0, alpha)
