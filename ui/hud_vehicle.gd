class_name HudVehicle
extends Control
## HUD w pojeździe (pokazuje go Hud, gdy gracz siedzi w aucie / wózku):
##
##  - prawy dolny róg: okrągły prędkościomierz w stylu HUD-u gry (gruby obrys, żółta wskazówka,
##    czerwone pole przy końcu skali), duża cyfrowa prędkość (skrzynia jest automatyczna, więc
##    bez biegów), kontrolki: otwarta klapa, wsteczny (R), ręczny (P), nitro (z paskiem butli wokół tarczy);
##  - na dole po środku: klawisze sterowania jako nakładki klawiszy (jak reszta HUD-u),
##    u pasażera tylko "wysiądź".
## Pojawia się i znika z animacją (rozjaśnienie i powiększenie tarczy).

const DIAL_R: float = 112.0
const START_DEG: float = 135.0     ## kąt początku skali (0 km/h), zgodnie z ruchem wskazówek
const SPAN_DEG: float = 270.0

var player: Player
## Tworzy nakładkę klawisza (Hud._keycap) - wspólny wygląd z resztą HUD-u.
var make_keycap: Callable

var _dial: Dial
var _hints: HBoxContainer
var _hint_key: String = ""
var _shown: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dial = Dial.new()
	_dial.anchor_left = 1.0
	_dial.anchor_right = 1.0
	_dial.anchor_top = 1.0
	_dial.anchor_bottom = 1.0
	_dial.offset_left = -DIAL_R * 2.0 - 70.0
	_dial.offset_top = -DIAL_R * 2.0 - 100.0
	_dial.offset_right = -70.0
	_dial.offset_bottom = -100.0
	add_child(_dial)
	var hint_panel := PanelContainer.new()
	hint_panel.theme_type_variation = "HelpPanel"
	hint_panel.anchor_left = 0.5
	hint_panel.anchor_right = 0.5
	hint_panel.anchor_top = 1.0
	hint_panel.anchor_bottom = 1.0
	hint_panel.offset_top = -24
	hint_panel.offset_bottom = -24
	hint_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(hint_panel)
	_hints = HBoxContainer.new()
	_hints.add_theme_constant_override("separation", 6)
	hint_panel.add_child(_hints)
	modulate.a = 0.0
	visible = false


func _process(delta: float) -> void:
	var van: Van = player.vehicle if player != null and is_instance_valid(player.vehicle) else null
	var want: float = 1.0 if van != null and not Settings.menu_open else 0.0
	_shown = move_toward(_shown, want, delta * 5.0)
	visible = _shown > 0.001
	modulate.a = _shown
	_dial.scale = Vector2.ONE * lerpf(0.8, 1.0, ease(_shown, 0.4))
	_dial.pivot_offset = _dial.size * 0.5
	if van == null:
		return
	var driver: bool = player.seat == Van.SEAT_DRIVER
	_dial.van = van
	_dial.driver = driver
	_dial.handbrake = driver and Keys.is_action_pressed("jump") and not Settings.input_blocked()
	_refresh_hints(van, driver)


func _refresh_hints(van: Van, driver: bool) -> void:
	var entries: Array = []
	if driver:
		entries.append(["%s %s" % [Settings.event_text("move_forward"), Settings.event_text("move_back")], "gas / brake"])
		entries.append([Pad.STICK_L if Couch.pad(self).active else "%s %s" % [Settings.event_text("move_left"), Settings.event_text("move_right")], "steer"])
		entries.append([Settings.event_text("jump"), "handbrake"])
		if van is StolenCar or van.get_node_or_null("Style") is VanStyle:
			entries.append([Settings.event_text("horn"), "horn"])
		if van.nitro_force > 0.0:
			entries.append([Settings.event_text("sprint"), "nitro"])
		if van.has_method("send_fork_input"):
			entries.append(["%s %s" % [Settings.event_text("fork_up"), Settings.event_text("fork_down")], "forks"])
	else:
		entries.append([Settings.event_text("lean"), "lean out"])
		entries.append([Settings.event_text("grab"), "throw a flyer"])
		entries.append([Settings.event_text("jump"), "to the back"])
	entries.append([Settings.event_text("interact"), "grab" if van.crew != null and van.crew.leaning(player.seat) else "get out"])
	var key: String = str(entries)
	if key == _hint_key:
		return
	_hint_key = key
	for c in _hints.get_children():
		c.queue_free()
	for i in entries.size():
		if i > 0:
			var gap := Control.new()
			gap.custom_minimum_size.x = 10
			_hints.add_child(gap)
		if entries[i][0] != "":
			for k: String in String(entries[i][0]).split(" "):
				_hints.add_child(make_keycap.call(k))
		var label := Label.new()
		label.add_theme_font_size_override("font_size", 18)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.text = entries[i][1]
		_hints.add_child(label)
	UITheme.ignore_mouse(_hints)


