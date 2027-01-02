class_name ModShopMenu
extends CanvasLayer
## Warsztat: karta zlecenia na podkładce po lewej (Clipboard), auto w kadrze po prawej. Tworzy go Workbench
## u gracza, który podszedł do stołu (E). Zdjęcia części to rendery z modelu busa (tools/ui/menu_render.py, PARTS).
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
const PANEL_W: float = 520.0         ## szerokość treści na kartce
const PANEL_X: float = 44.0
const PANEL_Y: float = 54.0          ## nad deską wystaje klips
const PANEL_HIDE: float = -760.0
const LIST_H: float = 460.0          ## stała wysokość listy, wiersze dzielą ją między siebie
const VISIBLE_ROWS: int = 10
## Ile wierszy najwyżej -> ich wysokość.
const ROW_SIZES: Array = [[5, 92.0], [8, 57.0], [VISIBLE_ROWS, 46.0]]
## Od tej ceny kupno trzeba potwierdzić.
const CONFIRM_PRICE: int = 2000
## Kamera: odległość od auta (min/max), wysokość, punkt patrzenia, przesunięcie kadru w prawo.
const ORBIT_MIN: float = 4.2
const ORBIT_MAX: float = 9.0
const ORBIT_HEIGHT: float = 1.9
const LOOK_HEIGHT: float = 0.9
const FRAME_SHIFT_DEG: float = 13.0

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
var _panel: Clipboard
var _counter: Label
var _rows_box: VBoxContainer
var _rows: Array[PartRow] = []
var _scroll_bar: Control
var _desc: Label
var _refusal: Label
var _stat_bars: Array[StatBar] = []
var _money: Label
var _message: Label
var _hints: KeyText
var _slip: BossNote                  ## paragon: pytanie przed drogim zakupem
var _slip_text: Label
var _slip_price: Label
var _plate_box: Control
var _plate_edit: LineEdit
var _editing: bool = false
var _last_horn: String = ""
var _sounds: Dictionary = {}
var _hung: Array[Node3D] = []        ## rower pod sufitem hali, schowany na czas menu, bo wisi przed samą kamerą


func _ready() -> void:
	layer = 20
	Settings.menu_open = true  # blokuje ruch, E i chwytanie
	player.grabber.release()
	_set_hud(false)  # kompas i klawisze gracza nie nakładają się na menu
	for node: Node in bench.get_parent().find_children("*", "Node3D", true, false):
		if node.scene_file_path.ends_with("/rower.glb"):
			(node as Node3D).visible = false
			_hung.append(node as Node3D)
	_build_tree()
	_build_audio()

	_camera = Camera3D.new()
	_camera.fov = 58.0
	_camera.cull_mask = player.camera.cull_mask
	add_child(_camera)
	_camera.global_transform = player.camera.global_transform
	_camera.make_current()
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_camera, "global_transform", _orbit_transform(), ZOOM_TIME)
	tween.tween_callback(Couch.owned(self, _show_menu))

	_build_ui()
	_panel.modulate.a = 0.0
	_panel.position.x = PANEL_HIDE
	Company.changed.connect(_refresh)
	bench.state_changed.connect(_refresh)
	_stack = [{"title": "Upgrades", "items": _root_items, "index": 0}]
	_refresh()


func _exit_tree() -> void:
	Couch.as_owner(self, func() -> void: Settings.menu_open = false)
	ComputerScreen.set_cursor(false)
	_set_hud(true)
	for node: Node3D in _hung:
		if is_instance_valid(node):
			node.visible = true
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
	Couch.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_panel, "position:x", PANEL_HIDE, 0.22)
	if is_instance_valid(player):
		tween.tween_property(_camera, "global_transform", player.camera.global_transform, ZOOM_TIME * 0.8)
	tween.tween_callback(Couch.owned(self, func() -> void:
		closed.emit()
		queue_free()))


func _show_menu() -> void:
	_shown = true
	add_to_group("pad_screen")
	Couch.mouse_mode = Input.MOUSE_MODE_VISIBLE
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
				levels.append({"label": "Plate Text", "cat": "plate", "lvl": -1, "plate_text": true})
			entries.append({"label": c["name"], "icon": _icon(cat_id), "cat": cat_id, "lvl": -1, "children": levels})
		_root_items.append({"label": g[1], "icon": _icon("group_" + str(g[0])), "cat": "", "lvl": -1,
				"children": entries, "desc": g[2], "focus": float(g[3])})


