class_name HudCasino
extends CanvasLayer
## Kasyno w mieście: stoper i pula na papierowej karcie, gdy jestem w środku (CasinoDesk). Do tego duża naklejka na koniec wieczoru.

const LOW := Color("c93a26")            ## ostatnia minuta

var desk: CasinoDesk

var _panel: PanelContainer
var _clock: Label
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
	_picture(row, "stoper")
	_clock = _label(row, 36)
	_picture(row, "zetony")
	_pool = _label(row, 25)
	_big = sticker(root, 66, CasinoHud.GOLD)
	_small = sticker(root, 27, Color("fff6e2"))


func _picture(parent: Control, id: String) -> void:
	var t := TextureRect.new()
	t.texture = RenderBox.texture(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(58, 58)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)


static func _label(parent: Node, px: int) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", UITheme.app_font(800, -3))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", UITheme.MENU_INK)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## Metka z jednym napisem (pierwsze dziecko to Label).
static func sticker(parent: Node, px: int, tint: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", RenderBox.make("etykieta", tint, px * 0.5, px * 0.08))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	_label(p, px)
	p.visible = false
	return p


func shout(big: String, small: String) -> void:
	(_big.get_child(0) as Label).text = big
	(_small.get_child(0) as Label).text = small
	_shout_t = 6.0


func _process(delta: float) -> void:
	var me: Player = Net.get_player(multiplayer.get_unique_id())
	var inside: bool = me != null and desk._inside(me)
	_panel.visible = inside
	var view: Vector2 = get_viewport().get_visible_rect().size
	if inside:
		var s: int = ceili(desk.left)
		_clock.text = "KONIEC" if desk.over() else "%d:%02d" % [s / 60, s % 60]
		_clock.add_theme_color_override("font_color", LOW if desk.left < 60.0 and (s % 2 == 0 or desk.over()) else UITheme.MENU_INK)
		_clock.modulate.a = 1.0 if desk.ticking or desk.over() else 0.55
		_pool.text = "%s zł" % CasinoCatalog.money(desk.bank.pool) if desk.bank.pool > 0 else ("do jutra" if desk.over() else "żetony w kasie")
		_panel.reset_size()
		_panel.position = Vector2((view.x - _panel.size.x) * 0.5, 74.0 if me.minigame == null else 12.0)
	_shout_t = maxf(_shout_t - delta, 0.0)
	for p: PanelContainer in [_big, _small]:
		p.visible = _shout_t > 0.0
		if p.visible:
			p.reset_size()
			p.pivot_offset = p.size * 0.5
			p.rotation_degrees = -2.5 if p == _big else 1.0
			p.modulate.a = clampf(_shout_t * 1.5, 0.0, 1.0)
			p.position = Vector2((view.x - p.size.x) * 0.5, view.y * 0.25 + (112.0 if p == _small else 0.0))
