class_name WorkshopScreen
extends CanvasLayer
## Warsztat: ulepszanie dostawczaka. Tworzy go Workbench u gracza, który podszedł do stołu.
##
## Kamera odjeżdża od gracza i krąży wokół prawdziwego auta w hali (przeciągnij myszą,
## kółko = przybliż; po wybraniu kategorii obraca się do tej części auta).
##   lewo   - kategorie (silnik, hamulce, zawieszenie, paka, lakier) z zamontowaną częścią
##   prawo  - osiągi: paski "teraz" i "po zmianie" (zielone = zysk, czerwone = strata)
##   dół    - poziomy wybranej części, opis i przycisk Kup / Zamontuj
## Najechanie na część pokazuje różnicę w osiągach (a lakier - od razu na aucie).
## Esc albo "Wyjdź" zamyka.

signal closed

const ZOOM_TIME: float = 0.55
const LEFT_W: float = 330.0
const RIGHT_W: float = 420.0
const BOTTOM_H: float = 300.0
const TOP_H: float = 78.0
const MARGIN: float = 24.0
## Lakiery (fabryczny + 16 kolorów) w siatce o tylu kolumnach.
const PAINT_COLUMNS: int = 9
## Kamera wokół auta: odległość (min/max), wysokość, punkt patrzenia nad podłogą.
const ORBIT_MIN: float = 4.2
const ORBIT_MAX: float = 9.0
const ORBIT_HEIGHT: float = 1.9
const LOOK_HEIGHT: float = 0.9

var bench: Workbench
var player: Player

var _camera: Camera3D
var _root: Control
var _money: Label
var _cat_buttons: Dictionary = {}  ## id kategorii -> Button
var _stat_bars: Array[StatBar] = []
var _stat_values: Array[Label] = []
var _cat_title: Label
var _cat_hint: Label
var _cards_row: GridContainer
var _cards: Array[Button] = []
var _desc: Label
var _blocker: Label
var _action: Button
var _closing: bool = false

var _cat: String = ""
var _selected: int = 0
var _hovered: int = -1
var _yaw: float = 0.6
var _yaw_target: float = 0.6
var _distance: float = 6.8
var _dragging: bool = false
var _ready_to_orbit: bool = false


func _ready() -> void:
	layer = 20
	Settings.menu_open = true  # blokuje ruch, E i chwytanie
	player.grabber.release()

	_camera = Camera3D.new()
	_camera.fov = 62.0
	_camera.cull_mask = player.camera.cull_mask
	bench.get_parent().add_child(_camera)
	_camera.global_transform = player.camera.global_transform
	_camera.make_current()
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_camera, "global_transform", _orbit_transform(), ZOOM_TIME)
	tween.tween_callback(_show_ui)

	_build_ui()
	_root.modulate.a = 0.0
	Company.changed.connect(_refresh)
	bench.state_changed.connect(_refresh)
	_select_category(UpgradeCatalog.CATEGORIES[0]["id"])


func _exit_tree() -> void:
	Settings.menu_open = false
	_set_cursor(false)
	if is_instance_valid(bench) and is_instance_valid(bench.van):
		bench.van.apply_upgrades()  # zdejmij podgląd lakieru
	if is_instance_valid(_camera):
		_camera.queue_free()
	if is_instance_valid(player):
		player.camera.make_current()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _process(delta: float) -> void:
	if not _ready_to_orbit or _closing or not is_instance_valid(bench.van):
		return
	if not _dragging:
		_yaw = lerp_angle(_yaw, _yaw_target, 1.0 - exp(-4.0 * delta))
	_camera.global_transform = _camera.global_transform.interpolate_with(_orbit_transform(), 1.0 - exp(-12.0 * delta))


func close() -> void:
	if _closing:
		return
	_closing = true
	_set_cursor(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_root, "modulate:a", 0.0, 0.12)
	if is_instance_valid(player):
		tween.tween_property(_camera, "global_transform", player.camera.global_transform, ZOOM_TIME * 0.8)
	tween.tween_callback(func() -> void:
		closed.emit()
		queue_free())


