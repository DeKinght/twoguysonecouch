class_name HudEvening
extends CanvasLayer
## HUD wieczoru w kasynie (CasinoEvening): „X stawia 100 zł!” z odliczaniem, wyzwania na dziś, komunikaty i kartka z podsumowaniem.

const SAY_TIME: float = 4.0
const CARD_TIME: float = 10.0

var evening: CasinoEvening

var _hold: PanelContainer
var _hold_who: Label
var _hold_do: Label
var _bar: ProgressBar
var _dares: PanelContainer
var _dare_rows: VBoxContainer
var _note: PanelContainer
var _note_big: Label
var _note_small: Label
var _note_t: float = 0.0
var _card: PanelContainer
var _card_box: VBoxContainer
var _card_t: float = 0.0
var _late: Label


func _ready() -> void:
	layer = 4
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.hud_theme()
	add_child(root)

	_hold = _panel(root, Color("b8322f"))
	var box: VBoxContainer = _column(_hold, 6)
	_hold_who = _label(box, 40, Color.WHITE, true)
	_hold_do = _label(box, 24, UITheme.HUD_YELLOW, true)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = CasinoEvening.HOLD
	_bar.custom_minimum_size = Vector2(360, 16)
	_bar.add_theme_stylebox_override("background", _flat(Color(0, 0, 0, 0.35)))
	_bar.add_theme_stylebox_override("fill", _flat(UITheme.HUD_YELLOW))
	box.add_child(_bar)

	_dares = _panel(root, Color("33254a"))
	_dare_rows = _column(_dares, 5)
	evening.dares_changed.connect(_fill_dares)
	evening.bank.changed.connect(_fill_dares)

	_note = _panel(root, Color("33254a"))
	box = _column(_note, 2)
	_note_big = _label(box, 32, UITheme.HUD_YELLOW, true)
	_note_small = _label(box, 21, Color.WHITE, true)

	_card = _panel(root, Color("33254a"))
	_card_box = _column(_card, 8)
	_late = _label(root, 30, UITheme.HUD_RED, true)
	_late.add_theme_color_override("font_outline_color", UITheme.INK)
	_late.add_theme_constant_override("outline_size", 12)
	_fill_dares()


func _panel(parent: Control, color: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", CartoonBox.make(color, 18, 3, 4.0, 20.0, 10.0))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.visible = false
	parent.add_child(p)
	return p


func _column(parent: Control, gap: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(v)
	return v


func _flat(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(8)
	return s


func _label(parent: Node, px: int, color: Color, center: bool = false) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", UITheme.hud_font(800))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func me() -> Player:
	return Net.get_player(multiplayer.get_unique_id())


## Jestem w kasynie albo tuż przed nim.
func near() -> bool:
	return me() != null and me().global_position.distance_to(evening.house.global_position) < 16.0


func say(big: String, small: String) -> void:
	if not near():
		return
	_note_big.text = big
	_note_small.text = small
	_note_t = SAY_TIME


func _fill_dares() -> void:
	for c: Node in _dare_rows.get_children():
		_dare_rows.remove_child(c)
		c.queue_free()
	_label(_dare_rows, 19, Color("b9b2c8")).text = "WYZWANIA NA DZIŚ   +%s zł" % evening.money(evening.dare_pay())
	for d: Array in evening.today:
		var info: Dictionary = CasinoEvening.DARES[d[0]]
		var l: Label = _label(_dare_rows, 20, UITheme.HUD_GREEN if d[2] else Color.WHITE)
		l.text = "%s %s%s" % ["✓" if d[2] else "•", info["text"], "" if int(info["goal"]) == 1 or d[2] else "  %d/%d" % [d[1], info["goal"]]]


func summary(total: int, rows: Array) -> void:
	if not near():
		return
	for c: Node in _card_box.get_children():
		_card_box.remove_child(c)
		c.queue_free()
	_label(_card_box, 24, Color("b9b2c8"), true).text = "ZŁOTA KANAPA, PODSUMOWANIE"
	_label(_card_box, 46, UITheme.HUD_GREEN if total >= 0 else UITheme.HUD_RED, true).text = "%s%s zł" % ["+" if total > 0 else "", evening.money(total)]
	for r: Array in rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 22)
		_card_box.add_child(line)
		var a: Label = _label(line, 22, UITheme.HUD_YELLOW)
		a.text = r[0]
		a.custom_minimum_size.x = 220
		var b: Label = _label(line, 22, Color.WHITE)
		b.text = r[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(line, 22, Color("e6e0f0")).text = r[2]
	_card_t = CARD_TIME


## Kto stawia i czy mogę go złapać: najpierw kumpel, dopiero potem ja sam.
func _show_hold() -> void:
	var mine: int = multiplayer.get_unique_id()
	var who: int = 0
	for peer: int in evening.holds:
		if who == 0 or who == mine:
			who = peer
	_hold.visible = who != 0 and near()
	if not _hold.visible:
		return
	var h: Dictionary = evening.holds[who]
	var what: String = "WSZYSTKO: %s zł" % evening.money(h["amount"]) if h["kind"] == CasinoCatalog.ALL_IN else ("mebel za %s zł" % evening.money(h["amount"]) if h["kind"] == CasinoCatalog.ITEM else "%s zł" % evening.money(h["amount"]))
	_hold_who.text = ("Stawiasz %s" if who == mine else Net.get_player_name(who).left(14) + " stawia %s!") % what
	_hold_do.text = "Kumpel może cię jeszcze odciągnąć" if who == mine else ("Podbiegnij i odciągnij: [%s]" % Settings.event_text("interact") if me().minigame == null else "Ktoś go odciągnie?")
	_bar.value = h["t"]


func _process(delta: float) -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	_show_hold()
	_place(_hold, Vector2((size.x - _hold.size.x) * 0.5, size.y * 0.17))
	var here: bool = me() != null and CasinoHouse.INSIDE.has_point(evening.house.to_local(me().global_position))
	_dares.visible = here and me().minigame == null and not evening.bank.closed and _card_t <= 0.0 and evening.bank.limit > 0
	_place(_dares, Vector2(size.x - _dares.size.x - 28.0, 150.0))
	_note_t = maxf(_note_t - delta, 0.0)
	_note.visible = _note_t > 0.0 and not _hold.visible
	_note.modulate.a = clampf(_note_t * 2.5, 0.0, 1.0)
	_place(_note, Vector2((size.x - _note.size.x) * 0.5, size.y * 0.17))
	_card_t = maxf(_card_t - delta, 0.0)
	_card.visible = _card_t > 0.0
	_card.modulate.a = clampf(_card_t * 2.0, 0.0, 1.0)
	_place(_card, Vector2((size.x - _card.size.x) * 0.5, size.y * 0.42))
	_late.visible = evening.evict_t >= 0.0
	if _late.visible:
		_late.text = "Ochroniarz wyprosi cię za %d s. Zabierz swoje graty!" % ceili(evening.evict_t)
		_place(_late, Vector2((size.x - _late.size.x) * 0.5, 134.0))


func _place(c: Control, at: Vector2) -> void:
	if c.visible:
		c.reset_size()
		c.position = at
