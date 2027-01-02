class_name HudPhone
extends Control
## Komórka służbowa w prawym dolnym rogu. Zawsze ma ten sam kształt i wielkość: zmienia się tylko ekran, a telefon wyjeżdża z dołu.
## Dzwoni i po fusze - widać go całego; w trakcie fuchy siedzi do połowy schowany, z zegarem i zadaniem na wierzchu
## (w aucie stoi nad prędkościomierzem, więc cały). Dzwoni i gada tylko lokalnie - stan przychodzi z JobCalls u każdego.

const RESULT_SECONDS: float = 6.5
const SIZE := Vector2(300.0, 548.0)      ## obudowa
const PAD: float = 30.0                  ## margines renderu obudowy na cień
const GLASS := Rect2(22.0, 40.0, 256.0, 400.0)      ## ekran w obudowie; pod nim klawisze
const FACE_H: float = 200.0              ## zdjęcie dzwoniącego na górze ekranu
const EDGE := Vector2(40.0, 34.0)        ## od brzegu ekranu gry
const ABOVE_DIAL: float = 340.0          ## w aucie dolna krawędź stoi tyle od dołu, nad prędkościomierzem (HudVehicle)
const SCALE: float = BossNote.HUD_SCALE  ## całość pomniejszona; SIZE, GLASS i PEEK są w wymiarach przed zmniejszeniem
const PEEK: float = 352.0                ## tyle telefonu wystaje w trakcie fuchy
const BUZZ_EVERY: float = 2.6            ## krótkie „brr-brr” co tyle sekund
const BUZZ_TURN: float = 0.55            ## [stopnie]
const RING_LOUD: float = -13.0
const RING_SOFT: float = -21.0           ## po chwili dzwonek cichnie
const COLORS: Dictionary = {"szef": Color("7a4a14"), "szwagier": Color("2f5c26"), "halinka": Color("7a3553"), "zenek": Color("6e5812"), "gwiazda": Color("4b3380"), "rywal": Color("1f4a7c")}     ## tło ekranu pod zdjęciem

var player: Player

var _calls: JobCalls
var _phone: Phone
var _screen: Control
var _bar: Tape
var _have: Label
var _steps: Marks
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
	_phone.pivot_offset = SIZE * 0.5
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
	if ringing != is_in_group("phone_rings"):          # na padzie ten sam przycisk to zwykle latarka (Pad._job)
		if ringing:
			add_to_group("phone_rings")
		else:
			remove_from_group("phone_rings")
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
	var rest: float = size.y - SIZE.y * SCALE - EDGE.y
	if driving:
		rest = size.y - ABOVE_DIAL - SIZE.y * SCALE
	elif working:
		rest = size.y - PEEK * SCALE
	if _slide <= delta * 3.0:
		_y = rest
	_y = lerpf(_y, rest, 1.0 - exp(-delta * 9.0))
	var shown: float = 1.0 - pow(1.0 - _slide, 3.0)
	_phone.scale = Vector2.ONE * SCALE
	_phone.position = Vector2(size.x - SIZE.x * SCALE - EDGE.x, lerpf(size.y + 20.0, _y, shown)) - SIZE * 0.5 * (1.0 - SCALE)      # skaluje się wokół środka


## Dwa krótkie, słabnące mruknięcia i przerwa. Drga tylko odrobinę, za to zielony klawisz spokojnie pulsuje.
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
	_phone.lit = move_toward(_phone.lit, (0.62 + 0.38 * sin(_rung * 5.0)) if ringing else 0.0, delta * 6.0)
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
	_caller("calling...")
	_bubble(_last["offer"], Rect2(8, 206, GLASS.size.x - 16, 112))
	var pay := HBoxContainer.new()
	pay.alignment = BoxContainer.ALIGNMENT_CENTER
	pay.add_theme_constant_override("separation", 8)
	pay.add_child(BossNote.tag("+$%d" % _last["reward"], Color("8fd67c"), 18))
	if int(_last["fine"]) > 0:
		pay.add_child(BossNote.tag("or −$%d" % _last["fine"], Color("f08a78"), 18))
	_put(pay, Rect2(8, 321, GLASS.size.x - 16, 32))
	# Podpis nad zielonym klawiszem i ile jeszcze będzie dzwonił.
	var key: KeyCap = KeyCap.make(Settings.event_text("phone"))
	_put(key, Rect2(12, 357, key.custom_minimum_size.x, 40))
	_put(_fit("Answer", 21, 90.0, 40.0, Color.WHITE), Rect2(18 + key.custom_minimum_size.x, 356, 90, 38))
	_bar = Tape.new()
	_put(_bar, Rect2(142, 362, 108, 28))
	_music.volume_db = RING_LOUD
	_play(_music, "dzwonek")
	if not _music.finished.is_connected(_ring_again):
		_music.finished.connect(_ring_again)
	_fresh()


