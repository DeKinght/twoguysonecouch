class_name SettingsPanel
extends VBoxContainer
## Zawartość ustawień (wspólna dla menu głównego i menu pod Esc) w trzech zakładkach: dźwięk, gra i obraz, sterowanie.
## Klawisze: kliknij przycisk, naciśnij klawisz, Esc anuluje. Wielkość jest stała, więc okno nie skacze między zakładkami.

const SIZE := Vector2(700, 448)
const TABS: Array[String] = ["Dźwięk", "Gra i obraz", "Sterowanie"]
## Akcje z Settings.ACTIONS w grupach; czego tu nie ma, ląduje w ostatniej.
const KEY_GROUPS: Array = [
	["Ruch", ["move_forward", "move_back", "move_left", "move_right", "jump", "sprint", "crouch"]],
	["Ręce i sprzęt", ["grab", "throw", "rotate", "interact", "pocket_1", "pocket_2", "drop_gear", "torch"]],
	["Pojazdy", ["radio", "lean", "fork_up", "fork_down"]],
	["Ekipa i reszta", []],
]

var _tabs: Array[Button] = []
var _pages: Array[Control] = []
var _sens: Array = []                ## [HSlider, Label]
var _volume: Array = []
var _group_sliders: Dictionary = {}  ## grupa dźwięków -> [HSlider, Label]
var _fps: Picker
var _quality: Picker
var _traffic: Picker
var _bind_buttons: Dictionary = {}   ## akcja -> Button
var _listening: String = ""


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	custom_minimum_size.x = SIZE.x
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	add_child(bar)
	for i in TABS.size():
		var tab := Button.new()
		tab.text = TABS[i]
		tab.theme_type_variation = "TabButton"
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tab.pressed.connect(show_tab.bind(i))
		bar.add_child(tab)
		_tabs.append(tab)
	var host := Control.new()
	host.custom_minimum_size = SIZE
	add_child(host)
	for build: Callable in [_sound_page, _game_page, _keys_page]:
		var page: Control = build.call()
		page.set_anchors_preset(Control.PRESET_FULL_RECT)
		host.add_child(page)
		_pages.append(page)
	show_tab(0)
	Settings.changed.connect(_refresh)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_stop_listening())
	_refresh()


func show_tab(index: int) -> void:
	_stop_listening()
	for i in _pages.size():
		_pages[i].visible = i == index
		_tabs[i].set_pressed_no_signal(i == index)


# --- Strony ---------------------------------------------------------------------------

func _sound_page() -> Control:
	var page := _page()
	_volume = _slider_row(page, "Głośność", "wszystko naraz", 0.0, 1.0, 0.01, Settings.master_volume, func(v: float) -> void: Settings.set_master_volume(v))
	# Grupy dźwięków - każda osobno (mnożą się z głośnością ogólną).
	for entry: Array in Settings.SOUND_GROUPS:
		var group: String = entry[0]
		var words: PackedStringArray = _split(entry[1])
		_group_sliders[group] = _slider_row(page, words[0], words[1], 0.0, 1.0, 0.01, float(Settings.group_volume.get(group, 1.0)),
				func(v: float) -> void: Settings.set_group_volume(group, v))
	return page


func _game_page() -> Control:
	var page := _page()
	_sens = _slider_row(page, "Czułość myszy", "", 0.1, 3.0, 0.05, Settings.sensitivity_mult, func(v: float) -> void: Settings.set_sensitivity(v))
	_quality = _picker_row(page, "Jakość grafiki", "Automatyczna sama schodzi niżej, gdy gra zwalnia.", Settings.QUALITY_NAMES, func(i: int) -> void: Settings.set_quality(i))
	var rates: Array[String] = []
	for value: int in Settings.FPS_OPTIONS:
		rates.append(Settings.fps_text(value))
	_fps = _picker_row(page, "Limit klatek", "Mniej = cichszy komputer. F3 w grze pokazuje licznik.", rates, func(i: int) -> void: Settings.set_max_fps(Settings.FPS_OPTIONS[i]))
	var cars: Array[String] = []
	for i in Settings.TRAFFIC_OPTIONS.size():
		var n: int = Settings.TRAFFIC_OPTIONS[i]
		cars.append(Settings.TRAFFIC_NAMES[i] + ("" if n == 0 else " (%d aut)" % n))
	_traffic = _picker_row(page, "Ruch uliczny", "Auta i piesi w mieście. Liczy się ustawienie hosta.", cars, func(i: int) -> void: Settings.set_traffic_level(i))
	return page


