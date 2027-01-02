class_name FurnitureScreen
extends CanvasLayer
## Lista mebli trybu kreatywnego (klawisz B): podkładka z działami, wyszukiwarką i kartami ze zdjęciem. Kliknięcie daje mebel
## pod celownik (Builder.pick). Pamięta ostatni dział i miejsce na liście.

const LEFT: float = 60.0
const TOP: float = 78.0
const WIDTH: float = 980.0
const COLUMNS: int = 6
const LIST_H: float = 612.0

static var _group: int = 0
static var _scrolled: int = 0

var builder: Builder
var _root: Control
var _tabs: Array[Button] = []
var _search: LineEdit
var _scroll: ScrollContainer
var _grid: GridContainer
var _empty: Label
var _photos: FurniturePhotos
var _cards: Dictionary = {}           ## model -> Card


func _ready() -> void:
	layer = 14                         # pod menu pauzy
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.paper_theme()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_root)
	_photos = FurniturePhotos.new()
	_photos.ready_one.connect(func(model: String) -> void:
		if _cards.has(model):
			(_cards[model] as Card).show_photo())
	add_child(_photos)
	_build()
	var clicks := ClickSounds.new()
	clicks.cursor = true
	add_child(clicks)
	Settings.menu_open = true
	Couch.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ComputerScreen.set_cursor(true)
	_fill()
	_scroll.set_deferred("scroll_vertical", _scrolled)
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.12)


func _exit_tree() -> void:
	ComputerScreen.set_cursor(false)
	Couch.as_owner(self, func() -> void: Settings.menu_open = false)


func close() -> void:
	if _search.text == "":
		_scrolled = _scroll.scroll_vertical
	Couch.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()


func _input(event: InputEvent) -> void:
	# B zamyka tak samo, jak otwiera, chyba że właśnie pisze się w wyszukiwarce.
	if event.is_action_pressed("ui_cancel") or (event.is_action_pressed("build") and not _search.has_focus()):
		get_viewport().set_input_as_handled()
		close()


func _process(_delta: float) -> void:
	if not Company.creative or not is_instance_valid(builder):     # poziom się zmienił albo gospodarz wyszedł
		close()


func _build() -> void:
	var sheet := Clipboard.new("Furniture", WIDTH, "FORM 5-F   TAKE WHAT YOU WANT. NOBODY IS COUNTING.")
	sheet.position = Vector2(LEFT, TOP)
	_root.add_child(sheet)
	_search = LineEdit.new()
	_search.placeholder_text = "Search furniture"
	_search.custom_minimum_size.x = 300.0
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t: String) -> void: _fill())
	_search.text_submitted.connect(func(_t: String) -> void: _search.release_focus())
	sheet.side.add_child(_search)
	var back := Button.new()
	back.text = "‹ Back"
	back.theme_type_variation = "SmallButton"
	back.focus_mode = Control.FOCUS_NONE
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back.pressed.connect(close)
	sheet.side.add_child(back)

	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 7)
	flow.add_theme_constant_override("v_separation", 7)
	flow.custom_minimum_size.x = WIDTH
	sheet.body.add_child(flow)
	var groups: Array = FurnitureCatalog.groups()
	_group = clampi(_group, 0, groups.size() - 1)
	for i in groups.size():
		var tab := Button.new()
		tab.text = groups[i][0]
		tab.theme_type_variation = "TabButton"
		tab.add_theme_font_size_override("font_size", 18)
		tab.toggle_mode = true
		tab.focus_mode = Control.FOCUS_NONE
		tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tab.pressed.connect(_open_group.bind(i))
		flow.add_child(tab)
		_tabs.append(tab)

	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(WIDTH, LIST_H)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.body.add_child(_scroll)
	var margin := MarginContainer.new()             # miejsce na cienie kart i pasek przewijania
	for side: Array in [["left", 5], ["top", 5], ["right", 16], ["bottom", 10]]:
		margin.add_theme_constant_override("margin_" + side[0], side[1])
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(margin)
	var col := VBoxContainer.new()
	margin.add_child(col)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 9)
	_grid.add_theme_constant_override("v_separation", 9)
	col.add_child(_grid)
	_empty = Label.new()
	_empty.text = "No furniture like that. Try a shorter word."
	_empty.theme_type_variation = "MutedLabel"
	col.add_child(_empty)


func _open_group(index: int) -> void:
	_group = index
	_search.text = ""
	_scrolled = 0
	_scroll.scroll_vertical = 0
	_fill()


func _fill() -> void:
	var looking: bool = _search.text.strip_edges() != ""
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == _group and not looking)
	for c: Node in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_cards.clear()
	var list: Array = FurnitureCatalog.search(_search.text) if looking else FurnitureCatalog.groups()[_group][1]
	var models: Array[String] = []
	var wide: float = (WIDTH - 21.0 - 9.0 * (COLUMNS - 1)) / COLUMNS
	for it: Dictionary in list:
		var card := Card.new()
		card.item = it
		card.custom_minimum_size = Vector2(wide, wide + 34.0)
		card.pressed.connect(_pick.bind(it))
		_grid.add_child(card)
		_cards[it["model"]] = card
		models.append(it["model"])
	_empty.visible = list.is_empty()
	_photos.want(models)


func _pick(item: Dictionary) -> void:
	close()
	if is_instance_valid(builder):
		builder.pick(item)


## Karta mebla: zdjęcie i nazwa. Póki zdjęcia nie ma, stoi pudło.
class Card extends Button:
	const PAPER := Color("fff7e8")
	const HOVER := Color("ffe2a0")
	var item: Dictionary
	var _photo: TextureRect

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = item["name"]
		for state: Array in [["normal", PAPER], ["hover", HOVER], ["pressed", HOVER.darkened(0.08)], ["hover_pressed", HOVER.darkened(0.08)]]:
			add_theme_stylebox_override(state[0], RenderBox.make("karta", state[1], 8.0, 6.0))
		var col := VBoxContainer.new()
		col.set_anchors_preset(Control.PRESET_FULL_RECT)
		col.offset_left = 8.0
		col.offset_right = -8.0
		col.offset_top = 7.0
		col.offset_bottom = -7.0
		col.add_theme_constant_override("separation", 0)
		add_child(col)
		_photo = TextureRect.new()
		_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_photo.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(_photo)
		var l := Label.new()
		l.text = item["name"]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.max_lines_visible = 2
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.custom_minimum_size.y = 42.0
		l.add_theme_font_override("font", UITheme.app_font(700, -4))
		l.add_theme_font_size_override("font_size", 17)
		col.add_child(l)
		for c: Control in [col, _photo, l]:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		show_photo()

	func show_photo() -> void:
		var picture: Texture2D = FurniturePhotos.of(item["model"])
		_photo.texture = picture if picture != null else RenderBox.texture("pudelko")
		_photo.modulate = Color.WHITE if picture != null else Color(1, 1, 1, 0.25)
