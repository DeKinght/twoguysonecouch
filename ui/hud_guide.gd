class_name HudGuide
extends BossNote
## Przewodnik na pierwsze zlecenie nowej firmy: kartka od szefa z jedną rzeczą do zrobienia teraz, a nad komputerem strzałka.
## Krok wynika ze stanu gry (nic nie zapisuje), więc każdy w ekipie widzi to samo. Zrobiony krok dostaje na chwilę ptaszka.
## Po pierwszym rozliczonym zleceniu kartka znika.

const NEAR: float = 26.0             ## tyle metrów od domu liczy się jako „na miejscu"
const HOME: float = 34.0             ## a tyle od komputera - jeszcze w Siedzibie
const STEPS: int = 7
const PRAISE: float = 1.3            ## tyle wisi ptaszek przy zrobionym kroku [s]
const WIDTH: float = 360.0

var player: Player
var notebook: Notebook               ## otwarty notes spycha kartkę niżej
var _step: Label
var _why: Label
var _icon: TextureRect
var _keys: VBoxContainer
var _check: Check
var _bar: Steps                      ## który krok z ilu
var _count: Label
var _load: Steps                     ## rzeczy: ile z ilu
var _load_row: HBoxContainer
var _at: int = 0
var _shown: String = ""
var _praise: float = 0.0
var _wait: float = 0.0
var _arrow: Node3D


func _init() -> void:
	super("Pierwsza robota")


