class_name LoadingScreen
extends CanvasLayer
## Ekran wczytywania: zdjęcie ekipy przyklejone taśmą (podpis = dokąd idziemy), a pod nim karta: co się teraz dzieje, rada
## i dostawczak, który rozwija miarkę do domu klienta. Zdjęcia i tło robi tools/ui/wczytywanie.py.
## Jest jeden naraz i wisi w korzeniu drzewa, więc przeżywa zmianę sceny. Póki stoi, gracze nie sterują postacią
## (Settings.input_blocked). Użycie:
##   var screen := LoadingScreen.open("Siedziba"); await screen.drawn(); ... screen.set_progress(0.5) ... screen.close()

const ART: Array[String] = ["kanapa", "przerwa", "pianino"]
const TIPS: Array[String] = [
	"Carry things marked FRAGILE. Throwing doesn't agree with them.",
	"Every three days the bank takes a payment. Pay early and it counts toward the next ones.",
	"Three jobs a day, and that's it. After that there's only bed.",
	"You can change your hard hat, shirt and mustache color in the wardrobe in the crew room.",
	"The competition reads the job board too. A good offer won't wait.",
	"Insurance from the bank pays back half the damage from one job.",
	"Shoving a buddy doesn't count as damage.",
	"The couch will fit through that door. The question is, in how many pieces.",
	"Open the door first. Then lift the piano.",
]
const DIR: String = "res://assets/ui/wczytywanie/%s.webp"
const INK := Color("2b1a10")
const SOFT := Color("7a6552")
const WIDE: float = 1000.0
const FADE: float = 0.3
const MATE_TIME: int = 60000             ## najdłużej tyle czekamy na drugiego gracza przy tym samym ekranie [ms]
const MATE_START: int = 8000             ## a tyle, gdy on w ogóle nic nie wczytuje

static var _current: LoadingScreen

var _title: String = ""
var _root: Control
var _step: Label
var _road: Road
var _target: float = 0.0
var _closing: bool = false
var _done: bool = false               ## u nas gotowe, czekamy na drugą połowę ekranu (Couch)


static func open(title: String) -> LoadingScreen:
	if busy() and Couch.split() and _current._title == title:
		_current._done = false
		return _current              # drugi gracz już dołączył, a ekran stoi od startu: zostaje ten sam
	dismiss()
	Couch.loads += 1
	_current = LoadingScreen.new()
	_current._title = title
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_current)
	return _current


## Czy ekran wczytywania teraz zasłania grę.
static func busy() -> bool:
	return is_instance_valid(_current) and not _current._closing


## Nic się już u nas nie wczytuje.
static func done() -> bool:
	return not busy() or _current._done


## Zamyka od razu (np. zerwane połączenie w trakcie wczytywania).
static func dismiss() -> void:
	if is_instance_valid(_current):
		_current.queue_free()
	_current = null


func _init() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_step = _label("Loading", 30, 800, INK)
	_road = Road.new()


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var back := TextureRect.new()
	back.texture = load(DIR % "tlo")
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.modulate = Color(0.78, 0.74, 0.74)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(back)

	var photo := Photo.new()
	photo.picture = load(DIR % ART.pick_random())
	photo.caption = _title
	photo.set_anchors_preset(Control.PRESET_FULL_RECT)
	photo.offset_top = 44.0
	photo.offset_bottom = -330.0
	_root.add_child(photo)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", RenderBox.make("karta", Color("fff6e2"), 34.0, 16.0))
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.offset_bottom = -44.0
	card.custom_minimum_size.x = WIDE
	_root.add_child(card)
	var low := VBoxContainer.new()
	low.add_theme_constant_override("separation", 8)
	card.add_child(low)
	low.add_child(_step)
	low.add_child(_road)
	var line := ColorRect.new()
	line.color = BossNote.LINE
	line.custom_minimum_size.y = 2.0
	low.add_child(line)
	var tip := _label(BossNote.glue(TIPS.pick_random()), 25, 600, SOFT)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	low.add_child(tip)


func _label(text: String, font_size: int, weight: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UITheme.app_font(weight, -3))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


## 0..1; dostawczak dojeżdża tam płynnie.
func set_progress(value: float) -> void:
	_target = maxf(_target, clampf(value, 0.0, 1.0))


func set_step(text: String) -> void:
	_step.text = text


## Czeka, aż ekran naprawdę się pokaże - dopiero potem można zatrzymać grę długim liczeniem.
func drawn() -> void:
	for i in 3:  # (klatki procesu - działa też bez okna, np. na serwerze)
		await (Engine.get_main_loop() as SceneTree).process_frame


