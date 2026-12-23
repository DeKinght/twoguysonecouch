class_name LoadingScreen
extends CanvasLayer
## Ekran wczytywania: naklejka z ekipą, tytuł, co się teraz dzieje, rada i dostawczak jadący drogą do domu klienta.
## Jest jeden naraz i wisi w korzeniu drzewa, więc przeżywa zmianę sceny. Póki stoi, gracze nie sterują postacią
## (Settings.input_blocked). Użycie:
##   var screen := LoadingScreen.open("Siedziba"); await screen.drawn(); ... screen.set_progress(0.5) ... screen.close()

const ART: Array[String] = ["kanapa", "przerwa", "pianino"]
const TIPS: Array[String] = [
	"Rzeczy z plakietką KRUCHE noście. Rzucanie im nie służy.",
	"Co trzy dni bank ściąga ratę. Wcześniejsza wpłata liczy się na poczet następnych.",
	"Trzy zlecenia dziennie i koniec. Potem zostaje już tylko łóżko.",
	"W szafie w pokoju ekipy zmienisz kask, koszulę i kolor wąsa.",
	"Konkurencja też czyta giełdę. Dobra oferta nie poczeka.",
	"Polisa z banku oddaje połowę szkód z jednego zlecenia.",
	"Popchnięcie kumpla nie wlicza się do szkód.",
	"Kanapa przejdzie przez te drzwi. Pytanie tylko, w ilu kawałkach.",
	"Najpierw otwórzcie drzwi. Potem podnoście pianino.",
]
const SKY := Color("6a52c4")
const SKY_LIGHT := Color("8a72e2")
const SKY_DARK := Color("432f92")
const INK := Color("2b1a10")
const CREAM := Color("fff6e2")
const FADE: float = 0.3

static var _current: LoadingScreen

var _title: String = ""
var _root: Control
var _step: Label
var _road: Road
var _target: float = 0.0
var _closing: bool = false


static func open(title: String) -> LoadingScreen:
	dismiss()
	_current = LoadingScreen.new()
	_current._title = title
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_current)
	return _current


## Czy ekran wczytywania teraz zasłania grę.
static func busy() -> bool:
	return is_instance_valid(_current) and not _current._closing


## Zamyka od razu (np. zerwane połączenie w trakcie wczytywania).
static func dismiss() -> void:
	if is_instance_valid(_current):
		_current.queue_free()
	_current = null


func _init() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_step = _label("Wczytywanie", 30, 700, CREAM)
	_road = Road.new()


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var back := Rays.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(back)

	var art := Sticker.new()
	art.texture = load("res://assets/ui/wczytywanie/%s.webp" % ART.pick_random())
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.offset_top = 150.0
	art.offset_bottom = -300.0
	_root.add_child(art)

	var title := _label(_title, 76, 800, Color.WHITE)
	title.add_theme_constant_override("outline_size", 24)
	title.add_theme_color_override("font_outline_color", INK)
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 44.0
	_root.add_child(title)

	var low := VBoxContainer.new()
	low.add_theme_constant_override("separation", 10)
	low.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	low.grow_vertical = Control.GROW_DIRECTION_BEGIN
	low.offset_left = 260.0
	low.offset_right = -260.0
	low.offset_bottom = -44.0
	_root.add_child(low)
	low.add_child(_step)
	low.add_child(_road)
	var tip := _label(TIPS.pick_random(), 27, 600, INK)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var card := PanelContainer.new()
	var box := CartoonBox.make(CREAM, 20, 5, 6.0, 30.0, 12.0)
	box.ink = INK
	card.add_theme_stylebox_override("panel", box)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.custom_minimum_size.x = 1000.0
	card.add_child(tip)
	low.add_child(card)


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


func close() -> void:
	if _closing:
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


## Kręcące się promienie i kropki, jak na ikonach.
class Rays extends Control:
	var _angle: float = 0.0

	func _process(delta: float) -> void:
		_angle += minf(delta, 0.05) * 0.05
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), SKY)
		var c := Vector2(size.x * 0.5, size.y * 0.5)
		var r: float = size.length()
		for i in 12:
			var a: float = _angle + i * TAU / 12.0
			draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * r, c + Vector2.from_angle(a + 0.26) * r]), Color(SKY_LIGHT, 0.55))
		var top: float = size.y * 0.6
		var y: float = top
		var row: int = 0
		while y < size.y + 30.0:
			var dot: float = remap(y, top, size.y, 0.5, 13.0)
			var x: float = 24.0 if row % 2 else 0.0
			while x < size.x + 24.0:
				draw_circle(Vector2(x, y), dot, Color(SKY_DARK, 0.6), true, -1.0, true)
				x += 48.0
			y += 34.0
			row += 1


## Naklejka buja się, jakby ekipa niosła ją po schodach.
class Sticker extends Control:
	var texture: Texture2D
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += minf(delta, 0.05)
		queue_redraw()

	func _draw() -> void:
		var s: Vector2 = texture.get_size()
		var k: float = minf(size.x / s.x, size.y / s.y)
		draw_set_transform(Vector2(size.x * 0.5, size.y) + Vector2(0, -absf(sin(_t * 4.2)) * 9.0), sin(_t * 2.1) * 0.017, Vector2.ONE * k)
		draw_texture(texture, Vector2(-s.x * 0.5, -s.y))


## Pasek postępu: droga, po której dostawczak jedzie do domu klienta.
class Road extends Control:
	# load, nie preload: ten skrypt wczytuje się z autoloadami, zanim świeży projekt zaimportuje obrazki
	var _van: Texture2D = load("res://assets/ui/menu/dostawczak.svg")
	var _house: Texture2D = load("res://assets/ui/menu/dom.svg")
	var value: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 118)

	func _draw() -> void:
		var bar := Rect2(0, size.y - 46.0, size.x, 40.0)
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(20)
		box.bg_color = Color("4a4f5c")
		box.border_color = INK
		box.set_border_width_all(6)
		draw_style_box(box, bar)
		var x: float = lerpf(bar.position.x + 66.0, bar.end.x - 180.0, value)
		var done := Rect2(bar.position + Vector2(6, 6), Vector2(x - bar.position.x - 6.0, 28))
		box.set_border_width_all(0)
		box.set_corner_radius_all(14)
		box.bg_color = Color("f5a83a")
		draw_style_box(box, done)
		box.bg_color = Color("ffcb45")
		draw_style_box(box, Rect2(done.position + Vector2(5, 4), Vector2(maxf(done.size.x - 10.0, 0.0), 9)))
		var dash: float = 100.0
		while dash < bar.end.x - 60.0:
			if dash > x + 40.0:
				draw_line(Vector2(dash, bar.get_center().y), Vector2(dash + 32.0, bar.get_center().y), Color("ffe9a8"), 6.0, true)
			dash += 62.0
		draw_texture_rect(_house, Rect2(bar.end.x - 122.0, size.y - 128.0, 122, 113), false)
		var bump: float = absf(sin(Time.get_ticks_msec() * 0.012)) * 2.5
		draw_texture_rect(_van, Rect2(x - 66.0, size.y - 114.0 - bump, 132, 94.6), false)
