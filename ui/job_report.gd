class_name JobReport
extends Clipboard
## Stan roboty w menu pod Esc: trwające zlecenie (ile dowiezione, czas, straty, wypłata), firma i kto jest w ekipie.

const EVERY: float = 0.5

var _wait: float = 0.0
var _job: VBoxContainer
var _name: Label
var _count: Label
var _boxes: Boxes
var _time: Label
var _lost: Label
var _pay: Label
var _free: Label
var _day: Label
var _money: Label
var _rate: Label
var _crew: VBoxContainer
var _crew_key: String = ""


func _init() -> void:
	super("Stan roboty", 480.0, "FORM 7-D   HONEST ESTIMATE, MORE OR LESS")
	stain = true


func _ready() -> void:
	body.add_theme_constant_override("separation", 6)
	_job = VBoxContainer.new()
	_job.add_theme_constant_override("separation", 6)
	body.add_child(_job)
	_name = Label.new()
	_name.add_theme_font_override("font", UITheme.app_font(800, -3))
	_name.add_theme_font_size_override("font_size", 25)
	_name.clip_text = true
	_job.add_child(_name)
	_count = field("Dowiezione", "", _job)
	_boxes = Boxes.new()
	_job.add_child(_boxes)
	_time = field("Zostało czasu", "", _job)
	_lost = field("Straty", "", _job)
	_pay = field("Wypłata na teraz", "", _job)
	_free = Label.new()
	_free.text = BossNote.glue("Nie macie teraz zlecenia. Nowe czekają w komputerze w biurze.")
	_free.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_free.custom_minimum_size.x = 480.0
	_free.add_theme_font_size_override("font_size", 21)
	body.add_child(_free)
	_heading("Firma")
	_day = field("Dzień")
	_money = field("Konto")
	_rate = field("Rata kredytu")
	_heading("Ekipa")
	_crew = VBoxContainer.new()
	_crew.add_theme_constant_override("separation", 4)
	body.add_child(_crew)


func _heading(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = "HeadingLabel"
	l.custom_minimum_size.y = 40.0
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	body.add_child(l)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and is_visible_in_tree():
		refresh()


func refresh() -> void:
	_wait = EVERY
	var s := get_tree().get_first_node_in_group("job") as JobSession
	_job.visible = s != null and s.total_count > 0
	_free.visible = not _job.visible
	if _job.visible:
		_name.text = String(s.job.get("title", "Zlecenie"))
		_count.text = "%d z %d" % [s.delivered_count, s.total_count]
		_boxes.put(s.delivered_count, s.total_count)
		_time.text = JobSession.format_time(s.time_left) if s.time_left > 0.0 else "po czasie"
		_time.add_theme_color_override("font_color", INK if s.time_left > 60.0 else Color("c23b2e"))
		var lost: int = Ledger.total_lost()
		_lost.text = "brak" if lost <= 0 else ComputerScreen._money(lost)
		_lost.add_theme_color_override("font_color", INK if lost <= 0 else Color("c23b2e"))
		_pay.text = ComputerScreen._money(s.projected_pay())
	_day.text = str(Company.day)
	_money.text = ComputerScreen._money(Company.money)
	_rate.text = "wszystko spłacone" if Company.debt <= 0 else "%s %s" % [ComputerScreen._money(Company.rate_due()), Company.when_text(Company.days_to_rate())]
	var key: String = str(Net.names)
	if key != _crew_key or _crew.get_child_count() == 0:
		_crew_key = key
		_fill_crew()
	reset_size.call_deferred()


func _fill_crew() -> void:
	for c: Node in _crew.get_children():
		_crew.remove_child(c)
		c.queue_free()
	var ids: Array = Net.names.keys()
	ids.sort()
	if ids.is_empty():
		ids = [multiplayer.get_unique_id()]
	for id: int in ids:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_crew.add_child(row)
		var hat := TextureRect.new()              # kask w kolorze gracza
		hat.texture = RenderBox.texture("kask")
		hat.modulate = UITheme.player_color(id)
		hat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hat.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hat.custom_minimum_size = Vector2(50, 38)
		var spot := AtlasTexture.new()
		spot.atlas = hat.texture
		spot.region = Rect2(40, 78, 220, 160)
		hat.texture = spot
		row.add_child(hat)
		var l := Label.new()
		l.text = Net.get_player_name(id) if Net.names.has(id) else Net.local_name
		l.add_theme_font_override("font", UITheme.app_font(800, -3))
		l.add_theme_font_size_override("font_size", 23)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		row.add_child(l)
		var tags: PackedStringArray = []
		if id == 1:
			tags.append("szef ekipy")
		if id == multiplayer.get_unique_id():
			tags.append("to ty")
		var t := Label.new()
		t.text = ", ".join(tags)
		t.theme_type_variation = "MutedLabel"
		row.add_child(t)


## Rząd pudełek: dowiezione w kolorze, reszta jako blade odbitki. Przy długiej liście zachodzą na siebie.
class Boxes extends Control:
	const SIDE: float = 50.0
	var _have: int = 0
	var _of: int = 1

	func _init() -> void:
		custom_minimum_size.y = 46.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func put(have: int, of: int) -> void:
		if have != _have or of != _of:
			_have = have
			_of = maxi(of, 1)
			queue_redraw()

	func _draw() -> void:
		var picture: Texture2D = RenderBox.texture("pudelko")
		var gap: float = minf(SIDE - 2.0, (size.x - SIDE + 8.0) / maxf(_of - 1, 1.0))
		for i in _of:
			draw_texture_rect(picture, Rect2(-4.0 + i * gap, -2.0, SIDE, SIDE), false, Color.WHITE if i < _have else Color(0.62, 0.52, 0.42, 0.26))
