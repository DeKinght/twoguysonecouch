extends CanvasLayer
## HUD w grze (styl plasteliny): celownik, podpowiedź, straty, pasek zlecenia, skróty klawiszy,
## notes (Tab). Dodaje też menu pauzy (Esc). Istnieje tylko dla lokalnego gracza.
##
## Wygląd: UITheme.hud_theme() - panele i klawisze z plasteliny, ikony z assets/ui/hud.
## Ruch: elementy wskakują z odbiciem, zmienione liczby podskakują (_bump).

const FEED_LINES: int = 5
const FEED_SECONDS: float = 8.0
const ICON: float = 34.0
const ICON_SMALL: float = 26.0
## Po tylu sekundach bez Esc / zmiany klawiszy pasek skrótów przygasa.
const HELP_IDLE: float = 20.0
const HELP_DIM: float = 0.4
const WARN_SECONDS: float = 60.0

@onready var grabber: Grabber = get_node("../Head/Camera3D/Grabber")

var _root: Control
var _crosshair: Crosshair

var _prompt_panel: PanelContainer
var _prompt_key: PanelContainer
var _prompt_key_label: Label
var _prompt_name: Label
var _prompt_mass_box: HBoxContainer
var _prompt_mass: Label
var _prompt_price_box: HBoxContainer
var _prompt_price: Label
var _prompt_extra: Label
var _prompt_shown: bool = false
var _prompt_last: String = ""
var _prompt_tween: Tween

var _job_panel: PanelContainer
var _job_stats: HBoxContainer
var _job_time: Label
var _job_delivered: Label
var _job_placed: Label
var _job_pay: Label
var _job_text: Label   ## zapasowy tekst (JobManager bez rozbicia na liczby)
var _job_second: int = -1

var _help_panel: PanelContainer
var _help_box: HBoxContainer
var _help_idle: float = 0.0

var _damage_panel: PanelContainer
var _total: Label
var _feed_box: VBoxContainer
## Wpisy listy szkód: {node: Label, expire: float}
var _feed_entries: Array[Dictionary] = []


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.hud_theme()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_root)

	_crosshair = Crosshair.new()
	_crosshair.anchor_left = 0.5
	_crosshair.anchor_right = 0.5
	_crosshair.anchor_top = 0.5
	_crosshair.anchor_bottom = 0.5
	_root.add_child(_crosshair)
	_build_prompt()
	_build_job_panel()
	_build_help()
	_build_damage_panel()
	_root.add_child(Notebook.new())
	UITheme.ignore_mouse(_root)

	add_child(PauseMenu.new())

	Ledger.damage_recorded.connect(_on_damage)
	Settings.changed.connect(_refresh_help)
	_refresh_help()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_help_idle = 0.0  # podejrzenie (bez przejmowania) - Esc obsługuje menu pauzy


func _process(delta: float) -> void:
	_refresh_crosshair()
	_refresh_prompt()
	_refresh_feed()
	_refresh_job()
	_help_idle += delta
	var help_alpha: float = 1.0 if _help_idle < HELP_IDLE else HELP_DIM
	_help_panel.modulate.a = move_toward(_help_panel.modulate.a, help_alpha, delta * 1.5)


# --- Klocki ------------------------------------------------------------------------------

func _panel(variation: String = "ClayPanel") -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = variation
	panel.resized.connect(func() -> void: panel.pivot_offset = panel.size * 0.5)
	return panel


