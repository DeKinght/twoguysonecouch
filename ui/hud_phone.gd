class_name HudPhone
extends Control
## Komórka służbowa po prawej: wyjeżdża, gdy ktoś dzwoni (JobCalls), i zostaje mniejsza, dopóki trwa fucha.
## Dzwoni i gada tylko lokalnie - stan przychodzi z JobCalls u każdego.

const DIR: String = "res://assets/ui/telefon/"
const SCREEN_WIDTH: float = 268.0
const RESULT_SECONDS: float = 6.5
const LCD := Color("fff6e2")

var make_keycap: Callable        ## klawisz w stylu HUD-a (Hud._keycap)

var _calls: JobCalls
var _phone: Phone
var _screen: VBoxContainer
var _bar: Bar
var _have: Label
var _clock: Label
var _slide: float = 0.0
var _show_left: float = 0.0
var _t: float = 0.0
var _last: Dictionary = {}
var _second: int = -1
var _buzzing: bool = false
var _music: AudioStreamPlayer
var _voice: AudioStreamPlayer
var _photo: ClientPhoto


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone = Phone.new()
	_phone.visible = false
	add_child(_phone)
	_screen = _phone.screen
	_music = _player(-9.0)
	_voice = _player(-7.0)


func _player(db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = db
	p.bus = &"UI"
	add_child(p)
	return p


func _process(delta: float) -> void:
	_t += delta
	var now := JobCalls.of(get_tree())
	if now != _calls:
		_calls = now
		_show_left = 0.0
		_music.stop()
		if _calls != null:
			_calls.ringing.connect(_on_ringing)
			_calls.started.connect(_on_started)
			_calls.progressed.connect(_on_progress)
			_calls.ended.connect(_on_ended)
			_warm_photo()
			if _calls.state == JobCalls.State.RINGING:
				_on_ringing()
	var live: bool = is_instance_valid(_calls)
	var ringing: bool = live and _calls.state == JobCalls.State.RINGING
	_show_left = maxf(_show_left - delta, 0.0)
	var want: bool = live and (_calls.state != JobCalls.State.IDLE or _show_left > 0.0)
	_slide = move_toward(_slide, 1.0 if want else 0.0, delta * 3.2)
	_phone.visible = _slide > 0.001
	if not _phone.visible:
		return
	if ringing and Input.is_action_just_pressed("phone") and not Settings.input_blocked():
		_calls.request_answer()
	if live and _calls.state != JobCalls.State.IDLE:
		_tick_clock(ringing)
	_phone.reset_size()
	# Dzwoni seriami: pół sekundy drgań, pół ciszy.
	var buzz: float = 1.0 if ringing and fposmod(_t, 1.1) < 0.6 else 0.0
	if buzz > 0.0 and not _buzzing:
		_play(_voice, "wibracja")
	_buzzing = buzz > 0.0
	_phone.pivot_offset = Vector2(_phone.size.x * 0.5, _phone.size.y)
	_phone.rotation_degrees = 2.0 + buzz * sin(_t * 62.0) * 2.6
	var shown: float = 1.0 - pow(1.0 - _slide, 3.0)
	_phone.position = Vector2(size.x - (_phone.size.x + 34.0) * shown + (1.0 - shown) * 60.0 + buzz * sin(_t * 71.0) * 2.0,
			clampf(size.y * 0.52 - _phone.size.y * 0.5, 120.0, maxf(size.y - _phone.size.y - 300.0, 120.0)))


## Zdjęcie klienta renderuje się chwilę - lepiej na początku zlecenia niż w środku rozmowy.
func _warm_photo() -> void:
	var session := _calls.get_parent() as JobSession
	if session == null or session.client() == null or DisplayServer.get_name() == "headless":
		return
	_photo = _client_photo(session)
	_photo.visible = false
	add_child(_photo)
	get_tree().create_timer(3.0).timeout.connect(_photo.queue_free)


func _client_photo(session: JobSession) -> ClientPhoto:
	var client: Dictionary = ClientPersona.of(session.job)
	var face := ClientPhoto.new()
	face.variant = int(client.get("variant", 0))
	face.look = int(client.get("look", 1))
	face.tint = ClientPersona.trait_info(ClientPersona.trait_of(session.job))["color"]
	return face


# --- Stany --------------------------------------------------------------------------------------

func _on_ringing() -> void:
	_last = _calls.call_data
	_clear()
	_status("DZWONI...")
	var face: Control = _face(132.0)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_screen.add_child(face)
	_label(_last["name"], 25, UITheme.INK, true)
	_label(_last["offer"], 19, Color("4a4356"), true, 700)
	var chips := HBoxContainer.new()
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", 8)
	_chip(chips, "+%d zł" % _last["reward"], UITheme.HUD_GREEN)
	if int(_last["fine"]) > 0:
		_chip(chips, "albo −%d zł" % _last["fine"], Color("ff8a7d"))
	_screen.add_child(chips)
	_add_bar(Color("5fd068"))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.add_child(make_keycap.call(Settings.event_text("phone")))
	var go := Label.new()
	go.text = "Bierzemy!"
	go.add_theme_font_size_override("font_size", 23)
	go.add_theme_color_override("font_color", Color.WHITE)
	row.add_child(go)
	_phone.set_foot(row, Color("2fae4a"))
	_play(_music, "dzwonek")
	if not _music.finished.is_connected(_ring_again):
		_music.finished.connect(_ring_again)
	_pop()


func _ring_again() -> void:
	if is_instance_valid(_calls) and _calls.state == JobCalls.State.RINGING:
		_music.play()


func _on_started() -> void:
	_last = _calls.call_data
	_music.stop()
	_clear()
	var by: int = int(_last.get("by", 0))
	_status("FUCHA" if by == multiplayer.get_unique_id() or Net.players.size() < 2 else "ODEBRANE: %s" % Ledger.display_name(by))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_face(74.0))
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", -4)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(side)
	_clock = _label("", 34, UITheme.INK, false, 800, side)
	_have = _label("", 21, Color("b8408a"), false, 800, side)
	_screen.add_child(row)
	_label(_last["task"], 21, UITheme.INK, false, 800)
	_add_bar(Color("ff7ac8"))
	_foot_text("+%d zł" % _last["reward"], Color("3a3550"))
	_on_progress()
	_second = -1
	_play(_music, "odbierz")
	_play(_voice, _talk(), 1.0)
	_pop()


