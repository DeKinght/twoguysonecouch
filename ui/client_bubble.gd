class_name ClientBubble
extends Control
## Dymek nad głową klienta (JobClient), przechodnia i gracza (PedSocial): papierowa karta (RenderBox) z ogonkiem w stronę
## głowy, buźka nastroju, ksywka i to, co klient właśnie mówi. Rysowany na ekranie (nie w 3D) -
## zawsze ostry i czytelny; pozycja z rzutu głowy na ekran co klatkę.
##
## Chowa się, gdy klient jest za kamerą, za daleko (FAR) albo za ścianą (promień od kamery).

const FAR: float = 22.0
const NEAR_FULL: float = 7.0        ## bliżej - pełny rozmiar, dalej maleje do MIN_SCALE
const MIN_SCALE: float = 0.7
const TEXT_WIDTH: float = 330.0
const ABOVE_HEAD: float = 0.32      ## [m] nad czubkiem głowy
const FILLS: Dictionary = {
	"normal": Color("fff6e2"),
	"angry": Color("ffcfc4"),
	"happy": Color("d6f0c4"),
}

var ped: Node3D = null              ## kto mówi: Pedestrian albo Player
var far: float = FAR
var own: bool = false               ## moja postać: kwestia na dole ekranu, bez ogonka
var show_face: bool = true
var who: String = ""
var tint: Color = Color.WHITE       ## kolor charakteru (ksywka)
var mood: float = 70.0

var _panel: PanelContainer
var _box: RenderBox
var _face: MoodFace
var _name: Label
var _text: Label
var _tail: Control
var _left: float = 0.0
var _shake: float = 0.0
var _occluded_t: float = 0.0
var _ray_t: float = 0.0
var _twin: ClientBubble = null      ## ten sam dymek w widoku drugiego gracza (podzielony ekran)
var _first: ClientBubble = null     ## bliźniak: kogo naśladuje


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.hud_theme()
	_panel = PanelContainer.new()
	_box = RenderBox.make("karta", FILLS["normal"], 16.0, 9.0)
	_panel.add_theme_stylebox_override("panel", _box)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	_panel.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 7)
	col.add_child(head)
	_face = MoodFace.new()
	_face.custom_minimum_size = Vector2(24, 24)
	head.add_child(_face)
	_name = Label.new()
	_name.add_theme_font_override("font", UITheme.hud_font(800))
	_name.add_theme_font_size_override("font_size", 16)
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_name)
	_text = Label.new()
	_text.add_theme_font_override("font", UITheme.hud_font(700))
	_text.add_theme_font_size_override("font_size", 21)
	_text.add_theme_color_override("font_color", UITheme.MENU_INK)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_text)
	_tail = Control.new()
	_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tail.draw.connect(_draw_tail)
	add_child(_tail)
	_panel.visible = false
	_tail.visible = false
	if Couch.split() and Couch.whose(self) == Couch.ONE:
		var layer := CanvasLayer.new()
		layer.layer = (get_parent() as CanvasLayer).layer if get_parent() is CanvasLayer else 3
		_twin = ClientBubble.new()
		_twin._first = self
		layer.add_child(_twin)
		Couch.view.add_child(layer)


func _exit_tree() -> void:
	if is_instance_valid(_twin):
		_twin.get_parent().queue_free()
		_twin = null


## Bliźniak pokazuje to samo, tylko oczami drugiego gracza.
func _copy() -> void:
	ped = _first.ped
	far = _first.far
	show_face = _first.show_face
	tint = _first.tint
	mood = _first.mood


## Nowa kwestia: dymek wyskakuje (sprężyście), zły klient dodatkowo się trzęsie.
func say(text: String, tone: String = "normal") -> void:
	if _first != null:
		_copy()
		who = _first.who
	if Couch.split() and ped is Player:          # "ja" to na każdej połowie ktoś inny
		own = Couch.whose(ped) == Couch.whose(self)
		who = "You" if own else Net.get_player_name(ped.get_multiplayer_authority())
	_text.text = text
	_face.visible = show_face
	_name.text = who
	_name.add_theme_color_override("font_color", tint.darkened(0.25))
	_box.tint = FILLS.get(tone, FILLS["normal"])
	_box.emit_changed()
	_left = clampf(2.6 + text.length() * 0.05, 3.0, 7.5)
	_shake = 0.45 if tone == "angry" else 0.0
	if ped is Pedestrian:
		(ped as Pedestrian).face.say(tone, _left)
	elif ped is HouseGuest and (ped as HouseGuest).face != null:
		(ped as HouseGuest).face.say(tone, _left)
	if _twin != null:
		_twin.say(text, tone)
	# Szerokość: krótkie kwestie wąskie, długie zawijane na TEXT_WIDTH.
	var font: Font = _text.get_theme_font("font")
	var w: float = font.get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	_text.custom_minimum_size.x = minf(w + 4.0, TEXT_WIDTH)
	_panel.reset_size()
	_panel.pivot_offset = Vector2(_panel.size.x * 0.5, _panel.size.y)
	_panel.scale = Vector2(0.3, 0.3)
	var tw := _panel.create_tween()
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func is_done() -> bool:
	return _left <= 0.0


