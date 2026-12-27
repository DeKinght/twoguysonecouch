class_name HudCasino
extends CanvasLayer
## Kasyno w mieście: zegar i pula, gdy jestem w środku (CasinoDesk). Do tego duży napis na koniec wieczoru.

var desk: CasinoDesk

var _panel: PanelContainer
var _clock: Label
var _pool: Label
var _big: Label
var _small: Label
var _shout_t: float = 0.0


func _ready() -> void:
	layer = 3
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.hud_theme()
	add_child(root)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", CartoonBox.make(Color("33254a"), 16, 3, 4.0, 16.0, 6.0))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_panel.add_child(row)
	_clock = _label(row, 30, UITheme.HUD_YELLOW)
	_pool = _label(row, 22, Color.WHITE)
	_big = _label(root, 64, UITheme.HUD_YELLOW)
	_small = _label(root, 28, Color.WHITE)
	for l: Label in [_big, _small]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", UITheme.INK)
		l.add_theme_constant_override("outline_size", 16)
		l.modulate.a = 0.0


func _label(parent: Node, px: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", UITheme.hud_font(800))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func shout(big: String, small: String) -> void:
	_big.text = big
	_small.text = small
	_shout_t = 6.0


func _process(delta: float) -> void:
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	var inside: bool = me != null and desk._inside(me)
	_panel.visible = inside
	var h: float = get_viewport().get_visible_rect().size.y
	if inside:
		var s: int = ceili(desk.left)
		_clock.text = "KONIEC" if desk.over() else "%d:%02d" % [s / 60, s % 60]
		_clock.add_theme_color_override("font_color", UITheme.HUD_RED if desk.left < 60.0 and (s % 2 == 0 or desk.over()) else UITheme.HUD_YELLOW)
		_clock.modulate.a = 1.0 if desk.ticking or desk.over() else 0.6
		_pool.text = "%s zł w żetonach" % CasinoCatalog.money(desk.bank.pool) if desk.bank.pool > 0 else ("do jutra" if desk.over() else "żetony w kasie")
		_panel.reset_size()
		_panel.position = Vector2((get_viewport().get_visible_rect().size.x - _panel.size.x) * 0.5, 78.0 if me.minigame == null else 12.0)
	_shout_t = maxf(_shout_t - delta, 0.0)
	var a: float = clampf(_shout_t, 0.0, 1.0)
	_big.modulate.a = a
	_small.modulate.a = a
	var w: float = get_viewport().get_visible_rect().size.x
	for l: Label in [_big, _small]:
		l.reset_size()
		l.position = Vector2((w - l.size.x) * 0.5, h * 0.26 + (78.0 if l == _small else 0.0))
