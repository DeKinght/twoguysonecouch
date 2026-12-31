class_name CrewBadge
extends Button
## Identyfikator członka ekipy w lobby: pasek w kolorze gracza, zdjęcie, imię i stanowisko. Puste miejsce ma przerywany obrys,
## a po kliknięciu zaprasza znajomych (gdy jest lobby Steama).

const INK := Color("2b1a10")
const SIZE := Vector2(214, 268)

var peer_id: int = 0                 ## 0 = wolne miejsce
var can_invite: bool = false
var _talk: Control                   ## mikrofon na zdjęciu, gdy ktoś mówi
var _on: float = 0.0
var _level: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	custom_minimum_size = SIZE
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	if peer_id == 0:
		disabled = not can_invite
		if can_invite:
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			pressed.connect(func() -> void: Net.invite_friends())
			UITheme.juice(self)
		return
	disabled = true                  # tylko do oglądania
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := WorkerPortrait.new()
	face.peer_id = peer_id
	face.custom_minimum_size = Vector2(134, 134)
	face.position = Vector2((SIZE.x - 134.0) * 0.5, 50.0)
	face.size = Vector2(134, 134)
	add_child(face)
	_talk = Control.new()
	_talk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_talk.draw.connect(_draw_talk)
	add_child(_talk)


## Kto teraz mówi (Voice), a przy sobie także wyciszony mikrofon.
func _process(delta: float) -> void:
	if _talk == null:
		return
	_time += delta
	var level: float = Voice.level_of(peer_id)
	_on = move_toward(_on, 1.0 if level > 0.02 else 0.0, delta * (9.0 if level > 0.02 else 3.0))
	_level = lerpf(_level, level, 1.0 - exp(-18.0 * delta))
	_talk.queue_redraw()


func _draw_talk() -> void:
	var off: bool = peer_id == multiplayer.get_unique_id() and Voice.is_live() and Voice.muted
	if _on > 0.0 or off:
		HudVoice.paint(_talk, Vector2(SIZE.x - 38.0, 170.0), 50.0, _on, _level, _time, off)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, SIZE - Vector2(0, 6))
	if peer_id == 0:
		_empty(r)
		return
	var card: Texture2D = RenderBox.texture("identyfikator")
	draw_texture_rect(card, Rect2(-16, -16, SIZE.x + 32.0, SIZE.y + 32.0 - 1.0), false)
	# Pasek w kolorze gracza: ten sam kawałek plastiku, tylko zabarwiony.
	draw_texture_rect_region(card, Rect2(0, 0, SIZE.x, 40), Rect2(32, 32, SIZE.x * 2.0, 80), UITheme.player_color(peer_id).lerp(Color("8a7a70"), 0.18))
	draw_line(Vector2(1, 40.5), Vector2(SIZE.x - 1.0, 40.5), Color(0.15, 0.1, 0.08, 0.35), 1.5)
	var bold: Font = UITheme.app_font(800, 0)
	var who: String = Net.get_player_name(peer_id)
	var fs: int = 27
	while fs > 15 and bold.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > SIZE.x - 24.0:
		fs -= 1
	draw_string(bold, Vector2(12, 213), who, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x - 24.0, fs, INK)
	draw_string(UITheme.app_font(700, 0), Vector2(12, 240), Lang.t("crew boss" if peer_id == 1 else "mover"), HORIZONTAL_ALIGNMENT_CENTER, SIZE.x - 24.0, 18, Color("b3541e") if peer_id == 1 else Color("7d6753"))


func _empty(r: Rect2) -> void:
	var lit: bool = is_hovered() and not disabled
	draw_style_box(RenderBox.make("rowek", Color("ffeec6") if lit else Color("f1e4c6")), r)
	var pts: PackedVector2Array = WorkerPortrait._rounded(r.grow(-12.0), 10.0)
	pts.append(pts[0])
	var gone: float = 0.0
	for i in pts.size() - 1:                                         # przerywany obrys
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var long: float = a.distance_to(b)
		var at: float = 0.0
		while at < long:
			var part: float = minf(9.0 - fposmod(gone, 9.0), long - at)
			if int(gone / 9.0) % 2 == 0:
				draw_line(a.lerp(b, at / long), a.lerp(b, (at + part) / long), Color("b39a72"), 2.5, true)
			at += part + 0.001
			gone += part + 0.001
	var c := Vector2(SIZE.x * 0.5, 108.0)
	for v: Vector2 in [Vector2(20, 0), Vector2(0, 20)]:
		draw_line(c - v, c + v, Color("b39a72"), 7.0, true)
	draw_string(UITheme.app_font(800, 0), Vector2(8, 186), Lang.t("Open Spot"), HORIZONTAL_ALIGNMENT_CENTER, SIZE.x - 16.0, 22, Color("7d6753"))
	draw_string(UITheme.app_font(600, 0), Vector2(8, 212), Lang.t("invite a buddy" if can_invite else "waiting for a buddy"), HORIZONTAL_ALIGNMENT_CENTER, SIZE.x - 16.0, 18, Color("7d6753"))

