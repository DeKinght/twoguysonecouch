class_name HudStunts
extends Control
## Numery na ekranie (StuntWatch): napis z kwotą, który wyskakuje pod celownikiem, pasek combo i kartka
## z zakładami szefa po lewej. Kartka pokazuje się na początku zlecenia, przy notesie (Tab) i po zaliczeniu.

const CARD_SECONDS: float = 14.0
const CARD_PEEK: float = 5.0
const COLORS: Array[Color] = [Color("ffffff"), Color("ffe066"), Color("ffb03a"), Color("ff7ac8"), Color("ff5a3c")]

var notebook: Notebook
var guide: Control            ## przewodnik (HudGuide) - kartka zakładów staje pod nim

var _watch: StuntWatch = null
var _pops: Array[Label] = []
var _combo: ComboBar
var _card: BossNote
var _rows: VBoxContainer
var _card_left: float = 0.0
var _slide: float = 0.0
var _shown_rows: String = ""
var _sound: AudioStreamPlayer
var _refresh: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo = ComboBar.new()
	add_child(_combo)
	_card = BossNote.new("Zakłady szefa")
	_card.width = 426.0
	add_child(_card)
	_rows = _card.body
	_card.visible = false
	_sound = AudioStreamPlayer.new()
	_sound.stream = SummaryScreen._make_pyk()
	_sound.volume_db = -6.0
	_sound.max_polyphony = 3
	add_child(_sound)


func _process(delta: float) -> void:
	var now := StuntWatch.of(get_tree())
	if now != _watch:
		_watch = now
		_shown_rows = ""
		if _watch != null:
			_watch.stunt.connect(_on_stunt)
			_watch.combo_broken.connect(_on_broken)
			_watch.dare_done.connect(_on_dare)
			_card_left = CARD_SECONDS
	var live: bool = is_instance_valid(_watch)
	_combo.mult = _watch.mult() if live and _watch.combo >= 2 else 0.0
	_combo.left = _watch.combo_left / StuntWatch.COMBO_TIME if live else 0.0
	_combo.position = Vector2(size.x * 0.5, size.y * 0.5 + 118.0)
	_card_left = maxf(_card_left - delta, 0.0)
	var want: bool = live and not _watch.dares.is_empty() and (_card_left > 0.0 or (notebook != null and notebook.is_open()))
	_slide = move_toward(_slide, 1.0 if want else 0.0, delta * 4.0)
	_card.visible = _slide > 0.001 and live
	if _card.visible:
		_refresh -= delta
		if _refresh <= 0.0:
			_refresh = 0.25
			_fill_card()
		var spot := Vector2(28.0, size.y * 0.5)
		if guide != null and guide.visible:          # pierwsze zlecenie: pod przewodnikiem, a przy otwartym notesie obok notesu
			spot.y = guide.position.y + guide.size.y + 34.0
			if notebook != null and notebook.is_open():
				spot = Vector2(notebook.right() + 34.0, 60.0)
		_card.position = Vector2(lerpf(-_card.size.x - 40.0, spot.x, ease(_slide, 0.35)), minf(spot.y, size.y - _card.size.y - 20.0))


func _fill_card() -> void:
	var key: String = ""
	for id: String in _watch.dares:
		key += "%s%s%s|" % [id, _watch.is_done(id), _watch.progress(id)]
	if key == _shown_rows:
		return
	_shown_rows = key
	for c: Node in _rows.get_children():
		c.free()
	var pay: int = 0
	var session := _watch.get_parent() as JobSession
	if session != null:
		pay = roundi(JobCatalog.perfect_pay(session.job) * DareCatalog.PAY / 10.0) * 10
	var won: int = 0
	for id: String in _watch.dares:
		var ok: bool = _watch.is_done(id)
		won += 1 if ok else 0
		_row(id, ok)
	for c: Node in _card.side.get_children():
		c.free()
	var score: Label = _card.text("%d z %d" % [won, _watch.dares.size()], 19, BossNote.SOFT, _card.side)
	score.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Kwoty raz, na dole - każdy zakład płaci tyle samo.
	var all: bool = won == _watch.dares.size()
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	_rows.add_child(foot)
	_card.text("Każdy", 19, BossNote.SOFT, foot)
	foot.add_child(BossNote.chip("+%d zł" % pay, UITheme.HUD_YELLOW, 19))
	var l: Label = _card.text("Komplet", 19, BossNote.DONE if all else BossNote.SOFT, foot)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot.add_child(BossNote.chip("+%d zł" % (roundi(pay * DareCatalog.ALL_PAY / DareCatalog.PAY / 10.0) * 10), UITheme.HUD_GREEN if all else UITheme.HUD_YELLOW, 19))
	UITheme.ignore_mouse(_card)
	_card.reset_size()