func _on_progress() -> void:
	if not is_instance_valid(_have) or _last.is_empty():
		return
	var goal: int = _last["goal"]
	var text: String = "" if goal <= 1 else "%d / %d%s" % [_calls.have, goal, {"gladko": " m", "taniec": " s"}.get(_last["id"], "")]
	if text != _have.text and _have.text != "" and not _last["id"] in ["gladko"]:
		_bump(_have)
	_have.text = text
	_have.visible = text != ""


func _on_ended(result: String, text: String, pay: int) -> void:
	_music.stop()
	if result == "missed":
		_show_left = 0.0
		_play(_music, "rozlacz")
		return
	_last = _calls.call_data
	_show_left = RESULT_SECONDS
	_clear()
	_status("ZAŁATWIONE" if result == "win" else "NIE WYSZŁO")
	var face: Control = _face(104.0)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_screen.add_child(face)
	_label(text, 20, UITheme.INK, true, 700)
	_foot_text("%s%d zł" % ["+" if pay >= 0 else "−", absi(pay)] if pay != 0 else "Bez kary",
			Color("2fae4a") if result == "win" else Color("d93a2b"))
	_play(_music, "sukces" if result == "win" else "porazka")
	_play(_voice, _talk(), 1.12 if result == "win" else 0.86, 0.35)
	_pop()


## Głos w słuchawce; klient pożycza go od kogoś podobnego.
func _talk() -> String:
	var who: String = _last["who"]
	if who == "klient":
		var session := _calls.get_parent() as JobSession
		var variant: int = int(ClientPersona.of(session.job).get("variant", 0)) if session != null else 0
		who = "halinka" if ClientLines.is_female(variant) else "zenek"
	return "gada_" + who


func _tick_clock(ringing: bool) -> void:
	var full: float = JobCalls.RING_TIME if ringing else float(_last.get("time", 1.0))
	if is_instance_valid(_bar):
		_bar.part = _calls.left / maxf(full, 0.1)
	if ringing or not is_instance_valid(_clock):
		return
	var s: int = ceili(_calls.left)
	if s == _second:
		return
	_second = s
	_clock.text = JobSession.format_time(_calls.left)
	if s <= 10:
		_clock.add_theme_color_override("font_color", Color("d93a2b"))
		_bar.color = Color("ff4d3d")
		_bump(_clock)


# --- Klocki -------------------------------------------------------------------------------------

func _clear() -> void:
	for c: Node in _screen.get_children():
		c.free()
	_bar = null
	_clock = null
	_have = null
	_phone.set_foot(null, Color.WHITE)


func _status(text: String) -> void:
	var row := HBoxContainer.new()
	var bars := Signal_.new()
	row.add_child(bars)
	var l: Label = _label(text, 15, Color("8a8296"), false, 800, row)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.clip_text = true
	_screen.add_child(row)


func _label(text: String, font_size: int, color: Color, center: bool, weight: int = 800, into: Node = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UITheme.app_font(weight, -4))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if into == null:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = SCREEN_WIDTH
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(into if into != null else _screen).add_child(l)
	return l