func _ring_again() -> void:
	if is_instance_valid(_calls) and _calls.state == JobCalls.State.RINGING:
		_music.play()


## Fucha w toku: wszystko, co ważne, leży w górnej części ekranu, bo dół chowa się za krawędzią.
func _on_started() -> void:
	_last = _calls.call_data
	_music.stop()
	_clear()
	var by: int = int(_last.get("by", 0))
	var mine: bool = by == multiplayer.get_unique_id() or Net.players.size() < 2
	var frame := Panel.new()                                 # odbitka w białej ramce
	frame.add_theme_stylebox_override("panel", RenderBox.make("karta", Color("fffaf0")))
	_put(frame, Rect2(10, 26, 66, 64))
	_put(_face(Vector2(56, 53)), Rect2(15, 31, 56, 53))
	_put(_fit(_last["name"], 20, 164.0, 26.0, Color.WHITE), Rect2(84, 30, 164, 26))
	_put(_fit("side job in progress" if mine else "answered by: %s" % Ledger.display_name(by), 16, 164.0, 22.0, Color(1, 1, 1, 0.78), 600), Rect2(84, 57, 164, 22))
	var card := _card(Rect2(8, 98, GLASS.size.x - 16, 200))
	_clock = _words("", 48, UITheme.MENU_INK)
	_clock.position = Vector2(16, 6)
	_clock.size = Vector2(130, 52)
	card.add_child(_clock)
	var pay := BossNote.tag("+$%d" % _last["reward"], Color("8fd67c"), 19)
	card.add_child(pay)
	pay.reset_size()
	pay.position = Vector2(card.size.x - 14.0 - pay.get_combined_minimum_size().x, 15)
	_bar = Tape.new()
	_bar.position = Vector2(8, 56)
	_bar.size = Vector2(card.size.x - 16.0, 36)
	card.add_child(_bar)
	var goal: int = _last["goal"]
	var room: float = 56.0 if goal > 1 else 92.0      # bez licznika zadanie ma więcej miejsca
	var task: Label = _fit(_last["task"], 20, card.size.x - 32.0, room, UITheme.MENU_INK, 800, true)
	task.position = Vector2(16, 98)
	task.size = Vector2(card.size.x - 32.0, room)
	task.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card.add_child(task)
	if goal > 1:
		_have = _words("", 18, Color("b3541e"))
		_have.position = Vector2(card.size.x - 134.0, 163)
		_have.size = Vector2(118, 26)
		_have.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		card.add_child(_have)
		_steps = Marks.new()
		_steps.position = Vector2(14, 160)
		_steps.size = Vector2(card.size.x - 120.0, 32)
		card.add_child(_steps)
	_bubble(_last["offer"], Rect2(8, 304, GLASS.size.x - 16, 91), 0.85)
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
	_have.text = "%d of %d%s" % [have, goal, {"gladko": " m", "taniec": " s"}.get(_last["id"], "")]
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
	_caller("")
	_bubble(text, Rect2(8, 206, GLASS.size.x - 16, 112))
	var sum := BossNote.tag("%s$%d" % ["+" if pay >= 0 else "−", absi(pay)] if pay != 0 else "no penalty", Color("8fd67c") if pay > 0 else (Color("ef7a68") if pay < 0 else Color("d9cbb2")), 25)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.add_child(sum)
	var stamp := Stamp.new()
	stamp.good = win
	row.add_child(stamp)
	_put(row, Rect2(4, 330, GLASS.size.x - 8, 56))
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
		_bar.hurry = true


# --- Klocki -------------------------------------------------------------------------------------

func _clear() -> void:
	for c: Node in _screen.get_children():
		c.free()
	_bar = null
	_clock = null
	_have = null
	_steps = null
	var who: String = _last.get("who", "szef")
	var tint: Color = COLORS.get(who, Color("5c4630"))
	var session: JobSession = _calls.get_parent() as JobSession if is_instance_valid(_calls) else null
	if who == "klient" and session != null:
		tint = (ClientPersona.trait_info(ClientPersona.trait_of(session.job))["color"] as Color).darkened(0.62)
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
		var box: Vector2 = font.get_multiline_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, w, fs) if wrap else font.get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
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


