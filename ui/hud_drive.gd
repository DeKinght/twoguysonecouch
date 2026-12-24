class_name HudDrive
extends Control
## Seria za styl jazdy (DriveStyle): u góry na środku rosną punkty z mnożnikiem, pod nimi lecą ostatnie
## numery, a pasek pokazuje, ile zostało do wypłaty. Dzwon rozbija całość na czerwono.

const COLORS: Array[Color] = [Color("ffffff"), Color("ffe066"), Color("ffb03a"), Color("ff7ac8"), Color("ff5a3c")]
const LINE_TIME: float = 2.2

var _watch: DriveStyle = null
var _lines: Array = []            ## [napis, punkty, wiek]
var _shown: float = 0.0           ## pokazywane punkty (dobiegają do prawdziwych)
var _alpha: float = 0.0
var _punch: float = 0.0
var _end: Dictionary = {}         ## {text, color, t}: wynik serii po wypłacie albo dzwonie
var _sound: AudioStreamPlayer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sound = AudioStreamPlayer.new()
	_sound.stream = SummaryScreen._make_pyk()
	_sound.volume_db = -8.0
	_sound.max_polyphony = 3
	add_child(_sound)


func _process(delta: float) -> void:
	var now := DriveStyle.of(get_tree())
	if now != _watch:
		_watch = now
		if now != null:
			now.scored.connect(_on_scored)
			now.banked.connect(_on_banked)
			now.broken.connect(_on_broken)
	var live: bool = is_instance_valid(_watch) and _watch.hits > 0
	_alpha = move_toward(_alpha, 1.0 if live else 0.0, delta * (8.0 if live else 3.0))
	_punch = move_toward(_punch, 0.0, delta * 4.0)
	if live:
		_shown = lerpf(_shown, _watch.points, 1.0 - exp(-delta * 12.0))
	for l: Array in _lines:
		l[2] += delta
	_lines = _lines.filter(func(l: Array) -> bool: return l[2] < LINE_TIME)
	if not _end.is_empty():
		_end["t"] += delta
		if _end["t"] > 1.8:
			_end = {}
	visible = _alpha > 0.0 or not _end.is_empty()
	if visible:
		queue_redraw()


func _on_scored(e: Dictionary) -> void:
	if _watch.hits <= 1:
		_shown = 0.0
		_lines.clear()
	_end = {}
	_lines.push_front([e["text"], e["points"], 0.0])
	if _lines.size() > 3:
		_lines.pop_back()
	_punch = 1.0
	_play(0.9 + 0.08 * mini(_watch.hits, 14))


func _on_banked(points: int, pay: int) -> void:
	_lines.clear()
	_alpha = 0.0
	_end = {"text": "+%d zł za jazdę" % pay if pay > 0 else "%d pkt" % points, "color": Color("8dff9a"), "t": 0.0}
	for k in 2:
		get_tree().create_timer(0.09 * k).timeout.connect(_play.bind(1.5 + 0.3 * k))


func _on_broken(points: int) -> void:
	_lines.clear()
	_alpha = 0.0
	_end = {"text": "Po serii... -%d pkt" % points, "color": Color("ff6b5a"), "t": 0.0}
	_play(0.45)


func _play(pitch: float) -> void:
	_sound.pitch_scale = pitch
	_sound.play()


func _draw() -> void:
	var c := Vector2(size.x * 0.5, 168.0)
	if not _end.is_empty():
		var t: float = _end["t"]
		var s: float = 1.0 + 0.5 * exp(-t * 9.0)
		_text(_end["text"], c + Vector2(0, -12.0 * t), roundi(42 * s), Color(_end["color"], clampf((1.8 - t) * 3.0, 0.0, 1.0)))
		return
	var level: int = clampi(_watch.hits - 1, 0, 12) / 3 if is_instance_valid(_watch) else 0
	var color: Color = COLORS[mini(level, COLORS.size() - 1)]
	var mult: float = _watch.mult() if is_instance_valid(_watch) else 1.0
	_text("%d  x%s" % [roundi(_shown), String.num(mult, 2)], c, roundi(44 + 14 * _punch), Color(color, _alpha))
	var left: float = _watch.left / DriveStyle.HOLD if is_instance_valid(_watch) else 0.0
	draw_rect(Rect2(c.x - 103.0, c.y + 13.0, 206.0, 13.0), Color(UITheme.INK, _alpha))
	draw_rect(Rect2(c.x - 100.0, c.y + 16.0, 200.0 * clampf(left, 0.0, 1.0), 7.0), Color(color, _alpha))
	for i in _lines.size():
		var l: Array = _lines[i]
		var fade: float = clampf((LINE_TIME - float(l[2])) * 2.5, 0.0, 1.0) * _alpha
		_text("%s  +%d" % [l[0], l[1]], c + Vector2(0, 58.0 + 32.0 * i), 27 if i == 0 else 22, Color(1, 1, 1, fade))


func _text(text: String, at: Vector2, fs: int, color: Color) -> void:
	var font: Font = UITheme.hud_font(800)
	var x: float = at.x - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5
	draw_string_outline(font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, Color(UITheme.INK, color.a))
	draw_string(font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