func _keys_page() -> Control:
	var page := _page()
	var top := HBoxContainer.new()
	page.add_child(top)
	var hint := Label.new()
	hint.text = "Kliknij klawisz i naciśnij nowy. Esc anuluje."
	hint.theme_type_variation = "MutedLabel"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(hint)
	var reset := Button.new()
	reset.text = "Przywróć domyślne"
	reset.theme_type_variation = "SmallButton"
	reset.tooltip_text = "Klawisze, czułość i głośność jak na początku"
	reset.pressed.connect(_on_reset)
	top.add_child(reset)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	var margin := MarginContainer.new()                 # odstęp od paska przewijania
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 20)
	scroll.add_child(margin)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	margin.add_child(list)
	var names: Dictionary = {}
	for entry: Array in Settings.ACTIONS:
		names[entry[0]] = entry[1]
	var left: Array = names.keys()
	for g: Array in KEY_GROUPS:
		for action: String in g[1]:
			left.erase(action)
	for g: Array in KEY_GROUPS:
		var heading := Label.new()
		heading.text = g[0]
		heading.theme_type_variation = "HeadingLabel"
		heading.custom_minimum_size.y = 46.0
		heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		list.add_child(heading)
		for action: String in (g[1] if not (g[1] as Array).is_empty() else left):
			if not names.has(action):
				continue
			var words: PackedStringArray = _split(names[action])
			var row: HBoxContainer = _row(list, words[0], words[1], 48.0)
			var button := Button.new()
			button.theme_type_variation = "KeyButton"
			button.custom_minimum_size.x = 170.0
			button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			button.pressed.connect(_start_listening.bind(action))
			row.add_child(button)
			_bind_buttons[action] = button
	return page


func _on_reset() -> void:
	Settings.reset_defaults()
	(_sens[0] as HSlider).set_value_no_signal(Settings.sensitivity_mult)
	(_volume[0] as HSlider).set_value_no_signal(Settings.master_volume)
	for group: String in _group_sliders:
		(_group_sliders[group][0] as HSlider).set_value_no_signal(float(Settings.group_volume.get(group, 1.0)))


# --- Wiersze --------------------------------------------------------------------------

func _page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	return page


## "Pojazdy (silniki, klaksony)" -> nazwa i dopisek.
static func _split(text: String) -> PackedStringArray:
	var at: int = text.find(" (")
	return [text, ""] if at < 0 else [text.left(at), text.substr(at + 2).trim_suffix(")")]


## Podpis (z dopiskiem pod spodem) po lewej, miejsce na kontrolkę po prawej, pod wierszem linia.
func _row(into: Control, caption: String, note: String, height: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = height
	row.add_theme_constant_override("separation", 18)
	into.add_child(row)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -5)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var l := Label.new()
	l.text = caption
	l.add_theme_font_override("font", UITheme.app_font(700, -3))
	l.add_theme_font_size_override("font_size", 22)
	words.add_child(l)
	if note != "":
		var n := Label.new()
		n.text = note
		n.theme_type_variation = "MutedLabel"
		n.add_theme_font_size_override("font_size", 16)
		words.add_child(n)
	var line := ColorRect.new()
	line.color = Clipboard.RULE
	line.custom_minimum_size.y = 2.0
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	into.add_child(line)
	return row


func _slider_row(into: Control, caption: String, note: String, from: float, to: float, step: float, value: float, on_change: Callable) -> Array:
	var row: HBoxContainer = _row(into, caption, note, 68.0)
	var slider := CouchSlider.new()
	slider.min_value = from
	slider.max_value = to
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(320, 52)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.scrollable = false                           # kółko myszy przewija, a nie zmienia wartości
	slider.value_changed.connect(on_change)
	row.add_child(slider)
	var shown := Label.new()
	shown.custom_minimum_size.x = 82.0
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	shown.add_theme_font_override("font", UITheme.app_font(800, -3))
	shown.add_theme_font_size_override("font_size", 22)
	row.add_child(shown)
	return [slider, shown]


func _picker_row(into: Control, caption: String, note: String, options: Array[String], on_pick: Callable) -> Picker:
	var row: HBoxContainer = _row(into, caption, note, 88.0)
	var pick := Picker.new()
	pick.options = options
	pick.picked.connect(on_pick)
	row.add_child(pick)
	return pick


# --- Klawisze -------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _listening == "":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE:
			_stop_listening()
		else:
			Settings.rebind(_listening, key)
			_stop_listening()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		var mouse := event as InputEventMouseButton
		if mouse.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
				MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			return
		Settings.rebind(_listening, mouse)
		_stop_listening()
		get_viewport().set_input_as_handled()


