class_name ComputerGuide
extends Control
## Samouczek na ekranie komputera przy pierwszym zleceniu nowej firmy (dalszy ciąg HudGuide, który przy komputerze jest schowany).
## Przyciemnia pulpit, podświetla jedną rzecz i kładzie obok kartkę od szefa. Niczego nie blokuje: klikać wolno wszędzie,
## a krok wynika z tego, co gracz już otworzył. Leży nad oknami (ComputerScreen._build_ui), pod ekranem startowym.

const STEPS: int = 5
const WIDTH: float = 430.0
const GAP: float = 46.0                  ## odstęp kartki od podświetlonej rzeczy (dziobek i zdjęcie szefa)
const DIM := Color(0.05, 0.03, 0.08, 0.5)
const GOLD := Color("ffc552")

var screen: ComputerScreen

var _card: BossNote
var _count: Label
var _head: Label
var _why: Label
var _next: Button
var _step: int = 0
var _read: int = 0                       ## kroki do przeczytania (oferty, szczegóły) odklikane przyciskiem
var _took: bool = false                  ## zlecenie wzięte przy tym siadaniu: jeszcze tylko wstać
var _hole: Rect2 = Rect2()
var _t: float = 0.0
var _fly: float = 0.0                    ## podświetlenie leci do następnej rzeczy [s]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = BossNote.new("First Job")
	_card.width = WIDTH
	add_child(_card)
	_count = _card.text("", 23, BossNote.SOFT, _card.side)
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_head = _card.text("", 30, BossNote.INK, null, 800)
	_why = _card.text("", 23, BossNote.SOFT)
	for l: Label in [_head, _why]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = WIDTH
	_next = JobsApp._button("Next", func() -> void: _read += 1)
	_next.custom_minimum_size = Vector2(170, 54)
	_next.size_flags_horizontal = Control.SIZE_SHRINK_END
	_card.body.add_child(_next)
	visible = false


## Gracz siada: czytanie od nowa, gdyby poprzednio wstał w połowie.
func restart() -> void:
	_step = 0
	_read = 0
	_took = false


func _process(delta: float) -> void:
	_t += delta
	var step: Dictionary = _current()
	visible = not step.is_empty()
	if not visible:
		_step = 0
		return
	var on: Control = step["on"]
	var hole: Rect2 = (get_global_transform().affine_inverse() * on.get_global_rect()).grow(10.0).intersection(Rect2(Vector2.ZERO, size).grow(-6.0))
	if _step != step["no"]:
		_step = step["no"]
		_count.text = "%d of %d" % [_step, STEPS]
		_head.text = step["head"]
		_why.text = BossNote.glue(step["why"])
		_next.visible = step.get("next", false)
		_card.reset_size()
		_card.modulate.a = 0.0
		create_tween().tween_property(_card, "modulate:a", 1.0, 0.25)
		if _hole.has_area():
			create_tween().tween_property(self, "_hole", hole, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_fly = 0.25 if _hole.has_area() else 0.0
	_fly -= delta
	if _fly <= 0.0:
		_hole = hole
	_card.position = _beside(hole)
	queue_redraw()


## Krok: {no, head, why, on = co podświetlić, next = z przyciskiem}. Pusty chowa samouczek.
func _current() -> Dictionary:
	if not screen.live or screen._closing or screen._booting() or is_instance_valid(screen._picker) or Company.jobs_done > 0 or Company.debt <= 0:
		return {}
	var pc: JobComputer = screen.computer
	if pc.is_free_roam() or pc.is_heist():
		return {}
	if pc.accepted_job != "":
		return {"no": 5, "head": "Now get to the van", "why": "Log out and off you go. When everything's delivered, come back here to settle the job and get paid.", "on": screen._logout} if _took else {}
	if screen._open_id == "":
		return {"no": 1, "head": "Open Jobs", "why": "This is the company computer. All work starts here. The other apps unlock as the company grows.", "on": screen._icons["jobs"]}
	var app := screen._app("jobs") as JobsApp
	if screen._open_id != "jobs" or app == null or app._accept == null or not is_instance_valid(app._accept):
		return {}
	if _read == 0:
		return {"no": 2, "head": "Pick an offer", "why": "One card is one move. Click around and compare the pay. Offers don't wait forever, other companies take them too.", "on": app._grid, "next": true}
	if _read == 1:
		return {"no": 3, "head": "Read the small print", "why": "Where from, where to, how much time you get and what you'll be carrying. For starters: light and low.", "on": app._side, "next": true}
	_took = true
	return {"no": 4, "head": "Take the job", "why": "Click it and the client is yours. You can still pick a different card on the left.", "on": app._accept}


## Kartka staje po tej stronie, gdzie jest najwięcej miejsca, i nie wychodzi za ekran.
func _beside(hole: Rect2) -> Vector2:
	var room := Rect2(Vector2(56.0, 66.0), size - Vector2(80.0, 90.0))
	var at: Vector2 = hole.get_center() - _card.size * 0.5
	var left: float = hole.position.x - room.position.x
	var right: float = room.end.x - hole.end.x
	if maxf(left, right) >= _card.size.x + GAP:
		at.x = hole.end.x + GAP if right >= left else hole.position.x - GAP - _card.size.x
	elif hole.position.y > size.y - hole.end.y:
		at.y = hole.position.y - GAP - _card.size.y
	else:
		at.y = hole.end.y + GAP
	return at.clamp(room.position, (room.end - _card.size).max(room.position))


func _draw() -> void:
	var h: Rect2 = _hole
	for r: Rect2 in [Rect2(0, 0, size.x, h.position.y), Rect2(0, h.end.y, size.x, size.y - h.end.y),
			Rect2(0, h.position.y, h.position.x, h.size.y), Rect2(h.end.x, h.position.y, size.x - h.end.x, h.size.y)]:
		draw_rect(r, DIM)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = GOLD
	ring.set_border_width_all(6)
	ring.set_corner_radius_all(16)
	draw_style_box(ring, h.grow(4.0 + 3.0 * sin(_t * 4.0)))
