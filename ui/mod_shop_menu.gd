class_name ModShopMenu
extends CanvasLayer
## Warsztat: menu tuningu w stylu "lista po lewej, auto w kadrze". Tworzy go Workbench
## u gracza, który podszedł do stołu (E).
##
## Kamera odlatuje od gracza i pokazuje vana w hali; po wybraniu kategorii przelatuje
## do tej części auta i lekko się buja. Po lewej jedna pionowa lista:
##   grupy (Mechanika, Nadwozie, Koła...) -> kategorie -> poziomy części.
## Sterowanie: W/S albo strzałki, Enter/Spacja = wybierz/kup, Backspace = wstecz,
## Esc = wstecz (na pierwszej liście: wyjście). Myszka też działa (najechanie, klik, PPM = wstecz).
## Zaznaczona część od razu pokazuje się na aucie (lakier) i na paskach osiągów.
## Kupno i montaż idą przez stół (host sprawdza i zmienia stan w Company).

signal closed

const ICON_DIR: String = "res://assets/ui/workshop/"
const SOUND_DIR: String = "res://assets/audio/workshop/"
const ZOOM_TIME: float = 0.6
const PANEL_W: float = 560.0
const PANEL_X: float = 48.0
const PANEL_Y: float = 36.0
const ROW_H: float = 46.0
const VISIBLE_ROWS: int = 11
## Od tej ceny kupno trzeba potwierdzić.
const CONFIRM_PRICE: int = 2000
## Kamera: odległość od auta (min/max), wysokość, punkt patrzenia, przesunięcie kadru w prawo.
const ORBIT_MIN: float = 4.2
const ORBIT_MAX: float = 9.0
const ORBIT_HEIGHT: float = 1.9
const LOOK_HEIGHT: float = 0.9
const FRAME_SHIFT_DEG: float = 11.0

var bench: Workbench
var player: Player

## Pozycja listy: {"label", "icon", "cat" (kategoria albo ""), "lvl" (poziom albo -1), "children"}.
var _root_items: Array[Dictionary] = []
## Stos otwartych list: [{"title", "items", "index"}].
var _stack: Array[Dictionary] = []
var _scroll: int = 0
var _confirm: Dictionary = {}  ## pozycja czekająca na potwierdzenie kupna
var _message_time: float = 0.0
var _closing: bool = false
var _shown: bool = false

var _camera: Camera3D
var _yaw: float = 0.6
var _yaw_target: float = 0.6
var _distance: float = 6.8
var _sway: float = 0.0
var _dragging: bool = false

var _root: Control
var _panel: Control
var _title: Label
var _counter: Label
var _rows_box: VBoxContainer
var _rows: Array[Control] = []
var _desc: Label
var _stat_bars: Array[StatBar] = []
var _money: Label
var _message: Label
var _hints_row: HBoxContainer
var _confirm_box: PanelContainer
var _confirm_label: Label
var _hint_labels: Array[Label] = []
var _plate_edit: LineEdit
var _editing: bool = false
var _last_horn: String = ""
var _sounds: Dictionary = {}


func _ready() -> void:
	layer = 20
	Settings.menu_open = true  # blokuje ruch, E i chwytanie
	player.grabber.release()
	_set_hud(false)  # kompas i klawisze gracza nie nakładają się na menu
	_build_tree()
	_build_audio()

	_camera = Camera3D.new()
	_camera.fov = 58.0
	_camera.cull_mask = player.camera.cull_mask
	bench.get_parent().add_child(_camera)
	_camera.global_transform = player.camera.global_transform
	_camera.make_current()
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_camera, "global_transform", _orbit_transform(), ZOOM_TIME)
	tween.tween_callback(_show_menu)

	_build_ui()
	_panel.modulate.a = 0.0
	_panel.position.x = -PANEL_W
	Company.changed.connect(_refresh)
	bench.state_changed.connect(_refresh)
	_stack = [{"title": "Ulepszenia", "items": _root_items, "index": 0}]
	_refresh()


