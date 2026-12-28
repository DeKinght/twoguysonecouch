class_name WallpaperPicker
extends Control
## Wybór tapety: miniatury nad paskiem zadań, tapeta zmienia się od razu u całej ekipy (Company.wallpaper).
## Klik obok albo Esc zamyka.

const THUMB := Vector2(250, 138)

var _grid: GridContainer
var _panel: PanelContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_panel = PanelContainer.new()
	var style := ComputerScreen.box(JobsApp.BG, 24, 0)
	style.shadow_color = Color(0, 0, 0, 0.4)
	style.shadow_size = 24
	_panel.add_theme_stylebox_override("panel", style)
	var corner := MarginContainer.new()
	corner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	corner.add_theme_constant_override("margin_right", 26)
	corner.add_theme_constant_override("margin_bottom", int(ComputerScreen.TASKBAR_H) + 22)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corner)
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	corner.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	_panel.add_child(ComputerScreen.padded(col, 24, 18))
	col.add_child(JobsApp._text("Wallpaper", 28, JobsApp.INK, true))
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	col.add_child(_grid)
	refresh()
	_panel.resized.connect(func() -> void: _panel.pivot_offset = _panel.size)
	_panel.scale = Vector2(0.94, 0.94)
	_panel.modulate.a = 0.0
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.16)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.12)


func refresh() -> void:
	if _grid.get_child_count() == 0:
		for w: Array in DesktopWallpaper.LIST:
			_grid.add_child(_card(w[0], w[1]))
	for i in _grid.get_child_count():
		(_grid.get_child(i).get_meta("style") as StyleBoxFlat).border_color = JobsApp.ORANGE \
				if DesktopWallpaper.LIST[i][0] == Company.wallpaper() else Color(JobsApp.ORANGE, 0.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		queue_free()
		accept_event()


func _card(id: String, title: String) -> Control:
	var card := PanelContainer.new()
	var style := ComputerScreen.box(JobsApp.CARD, 18, 4)
	card.add_theme_stylebox_override("panel", style)
	card.set_meta("style", style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	card.add_child(ComputerScreen.padded(col, 6, 6))
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", ComputerScreen.box(JobsApp.LINE, 12, 0))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.custom_minimum_size = THUMB
	var pic := DesktopWallpaper.new()
	pic.fixed = id
	frame.add_child(pic)
	col.add_child(frame)
	col.add_child(JobsApp._center(title, 18, JobsApp.INK, true))
	UITheme.ignore_mouse(card)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			Company.request_wallpaper(id))
	UITheme.juice(card)
	return card
