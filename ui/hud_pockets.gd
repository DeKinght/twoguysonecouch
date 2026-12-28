class_name HudPockets
extends HBoxContainer
## Dwie kieszenie ogrodniczek na sprzęt (klawisze 1 i 2) na środku dołu ekranu, tuż nad paskiem klawiszy. Rzecz wystaje z kieszeni, wzięta do ręki
## wysuwa się wyżej i świeci, a założona na siebie ma ptaszka. Na metce liczba użyć. Kieszeń to render (tools/ui/menu_render.py kieszen).

const SIZE := Vector2(98.0, 122.0)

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
	add_theme_constant_override("separation", 22)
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
	var _lift: float = 0.0               ## 0 schowana, 1 w ręku

	func _ready() -> void:
		custom_minimum_size = SIZE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		pivot_offset = custom_minimum_size * 0.5
		_cap = KeyCap.make("", "pocket_%d" % (index + 1))
		_cap.scale = Vector2(0.8, 0.8)
		_cap.position = Vector2(-10, 58)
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
		_lift = move_toward(_lift, 1.0 if active else 0.0, delta * 6.0)
		scale = Vector2.ONE * (1.0 + 0.12 * sin(_pop * PI))
		queue_redraw()

	func _draw() -> void:
		var empty: bool = _id == ""
		var pocket: Texture2D = RenderBox.texture("kieszen")
		var full: Vector2 = pocket.get_size() * RenderBox.SCALE * 0.95
		var at := Vector2((size.x - full.x) * 0.5, size.y - full.y + 14.0)
		if not empty:
			var icon: Texture2D = GearCatalog.icon(_id)
			var spot := Vector2(size.x * 0.5, 42.0 - 8.0 * _lift)
			if _lift > 0.0:
				for q: Array in [[52.0, 0.16], [44.0, 0.22], [35.0, 0.34]]:
					draw_circle(spot, q[0], Color(1.0, 0.78, 0.30, q[1] * _lift), true, -1.0, true)
			if icon != null:
				draw_texture_rect(icon, Rect2(spot - Vector2(42, 42), Vector2(84, 84)), false)
		draw_texture_rect(pocket, Rect2(at, full), false, Color.WHITE if not empty else Color(0.86, 0.86, 0.90, 0.80))
		if empty:
			return
		if int(GearCatalog.info(_id).get("uses", 0)) > 1:
			var many: String = "x%d" % int(_data.get("uses", 0))
			var font: Font = UITheme.hud_font(800)
			var w: float = font.get_string_size(many, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
			var r := Rect2(size.x - w - 16.0, size.y - 30.0, w + 18.0, 27.0)
			draw_style_box(RenderBox.make("etykieta", Color("fff6e2")), r)
			draw_string(font, Vector2(r.position.x + 9.0, r.position.y + 19.0), many, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UITheme.MENU_INK)
		if bool(_data.get("on", false)) or bool(_data.get("play", false)):
			draw_texture_rect(RenderBox.texture("ptaszek"), Rect2(size.x * 0.5 - 19.0, size.y - 44.0, 38.0, 33.0), false, Color(1.5, 1.6, 1.4))
