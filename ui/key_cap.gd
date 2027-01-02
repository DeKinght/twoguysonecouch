class_name KeyCap
extends Control
## Klawisz z renderu (RenderBox): na HUD-zie, kartkach i w menu. Przyciski myszy to obrazek myszy z zaznaczonym przyciskiem.
## Z podaną akcją wciska się razem z prawdziwym klawiszem.

const FACE := Color("fff4dc")
const LIT := Color("ffc95c")           ## wciśnięty
const PRESS: float = 3.0
const MOUSE: Array[String] = ["LMB", "RMB", "MMB", "mouse", "wheel"]

var text: String = "":
	set(v):
		if v != text or custom_minimum_size == Vector2.ZERO:
			text = v
			_fit()
var action: String = ""
var _shown: String = ""              ## to, co widać: przy graniu padem jego przycisk (Pad.cap)
var _down: float = 0.0


static func make(key: String, input_action: String = "") -> KeyCap:
	var k := KeyCap.new()
	k.text = key
	k.action = input_action
	k.set_process(input_action != "")
	return k


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_to_group("keycaps")


## Dopiero w drzewie wiadomo, którego gracza to klawisz.
func _enter_tree() -> void:
	if Couch.split():
		refit()


## Zmiana klawiatury na pada i z powrotem.
func refit() -> void:
	if text != "":
		_fit()


func _fit() -> void:
	_shown = (Couch.pad(self) if is_inside_tree() else Couch.pad()).cap(text)
	var w: float = 30.0
	if _shown in Pad.MARKS:
		w = PadCap.width(_shown)
	elif _shown == "mouse":
		w = 46.0
	elif not _shown in MOUSE:
		w = maxf(36.0, UITheme.hud_font(800).get_string_size(Lang.t(_shown), HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x + 20.0)
	custom_minimum_size = Vector2(w, 40.0)
	queue_redraw()


func _font_size() -> int:
	return 20 if _shown.length() <= 2 else 17


func _process(delta: float) -> void:
	var want: float = 1.0 if InputMap.has_action(action) and Keys.is_action_pressed(action) else 0.0
	if want != _down:
		_down = move_toward(_down, want, delta * 14.0)
		queue_redraw()


func _draw() -> void:
	if _shown in Pad.MARKS:
		PadCap.paint(self, _shown, size * 0.5 + Vector2(0, _down * 1.5), 1.0, _down)
		return
	if _shown in MOUSE:
		var picture: Texture2D = RenderBox.texture("mysz_" + {"LMB": "lpm", "RMB": "ppm", "mouse": "ruch"}.get(_shown, "spm"))
		var full: Vector2 = picture.get_size() * RenderBox.SCALE
		draw_texture_rect(picture, Rect2((size - full) * 0.5 + Vector2(0, _down * 2.0), full), false, Color.WHITE.lerp(Color(1.0, 0.88, 0.66), _down))
		return
	var dip: float = _down * PRESS
	draw_style_box(RenderBox.make("klawisz", FACE.lerp(LIT, _down)), Rect2(0, 2 + dip, size.x, size.y - 4.0 - dip * 0.5))
	var font: Font = UITheme.hud_font(800)
	var w: float = font.get_string_size(Lang.t(_shown), HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x
	draw_string(font, Vector2((size.x - w) * 0.5, size.y * 0.5 - 3.0 + dip + _font_size() * 0.36), Lang.t(_shown), HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size(), UITheme.MENU_INK)