## Zdjęcie kategorii albo grupy.
const PICTURES: Dictionary = {"group_mech": "narzedzia", "group_body": "bus", "group_wheels": "kolo_felga", "group_paint": "farba", "group_lights": "reflektor",
	"engine": "silnik", "brakes": "hamulec", "suspension": "zawieszenie", "cargo": "czesc_cargo", "paint_cab": "spray", "paint_box": "spray", "wheels": "felga_kolor", "tint": "szyba",
	"lights": "reflektor", "plate": "tablica_nowa", "horn": "klakson", "tires": "czesc_tires", "drive": "naped", "nitro": "czesc_nitro", "height": "bus_lift", "tailgate": "klapa",
	"exhaust": "czesc_exhaust", "livery": "naklejka", "bumper": "czesc_bumper", "grille": "czesc_grille", "roof": "czesc_roof", "skirt": "czesc_skirt", "spoiler": "czesc_spoiler", "bling": "czesc_bling",
	"rims": "czesc_rims", "finish": "wykonczenie", "neon": "neon"}


func _icon(cat_id: String) -> Texture2D:
	return RenderBox.texture(PICTURES[cat_id]) if PICTURES.has(cat_id) else null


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
		return "Mod Shop " + bench_block
	if Company.owns(item["cat"], item["lvl"]):
		return ""
	return Company.buy_blocker(item["cat"], item["lvl"])


func _try_buy(item: Dictionary) -> void:
	var cat_id: String = item["cat"]
	var lvl: int = item["lvl"]
	if Company.equipped_level(cat_id) == lvl:
		_play("denied")
		_flash("Already installed")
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
		_flash("Mod Shop " + bench.use_blocker())
		return
	_editing = true
	_plate_edit.text = str(Company.extras.get("plate_text", Company.DEFAULT_PLATE))
	_plate_box.visible = true
	_plate_edit.grab_focus()
	_plate_edit.select_all()
	_play("select")
	_refresh()


func _end_plate_edit(save: bool) -> void:
	if not _editing:
		return
	_editing = false
	_plate_box.visible = false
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
	_hints.visible = false


# --- Wejście --------------------------------------------------------------------------

## Pad: krzyżak chodzi po liście, ✕ wybiera, prawa gałka obraca auto.
func pad_job(button: String) -> String:
	if _editing:
		return ""
	return {Pad.UP: "ui_up", Pad.DOWN: "ui_down", Pad.CROSS: "ui_accept"}.get(button, "")


