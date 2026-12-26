class_name HudPhone
extends Control
## Komórka służbowa w prawym dolnym rogu. Zawsze ma ten sam kształt i wielkość: zmienia się tylko ekran, a telefon wyjeżdża z dołu.
## Dzwoni i po fusze - widać go całego; w trakcie fuchy siedzi do połowy schowany, z zegarem i zadaniem na wierzchu
## (w aucie stoi nad prędkościomierzem, więc cały). Dzwoni i gada tylko lokalnie - stan przychodzi z JobCalls u każdego.

const DIR: String = "res://assets/ui/telefon/"
const RESULT_SECONDS: float = 6.5
const SIZE := Vector2(300.0, 548.0)      ## obudowa
const RIM: float = 11.0                  ## ramka wokół ekranu
const GLASS := Vector2(278.0, 526.0)     ## ekran
const EDGE := Vector2(40.0, 34.0)        ## od brzegu ekranu gry
const ABOVE_DIAL: float = 340.0          ## w aucie dolna krawędź stoi tyle od dołu, nad prędkościomierzem (HudVehicle)
const PEEK: float = 330.0                ## tyle telefonu wystaje w trakcie fuchy
const BUZZ_EVERY: float = 2.6            ## krótkie „brr-brr” co tyle sekund
const BUZZ_TURN: float = 0.55            ## [stopnie]
const RING_LOUD: float = -13.0
const RING_SOFT: float = -21.0           ## po chwili dzwonek cichnie
const COLORS: Dictionary = {"szef": Color("e08a1e"), "szwagier": Color("4e9a3a"), "halinka": Color("cf5f93"), "zenek": Color("d9a11c"), "gwiazda": Color("7d55c7"), "rywal": Color("2f7fd6")}

var make_keycap: Callable        ## klawisz w stylu HUD-a (Hud._keycap)
var player: Player

var _calls: JobCalls
var _phone: Phone
var _screen: Control
var _bar: Bar
var _have: Label
var _steps: BossNote.Steps
var _clock: Label
var _slide: float = 0.0          ## 0 = schowany, 1 = na miejscu
var _y: float = 0.0              ## gdzie stoi górna krawędź [px]
var _show_left: float = 0.0
var _t: float = 0.0
var _rung: float = 0.0
var _last: Dictionary = {}
var _second: int = -1
var _buzz_no: int = -1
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
	_music = _player(RING_LOUD)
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
	_slide = move_toward(_slide, 1.0 if want else 0.0, delta * 2.6)
	_phone.visible = _slide > 0.001
	if not _phone.visible:
		return
	if ringing and Input.is_action_just_pressed("phone") and not Settings.input_blocked():
		_calls.request_answer()
	if live and _calls.state != JobCalls.State.IDLE:
		_tick_clock(ringing)
	_place(delta, live and _calls.state == JobCalls.State.ACTIVE)
	_buzz(delta, ringing)


## Z dołu ekranu na swoje miejsce; między stanami przesuwa się płynnie, a wielkości nie zmienia nigdy.
func _place(delta: float, working: bool) -> void:
	var driving: bool = player != null and player.vehicle != null
	var rest: float = size.y - SIZE.y - EDGE.y
	if driving:
		rest = size.y - ABOVE_DIAL - SIZE.y
	elif working:
		rest = size.y - PEEK
	if _slide <= delta * 3.0:
		_y = rest
	_y = lerpf(_y, rest, 1.0 - exp(-delta * 9.0))
	var shown: float = 1.0 - pow(1.0 - _slide, 3.0)
	_phone.position = Vector2(size.x - SIZE.x - EDGE.x, lerpf(size.y + 20.0, _y, shown))


## Dwa krótkie, słabnące mruknięcia i przerwa. Drga tylko odrobinę, za to zdjęcie dzwoniącego puszcza spokojne kręgi.
func _buzz(delta: float, ringing: bool) -> void:
	var push: float = 0.0
	if ringing:
		_rung += delta
		var turn: int = int(_rung / BUZZ_EVERY)
		var at: float = fposmod(_rung, BUZZ_EVERY)
		if turn != _buzz_no:
			_buzz_no = turn
			_voice.volume_db = -17.0
			_play(_voice, "wibracja")
		if at < 0.62:
			push = absf(sin(at / 0.62 * TAU)) * (1.0 - at * 0.8)
		_music.volume_db = lerpf(RING_LOUD, RING_SOFT, smoothstep(3.0, 9.0, _rung))
	_phone.pivot_offset = SIZE * 0.5
	_phone.rotation_degrees = push * sin(_rung * 58.0) * BUZZ_TURN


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
# Każdy ekran ma stałe miejsca: nazwisko, dymek i przycisk leżą zawsze tam samo, a długi tekst dostaje mniejszą czcionkę.

