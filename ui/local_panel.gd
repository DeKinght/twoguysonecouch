class_name LocalPanel
extends VBoxContainer
## Menu „Lokalnie”: sam albo we dwóch na podzielonym ekranie, i kto czym gra (klawiatura z myszą i pad albo dwa pady).
## Pada wybiera się, wciskając na nim cokolwiek (Couch.takes).

signal go                                  ## wybrane, pora na firmę

const OPEN: String = "--split-screen"      ## gra uruchomiona z tym otwiera od razu tę stronę
const ABOUT: String = "Half a screen each. You need at least one gamepad."
const LOST: String = "No gamepad yet. Plug one in. If it's plugged in, replug it or restart the game."
const ICON: String = "ubior_kask"

var split: bool = false
var _solo_tab: Button
var _split_tab: Button
var _solo_page: Control
var _split_page: Control
var _modes: Array[Button] = []
var _screen: Picture
var _start: Button
var _about: Label
var _again: Button                         ## gdy gra nie widzi pada


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	var top := _row(self)
	_solo_tab = _tab(top, "Solo", func() -> void: _pick(false))
	_split_tab = _tab(top, "Split Screen", func() -> void: _pick(true))

	_solo_page = VBoxContainer.new()
	add_child(_solo_page)
	_solo_page.add_child(_note("Just you and the couch. No Steam, no internet."))

	_split_page = VBoxContainer.new()
	_split_page.add_theme_constant_override("separation", 14)
	add_child(_split_page)
	_about = _note(ABOUT)
	_split_page.add_child(_about)
	var how := _row(_split_page)
	_modes = [_tab(how, "Keyboard + Gamepad", func() -> void: _mode(false)), _tab(how, "Two Gamepads", func() -> void: _mode(true))]
	_screen = Picture.new()
	_split_page.add_child(_screen)
	var swap := Button.new()
	swap.text = "Swap Sides"
	swap.theme_type_variation = "SmallButton"
	swap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	swap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	swap.pressed.connect(func() -> void:
		Couch.swapped = not Couch.swapped
		_screen.queue_redraw())
	var under := _row(_split_page)                 # jeden rząd: strona ledwo mieści się w pionie
	under.alignment = BoxContainer.ALIGNMENT_CENTER
	under.add_child(swap)

	_again = Button.new()
	_again.text = "Restart the Game"
	_again.theme_type_variation = "SmallButton"
	_again.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_again.pressed.connect(restart)
	under.add_child(_again)

	_start = Button.new()
	_start.text = "Pick a Company"
	_start.theme_type_variation = "PrimaryButton"
	_start.custom_minimum_size.y = 66.0
	_start.add_theme_font_size_override("font_size", 30)
	_start.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_start.pressed.connect(func() -> void: go.emit())
	UITheme.juice(_start)
	add_child(_start)
	Couch.changed.connect(_refresh)
	visibility_changed.connect(_watch)
	_refresh()


func _exit_tree() -> void:
	Couch.pick(false)


## Pady przypisuje się tylko wtedy, gdy widać tę stronę.
func _watch() -> void:
	if not is_visible_in_tree():
		if Couch.picking:
			Couch.picking = false
	elif split:
		Couch.pick(true)
	_refresh()


func _pick(on: bool) -> void:
	split = on
	if on:
		Couch.set_two_pads(Pad.active and Input.get_connected_joypads().size() > 1)
	else:
		Couch.pick(false)
	_refresh()


## System czasem nie oddaje pada programowi, który już działa (trzyma go np. Steam). Nowo uruchomiona gra dostaje go od razu.
static func restart() -> void:
	var args: PackedStringArray = ["--path", ProjectSettings.globalize_path("res://")] if OS.has_feature("editor") else []
	args.append_array(["--", OPEN])
	OS.set_restart_on_exit(true, args)
	(Engine.get_main_loop() as SceneTree).quit()


func _mode(two: bool) -> void:
	Couch.set_two_pads(two)


func _refresh() -> void:
	if _start == null:
		return
	_solo_tab.set_pressed_no_signal(not split)
	_split_tab.set_pressed_no_signal(split)
	_solo_page.visible = not split
	_split_page.visible = split
	_modes[0].set_pressed_no_signal(not Couch.two_pads)
	_modes[1].set_pressed_no_signal(Couch.two_pads)
	_start.disabled = split and not Couch.ready_to_play()
	_again.visible = split and not Couch.ready_to_play() and Input.get_connected_joypads().size() < (2 if Couch.two_pads else 1)
	_about.text = LOST if _again.visible else ABOUT
	_screen.queue_redraw()
	var page: Control = self
	while page != null and not page is Clipboard:
		page = page.get_parent() as Control
	if page != null:
		page.reset_size.call_deferred()


