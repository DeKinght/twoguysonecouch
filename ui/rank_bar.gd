class_name RankBar
extends Control
## Mały pasek rangi (nagłówek giełdy zleceń): tarcza z numerem rangi (RankBadge), nazwa i ile renomy do następnej. W trybie "Wszystko otwarte" niewidoczny.

const FILL := Color("f7a92f")
const GROOVE := Color(1, 1, 1, 0.16)
const TEXT := Color("fff2db")

var _badge: RankBadge


func _init() -> void:
	custom_minimum_size = Vector2(270.0, 52.0)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_PASS
	_badge = RankBadge.make(1, 58.0)
	_badge.position = Vector2(-4, -3)
	_badge.size = Vector2(58, 58)
	add_child(_badge)


func refresh() -> void:
	visible = Company.career
	var to: Vector2i = ProgressCatalog.stretch(Company.renoma)
	tooltip_text = "Reputation %d of %d. It grows from jobs, good reviews and the boss's wagers." % [Company.renoma, to.y]
	_badge.number = Company.rank()
	_badge.queue_redraw()
	queue_redraw()


func _draw() -> void:
	var span: Vector2i = ProgressCatalog.stretch(Company.renoma)
	var part: float = clampf(float(Company.renoma - span.x) / maxf(float(span.y - span.x), 1.0), 0.0, 1.0)
	var bold: Font = UITheme.app_font(800, -3)
	var mid: float = size.y * 0.5
	var title: String = ProgressCatalog.title(Company.renoma)
	var px: int = 18
	while px > 12 and bold.get_string_size(Lang.t(title), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > size.x - 62.0:
		px -= 1
	draw_string(bold, Vector2(62, mid - 5.0), Lang.t(title), HORIZONTAL_ALIGNMENT_LEFT, size.x - 62.0, px, TEXT)
	var bar := Rect2(62, mid + 6.0, size.x - 62.0, 12.0)
	draw_style_box(ComputerScreen.box(GROOVE, 6, 0), bar)
	if part > 0.0:
		draw_style_box(ComputerScreen.box(FILL, 6, 0), Rect2(bar.position, Vector2(maxf(bar.size.x * part, 12.0), bar.size.y)))