## Zdjęcie na całą szerokość ekranu, które na dole przechodzi w tło, a na nim nazwisko i podpis stanu.
func _caller(note: String) -> void:
	_put(_face(Vector2(GLASS.size.x, FACE_H)), Rect2(0, 0, GLASS.size.x, FACE_H))
	var fade := Fade.new()
	fade.color = _phone.tint
	_put(fade, Rect2(0, FACE_H - 86.0, GLASS.size.x, 87.0))
	var name_: Label = _fit(_last["name"], 27, GLASS.size.x - 24.0, 32.0, Color.WHITE)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shade(name_)
	_put(name_, Rect2(12, 152 if note != "" else 164, GLASS.size.x - 24, 32))
	if note != "":
		var under: Label = _words(note, 17, Color(1, 1, 1, 0.85), 600)
		under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_shade(under)
		_put(under, Rect2(12, 179, GLASS.size.x - 24, 22))


func _shade(l: Label) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 5)


## Karteczka z tym, co mówi dzwoniący.
func _bubble(text: String, at: Rect2, alpha: float = 1.0) -> void:
	var card := _card(at)
	card.modulate.a = alpha
	var l: Label = _fit(text, 19, at.size.x - 22.0, at.size.y - 14.0, Color("3a2a1c"), 600, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(11, 6)
	l.size = Vector2(at.size.x - 22.0, at.size.y - 14.0)
	card.add_child(l)


func _card(at: Rect2) -> Control:
	var c := Panel.new()
	c.add_theme_stylebox_override("panel", RenderBox.make("karta", Color("fff7e6")))
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(c, at)
	return c


## Portret dzwoniącego (render dzwoni_<kto>); klient ma swoje zdjęcie z karty zlecenia.
func _face(area: Vector2) -> Control:
	var who: String = _last["who"]
	var session: JobSession = _calls.get_parent() as JobSession if is_instance_valid(_calls) else null
	if who == "klient" and session != null and session.client() != null and DisplayServer.get_name() != "headless":
		return _client_face(_client_photo(session), area)
	var pic := TextureRect.new()
	pic.texture = RenderBox.texture("dzwoni_" + ("szef" if who == "klient" else who))
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.custom_minimum_size = area
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pic


## Zdjęcie klienta jest kwadratowe: kadr trzyma się góry (czapki, kapelusze), a rogi zaokrąglają się jak ekran.
func _client_face(photo: ClientPhoto, area: Vector2) -> Control:
	var frame := Panel.new()
	var shape := StyleBoxFlat.new()
	shape.corner_radius_top_left = 14 if area.x > 100.0 else 3
	shape.corner_radius_top_right = shape.corner_radius_top_left
	frame.add_theme_stylebox_override("panel", shape)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(photo)
	photo.position = Vector2(0.0, -16.0 if area.x > 100.0 else 0.0)      # broda ma zostać nad nazwiskiem
	photo.size = Vector2(area.x, area.x)
	return frame


func _play(p: AudioStreamPlayer, sound: String, pitch: float = 1.0, delay: float = 0.0) -> void:
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(_play.bind(p, sound, pitch))
		return
	p.stream = load("res://assets/audio/ui/tel_%s.wav" % sound)
	p.pitch_scale = pitch
	p.play()


## Obudowa: render (tools/ui/menu_render.py komorka) z podświetlanym zielonym klawiszem, na nim ekran w kolorze dzwoniącego,
## a na wierzchu szkło z odblaskiem i pęknięciem.
class Phone extends Control:
	var screen: Control
	var tint: Color = Color("7a4a14")
	var lit: float = 0.0:                        ## jak mocno świeci zielony klawisz
		set(v):
			if v != lit:
				lit = v
				queue_redraw()

	func _init() -> void:
		size = HudPhone.SIZE
		custom_minimum_size = HudPhone.SIZE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		screen = Control.new()
		screen.position = HudPhone.GLASS.position
		screen.size = HudPhone.GLASS.size
		screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(screen)
		var top := Control.new()                 # pasek stanu i szkło nad treścią
		top.position = HudPhone.GLASS.position
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.draw.connect(_glass.bind(top))
		add_child(top)

	func paint(color: Color) -> void:
		tint = color
		queue_redraw()

	func _draw() -> void:
		var all: Rect2 = Rect2(Vector2.ZERO, HudPhone.SIZE).grow(HudPhone.PAD)
		draw_texture_rect(RenderBox.texture("komorka"), all, false)
		if lit > 0.0:
			draw_texture_rect(RenderBox.texture("komorka_dzwoni"), all, false, Color(1, 1, 1, lit))
		# Tło ekranu: kolor dzwoniącego, ciemniejszy ku dołowi.
		var g: Rect2 = HudPhone.GLASS
		var pts: PackedVector2Array = WorkerPortrait._rounded(g, 14.0)
		var colors := PackedColorArray()
		for p: Vector2 in pts:
			colors.append(tint.lerp(Color("120d10"), 0.55 * (p.y - g.position.y) / g.size.y))
		draw_polygon(pts, colors)

	func _glass(on: Control) -> void:
		var w: float = HudPhone.GLASS.size.x
		var font: Font = UITheme.hud_font(700)
		var white := Color(1, 1, 1, 0.92)
		on.draw_string_outline(font, Vector2(12, 18), "BOXTEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.25))
		on.draw_string(font, Vector2(12, 18), "BOXTEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, white)
		for i in 4:
			var h: float = 4.0 + i * 2.6
			on.draw_rect(Rect2(w - 62 + i * 5.0, 18 - h, 3.5, h), white if i < 3 else Color(1, 1, 1, 0.4))
		var b := Rect2(w - 37, 8, 21, 10)
		on.draw_rect(b, white, false, 1.6)
		on.draw_rect(Rect2(b.position + Vector2(2.5, 2.5), Vector2(10, 5)), white)
		on.draw_rect(Rect2(b.end.x + 1.2, b.position.y + 3.0, 2.0, 4), white)
		on.draw_texture_rect(RenderBox.texture("komorka_szklo"), Rect2(Vector2.ZERO, HudPhone.GLASS.size), false)


## Zdjęcie przechodzi w tło.
class Fade extends Control:
	var color: Color = Color.BLACK

	func _draw() -> void:
		var low: Color = color.lerp(Color("120d10"), 0.27)
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([Color(low, 0.0), Color(low, 0.0), low, low]))


## Czas: miarka, którą zwija kanapa. `hurry` = końcówka, miarka czerwienieje.
class Tape extends Control:
	var part: float = 1.0:
		set(v):
			part = clampf(v, 0.0, 1.0)
			queue_redraw()
	var hurry: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var couch: float = minf(size.y * 1.35, 50.0)
		TapeBar.paint(self, size, couch * 0.42 + 6.0 + (size.x - couch * 0.84 - 12.0) * part, couch, false)
		if hurry:
			draw_rect(Rect2(13.0, size.y * 0.5 - 7.0, maxf((size.x - couch) * part, 0.0), 14.0), Color(0.9, 0.12, 0.05, 0.42))


## Postęp fuchy: kratki z ptaszkami, a przy dużych liczbach (metry) pasek w rowku.
class Marks extends Control:
	var have: int = 0
	var of: int = 1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func put(done: int, all: int) -> void:
		have = done
		of = maxi(all, 1)
		queue_redraw()

	func _draw() -> void:
		if of <= 5:
			for i in of:
				draw_texture_rect(RenderBox.texture("kratka"), Rect2(i * 25.0 - 1.0, 5, 27, 27), false)
				if i < have:
					draw_texture_rect(RenderBox.texture("ptaszek"), Rect2(i * 25.0, -3, 37, 33), false)
			return
		draw_style_box(TapeBar._groove(), Rect2(2, 7, size.x - 14.0, 18))
		if have <= 0:
			return
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(6)
		box.bg_color = Color("4b9c46")
		draw_style_box(box, Rect2(5, 10, maxf((size.x - 20.0) * have / of, 10.0), 12))


## Pieczątka obok kwoty: DONE albo FAILED.
class Stamp extends Control:
	const FONT: int = 27
	var good: bool = true

	func _init() -> void:
		custom_minimum_size = Vector2(120, 50)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var font: Font = UITheme.print_font()
		var word: String = "DONE" if good else "FAILED"
		var color := Color("23913a") if good else Color("cf2f1e")
		var w: float = font.get_string_size(Lang.t(word), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x
		draw_set_transform(size * 0.5, deg_to_rad(-7.0))
		var r := Rect2(-w * 0.5 - 9.0, -18, w + 18.0, 36)
		draw_rect(r, Color(1.0, 0.97, 0.9, 0.82))
		draw_rect(r, color, false, 3.0)
		draw_rect(r.grow(-4.0), Color(color, 0.8), false, 1.2)
		draw_string(font, Vector2(-w * 0.5, 9.5), Lang.t(word), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, color)
		draw_set_transform(Vector2.ZERO)