## Na podzielonym ekranie jest jeden ekran wczytywania dla obu: znika dopiero, gdy drugi gracz też ma gotową mapę, i od razu staje podział.
func close() -> void:
	if _closing or _done:
		return
	if Couch.split():
		_done = true
		set_progress(1.0)
		set_step("Waiting for the rest of the crew")
		var from: int = Time.get_ticks_msec()
		while _done and Couch.split() and not Couch.mate_loaded():
			var long: int = Time.get_ticks_msec() - from
			if long > MATE_TIME or long > MATE_START and not Couch.mate_started():
				break
			await get_tree().process_frame
		if not _done:
			return                      # w międzyczasie zaczęło się następne wczytywanie
		_closing = true
		if _current == self:
			_current = null
		queue_free()
		return
	_closing = true
	_target = 1.0
	if _current == self:
		_current = null
	if not is_inside_tree():
		queue_free()
		return
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := create_tween()
	t.tween_interval(0.15)
	t.tween_property(_root, "modulate:a", 0.0, FADE)
	t.tween_callback(queue_free)


func _process(delta: float) -> void:
	_road.value = lerpf(_road.value, _target, 1.0 - exp(-minf(delta, 0.05) * 7.0))
	_road.queue_redraw()


## Odbitka w białej ramce, przyklejona taśmą. Buja się, jakby ekipa niosła ją po schodach.
class Photo extends Control:
	const RIM: float = 22.0
	const FOOT: float = 104.0
	var picture: Texture2D
	var caption: String = ""
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += minf(delta, 0.05)
		queue_redraw()

	func _draw() -> void:
		var h: float = size.y - RIM - FOOT
		var w: float = h * picture.get_width() / picture.get_height()
		var print := Rect2(-w * 0.5 - RIM, -size.y * 0.5, w + RIM * 2.0, size.y)
		draw_set_transform(size * 0.5 + Vector2(0, -absf(sin(_t * 2.4)) * 5.0), deg_to_rad(-1.6) + sin(_t * 1.2) * 0.010)
		draw_style_box(RenderBox.make("karta", Color("fffaf0")), print)
		draw_texture_rect(picture, Rect2(-w * 0.5, print.position.y + RIM, w, h), false)
		var rim := PackedVector2Array([Vector2(-w * 0.5, print.position.y + RIM), Vector2(w * 0.5, print.position.y + RIM), Vector2(w * 0.5, print.end.y - FOOT), Vector2(-w * 0.5, print.end.y - FOOT)])
		for i in 4:                                      # wygładzony brzeg: przy przechyle sama tekstura ma schodki
			draw_line(rim[i], rim[(i + 1) % 4], Color("f3ece0"), 3.5, true)
		draw_texture_rect(RenderBox.texture("tasma"), Rect2(-92.0, print.position.y - 36.0, 184.0, 72.0), false)
		var font: Font = BossNote.hand_font()
		var px: int = 78
		var words: float = font.get_string_size(Lang.t(caption), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		while words > w - 40.0 and px > 30:
			px -= 2
			words = font.get_string_size(Lang.t(caption), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var y: float = print.end.y - FOOT * 0.5
		draw_texture_rect(RenderBox.texture("zakreslacz"), Rect2(-words * 0.5 - 26.0, y + 2.0, words + 52.0, 34.0), false, Color(1, 1, 1, 0.85))
		draw_string(font, Vector2(-words * 0.5, y + px * 0.27), Lang.t(caption), HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)


## Pasek postępu: dostawczak rozwija miarkę w rowku, aż dojedzie do domu klienta.
class Road extends Control:
	var value: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 104)

	func _draw() -> void:
		var mid: float = size.y - 26.0
		draw_style_box(RenderBox.make("rowek", Color("e6d3a8")), Rect2(0, mid - 13.0, size.x, 26.0))
		var x: float = lerpf(60.0, size.x - 172.0, value)
		var long: float = maxf(x - 5.0, 0.0)
		draw_rect(Rect2(6.0, mid + 7.0, long, 3.0), Color(0.2, 0.1, 0.02, 0.28))
		var tape: Texture2D = RenderBox.texture("miarka")
		draw_texture_rect_region(tape, Rect2(6.0, mid - 8.0, long, 16.0), Rect2(0, 0, minf(long * 1.75, tape.get_width()), tape.get_height()))
		draw_texture_rect(RenderBox.texture("dom"), Rect2(size.x - 122.0, size.y - 128.0, 126, 126), false)
		var bump: float = absf(sin(Time.get_ticks_msec() * 0.012)) * 2.5
		draw_texture_rect(RenderBox.texture("bus"), Rect2(x - 62.0, size.y - 124.0 - bump, 124, 124), false)