func _ready() -> void:
	width = WIDTH
	super()
	position.x = 28.0
	_count = text("", 19, SOFT, side)
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar = Steps.new(0, STEPS, true)
	body.add_child(_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	_check = Check.new(true)
	row.add_child(_check)
	_step = text("", 26, UITheme.INK, row, 800)
	_step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step.clip_text = true
	var why := HBoxContainer.new()
	why.add_theme_constant_override("separation", 10)
	body.add_child(why)
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.custom_minimum_size = Vector2(40, 40)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	why.add_child(_icon)
	_why = text("", 20, SOFT, why, 600)
	_why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_load_row = HBoxContainer.new()
	_load_row.add_theme_constant_override("separation", 10)
	body.add_child(_load_row)
	_load = Steps.new(0, 1)
	_load.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_load.custom_minimum_size.y = 16.0
	_load_row.add_child(_load)
	text("", 20, UITheme.INK, _load_row, 800)
	_keys = VBoxContainer.new()
	_keys.add_theme_constant_override("separation", 6)
	body.add_child(_keys)
	visible = false


func _exit_tree() -> void:
	if is_instance_valid(_arrow):
		_arrow.queue_free()


func _process(delta: float) -> void:
	if is_instance_valid(_arrow):
		_arrow.get_child(0).position.y = sin(Time.get_ticks_msec() * 0.005) * 0.06
	var low: float = notebook.bottom() + 22.0 if notebook != null else 0.0
	position.y = lerpf(position.y, maxf(get_viewport_rect().size.y * 0.29, low), 1.0 - exp(-delta * 10.0))
	_praise = maxf(_praise - delta, 0.0)
	_wait -= delta
	if _wait > 0.0 or _praise > 0.0:
		return
	_wait = 0.4
	show_step(_current())


## Krok: {no, head, why, icon, keys, have, of}; pusty chowa kartkę.
func show_step(step: Dictionary) -> void:
	visible = not step.is_empty()
	_mark(visible and int(step["no"]) in [1, 7])
	if not visible:
		_shown = ""
		_at = 0
		return
	var no: int = step["no"]
	if _at > 0 and no == _at + 1 and not _check.visible:      # poprzedni zrobiony: najpierw ptaszek
		_at = no
		_praise = PRAISE
		_check.visible = true
		_step.add_theme_color_override("font_color", DONE)
		_bar.put(no - 1, STEPS)
		_fold(false)
		return
	_at = no
	_check.visible = false
	_step.add_theme_color_override("font_color", UITheme.INK)
	_count.text = "%d z %d" % [no, STEPS]
	_bar.put(no - 1, STEPS, true)
	_step.text = step["head"]
	_why.text = glue(step["why"])
	_icon.visible = step.has("icon")
	_why.custom_minimum_size.x = WIDTH - (50.0 if _icon.visible else 0.0)      # szerokość z góry, bo od niej zależy liczba wierszy
	if _icon.visible:
		_icon.texture = UITheme.hud_icon(step["icon"])
	_fold(true)
	_load_row.visible = step.has("of")
	if _load_row.visible:
		_load.put(step["have"], step["of"])
		(_load_row.get_child(1) as Label).text = "%d z %d" % [step["have"], step["of"]]
	var keys: Array = step.get("keys", [])
	if _shown != step["head"] + str(keys):
		_shown = step["head"] + str(keys)
		for c: Node in _keys.get_children():
			c.free()
		for k: String in keys:
			var line := KeyText.new()
			line.color = UITheme.INK
			line.font_size = 19
			line.text = k
			_keys.add_child(line)
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
	_keys.visible = not keys.is_empty()
	reset_size()


## Zwija opis przy ptaszku, ale kartka nie skacze: wysokość zostaje.
func _fold(open: bool) -> void:
	custom_minimum_size.y = 0.0 if open else size.y
	(_why.get_parent() as Control).visible = open
	_load_row.visible = open and _load_row.visible
	_keys.visible = open


func _current() -> Dictionary:
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	if pc == null or Company.jobs_done > 0 or Company.debt <= 0 or player == null:
		return {}
	var use: String = Settings.event_text("interact")
	if pc.accepted_job == "":
		return {"no": 1, "head": "Weźcie zlecenie", "why": "Komputer stoi w biurze na dole. Szukajcie żółtej strzałki.", "keys": ["[%s] usiądź do komputera" % use]}
	var session := get_tree().get_first_node_in_group("job") as JobSession
	if session == null or session.total_count == 0:
		return {}
	var world: Node = session.get_parent()
	if not world is WorldGenerator or (world as WorldGenerator).pickup_house == null:
		return {}
	var w := world as WorldGenerator
	var left: int = session.total_count - session.delivered_count
	if left <= 0:
		return {"no": 7, "head": "Wracajcie po wypłatę", "why": "Zaparkujcie w Siedzibie, zamknijcie bramę i drzwi, a potem rozliczcie zlecenie na komputerze.", "icon": "compass_hq"}
	var van: Van = null
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		if v is Van and (v as Van).is_company_van():
			van = v as Van
	var loaded: int = 0
	for it: Variant in w.target_items:
		if is_instance_valid(it) and (it as Grabbable).required and van != null and van.is_in_cargo((it as Grabbable).global_position):
			loaded += 1
	var at: Vector3 = player.global_position
	if w.destination_house != null and at.distance_to(w.destination_house.global_position) < NEAR and (loaded > 0 or session.delivered_count > 0):
		return {"no": 6, "head": "Rozstawcie rzeczy w domu", "why": "Każda ma swój błękitny kontur. Dobrze postawiona świeci na zielono.", "have": session.delivered_count, "of": session.total_count,
				"keys": ["[%s] i [mysz]: obróć rzecz w rękach" % Settings.event_text("rotate")]}
	if loaded >= left:
		return {"no": 5, "head": "Jedźcie pod nowy adres", "why": "Najpierw zamknijcie pakę. Drogę pokazuje zielona ikona na pasku u góry.", "icon": "compass_delivery"}
	if at.distance_to(w.pickup_house.global_position) < NEAR or loaded > 0:
		return {"no": 4, "head": "Zapakujcie rzeczy na busa", "why": "Bierzcie to, co świeci. Ciężkie noście we dwóch.", "have": loaded, "of": left,
				"keys": ["[%s] trzymaj: łap" % Settings.event_text("grab"), "[%s] lista rzeczy" % Settings.event_text("notes")]}
	if player.vehicle == null and at.distance_to(pc.global_position) < HOME:
		return {"no": 2, "head": "Wsiądźcie do busa", "why": "Otwórzcie bramę garażu przełącznikiem na ścianie. Bus stoi na podjeździe.", "icon": "compass_van", "keys": ["[%s] otwórz bramę, wsiądź" % use]}
	return {"no": 3, "head": "Jedźcie do klienta", "why": "Drogę pokazuje niebieska ikona na pasku u góry.", "icon": "compass_pickup"}


## Podskakująca strzałka nad komputerem.
func _mark(on: bool) -> void:
	if not on:
		if is_instance_valid(_arrow):
			_arrow.queue_free()
			_arrow = null
		return
	if is_instance_valid(_arrow):
		return
	var pc := get_tree().get_first_node_in_group("job_computer") as Node3D
	if pc == null:
		return
	_arrow = Node3D.new()
	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.09
	cone.bottom_radius = 0.0
	cone.height = 0.17
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ffcb45")
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	mat.render_priority = 5
	cone.material = mat
	tip.mesh = cone
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arrow.add_child(tip)
	pc.add_child(_arrow)
	_arrow.global_position = pc.global_position + Vector3.UP * 0.75