## Wysokość głowy nad stopami: leżący mówi przy ziemi.
func _head_up() -> float:
	if ped is Pedestrian:
		return (ped as Pedestrian).head_height() if (ped as Pedestrian).is_standing() else 0.45
	if ped is RivalVan:
		return 2.75
	if ped is CasinoGuest:
		return (ped as CasinoGuest).head_up()
	var pl := ped as Player
	return pl.net_height + 0.05 if pl != null else 1.6


func _process(delta: float) -> void:
	if _first != null:
		_copy()
	_face.mood = mood
	_left -= delta
	if own:
		_panel.visible = _left > 0.0
		_tail.visible = false
		_panel.reset_size()
		var area: Vector2 = get_viewport_rect().size
		_panel.position = Vector2((area.x - _panel.size.x) * 0.5, area.y * 0.825 - _panel.size.y)  # nad podpowiedzią E, pod twarzą rozmówcy
		_panel.modulate.a = clampf(_left / 0.3, 0.0, 1.0)
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var show: bool = _left > 0.0 and ped != null and is_instance_valid(ped) and cam != null
	var head := Vector3.ZERO
	if show:
		head = ped.global_position + Vector3.UP * (_head_up() + ABOVE_HEAD)
		var dist: float = cam.global_position.distance_to(head)
		show = dist < far and not cam.is_position_behind(head)
		if show:
			_ray_t -= delta
			if _ray_t <= 0.0:
				_ray_t = 0.15
				_occluded_t = _occluded_t + 0.15 if _occluded(cam, head) else 0.0
			show = _occluded_t < 0.3
	_panel.visible = show
	_tail.visible = show
	if not show:
		return
	_panel.reset_size()  # zawijany tekst: wysokość znana dopiero po ułożeniu szerokości
	var dist: float = cam.global_position.distance_to(head)
	var k: float = 1.0 if dist < NEAR_FULL else lerpf(1.0, MIN_SCALE, clampf((dist - NEAR_FULL) / (far - NEAR_FULL), 0.0, 1.0))
	var anchor: Vector2 = cam.unproject_position(head)
	var tail_h: float = 16.0 * k
	_shake = maxf(0.0, _shake - delta)
	var jitter := Vector2(sin(_left * 70.0) * 4.0 * _shake / 0.45, 0.0)
	var vp: Vector2 = get_viewport_rect().size
	var ps: Vector2 = _panel.size * k
	var pos := Vector2(anchor.x - ps.x * 0.5, anchor.y - tail_h - ps.y) + jitter
	pos.x = clampf(pos.x, 8.0, vp.x - ps.x - 8.0)
	pos.y = clampf(pos.y, 8.0, vp.y - ps.y - 8.0)
	_panel.position = pos
	if _panel.scale.x >= 0.999 or _panel.scale.x < 0.29:
		_panel.scale = Vector2(k, k)
	_panel.pivot_offset = Vector2.ZERO
	# Ogonek: od dołu dymku (nad głową) w stronę głowy.
	_tail.position = Vector2.ZERO
	_tail.size = vp
	_tail.set_meta("a", Vector2(clampf(anchor.x, pos.x + 18.0 * k, pos.x + ps.x - 18.0 * k), pos.y + ps.y - 3.0 * k))
	_tail.set_meta("tip", Vector2(anchor.x, minf(anchor.y, pos.y + ps.y + tail_h)))
	_tail.set_meta("k", k)
	_tail.queue_redraw()
	_panel.modulate.a = clampf((far - dist) / 3.0, 0.0, 1.0)
	_tail.modulate.a = _panel.modulate.a


func _draw_tail() -> void:
	if not _tail.has_meta("a"):
		return
	var a: Vector2 = _tail.get_meta("a")
	var tip: Vector2 = _tail.get_meta("tip")
	var k: float = _tail.get_meta("k")
	var half: float = 10.0 * k
	var pts := PackedVector2Array([a + Vector2(-half, 0), a + Vector2(half, 0), tip])
	_tail.draw_colored_polygon(PackedVector2Array([pts[0] + Vector2(1, 3) * k, pts[1] + Vector2(1, 3) * k, tip + Vector2(1, 4) * k]), Color(0.10, 0.05, 0.03, 0.28))
	_tail.draw_colored_polygon(pts, _box.tint.darkened(0.03))


## Ściana między kamerą a głową klienta (świat, warstwa 1 - bez graczy, pieszych i rzeczy).
func _occluded(cam: Camera3D, head: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, head, 1)
	q.hit_from_inside = false
	var hit: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	return (hit["position"] as Vector3).distance_to(head) > 0.4