func _exit_tree() -> void:
	Settings.menu_open = false
	ComputerScreen.set_cursor(false)
	_set_hud(true)
	if is_instance_valid(bench) and is_instance_valid(bench.van):
		bench.van.apply_upgrades()  # zdejmij podgląd
		var style := bench.van.get_node_or_null("Style") as VanStyle
		if style != null:
			style.refresh()
	if is_instance_valid(_camera):
		_camera.queue_free()
	if is_instance_valid(player):
		player.camera.make_current()


func close() -> void:
	if _closing:
		return
	_closing = true
	ComputerScreen.set_cursor(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_panel, "position:x", -PANEL_W, 0.18)
	if is_instance_valid(player):
		tween.tween_property(_camera, "global_transform", player.camera.global_transform, ZOOM_TIME * 0.8)
	tween.tween_callback(func() -> void:
		closed.emit()
		queue_free())


func _show_menu() -> void:
	_shown = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ComputerScreen.set_cursor(true)
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, "position:x", PANEL_X, 0.35)
	tween.tween_property(_panel, "modulate:a", 1.0, 0.2)


# --- Drzewo menu ----------------------------------------------------------------------

## Grupy (UpgradeCatalog.GROUPS) -> kategorie -> poziomy.
func _build_tree() -> void:
	_root_items.clear()
	for g: Array in UpgradeCatalog.GROUPS:
		var entries: Array[Dictionary] = []
		for c: Dictionary in UpgradeCatalog.CATEGORIES:
			if c.get("group", "") != g[0]:
				continue
			var cat_id: String = c["id"]
			var levels: Array[Dictionary] = []
			for lvl in UpgradeCatalog.level_count(cat_id):
				levels.append({"label": UpgradeCatalog.level(cat_id, lvl)["name"], "cat": cat_id, "lvl": lvl})
			if cat_id == "plate":
				levels.append({"label": "Tekst tablicy", "cat": "plate", "lvl": -1, "plate_text": true})
			entries.append({"label": c["name"], "icon": _icon(cat_id), "cat": cat_id, "lvl": -1, "children": levels})
		_root_items.append({"label": g[1], "icon": _icon("group_" + str(g[0])), "cat": "", "lvl": -1,
				"children": entries, "desc": g[2], "focus": float(g[3])})


func _icon(cat_id: String) -> Texture2D:
	cat_id = {"group_mech": "repair", "group_paint": "paint_box", "group_lights": "lights"}.get(cat_id, cat_id)
	var path: String = ICON_DIR + "icon_%s.png" % cat_id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _items() -> Array:
	return _stack.back()["items"]


func _index() -> int:
	return int(_stack.back()["index"])


func _current() -> Dictionary:
	var items: Array = _items()
	return items[_index()] if _index() < items.size() else {}


func _move(step: int) -> void:
	var count: int = _items().size()
	if count == 0:
		return
	_stack.back()["index"] = posmod(_index() + step, count)
	_play("move")
	_refresh()


func _accept() -> void:
	var item: Dictionary = _current()
	if item.is_empty():
		return
	if item.has("children"):
		var start: int = 0
		if item["cat"] != "":
			start = Company.equipped_level(item["cat"])  # od razu na zamontowanej części
		_stack.append({"title": item["label"], "items": item["children"], "index": start, "focus": _focus_of(item)})
		_play("select")
		_refresh()
		return
	if item.has("plate_text"):
		_start_plate_edit()
		return
	_try_buy(item)


func _back() -> void:
	if not _confirm.is_empty():
		_confirm = {}
		_play("back")
		_refresh()
		return
	if _stack.size() <= 1:
		close()
		return
	_stack.pop_back()
	_play("back")
	_refresh()


func _focus_of(item: Dictionary) -> float:
	if item.has("focus"):
		return float(item["focus"])
	if item.get("cat", "") != "":
		return float(UpgradeCatalog.category(item["cat"]).get("focus", 0.6))
	return 0.6


## Pusty tekst = pozycję można kupić albo zamontować.
func _blocker(item: Dictionary) -> String:
	var bench_block: String = bench.use_blocker()
	if bench_block != "":
		return "Warsztat " + bench_block
	if Company.owns(item["cat"], item["lvl"]):
		return ""
	return Company.buy_blocker(item["cat"], item["lvl"])


