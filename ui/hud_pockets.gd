class_name HudPockets
extends HBoxContainer
## Dwie kieszenie na sprzęt (klawisze 1 i 2) na środku dołu ekranu, tuż nad paskiem klawiszy: ikona i ile użyć zostało.
## Rzecz w ręku ma żółtą ramkę, założona na siebie - zieloną kropkę. Puste kieszenie są przygaszone.

const SIDE: float = 84.0

var player: Player
var _slots: Array[Slot] = []


func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_bottom = -92  # nad paskiem klawiszy
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_theme_constant_override("separation", 16)
	for i in 2:
		var s := Slot.new()
		s.index = i
		add_child(s)
		_slots.append(s)


func _process(delta: float) -> void:
	if player == null or player.gear == null:
		return
	visible = player.vehicle == null and player.minigame == null
	for i in 2:
		_slots[i].show_state(player.gear.slots[i], player.gear.active == i, delta)


class Slot extends Control:
	var index: int = 0
	var _data: Dictionary = {}
	var _active: bool = false
	var _id: String = ""
	var _pop: float = 0.0
	var _cap: KeyCap
	var _font: Font

	func _ready() -> void:
		custom_minimum_size = Vector2(SIDE, SIDE)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		pivot_offset = custom_minimum_size * 0.5
		_font = UITheme.hud_font(900)
		_cap = KeyCap.make("", "pocket_%d" % (index + 1))
		_cap.scale = Vector2(0.8, 0.8)
		_cap.position = Vector2(-9, -12)
		add_child(_cap)

	func show_state(d: Dictionary, active: bool, delta: float) -> void:
		var id: String = String(d.get("id", ""))
		if id != _id or active != _active:
			_pop = 1.0
		_id = id
		_active = active
		_data = d
		_cap.text = Settings.event_text("pocket_%d" % (index + 1))
		_pop = maxf(_pop - delta * 4.0, 0.0)
		scale = Vector2.ONE * (1.0 + 0.18 * sin(_pop * PI) + (0.08 if active else 0.0))
		queue_redraw()

	func _draw() -> void:
		var empty: bool = _id == ""
		var back := StyleBoxFlat.new()
		back.set_corner_radius_all(20)
		back.bg_color = UITheme.INK
		draw_style_box(back, Rect2(Vector2(0, 6), size))            # twardy cień jak w całym HUD-zie
		back.bg_color = UITheme.HUD_CASE if empty else Color("fff6e2")
		back.set_border_width_all(5)
		back.border_color = UITheme.INK
		draw_style_box(back, Rect2(Vector2.ZERO, size))
		if _active:
			back.draw_center = false
			back.set_corner_radius_all(16)
			back.border_color = UITheme.HUD_YELLOW
			draw_style_box(back, Rect2(Vector2.ZERO, size).grow(-4.0))
		if empty:   # zarys kieszeni: szew i klapka
			var line := Color("6f6796")
			var pocket := PackedVector2Array([Vector2(24, 32), Vector2(24, 54), Vector2(42, 65), Vector2(60, 54), Vector2(60, 32), Vector2(24, 32)])
			draw_polyline(pocket, line, 5.0, true)
			draw_dashed_line(Vector2(29, 41), Vector2(56, 41), line, 3.0, 5.0)
		if not empty:
			var icon: Texture2D = GearCatalog.icon(_id)
			if icon != null:
				draw_texture_rect(icon, Rect2(Vector2(9, 9), size - Vector2(18, 18)), false)
			var uses: int = int(_data.get("uses", 0))
			if int(GearCatalog.info(_id).get("uses", 0)) > 1:
				_text("%d" % uses, Vector2(size.x - 9, size.y - 9), 24, _font, HORIZONTAL_ALIGNMENT_RIGHT)
			if bool(_data.get("on", false)) or bool(_data.get("play", false)):
				draw_circle(Vector2(size.x - 14, 15), 9, UITheme.INK)
				draw_circle(Vector2(size.x - 14, 15), 6, Color("6fdc5a"))

	func _text(t: String, at: Vector2, px: int, f: Font, align: HorizontalAlignment, alpha: float = 1.0) -> void:
		var w: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		at.x -= w if align == HORIZONTAL_ALIGNMENT_RIGHT else (w * 0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0)
		draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color(UITheme.INK, alpha))
		draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, alpha))
