class_name LoadingBar
extends CanvasLayer
## Mini ekran wczytywania: pasek na dole ekranu (w stylu HUD-a) z kręcącym się kółkiem,
## np. "Wczytywanie zlecenia..." - żeby gracze wiedzieli, czemu gra na chwilę staje.
## Użycie: var bar := LoadingBar.open(rodzic, "tekst"); (czekamy klatkę) ... bar.close()

var _text: String = "Wczytywanie..."
var _sub: String = ""
var _spinner: Spinner
var _panel: PanelContainer
var _sub_label: Label


## Pokazuje pasek. Zanim zacznie się długie liczenie, trzeba poczekać 2-3 klatki (aż się
## narysuje), inaczej gra stanie, zanim pasek się pojawi.
static func open(parent: Node, text: String, sub: String = "") -> LoadingBar:
	var bar := LoadingBar.new()
	bar._text = text
	bar._sub = sub
	parent.add_child(bar)
	return bar


func _ready() -> void:
	layer = 60
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.hud_theme()
	add_child(root)
	_panel = PanelContainer.new()
	_panel.theme_type_variation = "CartoonYellow"
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_top = -92
	_panel.offset_bottom = -92
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_panel.add_child(row)
	_spinner = Spinner.new()
	_spinner.custom_minimum_size = Vector2(34, 34)
	_spinner.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_spinner)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	var title := Label.new()
	title.text = _text
	title.add_theme_font_size_override("font_size", 24)
	col.add_child(title)
	_sub_label = Label.new()
	_sub_label.text = _sub
	_sub_label.visible = _sub != ""
	_sub_label.theme_type_variation = "HudSmallLabel"
	_sub_label.add_theme_font_size_override("font_size", 17)
	col.add_child(_sub_label)
	_panel.modulate.a = 0.0
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.12)


## Zmienia dolny (mniejszy) napis, np. kolejny etap wczytywania.
func set_sub(text: String) -> void:
	_sub = text
	if _sub_label != null:
		_sub_label.text = text
		_sub_label.visible = text != ""


func close() -> void:
	if _panel == null:
		queue_free()
		return
	var t := create_tween()
	t.tween_property(_panel, "modulate:a", 0.0, 0.25)
	t.tween_callback(queue_free)


## Kręcące się kółko (łuk z grubym obrysem, jak naklejki HUD-a).
class Spinner extends Control:
	var _angle: float = 0.0

	func _process(delta: float) -> void:
		_angle = wrapf(_angle + delta * 6.0, 0.0, TAU)
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5 - 4.0
		draw_arc(c, r, 0.0, TAU, 32, Color(UITheme.INK, 0.2), 6.0, true)
		draw_arc(c, r, _angle, _angle + PI * 1.3, 24, UITheme.INK, 6.0, true)
