class_name MenuCarton
extends Button
## Pozycja w menu głównym i pod Esc: wyrenderowany kawałek kartonu z nadrukiem, napis i przedmiot 3D, który z niego wystaje.
## Pod myszą albo strzałkami wysuwa się w bok. Rysuje się sam, więc `text` zostaje pusty (napis to `caption`, dopisek `note`).

const INK := Color("33200f")
const PAD: float = 30.0              ## margines obrazka na cień
const EDGE: float = 13.0             ## widoczny spód z falą
const OUT: float = 20.0              ## tyle wysuwa się w bok

var caption: String = "":
	set(v):
		caption = v
		queue_redraw()
var note: String = "":
	set(v):
		note = v
		queue_redraw()
var danger: bool = false:            ## czerwony: pytanie „na pewno?”
	set(v):
		danger = v
		queue_redraw()
var entered: float = 1.0:            ## 0 = jeszcze za lewą krawędzią ekranu
	set(v):
		entered = v
		queue_redraw()
var big: bool = false
var _card: Texture2D
var _item: Texture2D
var _face := Vector2.ZERO            ## przód kartonu
var _lit: float = 0.0
var _hop: float = 1.0                ## podskok przedmiotu: 0 -> 1


## key = obrazek kartonu (karton_<key>), item = przedmiot; oba z assets/ui/menu/render.
static func make(p_caption: String, key: String, item: String, on_pressed: Callable) -> MenuCarton:
	var c := MenuCarton.new()
	c.caption = p_caption
	c._card = RenderBox.texture("karton_" + key)
	c._item = RenderBox.texture(item)
	c._face = c._card.get_size() * RenderBox.SCALE - Vector2(PAD, PAD) * 2.0 - Vector2(0, EDGE)
	c.big = c._face.y > 90.0
	c.custom_minimum_size = c._face + Vector2(0, EDGE)
	c.pressed.connect(on_pressed)
	return c


func _init() -> void:
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	# Jedno podświetlenie naraz: mysz przejmuje zaznaczenie od klawiatury.
	mouse_entered.connect(func() -> void: if not disabled: grab_focus())
	mouse_exited.connect(release_focus)
	focus_entered.connect(func() -> void: _hop = 0.0)


func _process(delta: float) -> void:
	var want: float = 1.0 if has_focus() and not disabled else 0.0
	if want != _lit or _hop < 1.0:
		_lit = move_toward(_lit, want, delta * 7.0)
		_hop = minf(_hop + delta * 2.6, 1.0)
		queue_redraw()


## Wjazd z lewej z opóźnieniem.
func enter(delay: float, time: float = 0.45) -> void:
	entered = 0.0
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(delay)
	tw.tween_property(self, "entered", 1.0, time)


func _draw() -> void:
	var down: float = 3.0 if get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED] else 0.0
	var at := Vector2(ease(_lit, 0.4) * OUT - (1.0 - entered) * (size.x + 200.0), down)
	var tilt: float = deg_to_rad(-0.5 if get_index() % 2 == 0 else 0.4)
	draw_set_transform(at, tilt)
	var light: Color = Color(0.98, 0.47, 0.40) if danger else Color.WHITE
	light = light.lerp(light * Color(1.13, 1.11, 1.06), _lit)
	if disabled:
		light = Color(0.52, 0.50, 0.52)
	draw_texture_rect(_card, Rect2(Vector2(-PAD, -PAD), _card.get_size() * RenderBox.SCALE), false, light)
	# Napis: tusz na kartonie, na czerwonym kremowy.
	var x: float = 152.0 if big else 112.0
	var bold: Font = UITheme.app_font(800, 0)
	var small: Font = UITheme.app_font(700, 0)
	var fs: int = 47 if big else 31
	var ink: Color = Color("fff3df") if danger else Color(INK, 0.93)
	var low: float = _face.y * 0.5 + fs * 0.34
	if note != "":
		low -= 14.0 if big else 11.0
		draw_string(small, Vector2(x + 1.0, low + (31.0 if big else 24.0)), Lang.t(note), HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 10.0, 20 if big else 17, Color(ink, 0.80 if not danger else 1.0))
	draw_string(bold, Vector2(x, low + 1.5), Lang.t(caption), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.93, 0.8, 0.28) if not danger else Color(0.2, 0.05, 0.02, 0.5))
	draw_string(bold, Vector2(x, low), Lang.t(caption), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	# Przedmiot stoi przed kartonem i wychodzi poza jego brzegi; po zaznaczeniu podskakuje.
	var side: float = (146.0 if big else 100.0) * (1.0 + 0.07 * _lit)
	var jump: float = sin(_hop * PI) * 9.0 * (1.0 - _hop * 0.4)
	draw_set_transform(at + Vector2(78.0 if big else 56.0, _face.y * 0.5 + 2.0 - jump), tilt + sin(_hop * TAU) * 0.07 * (1.0 - _hop))
	draw_texture_rect(_item, Rect2(-side * 0.5, -side * 0.5, side, side), false, Color(0.6, 0.58, 0.6) if disabled else Color.WHITE)
	draw_set_transform(Vector2.ZERO)