func _on_ringing() -> void:
	_last = _calls.call_data
	_rung = 0.0
	_buzz_no = -1
	_clear()
	_caller("dzwoni...", true)
	_bubble(_last["offer"], 140.0)
	var chips := HBoxContainer.new()
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", 8)
	chips.add_child(BossNote.chip("+%d zł" % _last["reward"], UITheme.HUD_GREEN, 20))
	if int(_last["fine"]) > 0:
		chips.add_child(BossNote.chip("albo −%d zł" % _last["fine"], Color("ff8a7d"), 20))
	_put(chips, Rect2(12, 396, GLASS.x - 24, 36))
	var button := _button(Color("2fae4a"))
	_bar = Bar.new()
	_bar.color = Color("1f8a38")
	button.add_child(_bar)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	_bar.offset_bottom = -9.0
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	var hand := TextureRect.new()
	hand.texture = load(DIR + "odbierz.svg")
	hand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hand.custom_minimum_size = Vector2(38, 38)
	hand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hand)
	row.add_child(_words("Odbierz", 26, Color.WHITE))
	row.add_child(make_keycap.call(Settings.event_text("phone")))
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_bottom = -5.0
	_music.volume_db = RING_LOUD
	_play(_music, "dzwonek")
	if not _music.finished.is_connected(_ring_again):
		_music.finished.connect(_ring_again)
	_fresh()


func _ring_again() -> void:
	if is_instance_valid(_calls) and _calls.state == JobCalls.State.RINGING:
		_music.play()


## Fucha w toku: wszystko, co ważne, leży w górnej połowie ekranu, bo dół chowa się za krawędzią.
func _on_started() -> void:
	_last = _calls.call_data
	_music.stop()
	_clear()
	var by: int = int(_last.get("by", 0))
	var mine: bool = by == multiplayer.get_unique_id() or Net.players.size() < 2
	_put(_face(56.0), Rect2(14, 44, 56, 56))
	_put(_fit(_last["name"], 20, 188.0, 26.0, Color.WHITE), Rect2(80, 46, 188, 26))
	_put(_fit("fucha w toku" if mine else "wziął: %s" % Ledger.display_name(by), 16, 188.0, 22.0, Color(1, 1, 1, 0.78), 600), Rect2(80, 74, 188, 22))
	var card := _card(Rect2(12, 112, GLASS.x - 24, 196))
	_clock = _words("", 50, UITheme.INK)
	_clock.position = Vector2(16, 8)
	_clock.size = Vector2(130, 54)
	card.add_child(_clock)
	var pay := BossNote.chip("+%d zł" % _last["reward"], UITheme.HUD_GREEN, 20)
	pay.position = Vector2(150, 18)
	card.add_child(pay)
	pay.reset_size()
	pay.position.x = card.size.x - 14.0 - pay.get_combined_minimum_size().x
	_bar = Bar.new()
	_bar.color = Color("ff7ac8")
	_bar.position = Vector2(16, 68)
	_bar.size = Vector2(card.size.x - 32.0, 12)
	card.add_child(_bar)
	var goal: int = _last["goal"]
	var room: float = 62.0 if goal > 1 else 92.0      # bez licznika zadanie ma więcej miejsca
	var task: Label = _fit(_last["task"], 21, card.size.x - 32.0, room, UITheme.INK, 800, true)
	task.position = Vector2(16, 88)
	task.size = Vector2(card.size.x - 32.0, room)
	task.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card.add_child(task)
	if goal > 1:
		_have = _words("", 19, Color("b8408a"))
		_have.position = Vector2(card.size.x - 136.0, 156)
		_have.size = Vector2(120, 24)
		_have.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		card.add_child(_have)
		_steps = BossNote.Steps.new(0, goal, false, Color("ff7ac8"))
		_steps.position = Vector2(16, 162)
		_steps.size = Vector2(card.size.x - 160.0, 14)
		card.add_child(_steps)
	_bubble(_last["offer"], 150.0, 340.0, 0.82)
	_on_progress()
	_second = -1
	_play(_music, "odbierz")
	_play(_voice, _talk(), 1.0)
	_fresh()


