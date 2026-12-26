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
	_dial.handbrake = driver and Input.is_action_pressed("jump") and not Settings.input_blocked()
	_refresh_hints(van, driver)


func _refresh_hints(van: Van, driver: bool) -> void:
	var entries: Array = []
	if driver:
		entries.append(["%s %s" % [Settings.event_text("move_forward"), Settings.event_text("move_back")], "gaz / hamulec"])
		entries.append(["%s %s" % [Settings.event_text("move_left"), Settings.event_text("move_right")], "skręt"])
		entries.append([Settings.event_text("jump"), "ręczny"])
		if van.nitro_force > 0.0:
			entries.append([Settings.event_text("sprint"), "nitro"])
		if van.has_method("send_fork_input"):
			entries.append(["%s %s" % [Settings.event_text("fork_up"), Settings.event_text("fork_down")], "widły"])
	else:
		entries.append([Settings.event_text("throw"), "wychyl się"])
		entries.append([Settings.event_text("grab"), "rzuć ulotką"])
		entries.append([Settings.event_text("jump"), "na pakę"])
	entries.append([Settings.event_text("interact"), "łap" if van.crew != null and van.crew.leaning(player.seat) else "wysiądź"])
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
		label.theme_type_variation = "HudLightLabel"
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
		queue_redraw()

	func _max_kmh() -> float:
		var top: float = van.max_speed_kmh * (Van.NITRO_SPEED if van.nitro_force > 0.0 else 1.0)
		return ceilf(top / 20.0) * 20.0

	func _angle(kmh: float, max_kmh: float) -> float:
		return deg_to_rad(HudVehicle.START_DEG + HudVehicle.SPAN_DEG * clampf(kmh / max_kmh, 0.0, 1.06))

	func _draw() -> void:
		if van == null or not is_instance_valid(van):
			return
		var ink: Color = UITheme.INK
		var c: Vector2 = size * 0.5
		var r: float = HudVehicle.DIAL_R
		var max_kmh: float = _max_kmh()
		var a0: float = deg_to_rad(HudVehicle.START_DEG)
		var a1: float = a0 + deg_to_rad(HudVehicle.SPAN_DEG)

		# Tarcza: cień, gruby obrys, ciemne wnętrze.
		draw_circle(c + Vector2(0, 6), r + 8.0, Color(0, 0, 0, 0.35))
		draw_circle(c, r + 8.0, ink)
		draw_circle(c, r, Color(UITheme.BG_DARK, 0.92))
		# Pasek nitro dookoła (zewnętrzny pierścień) - ile w butli.
		if van.nitro_force > 0.0:
			var fill: float = clampf(van.net_nitro, 0.0, 1.0)
			draw_arc(c, r + 18.0, a0, a1, 64, Color(ink, 0.85), 12.0, true)
			var ncol: Color = Color("4fc3ff").lerp(Color("ff8a2a"), _boost)
			if fill > 0.005:
				draw_arc(c, r + 18.0, a0, a0 + (a1 - a0) * fill, 64, ncol, 6.0, true)
		# Czerwone pole na końcu skali (prędkość maksymalna bez nitro i dalej).
		var red_from: float = _angle(van.max_speed_kmh * 0.9, max_kmh)
		draw_arc(c, r - 14.0, red_from, a1, 32, Color(UITheme.HUD_RED, 0.85), 10.0, true)
		# Podziałka: co 10 km/h krótka, co 20 długa z liczbą.
		var step: int = 10
		for v in range(0, int(max_kmh) + 1, step):
			var a: float = _angle(v, max_kmh)
			var dir := Vector2(cos(a), sin(a))
			var big: bool = v % 20 == 0
			var inner: float = r - (24.0 if big else 16.0)
			draw_line(c + dir * inner, c + dir * (r - 6.0), Color(UITheme.TEXT, 0.9 if big else 0.45), 4.0 if big else 2.0, true)
			if big:
				var txt: String = str(v)
				var fs: int = 17
				var tsz: Vector2 = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
				var p: Vector2 = c + dir * (r - 42.0) - Vector2(tsz.x * 0.5, -fs * 0.35)
				draw_string(_font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UITheme.TEXT, 0.75))
		# Wskazówka (żółta z obrysem) i oś.
		var na: float = _angle(_needle, max_kmh)
		var nd := Vector2(cos(na), sin(na))
		var tip: Vector2 = c + nd * (r - 12.0)
		var tail: Vector2 = c - nd * 16.0
		draw_line(tail, tip, ink, 10.0, true)
		draw_line(tail, tip, UITheme.HUD_YELLOW.lerp(Color("ff8a2a"), _boost), 5.0, true)
		draw_circle(c, 13.0, ink)
		draw_circle(c, 8.0, UITheme.HUD_YELLOW)

		# Prędkość cyfrowo (pod osią) z obrysem.
		var speed_txt: String = str(roundi(absf(van.speed_kmh())))
		_outlined(speed_txt, c + Vector2(0, 52.0), 46, Color.WHITE)
		_outlined("km/h", c + Vector2(0, 74.0), 16, Color(UITheme.TEXT, 0.7))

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
			_lamp(c + Vector2(0, -r - 40.0), "KLAPA OTWARTA", UITheme.HUD_RED if fmod(_t, 0.9) < 0.6 else UITheme.HUD_YELLOW, true, 142.0)

	func _lamp(at: Vector2, txt: String, col: Color, on: bool, width: float = 44.0) -> void:
		var box := Rect2(at - Vector2(width * 0.5, 13), Vector2(width, 26))
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(7)
		s.set_border_width_all(2)
		s.border_color = UITheme.INK
		var pulse: float = 0.75 + 0.25 * sin(_t * 12.0)
		s.bg_color = col.lerp(Color.WHITE, 0.25 * pulse) if on else Color(UITheme.BG_LIGHT, 0.9)
		draw_style_box(s, box)
		var fs: int = 15
		var tsz: Vector2 = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(_font, box.get_center() + Vector2(-tsz.x * 0.5, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				UITheme.INK if on else Color(UITheme.TEXT, 0.45))

	func _outlined(txt: String, center: Vector2, fs: int, col: Color) -> void:
		var tsz: Vector2 = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var p: Vector2 = center - Vector2(tsz.x * 0.5, 0)
		draw_string_outline(_font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, UITheme.INK)
		draw_string(_font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