func _start_listening(action: String) -> void:
	_stop_listening()
	_listening = action
	var button: Button = _bind_buttons[action]
	button.text = "Naciśnij klawisz…"
	button.theme_type_variation = "PrimaryButton"


func _stop_listening() -> void:
	if _listening == "":
		return
	var button: Button = _bind_buttons[_listening]
	button.theme_type_variation = "KeyButton"
	_listening = ""
	_refresh()


func _refresh() -> void:
	(_sens[1] as Label).text = "%.2f×" % Settings.sensitivity_mult
	_traffic.show_option(Settings.traffic_level)
	_quality.show_option(Settings.quality)
	_fps.show_option(maxi(0, Settings.FPS_OPTIONS.find(Settings.max_fps)))
	_percent(_volume[1], Settings.master_volume)
	for group: String in _group_sliders:
		_percent(_group_sliders[group][1], float(Settings.group_volume.get(group, 1.0)))
	for action: String in _bind_buttons:
		if action != _listening:
			(_bind_buttons[action] as Button).text = Settings.event_text(action)


func _percent(label: Label, v: float) -> void:
	label.text = "cisza" if v <= 0.001 else "%d%%" % roundi(v * 100.0)


## Suwak: kanapa wyciąga miarkę z rowka.
class CouchSlider extends HSlider:
	const GRIP := Vector2(56, 44)
	const COUCH: float = 68.0

	func _init() -> void:
		var blank := ImageTexture.create_from_image(Image.create_empty(int(GRIP.x), int(GRIP.y), false, Image.FORMAT_RGBA8))
		for icon: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
			add_theme_icon_override(icon, blank)
		for box: String in ["slider", "grabber_area", "grabber_area_highlight"]:
			add_theme_stylebox_override(box, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var mid: float = size.y * 0.5
		var x: float = GRIP.x * 0.5 + (size.x - GRIP.x) * ratio
		draw_style_box(RenderBox.make("rowek", Color("dfcba2")), Rect2(8.0, mid - 11.0, size.x - 16.0, 22.0))
		var tape: Texture2D = RenderBox.texture("miarka")
		var long: float = maxf(x - 13.0, 0.0)
		draw_rect(Rect2(13.0, mid + 6.0, long, 3.0), Color(0.2, 0.1, 0.02, 0.28))
		draw_texture_rect_region(tape, Rect2(13.0, mid - 7.0, long, 14.0), Rect2(0, 0, long * 2.0, 28))
		var lit: bool = is_visible_in_tree() and Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position())
		var side: float = COUCH * (1.06 if lit else 1.0)
		draw_texture_rect(RenderBox.texture("suwak"), Rect2(x - side * 0.5, mid - side * 0.5 - 3.0, side, side), false, Color(1.08, 1.06, 1.03) if lit else Color.WHITE)


## Wybór jednej z kilku opcji: strzałki po bokach i kropki pod nazwą.
class Picker extends HBoxContainer:
	signal picked(index: int)

	var options: Array[String] = []
	var _at: int = 0
	var _name: Label
	var _dots: Control

	func _ready() -> void:
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_theme_constant_override("separation", 6)
		var left: Button = _arrow("‹", -1)
		add_child(left)
		var mid := VBoxContainer.new()
		mid.add_theme_constant_override("separation", 0)
		mid.custom_minimum_size.x = 176.0
		mid.alignment = BoxContainer.ALIGNMENT_CENTER
		add_child(mid)
		_name = Label.new()
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name.add_theme_font_override("font", UITheme.app_font(800, -3))
		_name.add_theme_font_size_override("font_size", 22)
		mid.add_child(_name)
		_dots = Control.new()
		_dots.custom_minimum_size.y = 12.0
		_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dots.draw.connect(_draw_dots)
		mid.add_child(_dots)
		add_child(_arrow("›", 1))
		show_option(_at)

	func _arrow(sign_text: String, by: int) -> Button:
		var b := Button.new()
		b.text = sign_text
		b.theme_type_variation = "SmallButton"
		b.custom_minimum_size = Vector2(46, 44)
		b.add_theme_font_size_override("font_size", 28)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func() -> void:
			show_option(posmod(_at + by, options.size()))
			picked.emit(_at))
		return b

	func show_option(index: int) -> void:
		_at = clampi(index, 0, options.size() - 1)
		if _name != null:
			_name.text = options[_at]
			_dots.queue_redraw()

	func _draw_dots() -> void:
		var x: float = _dots.size.x * 0.5 - (options.size() - 1) * 7.0
		for i in options.size():
			_dots.draw_circle(Vector2(x + i * 14.0, 6.0), 5.0 if i == _at else 3.5, Color("e08a1e") if i == _at else Color("d3bf95"), true, -1.0, true)
