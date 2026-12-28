class_name HudEvening
extends CanvasLayer
## HUD wieczoru w kasynie (CasinoEvening): „X stawia 100 zł!” z odliczaniem, wyzwania na dziś, komunikaty i kartka z podsumowaniem.
## Papier, metki i miarka z renderów, tak jak kartki szefa (BossNote).

const SAY_TIME: float = 4.0
const CARD_TIME: float = 10.0
const PAPER := Color("fff6e2")
const RED := Color("e2574c")
const GREEN := Color("8fd48a")

var evening: CasinoEvening

var _hold: PanelContainer
var _hold_who: Label
var _hold_do: KeyText
var _bar: TapeBar
var _dares: BossNote
var _dare_pay: PanelContainer
var _note: PanelContainer
var _note_big: PanelContainer
var _note_small: Label
var _note_t: float = 0.0
var _card: BossNote
var _card_t: float = 0.0
var _late: PanelContainer


func _ready() -> void:
	layer = 4
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.hud_theme()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(root)

	_hold = _paper(root)
	var box: VBoxContainer = _column(_hold, 8)
	var who: PanelContainer = RenderBox.tag(box, 40, RED)
	who.visible = true
	_hold_who = who.get_child(0)
	_hold_who.add_theme_color_override("font_color", Color("fff6ea"))
	_hold_do = KeyText.new()
	_hold_do.color = UITheme.MENU_INK
	_hold_do.font_size = 23
	_hold_do.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(_hold_do)
	_bar = TapeBar.new()
	_bar.custom_minimum_size.x = 440.0
	box.add_child(_bar)

	_dares = BossNote.new("Dares", "zetony")
	_dares.width = 372.0
	root.add_child(_dares)
	_dare_pay = BossNote.tag("", Color("f5b942"), 20)
	_dares.side.add_child(_dare_pay)
	evening.dares_changed.connect(_fill_dares)
	evening.bank.changed.connect(_fill_dares)

	_note = _paper(root)
	box = _column(_note, 6)
	_note_big = RenderBox.tag(box, 32, CasinoHud.GOLD)
	_note_big.visible = true
	_note_big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_note_small = RenderBox.words(box, 22)

	_card = BossNote.new("The Golden Couch", "zetony")
	_card.width = 500.0
	root.add_child(_card)
	_late = RenderBox.tag(root, 25, RED)
	(_late.get_child(0) as Label).add_theme_color_override("font_color", Color("fff6ea"))
	_fill_dares()


func _paper(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", RenderBox.make("karta", PAPER, 16.0, 14.0))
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


func me() -> Player:
	return Net.get_player(multiplayer.get_unique_id())


## Jestem w kasynie albo tuż przed nim.
func near() -> bool:
	return me() != null and me().global_position.distance_to(evening.house.global_position) < 16.0


func say(big: String, small: String) -> void:
	if not near():
		return
	(_note_big.get_child(0) as Label).text = big
	_note_small.text = small
	_note_t = SAY_TIME


func _clear(box: Node) -> void:
	for c: Node in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _row(note: BossNote, gap: int = 12) -> HBoxContainer:
	if note.body.get_child_count() > 0:
		note.rule()
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", gap)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.body.add_child(line)
	return line


func _fill_dares() -> void:
	_clear(_dares.body)
	(_dare_pay.get_child(0) as Label).text = "+$%s" % evening.money(evening.dare_pay())
	for d: Array in evening.today:
		var info: Dictionary = CasinoEvening.DARES[d[0]]
		var line: HBoxContainer = _row(_dares)
		var check := BossNote.Check.new(d[2])
		check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(check)
		var l: Label = _dares.text(BossNote.glue(info["text"]), 20, BossNote.DONE if d[2] else BossNote.INK, line)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if int(info["goal"]) > 1 and not d[2]:
			_dares.text("%d of %d" % [d[1], info["goal"]], 18, BossNote.SOFT, line)


func summary(total: int, rows: Array) -> void:
	if not near():
		return
	_clear(_card.side)
	_card.side.add_child(BossNote.tag("%s$%s" % ["+" if total > 0 else "", evening.money(total)], GREEN if total >= 0 else Color("f0857a"), 30))
	_clear(_card.body)
	for r: Array in rows:
		var line: HBoxContainer = _row(_card, 16)
		_card.text(r[0], 21, BossNote.INK, line, 800).custom_minimum_size.x = 196
		_card.text(String(r[1]).left(14), 21, Color("b04a1c"), line, 800).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_card.text(r[2], 19, BossNote.SOFT, line)
	_card_t = CARD_TIME


## Kto stawia i czy mogę go złapać: najpierw kumpel, dopiero potem ja sam.
func _show_hold() -> void:
	var mine: int = multiplayer.get_unique_id()
	var who: int = 0
	for peer: int in evening.holds:
		if who == 0 or who == mine:
			who = peer
	var fresh: bool = not _hold.visible
	_hold.visible = who != 0 and near()
	if not _hold.visible:
		return
	var h: Dictionary = evening.holds[who]
	if fresh:
		_bar._now = float(h["t"]) / CasinoEvening.HOLD
	var what: String = "EVERYTHING: $%s" % evening.money(h["amount"]) if h["kind"] == CasinoCatalog.ALL_IN else ("furniture for $%s" % evening.money(h["amount"]) if h["kind"] == CasinoCatalog.ITEM else "$%s" % evening.money(h["amount"]))
	_hold_who.text = ("You're betting %s" if who == mine else Net.get_player_name(who).left(14) + " is betting %s!") % what
	_hold_do.text = "A buddy can still pull you away" if who == mine else ("Run over and pull them away: [%s]" % Settings.event_text("interact") if me().minigame == null else "Will somebody pull them away?")
	_bar.part = float(h["t"]) / CasinoEvening.HOLD


func _process(delta: float) -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	_show_hold()
	_place(_hold, Vector2((size.x - _hold.size.x) * 0.5, size.y * 0.17))
	var here: bool = me() != null and CasinoHouse.INSIDE.has_point(evening.house.to_local(me().global_position))
	_dares.visible = here and me().minigame == null and not evening.bank.closed and _card_t <= 0.0 and evening.bank.limit > 0
	_place(_dares, Vector2(size.x - _dares.size.x - 30.0, 120.0))
	_note_t = maxf(_note_t - delta, 0.0)
	_note.visible = _note_t > 0.0 and not _hold.visible
	_note.modulate.a = clampf(_note_t * 2.5, 0.0, 1.0)
	_place(_note, Vector2((size.x - _note.size.x) * 0.5, size.y * 0.17))
	_card_t = maxf(_card_t - delta, 0.0)
	_card.visible = _card_t > 0.0
	_card.modulate.a = clampf(_card_t * 2.0, 0.0, 1.0)
	_place(_card, Vector2((size.x - _card.size.x) * 0.5, size.y * 0.44))
	_late.visible = evening.evict_t >= 0.0
	if _late.visible:
		var sec: int = ceili(evening.evict_t)
		(_late.get_child(0) as Label).text = ("The bouncer shows you out in %d s. Take your junk with you!" if evening.bank.closed else "Run! The bouncer throws you out in %d s") % sec
		_late.modulate = Color(1.35, 1.2, 1.1) if sec <= 5 and fposmod(evening.evict_t, 0.5) < 0.25 else Color.WHITE
	_place(_late, Vector2((size.x - _late.size.x) * 0.5, 152.0))


func _place(c: Control, at: Vector2) -> void:
	if c.visible:
		c.reset_size()
		c.position = at
