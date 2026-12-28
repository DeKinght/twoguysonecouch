class_name HudCasino
extends CanvasLayer
## Kasyno w mieście: pula na papierowej karcie, gdy jestem w środku (CasinoDesk). Do tego duża naklejka na koniec wieczoru.

var desk: CasinoDesk

var _panel: PanelContainer
var _pool: Label
var _big: PanelContainer
var _small: PanelContainer
var _shout_t: float = 0.0


func _ready() -> void:
	layer = 3
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.hud_theme()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(root)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", RenderBox.make("karta", Color("fff6e2"), 14.0, 3.0))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_panel.add_child(row)
	_picture(row, "zetony")
	_pool = RenderBox.words(row, 30)
	_big = RenderBox.tag(root, 66, CasinoHud.GOLD)
	_small = RenderBox.tag(root, 27, Color("fff6e2"))


func _picture(parent: Control, id: String) -> void:
	var t := TextureRect.new()
	t.texture = RenderBox.texture(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(58, 58)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)


func shout(big: String, small: String) -> void:
	(_big.get_child(0) as Label).text = big
	(_small.get_child(0) as Label).text = small
	_shout_t = 6.0


func _process(delta: float) -> void:
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	var inside: bool = me != null and desk._inside(me)
	_panel.visible = inside and not me.minigame is CasinoGame      # przy stole pulę pokazuje sama gra (CasinoHud)
	var view: Vector2 = get_viewport().get_visible_rect().size
	if _panel.visible:
		_pool.text = "$%s" % CasinoCatalog.money(desk.bank.pool) if desk.bank.pool > 0 else ("closed till tomorrow" if desk.over() else ("chips at the cashier" if desk.buy_ok() else "empty"))
		_panel.reset_size()
		_panel.position = Vector2((view.x - _panel.size.x) * 0.5, 74.0)
	_shout_t = maxf(_shout_t - delta, 0.0)
	for p: PanelContainer in [_big, _small]:
		p.visible = _shout_t > 0.0
		if p.visible:
			p.reset_size()
			p.pivot_offset = p.size * 0.5
			p.rotation_degrees = -2.5 if p == _big else 1.0
			p.modulate.a = clampf(_shout_t * 1.5, 0.0, 1.0)
			p.position = Vector2((view.x - p.size.x) * 0.5, view.y * 0.25 + (112.0 if p == _small else 0.0))