func _try_buy(item: Dictionary) -> void:
	var cat_id: String = item["cat"]
	var lvl: int = item["lvl"]
	if Company.equipped_level(cat_id) == lvl:
		_play("denied")
		_flash("Już zamontowane")
		return
	var blocker: String = _blocker(item)
	if blocker != "":
		_play("denied")
		_flash(blocker)
		return
	if Company.owns(cat_id, lvl):
		bench.request_equip(cat_id, lvl)
		_play("install")
		return
	var price: int = int(UpgradeCatalog.level(cat_id, lvl)["price"])
	if price >= CONFIRM_PRICE and _confirm.is_empty():
		_confirm = item
		_play("select")
		_refresh()
		return
	_confirm = {}
	bench.request_buy(cat_id, lvl)
	_play("buy")
	_play("install", 0.25)
	_refresh()


func _start_plate_edit() -> void:
	if bench.use_blocker() != "":
		_play("denied")
		_flash("Warsztat " + bench.use_blocker())
		return
	_editing = true
	_plate_edit.text = str(Company.extras.get("plate_text", Company.DEFAULT_PLATE))
	_plate_edit.visible = true
	_plate_edit.grab_focus()
	_plate_edit.select_all()
	_play("select")
	_refresh()


func _end_plate_edit(save: bool) -> void:
	if not _editing:
		return
	_editing = false
	_plate_edit.visible = false
	_plate_edit.release_focus()
	var text: String = Company.clean_plate(_plate_edit.text)
	if save and text != "":
		bench.request_plate_text(text)
		_play("install")
	else:
		_play("back")
	_refresh()


func _flash(text: String) -> void:
	_message.text = text
	_message_time = 2.5


# --- Wejście --------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not _shown or _closing:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
		return
	if _editing:
		if event.is_action_pressed("ui_cancel"):
			_end_plate_edit(false)
			get_viewport().set_input_as_handled()
		return  # resztę klawiszy dostaje pole tekstowe
	var key := event as InputEventKey
	var handled: bool = true
	if event.is_action_pressed("ui_up", true) or (key != null and key.pressed and key.physical_keycode == KEY_W):
		if _confirm.is_empty():
			_move(-1)
	elif event.is_action_pressed("ui_down", true) or (key != null and key.pressed and key.physical_keycode == KEY_S):
		if _confirm.is_empty():
			_move(1)
	elif event.is_action_pressed("ui_accept"):
		if _confirm.is_empty():
			_accept()
		else:
			_try_buy(_confirm)
	elif event.is_action_pressed("ui_cancel") or (key != null and key.pressed and not key.echo and key.physical_keycode == KEY_BACKSPACE):
		_back()
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _on_view_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		if button.button_index == MOUSE_BUTTON_LEFT:
			_dragging = button.pressed
		elif button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
			_back()
		elif button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			_distance = maxf(ORBIT_MIN, _distance - 0.4)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			_distance = minf(ORBIT_MAX, _distance + 0.4)
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		_yaw -= motion.relative.x * 0.008
		_yaw_target = _yaw


func _on_row_input(event: InputEvent, row: int) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed or _editing:
		return
	if button.button_index == MOUSE_BUTTON_LEFT:
		_stack.back()["index"] = _scroll + row
		if _confirm.is_empty():
			_accept()
		else:
			_try_buy(_confirm)
	elif button.button_index == MOUSE_BUTTON_RIGHT:
		_back()
	elif button.button_index == MOUSE_BUTTON_WHEEL_UP:
		_move(-1)
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_move(1)


func _on_row_hover(row: int) -> void:
	var index: int = _scroll + row
	if _editing or not _confirm.is_empty() or index == _index() or index >= _items().size():
		return
	_stack.back()["index"] = index
	_play("move")
	_refresh()


# --- Kamera -----------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _message_time > 0.0:
		_message_time -= delta
		if _message_time <= 0.0:
			_message.text = ""
	if not _shown or _closing or not is_instance_valid(bench.van):
		return
	_sway += delta
	if not _dragging:
		_yaw = lerp_angle(_yaw, _yaw_target, 1.0 - exp(-3.0 * delta))
	_camera.global_transform = _camera.global_transform.interpolate_with(_orbit_transform(), 1.0 - exp(-6.0 * delta))