func _show_ui() -> void:
	_ready_to_orbit = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_cursor(true)
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.18)


# --- Kamera -----------------------------------------------------------------------------

## Kamera na okręgu wokół auta (kąt 0 = przód auta), nie wchodzi w ściany hali.
func _orbit_transform() -> Transform3D:
	var van: Van = bench.van
	var center: Vector3 = van.global_position + Vector3.UP * LOOK_HEIGHT
	var dir: Vector3 = van.global_basis * Vector3(sin(_yaw), 0.0, cos(_yaw))
	dir.y = 0.0
	dir = dir.normalized()
	# Hala jest wąska (z boku i z tyłu auta ledwie 1-3 m do ściany): gdy coś zasłania,
	# kamera idzie wyżej (sufit hali jest wysoko) i patrzy na auto bardziej z góry.
	var space := van.get_world_3d().direct_space_state
	var exclude: Array[RID] = [van.get_rid()]
	for body: Node in van.find_children("*", "CollisionObject3D", true, false):
		exclude.append((body as CollisionObject3D).get_rid())  # klapa paki, strefy
	# Odległość od auta ma zostać ta sama: im mniej miejsca w bok, tym wyżej kamera.
	var pos: Vector3 = center + dir * 2.0 + Vector3.UP * 3.0
	var best: float = -1.0
	for lift: float in [0.0, 1.0, 2.0, 3.0, 4.0, 5.0]:
		var height: float = ORBIT_HEIGHT - LOOK_HEIGHT + lift  # nad punktem patrzenia
		var above: Vector3 = center + Vector3.UP * height
		if lift > 0.0 and _blocked(space, exclude, van.global_position + Vector3.UP * 1.5, above):
			break  # nad autem strop (np. antresola) - wyżej się nie da
		var flat: float = sqrt(maxf(_distance * _distance - height * height, 1.0))
		var query := PhysicsRayQueryParameters3D.create(above, above + dir * (flat + 0.6), 1)
		query.exclude = exclude
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			flat = maxf((hit["position"] as Vector3).distance_to(above) - 0.6, 0.5)
		var candidate: Vector3 = above + dir * flat
		var dist: float = candidate.distance_to(center)
		if dist > best and not _blocked(space, exclude, candidate, center):
			best = dist
			pos = candidate
		if best >= minf(_distance * 0.92, 4.8):  # wystarczająco daleko - nie wyżej, niż trzeba
			break
	# Panele zasłaniają boki i dół ekranu - auto ma stać w wolnym środku, trochę wyżej.
	var t := Transform3D(Basis.IDENTITY, pos).looking_at(center + Vector3.DOWN * 0.55, Vector3.UP)
	return t


func _blocked(space: PhysicsDirectSpaceState3D, exclude: Array[RID], from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = exclude
	return not space.intersect_ray(query).is_empty()


func _on_view_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		if button.button_index == MOUSE_BUTTON_LEFT:
			_dragging = button.pressed
		elif button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			_distance = maxf(ORBIT_MIN, _distance - 0.4)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			_distance = minf(ORBIT_MAX, _distance + 0.4)
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		_yaw -= motion.relative.x * 0.008
		_yaw_target = _yaw


# --- Interfejs -------------------------------------------------------------------------

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)

	# Środek ekranu (widok auta) - łapie przeciąganie i kółko myszy.
	var view := Control.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.mouse_default_cursor_shape = Control.CURSOR_DRAG
	view.gui_input.connect(_on_view_input)
	_root.add_child(view)

	_root.add_child(_build_top_bar())
	_root.add_child(_build_categories())
	_root.add_child(_build_stats())
	_root.add_child(_build_parts())

	var hint := Label.new()
	hint.text = "Przeciągnij myszą, żeby obrócić  •  kółko: przybliż"
	hint.theme_type_variation = "MutedLabel"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.anchor_left = 0.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = LEFT_W + MARGIN * 2.0
	hint.offset_right = -(RIGHT_W + MARGIN * 2.0)
	hint.offset_top = -(BOTTOM_H + MARGIN + 36.0)
	hint.offset_bottom = -(BOTTOM_H + MARGIN + 8.0)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(hint)


