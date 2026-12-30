class_name HudPassenger
extends Control
## Widok pasażera w busie (VanCrew): celownik, kółka na skrzynkach do obsłużenia i podpowiedź, co da się złapać.

const FAR: float = 34.0

var player: Player


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _process(_delta: float) -> void:
	visible = player != null and is_instance_valid(player.vehicle) and player.seat > Van.SEAT_DRIVER and player.vehicle.crew != null and not Settings.menu_open
	if visible:
		queue_redraw()


func _draw() -> void:
	var crew: VanCrew = player.vehicle.crew
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var from: Vector3 = crew.van.global_transform * (VanCrew.WINDOW * Van.S)
	var aimed: Vector3 = crew.aimed_box(from, player.view_direction())
	var beat: float = 1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.008)
	for b: Array in crew.boxes():
		var p: Vector3 = b[1]
		var d: float = p.distance_to(from)
		if d > FAR or crew.is_done(b[0]) or cam.is_position_behind(p):
			continue
		var at: Vector2 = cam.unproject_position(p)
		var on: bool = p == aimed
		var r: float = clampf(260.0 / d, 11.0, 44.0) * (1.25 if on else beat)
		var a: float = clampf((FAR - d) / 8.0, 0.0, 1.0)
		draw_arc(at, r, 0.0, TAU, 28, Color(UITheme.INK, a), 9.0, true)
		draw_arc(at, r, 0.0, TAU, 28, Color(Color("8dff9a") if on else Color("ffe066"), a), 4.5, true)
	var lean: bool = crew.leaning(player.seat)
	if lean:
		var c: Vector2 = size * 0.5
		draw_circle(c, 7.0, UITheme.INK)
		draw_circle(c, 4.0, Color("8dff9a") if aimed != Vector3.INF else Color.WHITE)
		if crew.snatch_target() >= 0:
			var font: Font = UITheme.hud_font(800)
			var text: String = "[%s]  Catch!" % Settings.event_text("interact")
			var w: float = font.get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
			draw_string_outline(font, c + Vector2(-w * 0.5, 74.0), Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 12, UITheme.INK)
			draw_string(font, c + Vector2(-w * 0.5, 74.0), Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color("ffe066"))