func _row(into: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	into.add_child(row)
	return row


func _tab(into: Control, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = "TabButton"
	b.toggle_mode = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(on_press)
	into.add_child(b)
	return b


func _note(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = "MutedLabel"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Telewizor przedzielony na pół: kto siedzi po której stronie i czym gra. Obrazki z tools/ui/menu_render.py.
class Picture extends Control:
	const SIDES: Array[Color] = [Color("ffcf7a"), Color("9cc6f2")]
	const HATS: Array[Color] = [Color("fbcc34"), Color("2b6fd0")]
	const TV := Vector2(600, 290)
	const GLASS := Vector2(262, 222)
	var _t: float = 0.0
	var _pop: Array[float] = [1.0, 1.0]      ## podskok przedmiotu, gdy ktoś weźmie pada
	var _had: Array[bool] = [false, false]

	func _init() -> void:
		custom_minimum_size = Vector2(0, 288)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		for who in 2:
			var has: bool = _ready_one(who)
			if has and not _had[who]:
				_pop[who] = 0.0
			_had[who] = has
			_pop[who] = minf(_pop[who] + delta * 2.6, 1.0)
		queue_redraw()

	func _ready_one(who: int) -> bool:
		return (not Couch.two_pads or Couch.host_pad >= 0) if who == 0 else Couch.guest_pad >= 0

	func _draw() -> void:
		var at := Vector2((size.x - TV.x) * 0.5, -2.0)
		for side in 2:
			var who: int = 1 - side if Couch.swapped else side
			var mid: Vector2 = at + TV * 0.5 + Vector2(-135.5 + side * 271.0, -2.0)
			_screen(Rect2(mid - GLASS * 0.5, GLASS), SIDES[who])
			_player(mid, who)
		draw_texture_rect(RenderBox.texture("telewizor"), Rect2(at, TV), false)

	## Ekran: jaśniejszy środek od góry i skośny odblask.
	func _screen(r: Rect2, color: Color) -> void:
		var low: Color = color.darkened(0.12)
		draw_polygon([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], [color.lightened(0.18), color.lightened(0.18), low, low])
		var x: float = r.position.x
		draw_colored_polygon([Vector2(x + 150, r.position.y), Vector2(x + 205, r.position.y), Vector2(x + 75, r.end.y), Vector2(x + 20, r.end.y)], Color(1, 1, 1, 0.10))

	func _player(mid: Vector2, who: int) -> void:
		var hat: Texture2D = RenderBox.texture(LocalPanel.ICON)
		var hat_size: Vector2 = hat.get_size() * 0.36
		draw_texture_rect(hat, Rect2(mid + Vector2(-hat_size.x * 0.5, -102.0), hat_size), false, HATS[who])
		_text("Player %d" % (who + 1), mid + Vector2(0, -34.0), 25, 800)
		var here: bool = _ready_one(who)
		var hop: float = -sin(_pop[who] * PI) * 12.0
		var at: Vector2 = mid + Vector2(0, 28.0 + hop)
		var say: String = "ready!"
		if who == 0 and not Couch.two_pads:
			_thing("klawiatura", at + Vector2(-32, 2), 138.0, 1.0)
			_thing("mysz", at + Vector2(72, 0), 78.0, 1.0)
			say = "keyboard and mouse"
		else:
			var shake: float = 0.0 if here else sin(_t * 26.0) * 0.05 * maxf(sin(_t * 2.6) - 0.35, 0.0)
			_thing("pad", at, 126.0, 1.0 if here else 0.62 + 0.14 * sin(_t * 4.0), shake)
			if not here:
				say = "then the second one" if who == 1 and Couch.two_pads and Couch.host_pad < 0 else "press any button"
		_text(say, mid + Vector2(0, 89.0), 19, 800 if say == "ready!" else 700, Color("23703a") if say == "ready!" else UITheme.MENU_INK)

	func _thing(picture: String, at: Vector2, side: float, strength: float, turn: float = 0.0) -> void:
		draw_set_transform(at, turn)
		draw_texture_rect(RenderBox.texture(picture), Rect2(Vector2(-side, -side) * 0.5, Vector2(side, side)), false, Color(1, 1, 1, strength))
		draw_set_transform(Vector2.ZERO)

	func _text(text: String, at: Vector2, font_size: int, weight: int, color: Color = UITheme.MENU_INK) -> void:
		var font: Font = UITheme.hud_font(weight)
		var shown: String = Lang.t(text)
		var w: float = font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, at + Vector2(-w * 0.5, font_size * 0.36), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