func _build_top_bar() -> Control:
	var bar := PanelContainer.new()
	bar.anchor_right = 1.0
	bar.offset_left = MARGIN
	bar.offset_right = -MARGIN
	bar.offset_top = MARGIN * 0.7
	bar.offset_bottom = MARGIN * 0.7 + TOP_H
	bar.add_theme_stylebox_override("panel", _panel_style(UITheme.PANEL, UITheme.PANEL_BORDER))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	bar.add_child(_padded(row, 18, 8))

	var title := Label.new()
	title.text = "Warsztat"
	title.add_theme_font_override("font", UITheme.title_font())
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", UITheme.PRIMARY)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(title)
	var sub := Label.new()
	sub.text = "Dostawczak firmowy"
	sub.theme_type_variation = "MutedLabel"
	sub.add_theme_font_size_override("font_size", 20)
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sub)

	var money_caption := Label.new()
	money_caption.text = "Konto firmy"
	money_caption.theme_type_variation = "MutedLabel"
	money_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(money_caption)
	_money = Label.new()
	_money.add_theme_font_override("font", UITheme.title_font())
	_money.add_theme_font_size_override("font_size", 34)
	_money.add_theme_color_override("font_color", UITheme.TAPE)
	_money.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_money)

	var leave := Button.new()
	leave.text = "Wyjdź  [Esc]"
	leave.custom_minimum_size = Vector2(170, 0)
	leave.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	leave.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	leave.pressed.connect(close)
	row.add_child(leave)
	return bar


func _build_categories() -> Control:
	var panel := PanelContainer.new()
	panel.anchor_bottom = 1.0
	panel.offset_left = MARGIN
	panel.offset_right = MARGIN + LEFT_W
	panel.offset_top = MARGIN * 1.4 + TOP_H
	panel.offset_bottom = -MARGIN
	panel.add_theme_stylebox_override("panel", _panel_style(UITheme.PANEL, UITheme.PANEL_BORDER))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(_padded(col, 16, 16))

	var head := Label.new()
	head.text = "Części"
	head.theme_type_variation = "HeadingLabel"
	col.add_child(head)
	for c: Dictionary in UpgradeCatalog.CATEGORIES:
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 74)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var cat_id: String = c["id"]
		b.pressed.connect(func() -> void: _select_category(cat_id))
		col.add_child(b)
		_cat_buttons[cat_id] = b
	return panel


func _build_stats() -> Control:
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -(MARGIN + RIGHT_W)
	panel.offset_right = -MARGIN
	panel.offset_top = MARGIN * 1.4 + TOP_H
	panel.add_theme_stylebox_override("panel", _panel_style(UITheme.PANEL, UITheme.PANEL_BORDER))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(_padded(col, 20, 16))

	var head := Label.new()
	head.text = "Osiągi"
	head.theme_type_variation = "HeadingLabel"
	col.add_child(head)
	for stat: Array in UpgradeCatalog.STATS:
		var row := HBoxContainer.new()
		var name_label := Label.new()
		name_label.text = stat[0]
		name_label.add_theme_font_size_override("font_size", 19)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var value := Label.new()
		value.add_theme_font_size_override("font_size", 19)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value)
		col.add_child(row)
		var bar := StatBar.new()
		col.add_child(bar)
		_stat_bars.append(bar)
		_stat_values.append(value)
	var legend := Label.new()
	legend.text = "Najedź na część, żeby porównać."
	legend.theme_type_variation = "MutedLabel"
	col.add_child(legend)
	return panel


