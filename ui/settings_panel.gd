class_name SettingsPanel
extends VBoxContainer
## Zawartość ustawień (wspólna dla menu głównego i menu pod Esc) w czterech zakładkach: dźwięk, rozmowy, gra i obraz, sterowanie.
## Klawisze: kliknij przycisk, naciśnij klawisz, Esc anuluje. Wielkość jest stała, więc okno nie skacze między zakładkami.

const SIZE := Vector2(700, 518)
const TABS: Array[String] = ["Sound", "Voice Chat", "Game", "Graphics", "Controls", "Gamepad"]
const TALK_TAB: int = 1
## Akcje z Settings.ACTIONS w grupach; czego tu nie ma, ląduje w ostatniej.
const KEY_GROUPS: Array = [
	["Movement", ["move_forward", "move_back", "move_left", "move_right", "jump", "sprint", "crouch"]],
	["Hands & Gear", ["grab", "throw", "rotate", "interact", "pocket_1", "pocket_2", "drop_gear", "torch"]],
	["Vehicles", ["horn", "radio", "lean", "fork_up", "fork_down"]],
	["Creative Mode", ["build", "build_remove"]],
	["Crew & Other", []],
]

## Ściąga z przyciskami pada (Pad.ON_FOOT, DRIVING, RIDING).
const PAD_HELP: Array = [
	["On Foot", [[[Pad.STICK_L], "Walk"], [[Pad.STICK_R], "Look around"], [[Pad.CROSS], "Jump"], [[Pad.CIRCLE], "Crouch"], [[Pad.SQUARE], "Use (hold: more)"], [[Pad.TRIANGLE], "Shove a buddy"],
		[["R2"], "Grab / hold"], [["L2", Pad.STICK_R], "Rotate"], [["R1"], "Throw (hold down)"], [["L1"], "Emotes (hold)"], [["L3"], "Sprint"], [["R3"], "Play dead"],
		[[Pad.UP], "Flashlight, phone"], [[Pad.DOWN], "Drop gear"], [[Pad.LEFT, Pad.RIGHT], "Pockets"], [[Pad.UP + Pad.DOWN], "Held item: closer / farther"],
		[[Pad.SHARE], "Job notebook"], [[Pad.TOUCH], "Microphone"]]],
	["In a Car", [[["R2"], "Gas"], [["L2"], "Brake and reverse"], [[Pad.STICK_L], "Steer"], [[Pad.CROSS], "Handbrake"], [[Pad.CIRCLE], "Nitro"], [[Pad.SQUARE], "Get out"],
		[[Pad.TRIANGLE], "Radio station"], [["L3"], "Horn"], [["L1", "R1"], "Forks down / up"], [["L2"], "Passenger: lean out"], [["R2"], "Passenger: throw"], [[Pad.UP], "Phone"]]],
	["Menus and Computer", [[[Pad.STICK_L], "Cursor"], [[Pad.UP + Pad.DOWN], "Jump to the next button"], [[Pad.CROSS], "Click"], [[Pad.CIRCLE], "Go back"], [[Pad.STICK_R], "Scroll"], [[Pad.OPTIONS], "Menu"]]],
	["Creative Mode", [[[Pad.TRIANGLE], "Furniture list"], [[Pad.DOWN], "Remove furniture"], [["L1", "R1"], "Rotate before placing"], [[Pad.CROSS, Pad.CROSS], "Fly"]]],
]

