class_name DesktopIcon
extends Control
## Ikona aplikacji na pulpicie: kafelek z obrazkiem i podpis (z obrysem - czytelny na każdej
## tapecie). Kafelek: assets/ui/ikony/<id>.svg (tools/ui/ikony.py), a gdy go nie ma, gradient i ComputerGlyph. Najechanie podświetla, kliknięcie otwiera aplikację. Odznaka w rogu (np. liczba
## nowych zleceń).

signal activated
signal refused                       ## kliknięcie w zamkniętą aplikację (kłódka)

const W: float = 136.0
const TILE: float = 86.0

var info: Dictionary
var badge: String = ""
var badge_color: Color = UITheme.DANGER
var lock: String = ""                ## np. "Od rangi 4": aplikacja jeszcze zamknięta
var _padlock: TextureRect
var _hover: float = 0.0
var _tile: Control


func _ready() -> void:
	custom_minimum_size = Vector2(W, TILE + 56.0)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Open: %s" % info.get("title", "")
	_tile = make_tile(info, TILE)
	_tile.position = Vector2((W - TILE) * 0.5, 8.0)
	_tile.pivot_offset = Vector2(TILE, TILE) * 0.5
	add_child(_tile)
	mouse_entered.connect(func() -> void: _animate(1.0))
	mouse_exited.connect(func() -> void: _animate(0.0))
	set_badge(badge, badge_color)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_tile.scale = Vector2(0.92, 0.92)
		else:
			_tile.create_tween().tween_property(_tile, "scale", Vector2.ONE * (1.0 + 0.06 * _hover), 0.1)
			if Rect2(Vector2.ZERO, size).has_point(event.position):
				(activated if lock == "" else refused).emit()
		accept_event()


func _animate(target: float) -> void:
	var tw := create_tween().set_parallel()
	tw.tween_method(func(v: float) -> void:
		_hover = v
		queue_redraw(), _hover, target, 0.12)
	tw.tween_property(_tile, "scale", Vector2.ONE * (1.0 + 0.06 * target), 0.12)


func _draw() -> void:
	# Podświetlenie po najechaniu.
	if _hover > 0.01:
		draw_style_box(ComputerScreen.box(Color(1, 1, 1, 0.13 * _hover), 14, 0), Rect2(Vector2.ZERO, size))
	# Podpis z obrysem i cieniem.
	var font: Font = UITheme.hud_font(800)
	var text: String = info.get("title", "")
	var fs: int = 20
	var tw: float = font.get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2((size.x - tw) * 0.5, TILE + 38.0)
	draw_string_outline(font, pos + Vector2(0, 2), Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.55))
	draw_string_outline(font, pos, Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, UITheme.INK)
	draw_string(font, pos, Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	if lock != "":
		var at := Vector2(0.0, TILE + 55.0)
		draw_string_outline(font, at, Lang.t(lock), HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, 5, UITheme.INK)
		draw_string(font, at, Lang.t(lock), HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, UITheme.TAPE)


## Zamknięta aplikacja: przygaszony kafelek z kłódką i od kiedy będzie ("" = otwarta).
func set_lock(text: String) -> void:
	if lock == text and (text == "") == (_padlock == null):
		return
	lock = text
	tooltip_text = "Open: %s" % info.get("title", "") if text == "" else text
	_tile.modulate = Color.WHITE if text == "" else Color(0.42, 0.4, 0.48)
	if text != "" and _padlock == null:
		_padlock = TextureRect.new()
		_padlock.texture = RenderBox.texture("klodka")
		_padlock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_padlock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_padlock.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_padlock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_padlock.size = Vector2(52, 52)
		_padlock.position = Vector2((W - 52.0) * 0.5, 8.0 + (TILE - 52.0) * 0.5)
		add_child(_padlock)
	elif text == "" and _padlock != null:
		_padlock.queue_free()
		_padlock = null
	queue_redraw()


## Odznaka w prawym górnym rogu kafelka ("" = brak).
func set_badge(text: String, color: Color) -> void:
	badge = text
	badge_color = color
	if not is_inside_tree():
		return
	var node: Label = get_node_or_null("Badge") as Label
	if text == "":
		if node != null:
			node.queue_free()
		return
	if node == null:
		node = Label.new()
		node.name = "Badge"
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		node.add_theme_font_override("font", UITheme.hud_font(800))
		node.add_theme_font_size_override("font_size", 17)
		node.add_theme_color_override("font_color", Color.WHITE)
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(node)
	node.text = text
	node.size = Vector2(32, 32)
	node.position = Vector2((W + TILE) * 0.5 - 20.0, 0.0)
	var style := ComputerScreen.box(color, 16, 3)
	style.border_color = UITheme.INK
	node.add_theme_stylebox_override("normal", style)


## Kafelek aplikacji (pulpit, pasek tytułu okna): zaokrąglony kwadrat z gradientem i ikoną.
static func make_tile(app: Dictionary, side: float) -> Control:
	var tile := AppTile.new()
	tile.app = app
	tile.custom_minimum_size = Vector2(side, side)
	tile.size = Vector2(side, side)
	tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER      # w wierszu zostaje kwadratem
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tile


class AppTile extends Control:
	const ART: String = "res://assets/ui/ikony/%s.svg"

	var app: Dictionary
	var _pic: Texture2D

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var s: float = size.x
		var r := Rect2(Vector2.ZERO, size)
		var art: String = ART % app.get("id", "")
		if ResourceLoader.exists(art):  # cały kafelek narysowany w pliku
			_pic = load(art) as Texture2D  # trzymana, bo narysowanie samo nie utrzymuje tekstury
			draw_texture_rect(_pic, r.grow(s * 0.04), false)
			return
		var shadow := ComputerScreen.box(Color(0, 0, 0, 0.35), int(s * 0.24), 0)
		draw_style_box(shadow, Rect2(Vector2(0, s * 0.05), size))
		var base := ComputerScreen.box(app.get("tile_dark", Color.BLACK), int(s * 0.24), 0)
		draw_style_box(base, r)
		var top := ComputerScreen.box(app.get("tile", Color.GRAY), int(s * 0.24), 0)
		draw_style_box(top, Rect2(Vector2.ZERO, Vector2(s, s * 0.93)))
		# Połysk w górnej połowie.
		var gloss := ComputerScreen.box(Color(1, 1, 1, 0.12), int(s * 0.2), 0)
		draw_style_box(gloss, Rect2(Vector2(s * 0.06, s * 0.05), Vector2(s * 0.88, s * 0.38)))
		var inner := Rect2(Vector2(s * 0.16, s * 0.13), Vector2(s * 0.68, s * 0.68))
		if app.has("glyph"):
			ComputerGlyph.draw_glyph(self, app["glyph"], inner, app.get("glyph_color", Color.WHITE))
		if app.has("glyph") and app.get("id", "") == "darkweb":
			draw_style_box(_outline(s, app.get("glyph_color", Color.WHITE)), r)

	func _outline(s: float, c: Color) -> StyleBoxFlat:
		var o := ComputerScreen.box(Color(0, 0, 0, 0), int(s * 0.24), maxi(1, int(s * 0.03)))
		o.border_color = Color(c, 0.6)
		return o
