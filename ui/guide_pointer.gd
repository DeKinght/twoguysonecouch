class_name GuidePointer
extends Control
## Pinezka samouczka (HudGuide): stoi na ekranie nad tym, do czego gracz ma teraz podejść, i mówi, ile to metrów.
## Gdy cel jest poza kadrem, trzyma się brzegu ekranu i pokazuje, w którą stronę się obrócić.

const HEAD := Vector2(62, 62)
const TAIL: float = 22.0
const GOLD := Color("ffc552")
const EDGE := Rect2(80, 175, 80, 250)      ## wolne miejsce od brzegów: lewy, górny, prawy, dolny
const FAR: float = 4.0                      ## bliżej metrów już nie widać
const CLOSE: float = 1.9                    ## tu podpowiedź z klawiszem jest na dole ekranu, więc pinezka blednie
const FLY: float = 0.35                     ## przelot do następnego celu [s]

var player: Player
var card: Control                           ## kartka samouczka: pinezka na nią nie wchodzi

var _to: Node3D
var _off: Vector3 = Vector3.ZERO
var _icon: String = ""
var _key: String = ""
var _from: Vector3 = Vector3.ZERO           ## skąd leci do nowego celu
var _fly: float = 0.0
var _last: Vector3 = Vector3.INF
var _spot: Vector2 = Vector2.ZERO
var _turn: float = 0.0                      ## dokąd patrzy dziubek [rad], 0 = w dół
var _far: float = 0.0
var _head: RenderBox = RenderBox.make("klawisz", GOLD)
var _rim := StyleBoxFlat.new()             ## ciemna obwódka, żeby pinezka odcinała się od jasnych ścian


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	_rim.bg_color = BossNote.INK
	_rim.set_corner_radius_all(15)


## to = cel (null chowa pinezkę), off = punkt w układzie celu, key = klawisz zamiast ikony.
func aim(to: Node3D, off: Vector3 = Vector3.ZERO, icon: String = "", key: String = "") -> void:
	if to != _to or not off.is_equal_approx(_off):
		if _last.is_finite() and is_instance_valid(_to) and to != null:
			_from = _last
			_fly = FLY
		_to = to
		_off = off
	_icon = icon
	_key = key


func target() -> Node3D:
	return _to if is_instance_valid(_to) else null


func _process(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var on: bool = is_instance_valid(_to) and _to.is_inside_tree() and cam != null and not Settings.input_blocked() and (player == null or player.minigame == null)
	var see: float = 0.0
	if on:
		_fly = maxf(_fly - delta, 0.0)
		var at: Vector3 = (_to.global_transform.orthonormalized() * _off).lerp(_from, ease(_fly / FLY, 0.5))
		_last = at
		_far = (player.global_position + Vector3.UP if player != null else cam.global_position).distance_to(at)
		_place(cam, at)
		see = 0.55 if _far < CLOSE and _turn == 0.0 else 1.0
	else:
		_last = Vector3.INF
	modulate.a = move_toward(modulate.a, see, delta * 5.0)
	visible = modulate.a > 0.0
	if visible:
		queue_redraw()


func _place(cam: Camera3D, at: Vector3) -> void:
	var room := Rect2(EDGE.position, size - EDGE.position - EDGE.size)
	var tip: Vector2 = cam.unproject_position(at)
	var back: bool = cam.is_position_behind(at)
	if not back and room.has_point(tip) and not _covered(tip):
		_spot = tip
		_turn = 0.0
		return
	# Poza kadrem: od środka ekranu w stronę celu, aż do brzegu.
	var mid: Vector2 = room.get_center()
	var way: Vector2 = tip - mid
	if back:                                    # za plecami liczy się tylko, czy obrócić się w lewo, czy w prawo
		way = Vector2(signf(cam.global_transform.basis.x.dot(at - cam.global_position)), 0.12)
	way = way.normalized() if way.length() > 1.0 or back else Vector2.DOWN
	var reach: float = minf(room.size.x * 0.5 / maxf(absf(way.x), 0.001), room.size.y * 0.5 / maxf(absf(way.y), 0.001))
	_spot = tip if not back and room.has_point(tip) else mid + way * reach
	if _covered(_spot):
		_spot.x = card.get_rect().position.x + card.size.x * card.scale.x + 70.0
		way = Vector2.LEFT if not room.has_point(tip) or back else (tip - _spot).normalized()
	_turn = way.angle() - PI * 0.5


func _covered(p: Vector2) -> bool:
	return card != null and card.visible and Rect2(card.position, card.size * card.scale).grow(50.0).has_point(p)


func _draw() -> void:
	var bob: float = 5.0 * absf(sin(Time.get_ticks_msec() * 0.0042))
	draw_set_transform(_spot, _turn)
	var up: float = -bob - 4.0
	for q: Array in [[4.0, BossNote.INK], [0.0, GOLD.darkened(0.12)]]:       # dziubek z ciemnym obrysem, końcem w cel
		var w: float = 16.0 + float(q[0])
		draw_colored_polygon(PackedVector2Array([Vector2(-w, up - TAIL - 2.0), Vector2(w, up - TAIL - 2.0), Vector2(0, up + float(q[0]) * 1.2)]), q[1])
	# Główka stoi prosto, także gdy dziubek patrzy w bok.
	var mid: Vector2 = _spot + Vector2(0, up - TAIL - HEAD.y * 0.5 + 3.0).rotated(_turn)
	draw_set_transform(Vector2.ZERO)
	draw_style_box(_rim, Rect2(mid - HEAD * 0.5, HEAD).grow(4.0))
	draw_style_box(_head, Rect2(mid - HEAD * 0.5, HEAD))
	var font: Font = UITheme.hud_font(800)
	if _key in Pad.MARKS:
		PadCap.paint(self, _key, mid, 0.95)
	elif _key != "":
		var fit: int = 35 if _key.length() < 2 else 20
		var wide: float = font.get_string_size(_key, HORIZONTAL_ALIGNMENT_LEFT, -1, fit).x
		draw_string(font, mid + Vector2(-wide * 0.5, font.get_ascent(fit) * 0.36), _key, HORIZONTAL_ALIGNMENT_LEFT, -1, fit, BossNote.INK)
	elif _icon != "":
		draw_texture_rect(UITheme.hud_icon(_icon), Rect2(mid - Vector2(24, 26), Vector2(48, 48)), false)
	if _far >= FAR:
		var words: String = Lang.t("%d m" % roundi(_far))
		var w: float = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var under: Vector2 = mid + (Vector2(-w * 0.5, -HEAD.y * 0.5 - 13.0) if absf(_turn) < PI * 0.75 else Vector2(-w * 0.5, HEAD.y * 0.5 + 28.0))
		draw_string_outline(font, under, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, BossNote.INK)
		draw_string(font, under, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("fff6e2"))