var _tabs: Array[Button] = []
var _pages: Array[Control] = []
var _sens: Array = []                ## [HSlider, Label]
var _volume: Array = []
var _group_sliders: Dictionary = {}  ## grupa dźwięków -> [HSlider, Label]
var _fps: Picker
var _quality: Picker
var _edges: Picker
var _fog_far: Array = []
var _fog_thick: Array = []
var _traffic: Picker
var _notes: Picker
var _language: Picker
var _voice: Picker
var _voice_note: Label
var _device: Picker
var _devices: PackedStringArray = []
var _sense: Array = []
var _meter: MicMeter
var _echo: Button
var _mates: VBoxContainer
var _pad_speed: Array = []
var _pad_invert: Picker
var _pad_rumble: Picker
var _bind_buttons: Dictionary = {}   ## akcja -> Button
var _listening: String = ""


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	custom_minimum_size.x = SIZE.x
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	add_child(bar)
	for i in TABS.size():
		var tab := Button.new()
		tab.text = TABS[i]
		tab.theme_type_variation = "TabButton"
		tab.add_theme_font_size_override("font_size", 18)      # sześć zakładek w szerokości okna, po polsku i po angielsku
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tab.pressed.connect(show_tab.bind(i))
		bar.add_child(tab)
		_tabs.append(tab)
	var host := Control.new()
	host.custom_minimum_size = SIZE
	add_child(host)
	for build: Callable in [_sound_page, _talk_page, _game_page, _video_page, _keys_page, _pad_page]:
		var page: Control = build.call()
		page.set_anchors_preset(Control.PRESET_FULL_RECT)
		host.add_child(page)
		_pages.append(page)
	show_tab(0)
	Settings.changed.connect(_refresh)
	Voice.changed.connect(_refresh)
	Net.player_list_changed.connect(_list_mates)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_stop_listening()
		_watch_mic())
	_refresh()


func show_tab(index: int) -> void:
	_stop_listening()
	for i in _pages.size():
		_pages[i].visible = i == index
		_tabs[i].set_pressed_no_signal(i == index)
	_watch_mic()


func _exit_tree() -> void:
	Voice.preview = false
	Voice.echo = false


## Mikrofon włącza się do podglądu tylko wtedy, gdy widać zakładkę z rozmowami.
func _watch_mic() -> void:
	var seen: bool = is_visible_in_tree() and _pages[TALK_TAB].visible
	if seen and not Voice.preview:
		_list_devices()
		_list_mates()
	Voice.preview = seen
	if not seen:
		Voice.echo = false


# --- Strony ---------------------------------------------------------------------------

func _sound_page() -> Control:
	var page := _page()
	_volume = _slider_row(page, "Volume", "everything at once", 0.0, 1.0, 0.01, Settings.master_volume, func(v: float) -> void: Settings.set_master_volume(v))
	# Grupy dźwięków - każda osobno (mnożą się z głośnością ogólną).
	for entry: Array in Settings.SOUND_GROUPS:
		var group: String = entry[0]
		if group == Settings.TALK_GROUP:
			continue                                    # suwak jest w "Rozmowach"
		var words: PackedStringArray = _split(entry[1])
		_group_sliders[group] = _slider_row(page, words[0], words[1], 0.0, 1.0, 0.01, float(Settings.group_volume.get(group, 1.0)),
				func(v: float) -> void: Settings.set_group_volume(group, v))
	return page


func _talk_page() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 20)
	scroll.add_child(margin)
	var page := _page()
	margin.add_child(page)
	_voice = _picker_row(page, "Voice chat", Voice.status(), Settings.VOICE_NAMES, func(i: int) -> void: Settings.set_voice_mode(i))
	_voice_note = _voice.get_parent().get_child(0).get_child(1)
	_voice_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_device = _picker_row(page, "Microphone", "", ["Default"], func(i: int) -> void: Settings.set_voice_device(_devices[i]))
	_device.widen(300.0)
	_sense = _slider_row(page, "Mic sensitivity", "higher = picks up quieter voices", 0.0, 1.0, 0.01, Settings.voice_sense, func(v: float) -> void: Settings.set_voice_sense(v))
	var test: HBoxContainer = _row(page, "Mic test", "say something: the bar should pass the line", 68.0)
	_meter = MicMeter.new()
	test.add_child(_meter)
	_echo = Button.new()
	_echo.text = "Hear yourself"
	_echo.toggle_mode = true
	_echo.tooltip_text = "This is how your crew hears you. Use headphones, or the speakers will screech."
	_echo.theme_type_variation = "SmallButton"
	_echo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_echo.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_echo.toggled.connect(func(on: bool) -> void: Voice.echo = on)
	test.add_child(_echo)
	_group_sliders[Settings.TALK_GROUP] = _slider_row(page, "Crew voices", "everybody at once", 0.0, 1.0, 0.01, float(Settings.group_volume.get(Settings.TALK_GROUP, 1.0)),
			func(v: float) -> void: Settings.set_group_volume(Settings.TALK_GROUP, v))
	_mates = VBoxContainer.new()
	_mates.add_theme_constant_override("separation", 0)
	page.add_child(_mates)
	return scroll