## Kamera na okręgu wokół auta (kąt 0 = przód auta), lekko się buja. Hala jest wąska:
## gdy ściana zasłania, kamera idzie wyżej i patrzy bardziej z góry (odległość ta sama).
## Kadr przesunięty tak, żeby auto stało na prawo od listy.
func _orbit_transform() -> Transform3D:
	var van: Van = bench.van
	var center: Vector3 = van.global_position + Vector3.UP * LOOK_HEIGHT
	var yaw: float = _yaw + sin(_sway * 0.35) * 0.06
	var dir: Vector3 = van.global_basis * Vector3(sin(yaw), 0.0, cos(yaw))
	dir.y = 0.0
	dir = dir.normalized()
	var space := van.get_world_3d().direct_space_state
	var exclude: Array[RID] = [van.get_rid()]
	for body: Node in van.find_children("*", "CollisionObject3D", true, false):
		exclude.append((body as CollisionObject3D).get_rid())
	var pos: Vector3 = center + dir * 2.0 + Vector3.UP * 3.0
	var best: float = -1.0
	for lift: float in [0.0, 1.0, 2.0, 3.0, 4.0, 5.0]:
		var height: float = ORBIT_HEIGHT - LOOK_HEIGHT + lift + sin(_sway * 0.5) * 0.05
		var above: Vector3 = center + Vector3.UP * height
		if lift > 0.0 and _blocked(space, exclude, van.global_position + Vector3.UP * 1.5, above):
			break  # nad autem strop (np. antresola)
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
		if best >= minf(_distance * 0.92, 4.8):
			break
	var t := Transform3D(Basis.IDENTITY, pos).looking_at(center + Vector3.DOWN * 0.3, Vector3.UP)
	t.basis = Basis(Vector3.UP, deg_to_rad(FRAME_SHIFT_DEG)) * t.basis  # auto na prawo od listy
	return t