func _icon(icon_name: String, side: float = ICON) -> TextureRect:
	var r := TextureRect.new()
	r.texture = UITheme.hud_icon(icon_name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(side, side)
	return r


## Ikona + liczba w jednym rzędzie (dodany do `parent`); zwraca etykietę liczby.
func _stat(parent: Control, icon_name: String, side: float = ICON) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(row)
	if UITheme.hud_icon(icon_name) != null:
		row.add_child(_icon(icon_name, side))
	var label := Label.new()
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.resized.connect(func() -> void: label.pivot_offset = label.size * 0.5)
	row.add_child(label)
	return label


## Klawisz z plasteliny z napisem (np. "E", "LPM", "Tab").
func _keycap(text: String) -> PanelContainer:
	var key := PanelContainer.new()
	key.theme_type_variation = "KeyCap"
	key.custom_minimum_size = Vector2(38, 38)
	var label := Label.new()
	label.theme_type_variation = "KeyLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = text
	key.add_child(label)
	return key


## Podskok jak ściśnięta plastelina - przy zmianie liczby albo pojawieniu się elementu.
func _bump(c: Control, amount: float = 1.25) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2(amount, 2.0 - amount)
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _set_number(label: Label, text: String) -> void:
	if label.text != text:
		var first: bool = label.text == ""
		label.text = text
		if not first:
			_bump(label)


# --- Podpowiedź (dół ekranu) -------------------------------------------------------------

func _build_prompt() -> void:
	_prompt_panel = _panel()
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.offset_top = -112
	_prompt_panel.offset_bottom = -112
	_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt_panel.visible = false
	_root.add_child(_prompt_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_prompt_panel.add_child(row)
	_prompt_key = _keycap("")
	_prompt_key_label = _prompt_key.get_child(0) as Label
	row.add_child(_prompt_key)
	_prompt_name = Label.new()
	_prompt_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_prompt_name)
	_prompt_mass = _stat(row, "weight", ICON_SMALL)
	_prompt_mass_box = _prompt_mass.get_parent() as HBoxContainer
	_prompt_price = _stat(row, "coins", ICON_SMALL)
	_prompt_price_box = _prompt_price.get_parent() as HBoxContainer
	_prompt_extra = Label.new()
	_prompt_extra.theme_type_variation = "HudSmallLabel"
	_prompt_extra.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_prompt_extra)


func _refresh_prompt() -> void:
	var key: String = ""
	var title: String = ""
	var mass: float = -1.0
	var price: float = -1.0
	var extra: String = ""
	var player := get_parent() as Player
	if player != null and player.vehicle != null:
		title = player.interact_hint
	elif grabber.held != null and is_instance_valid(grabber.held):
		var h: Grabbable = grabber.held
		title = "Trzymasz: %s" % h.item_name
		mass = h.mass
		price = h.value if h.has_value() else -1.0
		extra = "kółko myszy: odległość"
	elif is_instance_valid(grabber.looked_at):  # przedmiot mógł właśnie zostać zniszczony
		var l: Grabbable = grabber.looked_at
		key = Settings.event_text("grab")
		title = l.item_name
		mass = l.mass
		price = l.value if l.has_value() else -1.0
	elif _usable() != null:
		key = Settings.event_text("interact")
		title = _usable().interact_text()
	elif player != null and player.interact_hint != "":
		title = player.interact_hint
		# "[E]  Wsiądź" -> klawisz + tekst
		if title.begins_with("[") and title.find("]") > 0:
			key = title.substr(1, title.find("]") - 1)
			title = title.substr(title.find("]") + 1).strip_edges()

	var shown: bool = title != ""
	if shown:
		_prompt_key.visible = key != ""
		_prompt_key_label.text = key
		_prompt_name.text = title
		_prompt_mass_box.visible = mass >= 0.0
		_prompt_mass.text = "%.0f kg" % mass
		_prompt_price_box.visible = price >= 0.0
		_prompt_price.text = "%.0f zł" % price
		_prompt_extra.visible = extra != ""
		_prompt_extra.text = extra
	if shown != _prompt_shown:
		_prompt_shown = shown
		_animate_prompt(shown)
	elif shown and title != _prompt_last:
		_bump(_prompt_panel, 1.06)  # inny cel - lekkie drgnięcie
	_prompt_last = title


func _animate_prompt(shown: bool) -> void:
	if _prompt_tween != null:
		_prompt_tween.kill()
	_prompt_tween = _prompt_panel.create_tween().set_parallel()
	if shown:
		_prompt_panel.visible = true
		_prompt_panel.modulate.a = 0.0
		_prompt_panel.scale = Vector2(0.85, 0.85)
		_prompt_tween.tween_property(_prompt_panel, "modulate:a", 1.0, 0.12)
		_prompt_tween.tween_property(_prompt_panel, "scale", Vector2.ONE, 0.3) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_prompt_tween.tween_property(_prompt_panel, "modulate:a", 0.0, 0.12)
		_prompt_tween.tween_property(_prompt_panel, "scale", Vector2(0.92, 0.92), 0.12)
		_prompt_tween.chain().tween_callback(func() -> void: _prompt_panel.visible = false)


## To, na co patrzy gracz i czego może użyć klawiszem E (drzwi, brama...), albo null.
func _usable() -> Node:
	var player := get_parent() as Player
	if player == null or player.interactor == null:
		return null
	var target: Node = player.interactor.looked_at
	return target if is_instance_valid(target) else null


