class_name HudMiniGame
extends Control
## Ekran minigierki (MiniGame.make_hud) i pasek jej klawiszy na dole. Reszta HUD-a na ten czas znika.

var player: Player

var _game: MiniGame
var _face: Control
var _bar: PanelContainer
var _hint: KeyText


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar = PanelContainer.new()
	_bar.theme_type_variation = "HelpPanel"
	_bar.anchor_left = 0.5
	_bar.anchor_right = 0.5
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	_bar.offset_top = -20
	_bar.offset_bottom = -20
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint = KeyText.new()
	_hint.color = UITheme.MENU_INK
	_bar.add_child(_hint)
	add_child(_bar)
	visible = false


func _process(_delta: float) -> void:
	var g: MiniGame = player.minigame if player != null and is_instance_valid(player.minigame) else null
	if g != _game:
		_game = g
		if _face != null:
			_face.queue_free()
			_face = null
		if g != null:
			_face = g.make_hud()
			if _face != null:
				add_child(_face)
				move_child(_face, 0)
				_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = g != null and not Settings.menu_open
	if g != null:
		_hint.text = g.hint() if Couch.pad().active else g.hint().replace("[E]", "[%s]" % Settings.event_text("interact"))      # przy padzie klawisze zamienia KeyCap
		_bar.visible = _hint.text != ""