func _blocked(space: PhysicsDirectSpaceState3D, exclude: Array[RID], from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = exclude
	return not space.intersect_ray(query).is_empty()


# --- Interfejs -------------------------------------------------------------------------

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)

	# Reszta ekranu (widok auta): przeciąganie obraca kamerę, kółko przybliża, PPM = wstecz.
	var view := Control.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.gui_input.connect(_on_view_input)
	_root.add_child(view)

	_panel = VBoxContainer.new()
	_panel.position = Vector2(PANEL_X, PANEL_Y)
	_panel.custom_minimum_size = Vector2(PANEL_W, 0)
	_panel.size = Vector2(PANEL_W, 0)
	(_panel as VBoxContainer).add_theme_constant_override("separation", 0)
	_root.add_child(_panel)

	var banner := TextureRect.new()
	banner.texture = load(ICON_DIR + "banner.png")
	banner.custom_minimum_size = Vector2(PANEL_W, 122)
	banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(banner)

	# Pasek z nazwą listy i licznikiem "3/9".
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", _style(Color(0.05, 0.04, 0.08, 0.95), 0, 14))
	var head_row := HBoxContainer.new()
	head.add_child(head_row)
	_title = Label.new()
	_title.add_theme_font_override("font", UITheme.title_font())
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", UITheme.TAPE)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(_title)
	_counter = Label.new()
	_counter.add_theme_font_size_override("font_size", 22)
	_counter.add_theme_color_override("font_color", UITheme.MUTED)
	_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head_row.add_child(_counter)
	_panel.add_child(head)

	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 0)
	_panel.add_child(_rows_box)
	for i in VISIBLE_ROWS:
		var row := _build_row(i)
		_rows_box.add_child(row)
		_rows.append(row)

	# Opis zaznaczonej pozycji.
	var desc_box := PanelContainer.new()
	desc_box.add_theme_stylebox_override("panel", _style(Color(0.05, 0.04, 0.08, 0.88), 0, 14))
	_desc = Label.new()
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(PANEL_W - 28, 52)
	_desc.add_theme_font_size_override("font_size", 18)
	_desc.add_theme_color_override("font_color", UITheme.TEXT)
	desc_box.add_child(_desc)
	_panel.add_child(desc_box)

	# Osiągi: obecne + zysk/strata zaznaczonej części.
	var stats_box := PanelContainer.new()
	stats_box.add_theme_stylebox_override("panel", _style(Color(0.08, 0.07, 0.12, 0.92), 0, 14))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	stats_box.add_child(grid)
	for stat: Array in UpgradeCatalog.STATS:
		var name_label := Label.new()
		name_label.text = stat[0]
		name_label.custom_minimum_size = Vector2(160, 0)
		name_label.add_theme_font_size_override("font_size", 17)
		grid.add_child(name_label)
		var bar := StatBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(bar)
		_stat_bars.append(bar)
	_panel.add_child(stats_box)

	# Stopka: konto, komunikat, klawisze.
	var foot := PanelContainer.new()
	foot.add_theme_stylebox_override("panel", _style(Color(0.05, 0.04, 0.08, 0.95), 0, 14))
	var foot_col := VBoxContainer.new()
	foot.add_child(foot_col)
	var money_row := HBoxContainer.new()
	foot_col.add_child(money_row)
	var coins := TextureRect.new()
	coins.texture = load("res://assets/ui/hud/icon_coins.png")
	coins.custom_minimum_size = Vector2(34, 34)
	coins.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coins.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	money_row.add_child(coins)
	_money = Label.new()
	_money.add_theme_font_override("font", UITheme.title_font())
	_money.add_theme_font_size_override("font_size", 28)
	_money.add_theme_color_override("font_color", UITheme.TAPE)
	_money.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	money_row.add_child(_money)
	_message = Label.new()
	_message.add_theme_font_size_override("font_size", 17)
	_message.add_theme_color_override("font_color", UITheme.DANGER_HOVER)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(300, 0)
	money_row.add_child(_message)
	var hints := HBoxContainer.new()
	hints.add_theme_constant_override("separation", 8)
	foot_col.add_child(hints)
	_hints_row = hints
	for icon_name: String in ["", "buy", "back"]:
		if icon_name != "":
			var icon := TextureRect.new()
			icon.texture = load(ICON_DIR + "icon_%s.png" % icon_name)
			icon.custom_minimum_size = Vector2(26, 26)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			hints.add_child(icon)
		var hint := Label.new()
		hint.add_theme_font_size_override("font_size", 16)
		hint.add_theme_color_override("font_color", UITheme.MUTED)
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hints.add_child(hint)
		_hint_labels.append(hint)
	_panel.add_child(foot)

	# Potwierdzenie drogiego zakupu (zamiast listy klawiszy, nad stopką).
	_confirm_box = PanelContainer.new()
	_confirm_box.add_theme_stylebox_override("panel", _style(UITheme.PRIMARY, 0, 14))
	_confirm_label = Label.new()
	_confirm_label.add_theme_font_size_override("font_size", 20)
	_confirm_label.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_label.custom_minimum_size = Vector2(PANEL_W - 28, 0)
	_confirm_box.add_child(_confirm_label)
	_confirm_box.visible = false
	_panel.add_child(_confirm_box)

	# Tekst tablicy: pole w ramce potwierdzenia (Enter = zapisz, Esc = anuluj).
	_plate_edit = LineEdit.new()
	_plate_edit.max_length = Company.PLATE_MAX
	_plate_edit.placeholder_text = Company.DEFAULT_PLATE
	_plate_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plate_edit.add_theme_font_override("font", UITheme.title_font())
	_plate_edit.add_theme_font_size_override("font_size", 34)
	_plate_edit.custom_minimum_size = Vector2(PANEL_W, 60)
	_plate_edit.visible = false
	_plate_edit.text_changed.connect(func(t: String) -> void:
		var caret: int = _plate_edit.caret_column
		var up: String = t.to_upper()
		if up != t:
			_plate_edit.text = up
			_plate_edit.caret_column = caret
		_refresh_preview(_current()))  # tablica na aucie zmienia się przy pisaniu
	_plate_edit.text_submitted.connect(func(_t: String) -> void: _end_plate_edit(true))
	_panel.add_child(_plate_edit)
	_panel.move_child(_confirm_box, foot.get_index())
	_panel.move_child(_plate_edit, foot.get_index())