# --- Celownik ----------------------------------------------------------------------------

func _refresh_crosshair() -> void:
	var holding: bool = is_instance_valid(grabber.held)
	_crosshair.set_state(is_instance_valid(grabber.looked_at) or _usable() != null, holding)


## Kulka z plasteliny: mała kremowa; nad czymś do złapania / użycia rośnie i robi się
## pomarańczowa (z "plaśnięciem"); przy trzymaniu - spłaszczony pierścień.
class Crosshair extends Control:
	var _active: bool = false
	var _holding: bool = false
	var _radius: float = 5.0
	var _ring: float = 0.0
	var _color: Color = UITheme.TEXT

	func set_state(active: bool, holding: bool) -> void:
		if active != _active or holding != _holding:
			scale = Vector2(1.35, 0.7)  # plaśnięcie
			create_tween().tween_property(self, "scale", Vector2.ONE, 0.35) \
					.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_active = active
		_holding = holding

	func _process(delta: float) -> void:
		var k: float = 1.0 - exp(-delta * 16.0)
		_radius = lerpf(_radius, 9.0 if _active and not _holding else 5.0, k)
		_ring = lerpf(_ring, 1.0 if _holding else 0.0, k)
		_color = _color.lerp(UITheme.PRIMARY if (_active or _holding) else UITheme.TEXT, k)
		queue_redraw()

	func _draw() -> void:
		var shadow := Color(0.1, 0.05, 0.02, 0.45)
		if _ring > 0.02:
			var r: float = lerpf(_radius, 11.0, _ring)
			draw_arc(Vector2(0, 2), r, 0.0, TAU, 32, shadow, 5.0, true)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, _color, 4.5, true)
			draw_arc(Vector2(-1, -1.5), r, PI * 1.05, PI * 1.45, 8, Color(1, 1, 1, 0.45 * _ring), 1.6, true)
		var dot: float = _radius * (1.0 - _ring)
		if dot > 0.5:
			draw_circle(Vector2(0, 2), dot + 1.5, shadow)
			draw_circle(Vector2.ZERO, dot, _color)
			draw_circle(Vector2(-dot * 0.3, -dot * 0.35), dot * 0.35, Color(1, 1, 1, 0.45))


# --- Pasek zlecenia (góra, środek) -------------------------------------------------------

func _build_job_panel() -> void:
	_job_panel = _panel()
	_job_panel.anchor_left = 0.5
	_job_panel.anchor_right = 0.5
	_job_panel.offset_top = 22
	_job_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_job_panel.visible = false
	_root.add_child(_job_panel)
	var box := HBoxContainer.new()
	_job_panel.add_child(box)
	_job_stats = HBoxContainer.new()
	_job_stats.add_theme_constant_override("separation", 30)
	box.add_child(_job_stats)
	_job_time = _stat(_job_stats, "clock")
	_job_delivered = _stat(_job_stats, "box")
	_job_placed = _stat(_job_stats, "check")
	_job_pay = _stat(_job_stats, "coins")
	for l: Label in [_job_time, _job_delivered, _job_placed, _job_pay]:
		l.add_theme_font_size_override("font_size", 28)
	_job_text = Label.new()
	_job_text.add_theme_font_size_override("font_size", 26)
	box.add_child(_job_text)


## Pasek zlecenia: JobSession (z rozbiciem na liczby) albo inny węzeł "job" z hud_text().
func _refresh_job() -> void:
	var job: Node = get_tree().get_first_node_in_group("job")
	var shown: bool = job != null and (job is JobSession or job.has_method("hud_text"))
	if shown and not _job_panel.visible:
		_job_panel.visible = true
		_bump(_job_panel, 1.15)
	_job_panel.visible = shown
	if not shown:
		return
	var session := job as JobSession
	_job_stats.visible = session != null
	_job_text.visible = session == null
	if session == null:
		_job_text.text = job.hud_text()
		return

	var late: bool = session.time_left <= 0.0
	var warn: bool = not late and session.time_left <= WARN_SECONDS
	var variation: String = "ClayPanelRed" if late else "ClayPanel"
	if _job_panel.theme_type_variation != variation:
		_job_panel.theme_type_variation = variation
		_bump(_job_panel, 1.15)
	_job_time.text = "PO CZASIE" if late else JobSession.format_time(session.time_left)
	_job_time.add_theme_color_override("font_color", UITheme.DANGER_HOVER if warn else UITheme.TEXT)
	var second: int = ceili(session.time_left)
	if warn and second != _job_second:
		_bump(_job_time, 1.18)  # tyka
	_job_second = second
	var total: int = session.total_count
	_set_number(_job_delivered, "%d / %d" % [session.delivered_count, total])
	_set_number(_job_placed, "%d / %d" % [session.placed_count, total])
	_set_number(_job_pay, "%d zł" % session.projected_pay())