func _on_progress() -> void:
	if not is_instance_valid(_have) or _last.is_empty():
		return
	var goal: int = _last["goal"]
	var have: int = mini(_calls.have, goal)
	_have.text = "%d z %d%s" % [have, goal, {"gladko": " m", "taniec": " s"}.get(_last["id"], "")]
	_steps.put(have, goal)


func _on_ended(result: String, text: String, pay: int) -> void:
	_music.stop()
	if result == "missed":
		_show_left = 0.0
		_play(_music, "rozlacz")
		return
	_last = _calls.call_data
	_show_left = RESULT_SECONDS
	_clear()
	var win: bool = result == "win"
	_caller("załatwione!" if win else "nie wyszło", false, 1 if win else -1)
	_bubble(text, 140.0)
	var button := _button(Color("2fae4a") if pay > 0 else (Color("d93a2b") if pay < 0 else Color("5d5570")))
	var l: Label = _words("%s%d zł" % ["+" if pay >= 0 else "−", absi(pay)] if pay != 0 else "Bez kary", 30, Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.offset_bottom = -5.0
	_play(_music, "sukces" if win else "porazka")
	_music.volume_db = -11.0
	_play(_voice, _talk(), 1.12 if win else 0.86, 0.35)
	_fresh()


## Głos w słuchawce; klient pożycza go od kogoś podobnego.
func _talk() -> String:
	_voice.volume_db = -7.0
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


# --- Klocki -------------------------------------------------------------------------------------

func _clear() -> void:
	for c: Node in _screen.get_children():
		c.free()
	_bar = null
	_clock = null
	_have = null
	_steps = null
	var who: String = _last.get("who", "szef")
	var tint: Color = COLORS.get(who, Color("8a6a4a"))
	var session: JobSession = _calls.get_parent() as JobSession if is_instance_valid(_calls) else null
	if who == "klient" and session != null:
		tint = (ClientPersona.trait_info(ClientPersona.trait_of(session.job))["color"] as Color).darkened(0.25)
	_phone.paint(tint)


## Nowa treść pojawia się miękko, a telefon stoi w miejscu.
func _fresh() -> void:
	UITheme.ignore_mouse(_phone)
	_screen.modulate.a = 0.0
	_screen.create_tween().tween_property(_screen, "modulate:a", 1.0, 0.18)


func _put(c: Control, at: Rect2) -> void:
	_screen.add_child(c)
	c.position = at.position
	c.size = at.size


func _words(text: String, font_size: int, color: Color, weight: int = 800) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UITheme.app_font(weight, -4))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Napis, który zawsze mieści się w swoim polu: gdy jest za długi, maleje czcionka, a nie rośnie telefon.
func _fit(line: String, font_size: int, w: float, h: float, color: Color, weight: int = 800, wrap: bool = false) -> Label:
	var text: String = BossNote.glue(line) if wrap else line
	var font: Font = UITheme.app_font(weight, -4)
	var fs: int = font_size
	while fs > 11:
		var box: Vector2 = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w, fs) if wrap else font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		if box.x <= w + 0.5 and box.y <= h:
			break
		fs -= 1
	var l: Label = _words(text, fs, color, weight)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_constant_override("line_spacing", 0)       # tak liczy get_multiline_string_size
	else:
		l.clip_text = true
	return l


## Zdjęcie, nazwisko i podpis stanu; mark: 1 = ptaszek, -1 = krzyżyk przy zdjęciu.
func _caller(note: String, pulse: bool, mark: int = 0) -> void:
	if pulse:
		var rings := Rings.new()
		_put(rings, Rect2(GLASS.x * 0.5 - 110.0, 100.0 - 110.0, 220, 220))
	_put(_face(112.0), Rect2(GLASS.x * 0.5 - 56.0, 44, 112, 112))
	if mark != 0:
		var badge := Badge.new()
		badge.good = mark > 0
		_put(badge, Rect2(GLASS.x * 0.5 + 30.0, 124, 40, 40))
	var name_: Label = _fit(_last["name"], 25, GLASS.x - 28.0, 32.0, Color.WHITE)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_put(name_, Rect2(14, 170, GLASS.x - 28, 32))
	var under: Label = _words(note, 18, Color(1, 1, 1, 0.8), 600)
	under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_put(under, Rect2(14, 200, GLASS.x - 28, 24))