## Jeden zakład: kratka, treść i ile już jest. To, co sprawdza się dopiero przy rozliczeniu, ma dopisek.
func _row(id: String, ok: bool) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 36.0
	row.add_theme_constant_override("separation", 12)
	_rows.add_child(row)
	row.add_child(BossNote.Check.new(ok))
	var d: Dictionary = DareCatalog.info(id)
	var l: Label = _card.text(d["text"], 21, BossNote.DONE if ok else UITheme.INK, row)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var goal: int = int(d.get("goal", 1))
	var note: String = ""
	if d.has("check") and not ok:
		note = "na koniec"
	elif goal > 1 and not ok:
		note = "%d z %d" % [mini(int(_watch.counts.get(d["stat"], 0)), goal), goal]
	if note != "":
		var n: Label = _card.text(note, 18, BossNote.SOFT, row, 600)
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_card.rule()


func _on_stunt(e: Dictionary) -> void:
	var level: int = clampi(roundi((float(e["mult"]) - 1.0) / StuntWatch.COMBO_STEP), 0, COLORS.size() - 1)
	var who: String = "" if e["peer"] == multiplayer.get_unique_id() else "%s: " % Ledger.display_name(e["peer"])
	var pay: String = "  +%d zł" % e["pay"] if e["pay"] > 0 else ""
	_pop("%s%s%s" % [who, e["text"], pay], COLORS[level], 34 + level * 4)
	_play(1.0 + level * 0.14)


func _on_broken(mult: float) -> void:
	if mult > 1.0:
		_pop("Po combo...", Color("c9ced6"), 28)
		_play(0.5)


func _on_dare(id: String) -> void:
	_pop("ZAKŁAD WYGRANY!", Color("8dff9a"), 44)
	_card_left = CARD_PEEK
	_shown_rows = ""
	for k: int in 3:
		get_tree().create_timer(0.12 * k).timeout.connect(_play.bind(1.2 + 0.25 * k))


func _play(pitch: float) -> void:
	_sound.pitch_scale = pitch
	_sound.play()


## Napis wyskakuje, wisi chwilę i odpływa; starsze przesuwają się w dół.
func _pop(text: String, color: Color, font_size: int) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", UITheme.INK)
	label.add_theme_constant_override("outline_size", 12)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.reset_size()
	label.pivot_offset = label.size * 0.5
	var at := Vector2(size.x * 0.5 - label.size.x * 0.5, size.y * 0.5 + 140.0)
	label.position = at
	label.rotation_degrees = randf_range(-3.0, 3.0)
	label.scale = Vector2(0.2, 0.2)
	_pops = _pops.filter(func(l: Variant) -> bool: return is_instance_valid(l))
	for old: Label in _pops:
		old.create_tween().tween_property(old, "position:y", old.position.y + 44.0, 0.15)
	_pops.append(label)
	if _pops.size() > 3:
		_pops.pop_front().queue_free()
	var tw := label.create_tween()
	tw.tween_property(label, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.3)
	tw.tween_property(label, "modulate:a", 0.0, 0.35)
	tw.tween_callback(label.queue_free)


## "x2" z paskiem, który ucieka: tyle czasu na następny numer.
class ComboBar extends Control:
	var mult: float = 0.0
	var left: float = 0.0
	var _seen: float = 0.0
	var _punch: float = 0.0

	func _process(delta: float) -> void:
		if mult != _seen:
			_punch = 1.0 if mult > _seen else 0.0
			_seen = mult
		_punch = move_toward(_punch, 0.0, delta * 3.0)
		visible = mult > 0.0
		if visible:
			queue_redraw()

	func _draw() -> void:
		var font: Font = UITheme.hud_font(800)
		var level: int = clampi(roundi((mult - 1.0) / StuntWatch.COMBO_STEP), 0, HudStunts.COLORS.size() - 1)
		var color: Color = HudStunts.COLORS[level]
		var fs: int = int(26 + 12 * _punch)
		var text: String = "COMBO x%s" % String.num(mult, 1)
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string_outline(font, Vector2(-w * 0.5, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, UITheme.INK)
		draw_string(font, Vector2(-w * 0.5, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
		draw_rect(Rect2(-73.0, 6.0, 146.0, 12.0), UITheme.INK)
		draw_rect(Rect2(-70.0, 9.0, 140.0 * clampf(left, 0.0, 1.0), 6.0), color)