# --- Skróty klawiszy (prawy dolny róg) ---------------------------------------------------

func _build_help() -> void:
	_help_panel = _panel()
	_help_panel.anchor_left = 1.0
	_help_panel.anchor_right = 1.0
	_help_panel.anchor_top = 1.0
	_help_panel.anchor_bottom = 1.0
	_help_panel.offset_left = -24
	_help_panel.offset_right = -24
	_help_panel.offset_top = -22
	_help_panel.offset_bottom = -22
	_help_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_help_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_help_panel)
	_help_box = HBoxContainer.new()
	_help_box.add_theme_constant_override("separation", 8)
	_help_panel.add_child(_help_box)


func _refresh_help() -> void:
	_help_idle = 0.0
	for c in _help_box.get_children():
		c.queue_free()
	var entries: Array = [
		[Settings.event_text("grab"), "złap"],
		[Settings.event_text("interact"), "użyj"],
		[Settings.event_text("shove"), "popchnij"],
		[Settings.event_text("flop"), "padnij"],
		[Settings.event_text("notes"), "notes"],
		["Esc", "menu"],
	]
	for i in entries.size():
		if i > 0:
			var gap := Control.new()
			gap.custom_minimum_size.x = 10
			_help_box.add_child(gap)
		var key: PanelContainer = _keycap(entries[i][0])
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_help_box.add_child(key)
		var label := Label.new()
		label.theme_type_variation = "HudSmallLabel"
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.text = entries[i][1]
		_help_box.add_child(label)
	UITheme.ignore_mouse(_help_box)


# --- Straty (prawy górny róg) -------------------------------------------------

func _build_damage_panel() -> void:
	_damage_panel = _panel("ClayPanelRed")
	_damage_panel.anchor_left = 1.0
	_damage_panel.anchor_right = 1.0
	_damage_panel.offset_left = -24
	_damage_panel.offset_right = -24
	_damage_panel.offset_top = 22
	_damage_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_damage_panel.visible = false
	_root.add_child(_damage_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	_damage_panel.add_child(box)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(head)
	_total = _stat(head, "vase")
	_total.add_theme_font_size_override("font_size", 26)
	_feed_box = VBoxContainer.new()
	_feed_box.add_theme_constant_override("separation", 0)
	box.add_child(_feed_box)


func _on_damage(peer_id: int, item_name: String, loss: int) -> void:
	var label := Label.new()
	label.theme_type_variation = "HudSmallLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.8))
	label.text = "%s: %s  −%d zł" % [Ledger.display_name(peer_id), item_name, loss]
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed_box.add_child(label)
	label.resized.connect(func() -> void: label.pivot_offset = Vector2(label.size.x, label.size.y * 0.5))
	label.scale = Vector2(1.3, 0.75)
	label.create_tween().tween_property(label, "scale", Vector2.ONE, 0.4) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_feed_entries.append({"node": label, "expire": Time.get_ticks_msec() / 1000.0 + FEED_SECONDS})
	while _feed_entries.size() > FEED_LINES:
		(_feed_entries.pop_front()["node"] as Node).queue_free()
	_shake(_damage_panel)


## Trzęsienie panelu strat przy nowej szkodzie.
func _shake(c: Control) -> void:
	var tw := c.create_tween()
	for a: float in [-3.0, 2.5, -1.5, 0.8, 0.0]:
		tw.tween_property(c, "rotation_degrees", a, 0.05)


func _refresh_feed() -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	while not _feed_entries.is_empty() and _feed_entries[0]["expire"] <= now:
		var label: Label = _feed_entries.pop_front()["node"]
		var tw := label.create_tween()
		tw.tween_property(label, "modulate:a", 0.0, 0.25)
		tw.tween_callback(label.queue_free)
	var lost: int = Ledger.total_lost()
	_set_number(_total, "Straty: %d zł" % lost)
	var shown: bool = lost > 0 or not _feed_entries.is_empty()
	if shown and not _damage_panel.visible:
		_damage_panel.visible = true
		_bump(_damage_panel, 1.2)
	_damage_panel.visible = shown