func _list_devices() -> void:
	_devices = AudioServer.get_input_device_list()
	var names: Array[String] = []
	for id: String in _devices:
		names.append("Default" if id == "Default" else id)
	_device.options = names
	_device.show_option(maxi(_devices.find(Settings.voice_device), 0))


## Osobny suwak dla każdego kumpla: ciszej, głośniej albo wcale. Do końca wspólnej gry.
func _list_mates() -> void:
	for old: Node in _mates.get_children():
		_mates.remove_child(old)
		old.queue_free()
	for id: int in Voice.mates_online():
		var row: Array = []
		row.append_array(_slider_row(_mates, Net.get_player_name(id), "", 0.0, 2.0, 0.05, Voice.volume_of(id), func(v: float) -> void:
			Voice.set_volume(id, v)
			_percent(row[1], v)))
		_percent(row[1], Voice.volume_of(id))


func _game_page() -> Control:
	var page := _page()
	_language = _picker_row(page, "Language", "Język. Everyone in the crew can pick their own.", Lang.NAMES, func(i: int) -> void: Settings.set_language(Lang.LANGS[i]))
	_sens = _slider_row(page, "Mouse sensitivity", "", 0.1, 3.0, 0.05, Settings.sensitivity_mult, func(v: float) -> void: Settings.set_sensitivity(v))
	var cars: Array[String] = []
	for i in Settings.TRAFFIC_OPTIONS.size():
		var n: int = Settings.TRAFFIC_OPTIONS[i]
		cars.append(Settings.TRAFFIC_NAMES[i] + ("" if n == 0 else " (%d cars)" % n))
	_traffic = _picker_row(page, "Traffic", "Cars and pedestrians in the city. The host's setting counts.", cars, func(i: int) -> void: Settings.set_traffic_level(i))
	_notes = _picker_row(page, "Job notebook", "How the list of things to move looks.", Settings.NOTEBOOK_NAMES, func(i: int) -> void: Settings.set_notebook_skin(i))
	return page


func _video_page() -> Control:
	var page := _page()
	_quality = _picker_row(page, "Graphics quality", "Automatic turns itself down when the game slows down.", Settings.QUALITY_NAMES, func(i: int) -> void: Settings.set_quality(i))
	_edges = _picker_row(page, "Edge smoothing", "Smoothest calms fences and cables too.", Settings.EDGE_NAMES, func(i: int) -> void: Settings.set_edges(i))
	var rates: Array[String] = []
	for value: int in Settings.FPS_OPTIONS:
		rates.append(Settings.fps_text(value))
	_fps = _picker_row(page, "Frame limit", "Lower = quieter computer. F3 in the game shows a counter.", rates, func(i: int) -> void: Settings.set_max_fps(Settings.FPS_OPTIONS[i]))
	_fog_far = _slider_row(page, "Fog distance", "Farther = more work.", Settings.FOG_FAR_MIN, Settings.FOG_FAR_MAX, 10.0, Settings.fog_far,
			func(v: float) -> void: Settings.set_fog(v, Settings.fog_thick))
	_fog_thick = _slider_row(page, "Fog density", "Less = clearer streets.", 0.0, 1.0, 0.05, Settings.fog_thick, func(v: float) -> void: Settings.set_fog(Settings.fog_far, v))
	return page