func _build_parts() -> Control:
	var panel := PanelContainer.new()
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = MARGIN * 2.0 + LEFT_W
	panel.offset_right = -MARGIN
	panel.offset_top = -(BOTTOM_H + MARGIN)
	panel.offset_bottom = -MARGIN
	var style := _panel_style(UITheme.PANEL, UITheme.PRIMARY)
	panel.add_theme_stylebox_override("panel", style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(_padded(col, 20, 14))

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	col.add_child(head)
	_cat_title = Label.new()
	_cat_title.add_theme_font_override("font", UITheme.title_font())
	_cat_title.add_theme_font_size_override("font_size", 32)
	_cat_title.add_theme_color_override("font_color", UITheme.TAPE)
	head.add_child(_cat_title)
	_cat_hint = Label.new()
	_cat_hint.theme_type_variation = "MutedLabel"
	_cat_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cat_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_cat_hint)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 22)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	_cards_row = GridContainer.new()  # części: jeden rząd kart, lakiery: siatka próbek
	_cards_row.add_theme_constant_override("h_separation", 10)
	_cards_row.add_theme_constant_override("v_separation", 10)
	_cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(_cards_row)

	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(380, 0)
	side.add_theme_constant_override("separation", 8)
	body.add_child(side)
	_desc = Label.new()
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.add_theme_font_size_override("font_size", 19)
	_desc.add_theme_color_override("font_color", UITheme.TEXT)
	_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(_desc)
	_blocker = Label.new()
	_blocker.add_theme_font_size_override("font_size", 17)
	_blocker.add_theme_color_override("font_color", UITheme.DANGER_HOVER)
	_blocker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(_blocker)
	_action = Button.new()
	_action.theme_type_variation = "PrimaryButton"
	_action.custom_minimum_size = Vector2(0, 64)
	_action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_action.pressed.connect(_on_action)
	UITheme.juice(_action)
	side.add_child(_action)
	return panel


func _select_category(cat_id: String) -> void:
	_cat = cat_id
	_selected = Company.equipped_level(cat_id)
	_hovered = -1
	_yaw_target = float(UpgradeCatalog.category(cat_id)["focus"])
	for c in _cards_row.get_children():
		_cards_row.remove_child(c)
		c.queue_free()
	_cards.clear()
	var tiered: bool = UpgradeCatalog.category(cat_id)["tiered"]
	_cards_row.columns = UpgradeCatalog.level_count(cat_id) if tiered else PAINT_COLUMNS
	for lvl in UpgradeCatalog.level_count(cat_id):
		var card := _build_card(cat_id, lvl)
		_cards_row.add_child(card)
		_cards.append(card)
	_refresh()