func pad_look(stick: Vector2) -> bool:
	_yaw -= stick.x * 2.4
	_yaw_target = _yaw
	_distance = clampf(_distance + stick.y * 4.0, ORBIT_MIN, ORBIT_MAX)
	return true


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
			_hints.visible = true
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
	_root.theme = UITheme.paper_theme()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_root)

	# Reszta ekranu (widok auta): przeciąganie obraca kamerę, kółko przybliża, PPM = wstecz.
	var view := Control.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.gui_input.connect(_on_view_input)
	_root.add_child(view)

	var banner := TextureRect.new()                    # szyld nad autem
	banner.texture = load(ICON_DIR + "banner.png")
	banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.anchor_left = 1.0
	banner.anchor_right = 1.0
	banner.offset_left = -486.0
	banner.offset_right = -36.0
	banner.offset_top = 26.0
	banner.offset_bottom = 124.0
	banner.pivot_offset = Vector2(225, 49)
	banner.rotation_degrees = 1.5
	_root.add_child(banner)

	_panel = Clipboard.new("", PANEL_W, "WORK ORDER 21-C   FASTER, LOUDER, STILL A VAN")
	_panel.position = Vector2(PANEL_X, PANEL_Y)
	_panel.body.add_theme_constant_override("separation", 5)
	_root.add_child(_panel)
	_counter = Label.new()
	_counter.theme_type_variation = "MutedLabel"
	_panel.side.add_child(_counter)

	var list := Control.new()
	list.custom_minimum_size = Vector2(PANEL_W, LIST_H)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.body.add_child(list)
	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 0)
	_rows_box.size = Vector2(PANEL_W, 0)
	list.add_child(_rows_box)
	for i in VISIBLE_ROWS:
		var row := PartRow.new()
		row.mouse_entered.connect(_on_row_hover.bind(i))
		row.gui_input.connect(_on_row_input.bind(i))
		_rows_box.add_child(row)
		_rows.append(row)
	_scroll_bar = Control.new()                        # ile listy widać, gdy jest dłuższa niż kartka
	_scroll_bar.position = Vector2(PANEL_W + 12.0, 0)
	_scroll_bar.size = Vector2(8, LIST_H)
	_scroll_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll_bar.draw.connect(_draw_scroll)
	list.add_child(_scroll_bar)

	# Opis zaznaczonej pozycji, a pod nim powód, dla którego nie da się jej kupić.
	var about := VBoxContainer.new()
	about.custom_minimum_size = Vector2(PANEL_W, 70.0)
	about.add_theme_constant_override("separation", -2)
	_panel.body.add_child(about)
	_desc = _text(about, 19, Color("4a3826"), 600)
	_refusal = _text(about, 18, PartRow.RED, 800)

	# Osiągi: miarka pokazuje obecne auto, a kolorowy kawałek zysk albo stratę zaznaczonej części.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 1)
	_panel.body.add_child(grid)
	for stat: Array in UpgradeCatalog.STATS:
		var name_label := Label.new()
		name_label.text = stat[0]
		name_label.custom_minimum_size = Vector2(168, 0)
		name_label.add_theme_font_override("font", UITheme.app_font(700, -4))
		name_label.add_theme_font_size_override("font_size", 18)
		grid.add_child(name_label)
		var bar := StatBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(bar)
		_stat_bars.append(bar)

	_panel.body.add_child(HSeparator.new())
	_money = _panel.field("Company account")
	_money.add_theme_font_size_override("font_size", 28)
	var foot := Control.new()                          # podpowiedzi klawiszy albo komunikat w tym samym miejscu
	foot.custom_minimum_size = Vector2(PANEL_W, 38.0)
	_panel.body.add_child(foot)
	_hints = KeyText.new()
	_hints.color = Color("5a4632")
	_hints.font_size = 18
	foot.add_child(_hints)
	_message = Label.new()
	_message.set_anchors_preset(Control.PRESET_FULL_RECT)
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.clip_text = true
	_message.add_theme_font_override("font", UITheme.app_font(800, -2))
	_message.add_theme_font_size_override("font_size", 21)
	_message.add_theme_color_override("font_color", PartRow.RED)
	foot.add_child(_message)
	_build_slip()
	_build_plate()


func _text(into: Control, font_size: int, color: Color, weight: int) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = PANEL_W
	l.add_theme_font_override("font", UITheme.app_font(weight, -4))
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	into.add_child(l)
	return l


## Paragon obok podkładki: pytanie przed drogim zakupem. Działa klawiszami i myszą.
func _build_slip() -> void:
	_slip = BossNote.new("Are you sure?")
	_slip.width = 330.0
	_slip.mouse_filter = Control.MOUSE_FILTER_STOP
	_slip.visible = false
	_root.add_child(_slip)
	_slip_text = _slip.text("", 23, BossNote.INK, null, 800)
	_slip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_slip_text.custom_minimum_size.x = 330.0
	var sum: PanelContainer = BossNote.tag("", Color("ffc552"), 30)
	sum.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_slip.body.add_child(sum)
	_slip_price = sum.get_child(0) as Label
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_slip.body.add_child(row)
	for b: Array in [["Buy It", "PrimaryButton", func() -> void: _try_buy(_confirm)], ["Changed My Mind", "", _back]]:
		var button := Button.new()
		button.text = b[0]
		button.theme_type_variation = b[1]
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(b[2])
		row.add_child(button)
	var keys := KeyText.new()
	keys.color = Color("5a4632")
	keys.text = "[Enter] yes   [Backspace] no"
	_slip.body.add_child(keys)


## Własny napis: pisze się wprost po tablicy rejestracyjnej (Enter = zapisz, Esc = anuluj).
func _build_plate() -> void:
	_plate_box = Control.new()
	_plate_box.size = Vector2(400, 160)
	_plate_box.visible = false
	_root.add_child(_plate_box)
	var picture := TextureRect.new()
	picture.texture = RenderBox.texture("tablica")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate_box.add_child(picture)
	_plate_edit = LineEdit.new()
	_plate_edit.max_length = Company.PLATE_MAX
	_plate_edit.placeholder_text = Company.DEFAULT_PLATE
	_plate_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plate_edit.position = Vector2(96, 34)
	_plate_edit.size = Vector2(268, 90)
	for box: String in ["normal", "focus", "read_only"]:
		_plate_edit.add_theme_stylebox_override(box, StyleBoxEmpty.new())
	_plate_edit.add_theme_font_override("font", UITheme.app_font(800, 0))
	_plate_edit.add_theme_font_size_override("font_size", 50)
	_plate_edit.add_theme_color_override("font_color", Color("2a2422"))
	_plate_edit.text_changed.connect(func(t: String) -> void:
		var caret: int = _plate_edit.caret_column
		var up: String = t.to_upper()
		if up != t:
			_plate_edit.text = up
			_plate_edit.caret_column = caret
		_refresh_preview(_current()))  # tablica na aucie zmienia się przy pisaniu
	_plate_edit.text_submitted.connect(func(_t: String) -> void: _end_plate_edit(true))
	_plate_box.add_child(_plate_edit)