## Biały dymek z tym, co mówi dzwoniący.
func _bubble(text: String, h: float, y: float = 244.0, alpha: float = 1.0) -> void:
	var card := _card(Rect2(12, y, GLASS.x - 24, h), true)
	card.modulate.a = alpha
	var l: Label = _fit(text, 20, card.size.x - 32.0, h - 24.0, Color("3a3345"), 600, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(16, 11)
	l.size = Vector2(card.size.x - 32.0, h - 24.0)
	card.add_child(l)


func _card(at: Rect2, tail: bool = false) -> Control:
	var c := Card.new()
	c.tail = tail
	_put(c, at)
	return c


func _button(color: Color) -> Control:
	var b := Panel.new()
	b.add_theme_stylebox_override("panel", CartoonBox.make(color, 24, 4, 5.0, 0.0, 0.0))
	_put(b, Rect2(16, 446, GLASS.x - 32, 62))
	return b


## Portret dzwoniącego; klient ma swoje zdjęcie z karty zlecenia.
func _face(side: float) -> Control:
	var who: String = _last["who"]
	var session: JobSession = _calls.get_parent() as JobSession if is_instance_valid(_calls) else null
	if who == "klient" and session != null and session.client() != null and DisplayServer.get_name() != "headless":
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", CartoonBox.make(UITheme.TAPE, int(side * 0.18), 4, 0.0, 0.0, 0.0))
		frame.custom_minimum_size = Vector2(side, side)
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
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pic


func _play(p: AudioStreamPlayer, sound: String, pitch: float = 1.0, delay: float = 0.0) -> void:
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(_play.bind(p, sound, pitch))
		return
	p.stream = load("res://assets/audio/ui/tel_%s.wav" % sound)
	p.pitch_scale = pitch
	p.play()


## Obudowa: ciemna ramka, boczne klawisze, głośnik, kamerka i pasek stanu. Ekran ma tło w kolorze dzwoniącego.
class Phone extends Control:
	var screen: Control
	var _tint: Color = Color("e08a1e")

	func _init() -> void:
		size = HudPhone.SIZE
		custom_minimum_size = HudPhone.SIZE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		screen = Control.new()
		screen.position = Vector2(HudPhone.RIM, HudPhone.RIM)
		screen.size = HudPhone.GLASS
		screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(screen)
		var top := Control.new()                 # pasek stanu nad treścią, żeby kręgi go nie zasłaniały
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.draw.connect(_status.bind(top))
		add_child(top)

	func paint(tint: Color) -> void:
		_tint = tint
		queue_redraw()

	func _round(at: Rect2, radius: float, color: Color) -> void:
		var b := StyleBoxFlat.new()
		b.bg_color = color
		b.set_corner_radius_all(int(radius))
		b.corner_detail = 12
		draw_style_box(b, at)

	func _draw() -> void:
		var s: Vector2 = HudPhone.SIZE
		for k: Array in [[118.0, 46.0], [176.0, 46.0]]:                         # klawisze z boku
			_round(Rect2(-6, k[0], 14, k[1]), 5, UITheme.INK)
		_round(Rect2(s.x - 8, 140, 14, 70), 5, UITheme.INK)
		_round(Rect2(0, 8, s.x, s.y), 44, UITheme.INK)                           # twardy cień
		_round(Rect2(Vector2.ZERO, s), 44, UITheme.INK)
		_round(Rect2(4, 4, s.x - 8, s.y - 8), 40, UITheme.HUD_CASE)
		_round(Rect2(8, 8, s.x - 16, s.y - 16), 37, UITheme.INK)
		var g := Rect2(Vector2(HudPhone.RIM, HudPhone.RIM), HudPhone.GLASS)
		_round(g, 34, _tint)
		# Tapeta: trzy łagodne fale jaśniejszego i ciemniejszego koloru.
		for i in 3:
			var y0: float = g.position.y + [250.0, 340.0, 436.0][i]
			var pts := PackedVector2Array()
			for k in 25:
				pts.append(Vector2(g.position.x + g.size.x * k / 24.0, y0 + 16.0 * sin(k * 0.42 + i * 1.9)))
			var r: float = 34.0
			for k in 9:
				var a: float = PI * 0.5 * k / 8.0
				pts.append(Vector2(g.end.x - r + cos(a) * r, g.end.y - r + sin(a) * r))
			for k in 9:
				var a: float = PI * 0.5 + PI * 0.5 * k / 8.0
				pts.append(Vector2(g.position.x + r + cos(a) * r, g.end.y - r + sin(a) * r))
			draw_colored_polygon(pts, _tint.darkened(0.10 + 0.09 * i))

	func _status(on: Control) -> void:
		var s: Vector2 = HudPhone.SIZE
		var g := Rect2(Vector2(HudPhone.RIM, HudPhone.RIM), HudPhone.GLASS)
		var pill := StyleBoxFlat.new()
		pill.bg_color = UITheme.INK
		pill.set_corner_radius_all(10)
		on.draw_style_box(pill, Rect2(s.x * 0.5 - 40, g.position.y + 8, 80, 20))
		on.draw_circle(Vector2(s.x * 0.5 + 26, g.position.y + 18), 4.0, Color("4b5a8a"))
		var font: Font = UITheme.hud_font(700)
		on.draw_string(font, g.position + Vector2(20, 23), "KARTON", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.9))
		for i in 4:
			var h: float = 4.0 + i * 3.0
			on.draw_rect(Rect2(g.end.x - 74 + i * 5.5, g.position.y + 24 - h, 4, h), Color(1, 1, 1, 0.95 if i < 3 else 0.4))
		var b := Rect2(g.end.x - 46, g.position.y + 12, 24, 12)
		on.draw_rect(b, Color(1, 1, 1, 0.95), false, 2.0)
		on.draw_rect(Rect2(b.position + Vector2(3, 3), Vector2(12, 6)), Color(1, 1, 1, 0.95))
		on.draw_rect(Rect2(b.end.x + 1.5, b.position.y + 3.5, 2.5, 5), Color(1, 1, 1, 0.95))


