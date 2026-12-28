class_name HudVoice
extends Control
## Własny mikrofon w lewym dolnym rogu: blady, gdy czeka, z falami, gdy ekipa cię słyszy, przekreślony, gdy wyciszony.
## Bez ekipy (sam w firmie) go nie ma. Na włamaniu kolor fal mówi, co słyszy domownik: zielone nic, żółte trochę, czerwone budzą.

const SIDE: float = 58.0
const CENTER := Vector2(46.0, 50.0)   ## od lewego dolnego rogu

var _show: float = 0.0
var _on: float = 0.0                  ## 0 czeka, 1 nadaje
var _level: float = 0.0
var _t: float = 0.0
var _key: KeyCap
var _wave: Color = CALM

const CALM := Color(1.0, 0.82, 0.36)
const HUSH := Color(0.50, 0.90, 0.52)
const YELL := Color(1.0, 0.30, 0.22)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key = KeyCap.make("", "voice")
	_key.scale = Vector2(0.8, 0.8)
	add_child(_key)
	visible = false


func _process(delta: float) -> void:
	_t += delta
	_show = move_toward(_show, 1.0 if Voice.is_live() else 0.0, delta * 5.0)
	visible = _show > 0.0
	if not visible:
		return
	_on = move_toward(_on, 1.0 if Voice.mic.talking else 0.0, delta * 9.0)
	_level = lerpf(_level, Voice.level_of(multiplayer.get_unique_id()), 1.0 - exp(-18.0 * delta))
	_wave = _wave.lerp(_danger(), 1.0 - exp(-8.0 * delta))
	_key.visible = Voice.muted or Settings.voice_mode == Voice.KEY and _on < 0.5
	_key.text = Settings.event_text("voice")
	_key.position = _at() + Vector2(SIDE * 0.5 + 2.0, -18.0)
	queue_redraw()


func _at() -> Vector2:
	return Vector2(CENTER.x - 100.0 * (1.0 - _show), size.y - CENTER.y)


func _draw() -> void:
	paint(self, _at(), SIDE, _on, _level, _t, Voice.muted and Settings.voice_mode == Voice.OPEN, _wave)


static func _danger() -> Color:
	if HeistSession.live == null:
		return CALM
	if Voice.effort <= HeistSession.WHISPER:
		return HUSH
	return CALM.lerp(YELL, clampf(Voice.effort / HeistSession.YELL, 0.0, 1.0))


## Mikrofon z falami; tak samo wygląda na HUD-zie i w lobby. on = 0..1 (nadaje), level = jak głośno.
static func paint(c: CanvasItem, at: Vector2, side: float, on: float, level: float, time: float, off: bool, wave: Color = CALM) -> void:
	for i in 3 if on > 0.0 else 0:
		var part: float = fposmod(time * 0.9 + i / 3.0, 1.0)
		var r: float = side * (0.36 + (0.28 + 0.42 * level) * part)
		c.draw_arc(at, r, 0.0, TAU, 40, Color(wave, (1.0 - part) * 0.85 * on), side * 0.055, true)
	var big: float = side * (1.0 + (0.08 + 0.14 * level) * on)
	c.draw_texture_rect(RenderBox.texture("mikrofon"), Rect2(at - Vector2.ONE * big * 0.5, Vector2.ONE * big), false,
			Color(0.62, 0.60, 0.66, 0.85) if off else Color(1, 1, 1, lerpf(0.55, 1.0, on)))
	if off:
		var d := Vector2(side, side) * 0.36
		c.draw_line(at - d, at + d, Color("fff6e2"), side * 0.17, true)
		c.draw_line(at - d, at + d, Color("d8402f"), side * 0.10, true)