func _draw_scroll() -> void:
	var count: int = _items().size()
	if count <= VISIBLE_ROWS:
		return
	var slot := StyleBoxFlat.new()
	slot.set_corner_radius_all(4)
	slot.bg_color = Color("e4d4b2")
	_scroll_bar.draw_style_box(slot, Rect2(0, 0, 7, LIST_H - 4.0))
	slot.bg_color = Color("b98f5c")
	_scroll_bar.draw_style_box(slot, Rect2(0, (LIST_H - 4.0) * _scroll / count, 7, (LIST_H - 4.0) * VISIBLE_ROWS / count))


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
	_panel.title.text = String(_stack.back()["title"])
	_counter.text = "%d of %d" % [index + 1, items.size()]
	var row_h: float = 46.0
	for step: Array in ROW_SIZES:
		if items.size() <= int(step[0]):
			row_h = step[1]
			break
	for i in VISIBLE_ROWS:
		var row: PartRow = _rows[i]
		var n: int = _scroll + i
		row.visible = n < items.size()
		if row.visible:
			row.custom_minimum_size = Vector2(PANEL_W, row_h)
			_fill_row(row, items[n], n == index)
	_rows_box.reset_size()
	_scroll_bar.queue_redraw()

	var item: Dictionary = _current()
	_desc.text = "" if item.has("desc") else BossNote.glue(_describe(item))      # opis grupy stoi już w jej wierszu
	_refusal.text = _why_not(item)
	_money.text = ComputerScreen._money(Company.money)
	_slip.visible = not _confirm.is_empty()
	if _slip.visible:
		var info: Dictionary = UpgradeCatalog.level(_confirm["cat"], _confirm["lvl"])
		_slip_text.text = "%s: %s" % [UpgradeCatalog.category(_confirm["cat"])["name"], info["name"]]
		_slip_price.text = ComputerScreen._money(int(info["price"]))
	var spot: float = _panel.position.y + 150.0 + (index - _scroll) * row_h        # przy zaznaczonym wierszu
	_slip.position = Vector2(PANEL_X + _panel.size.x + 62.0, clampf(spot - 60.0, 90.0, _root.size.y - 420.0))
	_plate_box.position = Vector2(PANEL_X + _panel.size.x + 40.0, clampf(spot - 60.0, 90.0, _root.size.y - 260.0))
	var accept_text: String = "open" if item.has("children") else ("change the text" if item.has("plate_text") else "buy, install")
	_hints.text = "[W] [S] choose   [Enter] %s   [Backspace] %s" % [accept_text, "exit" if _stack.size() <= 1 else "back"]
	if _editing:
		_hints.text = "[Enter] save   [Esc] cancel   (up to %d characters)" % Company.PLATE_MAX
	_hints.visible = _message.text == ""

	# Kamera: na otwartą kategorię albo na zaznaczoną na pierwszej liście.
	if _stack.size() > 1 and not item.has("children"):
		_yaw_target = float(_stack.back().get("focus", _yaw_target))
		if int(item.get("lvl", -1)) >= 0:
			_yaw_target = float(UpgradeCatalog.level(item["cat"], item["lvl"]).get("focus", _yaw_target))
	elif not item.is_empty():
		_yaw_target = _focus_of(item)
	_refresh_preview(item)