func _keys_page() -> Control:
	var page := _page()
	var top := HBoxContainer.new()
	page.add_child(top)
	var hint := Label.new()
	hint.text = "Click a key and press a new one. Esc cancels."
	hint.theme_type_variation = "MutedLabel"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(hint)
	var reset := Button.new()
	reset.text = "Restore Defaults"
	reset.theme_type_variation = "SmallButton"
	reset.tooltip_text = "Keys, sensitivity and volume, back to square one"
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


## Pad PS4: trzy ustawienia i ściąga z przyciskami.
func _pad_page() -> Control:
	var page := _page()
	var set_all := func(_x: Variant) -> void: Settings.set_pad((_pad_speed[0] as HSlider).value, _pad_invert._at == 1, _pad_rumble._at == 1)
	_pad_speed = _slider_row(page, "Camera speed", "right stick", 0.3, 2.5, 0.05, Settings.pad_speed, set_all)
	_pad_invert = _picker_row(page, "Camera up and down", "", ["Normal", "Inverted"], set_all)
	_pad_rumble = _picker_row(page, "Vibration", "Crashes and falls.", ["Off", "On"], set_all)
	for row: Picker in [_pad_invert, _pad_rumble]:
		(row.get_parent() as Control).custom_minimum_size.y = 68.0
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 20)
	scroll.add_child(margin)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	margin.add_child(list)
	for g: Array in PAD_HELP:
		var heading := Label.new()
		heading.text = g[0]
		heading.theme_type_variation = "HeadingLabel"
		heading.custom_minimum_size.y = 46.0
		heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		list.add_child(heading)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 4)
		list.add_child(grid)
		for e: Array in g[1]:
			var line := HBoxContainer.new()
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_theme_constant_override("separation", 10)
			grid.add_child(line)
			var caps := HBoxContainer.new()
			caps.custom_minimum_size.x = 92.0
			caps.alignment = BoxContainer.ALIGNMENT_CENTER
			caps.add_theme_constant_override("separation", 4)
			line.add_child(caps)
			for mark: String in e[0]:
				caps.add_child(KeyCap.make(mark))
			var words := Label.new()
			words.text = e[1]
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			words.add_theme_font_override("font", UITheme.app_font(700, -3))
			words.add_theme_font_size_override("font_size", 18)
			line.add_child(words)
	return page


func _on_reset() -> void:
	Settings.reset_defaults()
	(_pad_speed[0] as HSlider).set_value_no_signal(Settings.pad_speed)
	(_sens[0] as HSlider).set_value_no_signal(Settings.sensitivity_mult)
	(_volume[0] as HSlider).set_value_no_signal(Settings.master_volume)
	(_sense[0] as HSlider).set_value_no_signal(Settings.voice_sense)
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
	var row: HBoxContainer = _row(into, caption, note, 82.0)
	var pick := Picker.new()
	pick.options = options
	pick.picked.connect(on_pick)
	row.add_child(pick)
	return pick


