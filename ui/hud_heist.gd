class_name HudHeist
extends Control
## Pasek włamania u góry ekranu, pod kompasem (HeistSession): czujność domowników, co właśnie hałasowało, ile zostało do świtu
## i łup, a pod nim świadkowie z ulicy i po telefonie odliczanie policji. Wysokość ustawia HUD.

const CREAM := Color("fff6e2")
const NIGHT := Color(0.13, 0.13, 0.24, 0.94)
const GREEN := Color(0.42, 0.86, 0.46)
const YELLOW := Color(1.0, 0.80, 0.26)
const RED := Color(1.0, 0.34, 0.27)
const W: float = 850.0
const PILL: float = 40.0
const H: float = 92.0

var player: Player
var _font: Font
var _level: float = 0.0
var _t: float = 0.0
var _beat: AudioStreamPlayer
var _beat_t: float = 0.0
var _pills: int = 0
var _notice: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -W * 0.5
	offset_right = W * 0.5
	place(80.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_font = UITheme.app_font(800, 0)
	_beat = AudioStreamPlayer.new()
	if ResourceLoader.exists("res://assets/audio/wlamanie/serce.wav"):
		_beat.stream = load("res://assets/audio/wlamanie/serce.wav")
	_beat.volume_db = -10.0
	add_child(_beat)


## HUD: pasek zaczyna się na tej wysokości.
func place(top: float) -> void:
	offset_top = top
	offset_bottom = top + H


## Dokąd sięga z tabliczkami (powiadomienia lecą niżej).
func bottom() -> float:
	return offset_top + H + _pills * (PILL + 8.0) + (24.0 if _notice else 0.0)


func _process(delta: float) -> void:
	var h: HeistSession = HeistSession.live
	visible = h != null and h.is_inside_tree() and not h.owners.is_empty()
	if not visible:
		return
	_t += delta
	_level = lerpf(_level, h.alert, 1.0 - exp(-6.0 * delta))
	_beat_t -= delta
	if _level > 0.55 and _beat_t <= 0.0 and _beat.stream != null and player != null and h.house.global_position.distance_to(player.global_position) < 30.0:
		_beat_t = lerpf(1.0, 0.42, _level)
		_beat.play()
	queue_redraw()


## [ikona, tekst, kolor] tego domownika, który jest najbliżej pobudki.
func _mood(h: HeistSession) -> Array:
	var best: HomeOwner = h.owners[0]
	for o: HomeOwner in h.owners:
		if _rank(o.state) > _rank(best.state):
			best = o
	var n: String = String(best.info["name"])
	match best.state:
		HomeOwner.SLEEP, HomeOwner.WAIT:
			return ["zzz", "%s śpi" % n if h.owners.size() == 1 else "Wszyscy śpią", GREEN]
		HomeOwner.STIR:
			return ["zzz", "%s się wierci..." % n, YELLOW]
		HomeOwner.LOOK:
			return ["oko", "%s sprawdza, co to było!" % n, YELLOW]
		HomeOwner.PATROL:
			return ["oko", ("%s już wstał%s" % [n, "" if n == "On" else "a"]) if h.morning >= 0.0 else "%s robi obchód" % n, YELLOW]
		HomeOwner.BACK:
			return ["zzz", "%s wraca do łóżka" % n, GREEN]
		HomeOwner.ASK:
			return ["?", "%s chce wyjaśnień: %d s" % [n, ceili(best.timer)], RED]
		HomeOwner.CHASE:
			return ["!", "%s goni was z kapciem!" % n, RED]
		HomeOwner.CALL:
			return ["!", "Dzwoni na policję: %d s" % ceili(best.timer), RED]
	return ["zzz", "", GREEN]


static func _rank(s: int) -> int:
	return {HomeOwner.WAIT: 0, HomeOwner.SLEEP: 1, HomeOwner.BACK: 2, HomeOwner.PATROL: 2, HomeOwner.STIR: 3, HomeOwner.LOOK: 4, HomeOwner.CHASE: 5, HomeOwner.ASK: 6, HomeOwner.CALL: 7}.get(s, 0)


func _draw() -> void:
	var h: HeistSession = HeistSession.live
	if h == null:
		return
	var mood: Array = _mood(h)
	var c: Color = mood[2]
	var box := StyleBoxFlat.new()
	box.bg_color = NIGHT
	box.set_corner_radius_all(18)
	box.set_border_width_all(4)
	box.border_color = UITheme.INK.lerp(c, 0.35 + 0.35 * sin(_t * 9.0) if c == RED else 0.0)
	draw_style_box(box, Rect2(0, 0, W, H))
	# twarz: śpi / patrzy / krzyczy
	var at := Vector2(46, 46)
	draw_circle(at, 30.0, UITheme.INK)
	draw_circle(at, 26.0, c)
	match String(mood[0]):
		"zzz":
			for s: float in [-1.0, 1.0]:
				draw_arc(at + Vector2(10 * s, -4), 6.0, 0.2, PI - 0.2, 10, UITheme.INK, 3.5, true)
			draw_circle(at + Vector2(0, 11), 3.0 + 2.0 * (0.5 + 0.5 * sin(_t * 1.8)), UITheme.INK)
			for i in 3:
				var k: float = fmod(_t * 0.4 + i * 0.33, 1.0)
				draw_string(_font, at + Vector2(20 + k * 14, -14 - k * 22), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(12 + k * 10), Color(CREAM, sin(k * PI)))
		"oko":
			for s: float in [-1.0, 1.0]:
				draw_circle(at + Vector2(10 * s, -4), 7.0, Color.WHITE)
				draw_circle(at + Vector2(10 * s + 3.0 * sin(_t * 2.0), -4), 3.4, UITheme.INK)
			draw_line(at + Vector2(-7, 12), at + Vector2(7, 12), UITheme.INK, 3.5, true)
		_:
			for s: float in [-1.0, 1.0]:
				draw_circle(at + Vector2(10 * s, -4), 5.0, UITheme.INK)
				draw_line(at + Vector2(17 * s, -17), at + Vector2(4 * s, -11), UITheme.INK, 4.0, true)
			draw_circle(at + Vector2(0, 12), 7.0, UITheme.INK)
			_text(String(mood[0]), at + Vector2(29, -12), 34, RED, 8)
	_text(String(mood[1]), Vector2(92, 30), _fit(String(mood[1]), 21, 424.0), CREAM)
	# pasek czujności z progami
	var bar := Rect2(92, 40, 424, 18)
	draw_rect(bar.grow(3.0), UITheme.INK)
	draw_rect(bar, Color(0.27, 0.27, 0.42))
	var fill: Color = GREEN if _level < HomeOwner.STIR_AT else (YELLOW if _level < HomeOwner.WAKE_AT else RED)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(_level, 0.0, 1.0), bar.size.y)), fill)
	if h.noise_flash > 0.0:
		draw_rect(bar, Color(1, 1, 1, 0.55 * h.noise_flash))
	for m: float in [HomeOwner.STIR_AT, HomeOwner.WAKE_AT]:
		draw_line(bar.position + Vector2(bar.size.x * m, 0), bar.position + Vector2(bar.size.x * m, bar.size.y), UITheme.INK, 3.0)
	if h.noise_flash > 0.05:
		_text("♪ " + h.last_noise, Vector2(92, 80), 17, Color(CREAM, minf(1.0, h.noise_flash * 2.0)))
	elif h.phone_cut:
		_text("telefon odcięty", Vector2(92, 80), 16, GREEN)
	else:
		_text("[%s] latarka   [%s] po cichu" % [Settings.event_text("torch"), Settings.event_text("crouch")], Vector2(92, 80), 15, Color(CREAM, 0.6))
	# świt
	draw_line(Vector2(534, 14), Vector2(534, H - 14), Color(CREAM, 0.22), 2.0)
	_draw_dawn(h)
	# łup
	draw_line(Vector2(664, 14), Vector2(664, H - 14), Color(CREAM, 0.22), 2.0)
	_text("ŁUP", Vector2(680, 27), 14, Color(CREAM, 0.65))
	_text("%d zł" % h.haul_value, Vector2(680, 54), 25, YELLOW)
	var prize: String = String((h.job["prize"] as Dictionary)["name"]) if (h.job["prize"] as Dictionary).has("name") else ""
	_text(("✓ " if h.prize_in else "• ") + prize, Vector2(680, 78), _fit("• " + prize, 15, 156.0), GREEN if h.prize_in else CREAM)
	_pills = 0
	_notice = false
	if h.police != null and h.police.called:
		_pill("POLICJA ZA %d s" % ceili(h.police.left) if not h.police.arrived else "POLICJA NA MIEJSCU",
				Color(0.75, 0.12, 0.12) if fmod(_t, 0.6) < 0.3 else Color(0.12, 0.2, 0.7), Color.WHITE)
		var watch: String = h.police.watch.notice() if h.police.watch != null else ""
		if watch != "":
			_notice = true
			_text(watch, Vector2(W * 0.5 - _font.get_string_size(watch, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x * 0.5, H + PILL + 32), 18, YELLOW)
	elif h.street != null:
		var eye: Array = h.street.worst()
		if int(eye[0]) == HeistStreet.CALL:
			_pill("ŚWIADEK DZWONI: %d s" % ceili(eye[1]), Color(0.75, 0.12, 0.12), Color.WHITE)
		elif int(eye[0]) == HeistStreet.STARE:
			_pill("Przechodzień się gapi", NIGHT, YELLOW)


## Tabliczka pod paskiem.
func _pill(text: String, back: Color, color: Color) -> void:
	var w: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var r := Rect2(W * 0.5 - w * 0.5 - 24, H + 8 + _pills * (PILL + 8.0), w + 48, PILL)
	var box := StyleBoxFlat.new()
	box.bg_color = back
	box.set_corner_radius_all(18)
	box.set_border_width_all(4)
	box.border_color = UITheme.INK
	draw_style_box(box, r)
	_text(text, r.position + Vector2(24, 28), 22, color)
	_pills += 1


## Zegar: księżyc schodzi, słońce wstaje, pod spodem ile zostało.
func _draw_dawn(h: HeistSession) -> void:
	var at := Vector2(566, 36)
	var k: float = 1.0 if h.morning >= 0.0 else (1.0 - h.left / h.night if h.night > 0.0 else 0.0)
	var c: Color = CREAM
	if h.night > 0.0 and h.left < 120.0:
		c = YELLOW if h.left >= 30.0 else RED.lerp(YELLOW, 0.5 + 0.5 * sin(_t * 9.0))
	draw_circle(at, 18.0, UITheme.INK)
	draw_circle(at, 15.0, Color(0.20, 0.22, 0.42).lerp(Color(1.0, 0.62, 0.36), k * k))
	if h.morning >= 0.0:
		for i in 8:
			var way := Vector2.RIGHT.rotated(i * TAU / 8.0 + _t * 0.4)
			draw_line(at + way * 9.0, at + way * 13.0, YELLOW, 3.0, true)
		draw_circle(at, 7.0, YELLOW)
	else:
		draw_circle(at, 10.0, CREAM)
		draw_circle(at + Vector2(5, -3), 8.5, Color(0.20, 0.22, 0.42).lerp(Color(1.0, 0.62, 0.36), k * k))
	draw_arc(at, 20.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - k), 32, c, 3.5, true)
	_text("ŚWIT", Vector2(594, 42), 17, Color(CREAM, 0.65))
	var text: String = "JUŻ!" if h.morning >= 0.0 else HeistSession.clock(h.left if h.night > 0.0 else HeistCatalog.night_time(h.job) * HeistSession.CREW_TIME[clampi(Net.players.size(), 0, 3)])
	_text(text, Vector2(599 - _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x * 0.5, 80), 24, c if h.night > 0.0 else Color(c, 0.6))


func _text(s: String, at: Vector2, px: int, color: Color, outline: int = 6, width: float = -1.0) -> void:
	draw_string_outline(_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, width, px, outline, Color(UITheme.INK, color.a))
	draw_string(_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, width, px, color)


## Rozmiar czcionki, przy którym napis mieści się w szerokości.
func _fit(s: String, px: int, width: float) -> int:
	return mini(px, floori(px * width / maxf(1.0, _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)))