func _fill_row(row: PartRow, item: Dictionary, selected: bool) -> void:
	row.selected = selected
	row.label = item["label"]
	row.note = item.get("desc", "")
	row.picture = item.get("icon")
	row.tint = Color.WHITE
	row.wide = false
	row.overlay = null
	row.swatch = Color.TRANSPARENT
	row.right = ""
	row.tag = Color.TRANSPARENT
	row.locked = false
	row.installed = false
	row.arrow = item.has("children")
	if item.has("plate_text"):
		row.right = str(Company.extras.get("plate_text", Company.DEFAULT_PLATE))
	elif item.has("children"):
		if item["cat"] != "":
			row.right = UpgradeCatalog.level(item["cat"], Company.equipped_level(item["cat"]))["name"]
			if item["cat"] in ["paint_cab", "paint_box"]:                                     # spray w kolorze, który jest na aucie
				row.overlay = RenderBox.texture("spray_kolor")
				row.tint = _paint_color(item["cat"], Company.equipped_level(item["cat"]))
	else:
		var cat_id: String = item["cat"]
		var lvl: int = item["lvl"]
		var info: Dictionary = UpgradeCatalog.level(cat_id, lvl)
		row.picture = null                            # ikony mają kategorie, tu tylko próbki kolorów i miniatury oklein
		var color: Variant = _paint_color(cat_id, lvl)
		if color != null:
			row.swatch = color
		elif cat_id == "plate":
			row.swatch = VanStyle.PLATE_STYLES[lvl][0]
		var livery: String = (info["mods"] as Dictionary).get("=livery", "")
		if livery != "":
			# Mały bus w okleinie: sama okleina to 16 MB, nie wczytujemy wszystkich naraz.
			row.picture = load(livery.get_base_dir() + "/icons/" + livery.get_file().trim_prefix("livery_"))
			row.wide = true
		if Company.equipped_level(cat_id) == lvl:
			row.right = "installed"
			row.installed = true
		elif lvl == 0:
			row.right = "stock"
		elif Company.owns(cat_id, lvl):
			row.right = "owned"
		elif not Company.is_open(ProgressCatalog.part(cat_id, lvl)) or Company.deed_text(cat_id, lvl) != "":
			var lock: String = Company.lock_text(ProgressCatalog.part(cat_id, lvl)).to_lower()       # ranga albo wyczyn, szczegóły w opisie
			row.right = lock if lock != "" else "for a feat"
			row.locked = true
			row.tag = Color("d9cbb2")
		else:
			row.right = ComputerScreen._money(int(info["price"]))
			row.locked = UpgradeCatalog.category(cat_id)["tiered"] and not Company.owns(cat_id, lvl - 1)
			row.tag = Color("d9cbb2") if row.locked else (Color("ffd36b") if Company.money >= int(info["price"]) else Color("ef8d7a"))
	row.queue_redraw()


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
		return "Your own text on both plates, for free. Letters, digits, space and dash."
	if item.has("children"):
		if item["cat"] == "":
			return str(item.get("desc", ""))
		return UpgradeCatalog.level(item["cat"], Company.equipped_level(item["cat"]))["desc"]
	return UpgradeCatalog.level(item["cat"], item["lvl"])["desc"]


## Czemu zaznaczonej części nie da się teraz kupić ani założyć (pusty = można).
func _why_not(item: Dictionary) -> String:
	if item.is_empty() or item.has("children") or item.has("plate_text") or Company.equipped_level(item["cat"]) == item["lvl"]:
		return ""
	return _blocker(item)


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


func _set_hud(shown: bool) -> void:
	if not is_instance_valid(player):
		return
	var hud := player.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = shown


## Pasek osiągu bez liczb: miarka do obecnej wartości, a po zmianie części zielony (zysk) albo czerwony (strata) kawałek.
class StatBar extends Control:
	var current: float = 0.0
	var preview: float = 0.0
	var _a: float = 0.0
	var _b: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 24)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_values(now: float, after: float) -> void:
		current = clampf(now, 0.04, 1.0)
		preview = clampf(after, 0.04, 1.0)

	func _process(delta: float) -> void:
		if not is_equal_approx(_a, current) or not is_equal_approx(_b, preview):
			_a = move_toward(_a, current, delta * 2.5)
			_b = move_toward(_b, preview, delta * 2.5)
			queue_redraw()

	func _draw() -> void:
		draw_style_box(TapeBar._groove(), Rect2(0, 2, size.x, 20))
		var tape: Texture2D = RenderBox.texture("miarka")
		var full: float = size.x - 10.0
		var low: float = full * minf(_a, _b)
		var high: float = full * maxf(_a, _b)
		draw_texture_rect_region(tape, Rect2(5, 5, low, 14), Rect2(0, 0, low * 2.0, 28))
		if high - low > 1.0:
			var change: Color = Color(0.45, 1.05, 0.50) if _b > _a else Color(1.05, 0.38, 0.32)
			draw_texture_rect_region(tape, Rect2(5.0 + low, 5, high - low, 14), Rect2(low * 2.0, 0, (high - low) * 2.0, 28), change)