## Tarcza prędkościomierza (rysowana w _draw).
class Dial extends Control:
	var van: Van
	var driver: bool = true
	var handbrake: bool = false
	var _needle: float = 0.0     ## prędkość wskazówki [km/h] (z bezwładnością)
	var _boost: float = 0.0
	var _t: float = 0.0
	var _draw_t: float = 0.0
	var _font: Font

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_font = UITheme.hud_font(800)

	func _process(delta: float) -> void:
		_t += delta
		if van == null or not is_instance_valid(van):
			return
		var kmh: float = absf(van.speed_kmh())
		_needle = lerpf(_needle, kmh, 1.0 - exp(-delta * 9.0))
		_boost = move_toward(_boost, 1.0 if van.net_boost else 0.0, delta * 5.0)
		_draw_t -= delta
		if _draw_t <= 0.0:      # podziałka i liczby to kilkadziesiąt rysowań, a wskazówce 30 razy na sekundę wystarcza
			_draw_t = 1.0 / 30.0
			queue_redraw()

	func _max_kmh() -> float:
		var top: float = van.max_speed_kmh * (Van.NITRO_SPEED if van.nitro_force > 0.0 else 1.0)
		return ceilf(top / 20.0) * 20.0

	func _angle(kmh: float, max_kmh: float) -> float:
		return deg_to_rad(HudVehicle.START_DEG + HudVehicle.SPAN_DEG * clampf(kmh / max_kmh, 0.0, 1.06))

	func _draw() -> void:
		if van == null or not is_instance_valid(van):
			return
		var ink: Color = UITheme.MENU_INK
		var c: Vector2 = size * 0.5
		var r: float = HudVehicle.DIAL_R
		var max_kmh: float = _max_kmh()
		var a0: float = deg_to_rad(HudVehicle.START_DEG)
		var a1: float = a0 + deg_to_rad(HudVehicle.SPAN_DEG)
		var face: Texture2D = RenderBox.texture("zegar")
		var full: Vector2 = face.get_size() * RenderBox.SCALE
		draw_texture_rect(face, Rect2(c - full * 0.5, full), false)
		# Nitro w butli: niebieski pasek w chromowanej obręczy.
		if van.nitro_force > 0.0:
			var fill: float = clampf(van.net_nitro, 0.0, 1.0)
			draw_arc(c, r + 8.0, a0, a1, 64, Color(ink, 0.65), 8.0, true)
			if fill > 0.005:
				draw_arc(c, r + 8.0, a0, a0 + (a1 - a0) * fill, 64, Color("4fc3ff").lerp(Color("ff8a2a"), _boost), 5.0, true)
		# Czerwone pole na końcu skali (prędkość maksymalna bez nitro i dalej).
		draw_arc(c, r - 13.0, _angle(van.max_speed_kmh * 0.9, max_kmh), a1, 32, Color("d8402f"), 9.0, true)
		# Podziałka: co 10 km/h krótka, co 20 długa z liczbą.
		for v in range(0, int(max_kmh) + 1, 10):
			var a: float = _angle(v, max_kmh)
			var dir := Vector2(cos(a), sin(a))
			var big: bool = v % 20 == 0
			draw_line(c + dir * (r - (24.0 if big else 17.0)), c + dir * (r - 8.0), Color(ink, 0.95 if big else 0.55), 4.0 if big else 2.0, true)
			if big:
				_word(str(v), c + dir * (r - 40.0), 18, Color(ink, 0.85))
		_word(str(roundi(absf(van.speed_kmh()))), c + Vector2(0, 44.0), 44, ink)
		_word("km/h", c + Vector2(0, 70.0), 15, BossNote.SOFT)
		var needle: Texture2D = RenderBox.texture("wskazowka")
		var long: Vector2 = needle.get_size() * RenderBox.SCALE
		draw_set_transform(c, _angle(_needle, max_kmh))
		draw_texture_rect(needle, Rect2(-long * 0.5, long), false, Color.WHITE.lerp(Color(1.3, 1.1, 0.7), _boost))
		draw_set_transform(Vector2.ZERO)

		# Kontrolki pod tarczą: wsteczny (R), ręczny (P) i nitro.
		var reverse: bool = van.net_speed < -0.5
		if driver:
			var nitro: bool = van.nitro_force > 0.0
			var x0: float = -50.0 if nitro else -26.0
			_lamp(c + Vector2(x0, r + 34.0), "R", UITheme.HUD_YELLOW, reverse)
			_lamp(c + Vector2(x0 + 50.0, r + 34.0), "P", UITheme.HUD_RED, handbrake)
			if nitro:
				_lamp(c + Vector2(x0 + 100.0, r + 34.0), "N₂O", Color("4fc3ff"), van.net_boost)
		else:
			_lamp(c + Vector2(0, r + 34.0), "R", UITheme.HUD_YELLOW, reverse)
		# Klapa puściła w trasie (albo ktoś jej nie zamknął): widać tylko wtedy, nad tarczą.
		if van.net_door_open and van.is_company_van():
			_lamp(c + Vector2(0, -r - 40.0), "TAILGATE OPEN", UITheme.HUD_RED if fmod(_t, 0.9) < 0.6 else UITheme.HUD_YELLOW, true, 142.0)

	func _lamp(at: Vector2, txt: String, col: Color, on: bool, width: float = 44.0) -> void:
		var glow: float = 0.5 + 0.5 * sin(_t * 12.0)
		draw_style_box(RenderBox.make("etykieta", col.lerp(Color.WHITE, 0.12 + 0.25 * glow) if on else Color("d9ccb0")), Rect2(at - Vector2(width * 0.5, 13), Vector2(width, 25)))
		_word(txt, at - Vector2(0, 2), 15, UITheme.MENU_INK if on else Color(UITheme.MENU_INK, 0.38))

	## Napis ze środkiem w punkcie.
	func _word(txt: String, center: Vector2, fs: int, col: Color) -> void:
		var w: float = _font.get_string_size(Lang.t(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(_font, center + Vector2(-w * 0.5, (_font.get_ascent(fs) - _font.get_descent(fs)) * 0.5), Lang.t(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