func _build_row(i: int) -> Control:
	var row := PanelContainer.new()
	row.custom_minimum_size = Vector2(PANEL_W, ROW_H)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_entered.connect(func() -> void: _on_row_hover(i))
	row.gui_input.connect(func(event: InputEvent) -> void: _on_row_input(event, i))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.custom_minimum_size = Vector2(38, 38)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(icon)
	var swatch := ColorRect.new()
	swatch.name = "Swatch"
	swatch.custom_minimum_size = Vector2(38, 30)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(swatch)
	var label := Label.new()
	label.name = "Label"
	label.add_theme_font_size_override("font_size", 22)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(label)
	var right := Label.new()
	right.name = "Right"
	right.add_theme_font_size_override("font_size", 20)
	right.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(right)
	var badge := TextureRect.new()
	badge.name = "Badge"
	badge.custom_minimum_size = Vector2(28, 28)
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(badge)
	return row


## Odświeża listę, opis, paski, kamerę i podgląd na aucie.
func _refresh() -> void:
	if _rows_box == null or _stack.is_empty():
		return
	var items: Array = _items()
	var index: int = clampi(_index(), 0, maxi(items.size() - 1, 0))
	_stack.back()["index"] = index
	if index < _scroll:
		_scroll = index
	elif index >= _scroll + VISIBLE_ROWS:
		_scroll = index - VISIBLE_ROWS + 1
	_scroll = clampi(_scroll, 0, maxi(items.size() - VISIBLE_ROWS, 0))
	_title.text = String(_stack.back()["title"]).to_upper()
	_counter.text = "%d/%d" % [index + 1, items.size()]
	for i in VISIBLE_ROWS:
		var row: Control = _rows[i]
		var n: int = _scroll + i
		row.visible = n < items.size()
		if row.visible:
			_fill_row(row, items[n], n == index)

	var item: Dictionary = _current()
	_desc.text = _describe(item)
	_money.text = ComputerScreen._money(Company.money)
	_confirm_box.visible = not _confirm.is_empty()
	if not _confirm.is_empty():
		var info: Dictionary = UpgradeCatalog.level(_confirm["cat"], _confirm["lvl"])
		_confirm_label.text = "Kupić „%s” za %s?\n[Enter] Tak     [Backspace] Nie" % [info["name"], ComputerScreen._money(int(info["price"]))]
	var accept_text: String = "Otwórz" if item.has("children") else ("Zmień tekst" if item.has("plate_text") else "Kup / zamontuj")
	_hint_labels[0].text = "[W/S] Wybór"
	_hint_labels[1].text = "[Enter] " + accept_text
	_hint_labels[2].text = "[Backspace] " + ("Wyjdź" if _stack.size() <= 1 else "Wstecz")
	if _editing:
		_hint_labels[0].text = "Wpisz tekst tablicy (max %d znaków)" % Company.PLATE_MAX
		_hint_labels[1].text = "[Enter] Zapisz"
		_hint_labels[2].text = "[Esc] Anuluj"
	_hints_row.visible = _confirm.is_empty()

	# Kamera: na otwartą kategorię albo na zaznaczoną na pierwszej liście.
	if _stack.size() > 1 and not item.has("children"):
		_yaw_target = float(_stack.back().get("focus", _yaw_target))
		if int(item.get("lvl", -1)) >= 0:
			_yaw_target = float(UpgradeCatalog.level(item["cat"], item["lvl"]).get("focus", _yaw_target))
	elif not item.is_empty():
		_yaw_target = _focus_of(item)
	_refresh_preview(item)