## Portret dzwoniącego; klient ma swoje zdjęcie z karty zlecenia.
func _face(side: float) -> Control:
	var who: String = _last["who"]
	var session: JobSession = _calls.get_parent() as JobSession if is_instance_valid(_calls) else null
	if who == "klient" and session != null and session.client() != null and DisplayServer.get_name() != "headless":
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", CartoonBox.make(UITheme.TAPE, int(side * 0.18), 4, 0.0, 0.0, 0.0))
		frame.custom_minimum_size = Vector2(side, side)
		frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var pad := MarginContainer.new()
		for m: String in ["left", "right", "top", "bottom"]:
			pad.add_theme_constant_override("margin_" + m, 4)
		pad.add_child(_client_photo(session))
		frame.add_child(pad)
		return frame
	var pic := TextureRect.new()
	pic.texture = load(DIR + ("szef" if who == "klient" else who) + ".svg")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.custom_minimum_size = Vector2(side, side)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pic


func _chip(into: Node, text: String, color: Color) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", CartoonBox.make(color, 11, 3, 3.0, 10.0, 0.0))
	_label(text, 20, UITheme.INK, false, 800, p)
	into.add_child(p)


func _add_bar(color: Color) -> void:
	_bar = Bar.new()
	_bar.color = color
	_bar.custom_minimum_size = Vector2(SCREEN_WIDTH, 16)
	_screen.add_child(_bar)


func _foot_text(text: String, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 25)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phone.set_foot(l, color)


func _pop() -> void:
	UITheme.ignore_mouse(_phone)
	_phone.scale = Vector2(1.12, 1.12)
	_phone.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(_phone, "scale", Vector2.ONE, 0.35)


func _bump(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2(1.25, 1.25)
	c.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(c, "scale", Vector2.ONE, 0.25)


func _play(p: AudioStreamPlayer, sound: String, pitch: float = 1.0, delay: float = 0.0) -> void:
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(_play.bind(p, sound, pitch))
		return
	p.stream = load("res://assets/audio/ui/tel_%s.wav" % sound)
	p.pitch_scale = pitch
	p.play()


## Obudowa: gruby obrys, antenka, głośnik; w środku ekran, a pod nim zielony albo czerwony klawisz.
class Phone extends PanelContainer:
	var screen: VBoxContainer
	var _foot: PanelContainer

	func _init() -> void:
		add_theme_stylebox_override("panel", CartoonBox.make(UITheme.HUD_CASE, 34, 5, 8.0, 16.0, 16.0))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 11)
		add_child(col)
		var slit := Control.new()
		slit.custom_minimum_size.y = 9
		slit.draw.connect(func() -> void:
			var c: Vector2 = slit.size * 0.5
			slit.draw_line(c - Vector2(26, 0), c + Vector2(26, 0), UITheme.INK, 8.0, true)
			for e: float in [-26.0, 26.0]:
				slit.draw_circle(c + Vector2(e, 0), 4.0, UITheme.INK))
		col.add_child(slit)
		var glass := PanelContainer.new()
		glass.add_theme_stylebox_override("panel", CartoonBox.make(HudPhone.LCD, 18, 4, 0.0, 14.0, 9.0))
		col.add_child(glass)
		screen = VBoxContainer.new()
		screen.add_theme_constant_override("separation", 7)
		glass.add_child(screen)
		_foot = PanelContainer.new()
		col.add_child(_foot)

	func set_foot(content: Control, color: Color) -> void:
		for c: Node in _foot.get_children():
			c.free()
		_foot.visible = content != null
		if content != null:
			_foot.add_theme_stylebox_override("panel", CartoonBox.make(color, 16, 4, 5.0, 12.0, 2.0))
			_foot.add_child(content)

	func _draw() -> void:
		# Antenka wystaje zza obudowy.
		var x: float = size.x - 54.0
		draw_line(Vector2(x, 4.0), Vector2(x, -30.0), UITheme.INK, 20.0)
		draw_circle(Vector2(x, -31.0), 13.0, UITheme.INK)
		draw_circle(Vector2(x, -31.0), 8.0, Color("ff7ac8"))
		draw_line(Vector2(x, 1.0), Vector2(x, -20.0), Color("6b6490"), 10.0)


## Pasek czasu z obrysem.
class Bar extends Control:
	var part: float = 1.0:
		set(v):
			part = clampf(v, 0.0, 1.0)
			queue_redraw()
	var color: Color = Color.WHITE

	func _draw() -> void:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(8)
		box.bg_color = UITheme.INK
		draw_style_box(box, Rect2(Vector2.ZERO, size))
		if part > 0.02:
			box.bg_color = color
			box.set_corner_radius_all(5)
			draw_style_box(box, Rect2(Vector2(3, 3), Vector2((size.x - 6.0) * part, size.y - 6.0)))


## Kreski zasięgu.
class Signal_ extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(26, 16)

	func _draw() -> void:
		for i in 4:
			var h: float = 5.0 + i * 3.5
			draw_rect(Rect2(i * 6.5, 16.0 - h, 4.5, h), Color("8a8296") if i < 3 else Color("d9cfb8"))
