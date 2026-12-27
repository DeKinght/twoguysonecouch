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
	_hint.color = Color.WHITE
	_bar.add_child(_hint)
	add_child(_bar)
	visible = false


## Pasek klawiszy: w kasynie papierowy, jak reszta jego HUD-u.
func _dress(paper: bool) -> void:
	if paper:
		_bar.add_theme_stylebox_override("panel", RenderBox.make("karta", Color("fff6e2"), 18.0, 5.0))
	else:
		_bar.remove_theme_stylebox_override("panel")
	_hint.text = ""
	_hint.paper = paper
	_hint.color = UITheme.MENU_INK if paper else Color.WHITE


func _process(_delta: float) -> void:
	var g: MiniGame = player.minigame if player != null and is_instance_valid(player.minigame) else null
	if g != _game:
		_game = g
		_dress(g is CasinoGame)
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
		_hint.text = g.hint()
		_bar.visible = _hint.text != ""