func _fill_row(row: Control, item: Dictionary, selected: bool) -> void:
	var icon := row.find_child("Icon", true, false) as TextureRect
	var swatch := row.find_child("Swatch", true, false) as ColorRect
	var label := row.find_child("Label", true, false) as Label
	var right := row.find_child("Right", true, false) as Label
	var badge := row.find_child("Badge", true, false) as TextureRect
	var text_color: Color = UITheme.TEXT_DARK if selected else UITheme.TEXT
	row.add_theme_stylebox_override("panel", _style(UITheme.PRIMARY if selected else Color(0.1, 0.085, 0.15, 0.9), 0, 14))
	label.text = item["label"]
	icon.texture = item.get("icon")
	icon.custom_minimum_size.x = 38.0
	icon.visible = icon.texture != null
	swatch.visible = false
	badge.texture = null
	right.text = ""
	var dim: bool = false

	if item.has("plate_text"):
		right.text = str(Company.extras.get("plate_text", Company.DEFAULT_PLATE))
		label.add_theme_color_override("font_color", text_color)
		right.add_theme_color_override("font_color", text_color)
		return
	if item.has("children"):
		if item["cat"] != "":
			right.text = UpgradeCatalog.level(item["cat"], Company.equipped_level(item["cat"]))["name"] + "  ›"
		else:
			right.text = "›"
	else:
		var cat_id: String = item["cat"]
		var lvl: int = item["lvl"]
		var info: Dictionary = UpgradeCatalog.level(cat_id, lvl)
		var color: Variant = _paint_color(cat_id, lvl)
		if color != null:
			swatch.visible = true
			swatch.color = color
		var livery: String = (info["mods"] as Dictionary).get("=livery", "")
		if livery != "":
			# Mały bus w okleinie: sama okleina to 16 MB, nie wczytujemy wszystkich naraz.
			icon.texture = load(livery.get_base_dir() + "/icons/" + livery.get_file().trim_prefix("livery_"))
			icon.custom_minimum_size.x = 66.0
			icon.visible = true
		if Company.equipped_level(cat_id) == lvl:
			badge.texture = load("res://assets/ui/hud/icon_check.png")
		elif lvl == 0:
			right.text = "Seryjne"
		elif Company.owns(cat_id, lvl):
			right.text = "Kupione"
		elif not Company.is_open(ProgressCatalog.part(cat_id, lvl)):
			badge.texture = load(ICON_DIR + "icon_lock.png")
			right.text = Company.lock_text(ProgressCatalog.part(cat_id, lvl))
			dim = true
		elif Company.deed_text(cat_id, lvl) != "":
			badge.texture = load(ICON_DIR + "icon_lock.png")
			right.text = "Za wyczyn"
			dim = true
		elif UpgradeCatalog.category(cat_id)["tiered"] and not Company.owns(cat_id, lvl - 1):
			badge.texture = load(ICON_DIR + "icon_lock.png")
			right.text = ComputerScreen._money(int(info["price"]))
			dim = true
		else:
			right.text = ComputerScreen._money(int(info["price"]))
			if Company.money < int(info["price"]):
				right.add_theme_color_override("font_color", UITheme.DANGER if selected else UITheme.DANGER_HOVER)
				label.add_theme_color_override("font_color", text_color)
				return
	label.add_theme_color_override("font_color", Color(text_color, 0.55) if dim else text_color)
	right.add_theme_color_override("font_color", Color(text_color, 0.55) if dim else text_color)


## Kolor próbki lakieru albo null (nie lakier). Fabryczny: kolory z modelu.
func _paint_color(cat_id: String, lvl: int) -> Variant:
	var factory: Dictionary = {"paint_cab": ["=cab_color", Color(0.9, 0.9, 0.92)],
			"paint_box": ["=box_color", Color(0.25, 0.62, 0.3)], "wheels": ["=rim_color", Color(0.7, 0.73, 0.82)],
			"tint": ["=tint", Color(0.21, 0.29, 0.34)], "neon": ["=neon_color", Color(0.08, 0.08, 0.1)], "lights": ["=lights", Color(0.35, 0.33, 0.3)]}
	if not factory.has(cat_id):
		return null
	var spec: Array = factory[cat_id]
	var c: Color = (UpgradeCatalog.level(cat_id, lvl)["mods"] as Dictionary).get(spec[0], spec[1])
	c.a = 1.0
	return c