func _build_card(cat_id: String, lvl: int) -> Button:
	var info: Dictionary = UpgradeCatalog.level(cat_id, lvl)
	var tiered: bool = UpgradeCatalog.category(cat_id)["tiered"]
	var card := Button.new()
	card.custom_minimum_size = Vector2(184, 0) if tiered else Vector2(100, 96)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.tooltip_text = info["name"]
	card.pressed.connect(func() -> void:
		_selected = lvl
		_refresh())
	card.mouse_entered.connect(func() -> void:
		_hovered = lvl
		_refresh_preview())
	card.mouse_exited.connect(func() -> void:
		if _hovered == lvl:
			_hovered = -1
			_refresh_preview())
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	var pad: int = 14 if tiered else 8
	col.offset_left = pad
	col.offset_right = -pad
	col.offset_top = pad - 2
	col.offset_bottom = -(pad - 2)
	col.add_theme_constant_override("separation", 6 if tiered else 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(col)

	var title := Label.new()
	title.text = info["name"]
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tiered:
		var tier := Label.new()
		tier.text = "Poziom %d" % lvl
		tier.theme_type_variation = "MutedLabel"
		col.add_child(tier)
		title.add_theme_font_override("font", UITheme.title_font())
		title.add_theme_font_size_override("font_size", 22)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		# Lakier: duża próbka koloru (fabryczny: biała kabina / zielona paka z modelu).
		var swatch := ColorRect.new()
		var param: String = "=cab_color" if cat_id == "paint_cab" else "=box_color"
		var factory: Color = Color(0.9, 0.9, 0.92) if cat_id == "paint_cab" else Color(0.25, 0.62, 0.3)
		swatch.color = (info["mods"] as Dictionary).get(param, factory)
		swatch.custom_minimum_size = Vector2(0, 30)
		swatch.size_flags_vertical = Control.SIZE_EXPAND_FILL
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(swatch)
		title.add_theme_font_size_override("font_size", 15)
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.clip_text = true
	col.add_child(title)
	var status := Label.new()
	status.name = "Status"
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.add_theme_font_size_override("font_size", 19 if tiered else 14)
	col.add_child(status)
	card.set_meta("compact", not tiered)
	return card


## Odświeża wszystko po zmianie stanu (kupno, montaż, kasa, wybór).
func _refresh() -> void:
	if _money == null or _cat == "":
		return
	_money.text = ComputerScreen._money(Company.money)
	for c: Dictionary in UpgradeCatalog.CATEGORIES:
		var b: Button = _cat_buttons[c["id"]]
		var lvl: int = Company.equipped_level(c["id"])
		b.text = "%s\n   %s" % [c["name"], UpgradeCatalog.level(c["id"], lvl)["name"]]
		b.theme_type_variation = "PrimaryButton" if c["id"] == _cat else ""
	var cat: Dictionary = UpgradeCatalog.category(_cat)
	_cat_title.text = cat["name"]
	_cat_hint.text = "Kupuj po kolei, poziom po poziomie" if cat["tiered"] else "Każdy kolor kupujesz osobno"

	var equipped: int = Company.equipped_level(_cat)
	for lvl in _cards.size():
		var card: Button = _cards[lvl]
		var status := card.find_child("Status", true, false) as Label
		var price: int = UpgradeCatalog.level(_cat, lvl)["price"]
		if lvl == equipped:
			status.text = "Na aucie ✓" if card.get_meta("compact") else "Zamontowane ✓"
			status.add_theme_color_override("font_color", UITheme.SUCCESS)
		elif Company.owns(_cat, lvl):
			status.text = "Kupione"
			status.add_theme_color_override("font_color", UITheme.TEXT)
		else:
			status.text = ComputerScreen._money(price)
			status.add_theme_color_override("font_color", UITheme.PRIMARY if Company.money >= price else UITheme.DANGER_HOVER)
		card.add_theme_stylebox_override("normal", _card_style(lvl == _selected, false))
		card.add_theme_stylebox_override("hover", _card_style(lvl == _selected, true))
		card.add_theme_stylebox_override("pressed", _card_style(true, true))
		card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	var info: Dictionary = UpgradeCatalog.level(_cat, _selected)
	_desc.text = info["desc"]
	var blocker: String = bench.use_blocker()
	if blocker != "":
		blocker = "Warsztat " + blocker
	if _selected == equipped:
		_action.text = "Zamontowane ✓"
		_action.disabled = true
	elif Company.owns(_cat, _selected):
		_action.text = "Zamontuj"
		_action.disabled = blocker != ""
	else:
		_action.text = "Kup za %s" % ComputerScreen._money(int(info["price"]))
		if blocker == "":
			blocker = Company.buy_blocker(_cat, _selected)
		_action.disabled = blocker != ""
	_blocker.text = blocker
	_blocker.visible = blocker != "" and _selected != equipped
	_refresh_preview()


## Paski osiągów i podgląd lakieru: najechana część, a jak nic - wybrana.
func _refresh_preview() -> void:
	var lvl: int = _hovered if _hovered >= 0 else _selected
	var now: Dictionary = Company.van_params()
	var trial: Dictionary = Company.equipped.duplicate()
	trial[_cat] = lvl
	var after: Dictionary = UpgradeCatalog.params(trial)
	for i in UpgradeCatalog.STATS.size():
		var stat: Array = UpgradeCatalog.STATS[i]
		var a: float = UpgradeCatalog.stat_value(stat[1], now)
		var b: float = UpgradeCatalog.stat_value(stat[1], after)
		_stat_bars[i].set_values(inverse_lerp(stat[2], stat[3], a), inverse_lerp(stat[2], stat[3], b))
		var label: Label = _stat_values[i]
		if is_equal_approx(a, b):
			label.text = UpgradeCatalog.stat_text(stat[1], a)
			label.add_theme_color_override("font_color", UITheme.TEXT)
		else:
			label.text = "%s → %s" % [UpgradeCatalog.stat_text(stat[1], a), UpgradeCatalog.stat_text(stat[1], b)]
			label.add_theme_color_override("font_color", UITheme.SUCCESS if b > a else UITheme.DANGER_HOVER)
	if is_instance_valid(bench.van):
		bench.van.preview_paint(after["cab_color"], after["box_color"])


func _on_action() -> void:
	if Company.owns(_cat, _selected):
		bench.request_equip(_cat, _selected)
	else:
		bench.request_buy(_cat, _selected)


# --- Pomocnicze ------------------------------------------------------------------------

func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(16)
	s.anti_aliasing = true
	return s


func _card_style(selected: bool, hover: bool) -> StyleBoxFlat:
	var s := _panel_style(UITheme.SECONDARY_HOVER if hover else UITheme.SECONDARY,
			UITheme.PRIMARY if selected else UITheme.PANEL_BORDER)
	s.set_border_width_all(3 if selected else 2)
	s.set_corner_radius_all(12)
	return s


func _padded(control: Control, x: int, y: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", x)
	m.add_theme_constant_override("margin_right", x)
	m.add_theme_constant_override("margin_top", y)
	m.add_theme_constant_override("margin_bottom", y)
	m.add_child(control)
	return m


func _set_cursor(enabled: bool) -> void:
	if enabled:
		Input.set_custom_mouse_cursor(ComputerScreen._cursor_texture(UITheme.TEXT), Input.CURSOR_ARROW, Vector2(3, 3))
		Input.set_custom_mouse_cursor(ComputerScreen._cursor_texture(UITheme.PRIMARY), Input.CURSOR_POINTING_HAND, Vector2(3, 3))
		Input.set_custom_mouse_cursor(ComputerScreen._cursor_texture(UITheme.TAPE), Input.CURSOR_DRAG, Vector2(3, 3))
	else:
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
		Input.set_custom_mouse_cursor(null, Input.CURSOR_POINTING_HAND)
		Input.set_custom_mouse_cursor(null, Input.CURSOR_DRAG)


## Pasek osiągu: obecna wartość + różnica po zmianie (zielona = zysk, czerwona = strata).
class StatBar extends Control:
	var current: float = 0.0
	var preview: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 16)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_values(now: float, after: float) -> void:
		current = clampf(now, 0.02, 1.0)
		preview = clampf(after, 0.02, 1.0)
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		draw_rect(Rect2(0, 0, w, h), UITheme.INPUT_BG)
		var low: float = minf(current, preview)
		draw_rect(Rect2(0, 0, w * low, h), UITheme.TAPE)
		if preview > current:
			draw_rect(Rect2(w * current, 0, w * (preview - current), h), UITheme.SUCCESS)
		elif preview < current:
			draw_rect(Rect2(w * preview, 0, w * (current - preview), h), UITheme.DANGER)
		for i in range(1, 10):  # podziałka
			draw_line(Vector2(w * i / 10.0, 0), Vector2(w * i / 10.0, h), Color(0, 0, 0, 0.25), 1.0)