# --- Klawisze -------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _listening == "":
		return
	if event is InputEventAction and event.is_action_pressed("ui_cancel"):     # kółko na padzie
		_stop_listening()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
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
	button.text = "Press a key…"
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
	(_pad_speed[1] as Label).text = "%.2f×" % Settings.pad_speed
	_pad_invert.show_option(int(Settings.pad_invert))
	_pad_rumble.show_option(int(Settings.pad_rumble))
	_traffic.show_option(Settings.traffic_level)
	(_fog_far[1] as Label).text = "%d m" % roundi(Settings.fog_far)
	(_fog_far[0] as Range).set_value_no_signal(Settings.fog_far)
	(_fog_thick[1] as Label).text = "%d%%" % roundi(Settings.fog_thick * 100.0)
	(_fog_thick[0] as Range).set_value_no_signal(Settings.fog_thick)
	_quality.show_option(Settings.quality)
	_edges.show_option(Settings.edges)
	_notes.show_option(Settings.notebook_skin)
	_language.show_option(Lang.LANGS.find(Settings.language))
	_fps.show_option(maxi(0, Settings.FPS_OPTIONS.find(Settings.max_fps)))
	_voice.show_option(Settings.voice_mode)
	_voice_note.text = Voice.status()
	(_sense[1] as Label).text = "%d%%" % roundi(Settings.voice_sense * 100.0)
	_echo.disabled = Settings.voice_mode == Voice.OFF or Voice.broken
	_echo.set_pressed_no_signal(Voice.echo)
	_percent(_volume[1], Settings.master_volume)
	for group: String in _group_sliders:
		_percent(_group_sliders[group][1], float(Settings.group_volume.get(group, 1.0)))
	for action: String in _bind_buttons:
		if action != _listening:
			(_bind_buttons[action] as Button).text = Settings.key_text(action)


func _percent(label: Label, v: float) -> void:
	label.text = "muted" if v <= 0.001 else "%d%%" % roundi(v * 100.0)


## Suwak rysowany jak TapeBar: kanapa wyciąga miarkę z rowka.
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
		var lit: bool = is_visible_in_tree() and Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position())
		TapeBar.paint(self, size, GRIP.x * 0.5 + (size.x - GRIP.x) * ratio, COUCH, lit)


## Głośność z mikrofonu na żywo, z kreską progu; zielony = ekipa to słyszy.
class MicMeter extends Control:
	var _shown: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(200, 30)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			_shown = maxf(Voice.mic.level, _shown - delta * 1.6)
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(RenderBox.make("rowek", Color("f1e4c6")), r)
		if not Voice.mic.is_open():
			return
		var inside: Rect2 = r.grow(-6.0)
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("46b05a") if Voice.mic.talking else Color("e0a94a")
		fill.set_corner_radius_all(5)
		if _shown > 0.02:
			draw_style_box(fill, Rect2(inside.position, Vector2(maxf(inside.size.x * _shown, 10.0), inside.size.y)))
		if Settings.voice_mode == Voice.OPEN:
			var x: float = inside.position.x + inside.size.x * Voice.mic.threshold
			draw_line(Vector2(x, 2.0), Vector2(x, size.y - 2.0), UITheme.MENU_INK, 3.0)


## Wybór jednej z kilku opcji: strzałki po bokach i kropki pod nazwą.
class Picker extends HBoxContainer:
	signal picked(index: int)

	var options: Array[String] = []
	var _at: int = 0
	var _name: Label
	var _dots: Control
	var _wide: float = 176.0

	func _ready() -> void:
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_theme_constant_override("separation", 6)
		var left: Button = _arrow("‹", -1)
		add_child(left)
		var mid := VBoxContainer.new()
		mid.add_theme_constant_override("separation", 0)
		mid.custom_minimum_size.x = _wide
		mid.alignment = BoxContainer.ALIGNMENT_CENTER
		add_child(mid)
		_name = Label.new()
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name.add_theme_font_override("font", UITheme.app_font(800, -3))
		_name.add_theme_font_size_override("font_size", 22)
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_name.clip_text = true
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

	## Szersze pole na długie nazwy.
	func widen(width: float) -> void:
		_wide = width
		if _name != null:
			(_name.get_parent() as Control).custom_minimum_size.x = width

	func show_option(index: int) -> void:
		_at = clampi(index, 0, options.size() - 1)
		if _name != null:
			_name.text = options[_at]
			_dots.queue_redraw()

	func _draw_dots() -> void:
		var x: float = _dots.size.x * 0.5 - (options.size() - 1) * 7.0
		for i in options.size():
			_dots.draw_circle(Vector2(x + i * 14.0, 6.0), 5.0 if i == _at else 3.5, Color("e08a1e") if i == _at else Color("d3bf95"), true, -1.0, true)