func _describe(item: Dictionary) -> String:
	if item.is_empty():
		return ""
	if item.has("plate_text"):
		return "Własny napis na obu tablicach, za darmo. Litery, cyfry, spacja i myślnik."
	if item.has("children"):
		if item["cat"] == "":
			return str(item.get("desc", ""))
		return UpgradeCatalog.level(item["cat"], Company.equipped_level(item["cat"]))["desc"]
	var text: String = UpgradeCatalog.level(item["cat"], item["lvl"])["desc"]
	var blocker: String = _blocker(item) if Company.equipped_level(item["cat"]) != item["lvl"] else ""
	return text + ("\n" + blocker if blocker != "" else "")


## Paski: obecne auto vs. auto z zaznaczoną częścią. Lakier od razu widać na aucie.
func _refresh_preview(item: Dictionary) -> void:
	var trial: Dictionary = Company.equipped.duplicate()
	if not item.is_empty() and not item.has("children") and not item.has("plate_text"):
		trial[item["cat"]] = item["lvl"]
	var now: Dictionary = Company.van_params()
	var after: Dictionary = UpgradeCatalog.params(trial)
	for i in UpgradeCatalog.STATS.size():
		var stat: Array = UpgradeCatalog.STATS[i]
		var a: float = UpgradeCatalog.stat_value(stat[1], now)
		var b: float = UpgradeCatalog.stat_value(stat[1], after)
		_stat_bars[i].set_values(inverse_lerp(stat[2], stat[3], a), inverse_lerp(stat[2], stat[3], b))
	if is_instance_valid(bench.van):
		bench.van.preview_paint(after["cab_color"], after["box_color"])
		var style := bench.van.get_node_or_null("Style") as VanStyle
		if style != null:
			style.preview(after, _plate_edit.text if _editing else "")
			var horn: String = str(after["horn"])
			if not item.is_empty() and item.get("cat", "") == "horn" and not item.has("children") and horn != _last_horn:
				style.play_horn_local(horn)
			_last_horn = horn if item.get("cat", "") == "horn" else ""


# --- Dźwięk i pomocnicze ----------------------------------------------------------------

func _build_audio() -> void:
	for sound: String in ["move", "select", "back", "buy", "install", "denied"]:
		var path: String = SOUND_DIR + sound + ".wav"
		if not ResourceLoader.exists(path):
			continue
		var p := AudioStreamPlayer.new()
		p.stream = load(path)
		p.volume_db = -8.0 if sound == "move" else -3.0
		p.max_polyphony = 3
		add_child(p)
		_sounds[sound] = p


func _play(sound: String, delay: float = 0.0) -> void:
	var p := _sounds.get(sound) as AudioStreamPlayer
	if p == null:
		return
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(func() -> void:
			if is_instance_valid(p):
				p.play())
	else:
		p.play()


func _style(bg: Color, radius: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.55
	s.content_margin_bottom = pad * 0.55
	return s


func _set_hud(shown: bool) -> void:
	if not is_instance_valid(player):
		return
	var hud := player.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = shown


## Pasek osiągu bez liczb: obecna wartość, a po zmianie części zielony (zysk) albo czerwony
## (strata) kawałek. Podzielony na równe klocki.
class StatBar extends Control:
	const BLOCKS: int = 5
	const GAP: float = 4.0
	var current: float = 0.0
	var preview: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 13)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_values(now: float, after: float) -> void:
		current = clampf(now, 0.04, 1.0)
		preview = clampf(after, 0.04, 1.0)
		queue_redraw()

	func _draw() -> void:
		var low: float = minf(current, preview)
		var high: float = maxf(current, preview)
		var change: Color = UITheme.SUCCESS if preview > current else UITheme.DANGER
		var w: float = (size.x - GAP * (BLOCKS - 1)) / BLOCKS
		for i in BLOCKS:
			var x: float = i * (w + GAP)
			draw_rect(Rect2(x, 0, w, size.y), Color(1, 1, 1, 0.13))
			var a: float = clampf(low * BLOCKS - i, 0.0, 1.0)
			var b: float = clampf(high * BLOCKS - i, 0.0, 1.0)
			if b > a:
				draw_rect(Rect2(x + w * a, 0, w * (b - a), size.y), change)
			if a > 0.0:
				draw_rect(Rect2(x, 0, w * a, size.y), UITheme.TAPE)