## Biała karta na ekranie; tail = dymek z ogonkiem ku górze.
class Card extends Control:
	var tail: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if tail:
			draw_colored_polygon(PackedVector2Array([Vector2(size.x * 0.5 - 13, 2), Vector2(size.x * 0.5, -13), Vector2(size.x * 0.5 + 13, 2)]), Color("fffaf0"))
		var b := StyleBoxFlat.new()
		b.bg_color = Color("fffaf0")
		b.set_corner_radius_all(18)
		b.shadow_color = Color(0, 0, 0, 0.16)
		b.shadow_size = 5
		b.shadow_offset = Vector2(0, 3)
		draw_style_box(b, Rect2(Vector2.ZERO, size))
		if tail:
			draw_colored_polygon(PackedVector2Array([Vector2(size.x * 0.5 - 13, 2), Vector2(size.x * 0.5, -13), Vector2(size.x * 0.5 + 13, 2)]), Color("fffaf0"))


## Spokojne kręgi wokół zdjęcia, gdy dzwoni.
class Rings extends Control:
	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var t: float = Time.get_ticks_msec() * 0.001
		for i in 2:
			var k: float = fposmod(t / 2.6 + i * 0.5, 1.0)
			draw_circle(size * 0.5, lerpf(58.0, 104.0, k), Color(1, 1, 1, 0.26 * (1.0 - k)))


## Ptaszek albo krzyżyk przy zdjęciu.
class Badge extends Control:
	var good: bool = true

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		draw_circle(c, 20.0, UITheme.INK)
		draw_circle(c, 16.0, UITheme.HUD_GREEN if good else UITheme.HUD_RED)
		if good:
			draw_polyline(PackedVector2Array([c + Vector2(-8, 1), c + Vector2(-2, 7), c + Vector2(8, -6)]), Color.WHITE, 5.0, true)
		else:
			draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), Color.WHITE, 5.0, true)
			draw_line(c + Vector2(6, -6), c + Vector2(-6, 6), Color.WHITE, 5.0, true)


## Pasek czasu; w przycisku „Odbierz” jest nim samo tło, które się kurczy.
class Bar extends Control:
	var part: float = 1.0:
		set(v):
			part = clampf(v, 0.0, 1.0)
			queue_redraw()
	var color: Color = Color.WHITE

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r: int = int(minf(size.y * 0.5, 20.0))
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(r)
		if size.y < 20.0:
			box.bg_color = Color("e4d8c0")
			draw_style_box(box, Rect2(Vector2.ZERO, size))
		if part > 0.02:
			box.bg_color = color
			draw_style_box(box, Rect2(Vector2.ZERO, Vector2(maxf(size.x * part, r * 2.0), size.y)))
