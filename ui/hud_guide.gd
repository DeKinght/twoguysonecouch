class_name HudGuide
extends BossNote
## Przewodnik na pierwsze zlecenie nowej firmy: kartka od szefa z jedną rzeczą do zrobienia teraz i pinezka (GuidePointer) na tym, do czego podejść.
## Krok wynika ze stanu gry (nic nie zapisuje), więc każdy w ekipie widzi to samo. Zrobiony krok dostaje na chwilę ptaszka.
## Po pierwszym rozliczonym zleceniu kartka znika.

const NEAR: float = 26.0             ## tyle metrów od domu liczy się jako „na miejscu"
const HOME: float = 34.0             ## a tyle od komputera - jeszcze w Siedzibie
const STEPS: int = 7
const PRAISE: float = 1.3            ## tyle wisi ptaszek przy zrobionym kroku [s]
const STAY: float = 1.5              ## o tyle bliżej musi być inna rzecz, żeby pinezka się na nią przeniosła [m]
const LEFT: float = 40.0
const WIDTH: float = 420.0

var player: Player
var notebook: Notebook               ## otwarty notes spycha kartkę niżej
var _step: Label
var _why: Label
var _icon: TextureRect
var _keys: VBoxContainer
var _check: Check
var _bar: TapeBar                    ## który krok z ilu
var _count: Label
var _load: ParcelRow                 ## rzeczy: ile z ilu
var _load_row: HBoxContainer
var _at: int = 0
var _shown: String = ""
var _praise: float = 0.0
var _wait: float = 0.0
var _slide: float = 0.0              ## wjazd kartki z lewej (0 = za ekranem)
var _pin: GuidePointer
var _ding: AudioStreamPlayer


func _init() -> void:
	super("First Job")


func _ready() -> void:
	width = WIDTH
	super()
	position.x = -600.0
	scale = Vector2.ONE * HUD_SCALE
	_count = text("", 23, SOFT, side)
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar = TapeBar.new()
	body.add_child(_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	_check = Check.new(true)
	row.add_child(_check)
	_step = text("", 31, INK, row, 800)
	_step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step.clip_text = true
	var why := HBoxContainer.new()
	why.add_theme_constant_override("separation", 10)
	body.add_child(why)
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.custom_minimum_size = Vector2(46, 46)
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	why.add_child(_icon)
	_why = text("", 24, SOFT, why, 700)
	_why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_load_row = HBoxContainer.new()
	_load_row.add_theme_constant_override("separation", 10)
	body.add_child(_load_row)
	_load = ParcelRow.new()
	_load.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_load_row.add_child(_load)
	text("", 24, INK, _load_row, 800)
	_keys = VBoxContainer.new()
	_keys.add_theme_constant_override("separation", 6)
	body.add_child(_keys)
	visible = false


func _enter_tree() -> void:
	if _pin == null:
		_pin = GuidePointer.new()
		_pin.player = player
		_pin.card = self
		add_sibling.call_deferred(_pin)
		_ding = AudioStreamPlayer.new()
		_ding.stream = SummaryScreen._make_pyk()
		_ding.volume_db = -8.0
		add_child(_ding)


func _process(delta: float) -> void:
	var low: float = notebook.bottom() + 40.0 if notebook != null else 0.0
	position.y = lerpf(position.y, maxf(get_viewport_rect().size.y * 0.12, low), 1.0 - exp(-delta * 10.0))
	_slide = move_toward(_slide, 1.0 if visible and not Settings.input_blocked() else 0.0, delta * 2.5)
	position.x = lerpf(-size.x * scale.x - 60.0, LEFT, ease(_slide, 0.3))
	_praise = maxf(_praise - delta, 0.0)
	_wait -= delta
	if _wait > 0.0 or _praise > 0.0:
		return
	_wait = 0.4
	show_step(_current())


## Krok: {no, head, why, icon, keys, have, of, to, off, key}; pusty chowa kartkę. Jeden numer może mieć kilka kroczków (otwórz pakę, ładuj, zamknij).
## to, off = na czym stoi pinezka, key = klawisz na niej.
func show_step(step: Dictionary) -> void:
	visible = not step.is_empty()
	if _pin != null:
		_pin.aim(step.get("to"), step.get("off", Vector3.ZERO), step.get("icon", ""), step.get("key", ""))
	if not visible:
		_shown = ""
		_at = 0
		return
	var no: int = step["no"]
	if _at > 0 and no == _at + 1 and not _check.visible:      # poprzedni zrobiony: najpierw ptaszek
		_at = no
		_praise = PRAISE
		if _ding != null:
			_ding.play()
		_check.visible = true
		_step.add_theme_color_override("font_color", DONE)
		_fold(false)
		return
	_at = no
	_check.visible = false
	_step.add_theme_color_override("font_color", INK)
	_count.text = "%d of %d" % [no, STEPS]
	_bar.part = float(no - 1) / (STEPS - 1)
	_step.text = step["head"]
	_why.text = glue(step["why"])
	_icon.visible = step.has("icon")
	_why.custom_minimum_size.x = WIDTH - (56.0 if _icon.visible else 0.0)      # szerokość z góry, bo od niej zależy liczba wierszy
	if _icon.visible:
		_icon.texture = UITheme.hud_icon(step["icon"])
	_fold(true)
	_load_row.visible = step.has("of")
	if _load_row.visible:
		_load.put(step["have"], step["of"])
		(_load_row.get_child(1) as Label).text = "%d of %d" % [step["have"], step["of"]]
	var keys: Array = step.get("keys", [])
	if _shown != step["head"] + str(keys):
		_shown = step["head"] + str(keys)
		for c: Node in _keys.get_children():
			c.free()
		for k: String in keys:
			var line := KeyText.new()
			line.color = INK
			line.font_size = 23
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


## Krok z tego, co widać w grze. Kolejność od końca roboty: rozliczenie, nowy dom, jazda, załadunek, bus, komputer.
func _current() -> Dictionary:
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	if pc == null or Company.jobs_done > 0 or Company.debt <= 0 or player == null:
		return {}
	var use: String = Settings.event_text("interact")
	if pc.accepted_job == "" or pc.is_free_roam():
		return {"no": 1, "head": "Take a job", "why": "Free roam doesn't pay. End it on the computer and take a job." if pc.is_free_roam() else "The computer's in the office. Pick an offer and accept it.",
				"keys": ["[%s] sit down at the computer" % use], "to": pc, "off": pc.screen_center, "key": use}
	var session := get_tree().get_first_node_in_group("job") as JobSession
	if session == null or session.total_count == 0:
		return {}
	var w := session.get_parent() as WorldGenerator
	if w == null or w.pickup_house == null:
		return {}
	var van: Van = null
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		if v is Van and (v as Van).is_company_van():
			van = v as Van
	if van == null:
		return {}
	var left: int = session.total_count - session.delivered_count
	if left <= 0:
		return _payday(pc, session, w, van)
	var outside: Array[Grabbable] = []        # jeszcze nie na pace i nie u celu
	var loaded: Array[Grabbable] = []
	for it: Variant in w.target_items:
		if is_instance_valid(it) and (it as Grabbable).required and not (it as Grabbable).is_queued_for_deletion():
			if (it as Grabbable).holder_count == 0 and van.is_in_cargo((it as Grabbable).global_position):
				loaded.append(it)
			elif not session.is_delivered(it):
				outside.append(it)
	var at: Vector3 = player.global_position
	var held: Grabbable = player.grabber.held if player.grabber != null and is_instance_valid(player.grabber.held) and player.grabber.held.required else null
	if w.destination_house != null and at.distance_to(w.destination_house.global_position) < NEAR and (not loaded.is_empty() or session.delivered_count > 0):
		return _unload(session, w.destination_house, van, held, loaded, outside)
	if loaded.size() >= left:
		if van.net_door_open:
			return {"no": 5, "head": "Close the back of the van", "why": "Otherwise the road gets your furniture.", "keys": ["[%s] close the back" % use], "to": van, "off": _rear(van), "key": use}
		if player.vehicle == null:
			return {"no": 5, "head": "Get in the van", "why": "Everything's loaded. Next stop: the new address.", "icon": "compass_van", "keys": ["[%s] get in" % use], "to": van, "off": _cab(van)}
		return {"no": 5, "head": "Drive to the new address", "why": "The green icon on the bar up top shows the way.", "icon": "compass_delivery", "to": w.destination_house, "off": Vector3.UP * 3.0}
	if at.distance_to(w.pickup_house.global_position) < NEAR or not loaded.is_empty():
		return _load_up(van, held, loaded.size(), left, outside)
	if player.vehicle == null and at.distance_to(pc.global_position) < HOME:
		if pc.inside_check.is_valid() and pc.inside_check.call(at) and not pc.gate.is_open and not (pc.front_door != null and pc.front_door.is_open):
			return {"no": 2, "head": "Open the garage gate", "why": "The switch is on the wall, right next to the gate.", "keys": ["[%s] press the switch" % use], "to": _switch(pc), "key": use}
		return {"no": 2, "head": "Get in the van", "why": "The driver gets in on the left, everybody else on the right.", "icon": "compass_van", "keys": ["[%s] get in" % use], "to": van, "off": _cab(van)}
	if player.vehicle == null:
		return {"no": 3, "head": "Get back in the van", "why": "It's too far to walk. Especially with a couch.", "icon": "compass_van", "keys": ["[%s] get in" % use], "to": van, "off": _cab(van)}
	return {"no": 3, "head": "Drive to the client", "why": "The blue icon on the bar up top shows the way.", "icon": "compass_pickup", "to": w.pickup_house, "off": Vector3.UP * 3.0}


## Pod domem klienta: zaparkuj, otwórz pakę, noś.
func _load_up(van: Van, held: Grabbable, have: int, of: int, outside: Array[Grabbable]) -> Dictionary:
	if player.vehicle != null:
		return _park(4)
	if not van.net_door_open:
		return _open_back(4, van)
	var step: Dictionary = {"no": 4, "head": "Load the van", "have": have, "of": of, "icon": "box"}
	if held != null:
		return step.merged({"why": "Carry it up the ramp and let go inside.", "head": "Put it in the van", "keys": _turning(), "to": van, "off": Vector3(0, 1.1, -0.6) * Van.S}, true)
	var next: Grabbable = _nearest(outside)
	return step.merged({"why": "Take whatever's glowing. Carry the heavy stuff together." if Net.players.size() > 1 else "Take whatever's glowing and carry it to the van.", "to": next,
			"off": _above(next), "keys": ["hold [%s]: grab" % Settings.event_text("grab"), "[%s] item list" % Settings.event_text("notes")]})


## Pod nowym domem: zaparkuj, otwórz pakę, a potem każda rzecz na swój kontur (na złomowisku: na taśmę).
func _unload(session: JobSession, house: JobHouse, van: Van, held: Grabbable, loaded: Array[Grabbable], outside: Array[Grabbable]) -> Dictionary:
	if player.vehicle != null:
		return _park(6)
	if not van.net_door_open and not loaded.is_empty() and held == null:
		return _open_back(6, van)
	var step: Dictionary = {"no": 6, "have": session.delivered_count, "of": session.total_count, "icon": "box"}
	var rest: Array[Grabbable] = outside.duplicate()
	rest.append_array(loaded)
	var next: Grabbable = _nearest(rest)
	if session.is_scrap():
		var press: Array[Node] = house.find_children("*", "Crusher", true, false)
		if held != null and not press.is_empty():
			return step.merged({"head": "Throw it on the belt", "why": "The crusher does the rest.", "to": press[0], "off": (press[0] as Crusher).belt_start + Vector3.UP * 0.8})
		return step.merged({"head": "Scrap everything", "why": "Take it out of the van and throw it on the crusher's belt.", "to": next, "off": _above(next), "keys": ["hold [%s]: grab" % Settings.event_text("grab")]})
	var why: String = "Each thing has its own blue outline. Put it down right and it glows green."
	if held != null:
		var goal: PlacementGuide = null
		for g: PlacementGuide in house.guides:
			if g.placed_item == null and held.model != null and g.model_path == held.model.resource_path \
					and (goal == null or g.global_position.distance_to(held.global_position) < goal.global_position.distance_to(held.global_position)):
				goal = g
		return step.merged({"head": "Put it on its outline", "why": why, "to": goal, "off": Vector3.UP * (goal.size.y * 0.5 + 0.2) if goal != null else Vector3.ZERO, "keys": _turning()})
	return step.merged({"head": "Set everything up in the house", "why": why, "to": next, "off": _above(next), "keys": ["hold [%s]: grab" % Settings.event_text("grab"), "[%s] item list" % Settings.event_text("notes")]})


## Wszystko dowiezione: powrót, zamknięcie Siedziby i rozliczenie.
func _payday(pc: JobComputer, session: JobSession, w: WorldGenerator, van: Van) -> Dictionary:
	var use: String = Settings.event_text("interact")
	var at: Vector3 = player.global_position
	var home: bool = at.distance_to(pc.global_position) < HOME
	if player.vehicle != null or not home:
		var loose: int = session.total_count - session.placed_count
		if player.vehicle == null and loose > 0 and w.destination_house != null and at.distance_to(w.destination_house.global_position) < NEAR:
			return {"no": 7, "head": "Go back and get paid", "why": "Not on their outlines yet: %d. Those pay less, so you can still fix that." % loose, "icon": "compass_van", "to": van, "off": _cab(van)}
		if player.vehicle == null:
			return {"no": 7, "head": "Go back and get paid", "why": "Everything's delivered. Get in the van and drive to HQ.", "icon": "compass_van", "keys": ["[%s] get in" % use], "to": van, "off": _cab(van)}
		return {"no": 7, "head": "Go back and get paid", "why": "Park at HQ and go inside, all of you.", "icon": "compass_hq", "to": pc}
	if pc.inside_check.is_valid() and not pc.inside_check.call(at):
		return {"no": 7, "head": "Go inside", "why": "The job gets settled on the computer in the office.", "icon": "compass_hq", "to": pc}
	if not pc.outside_names().is_empty():
		return {"no": 7, "head": "Wait for the crew", "why": "Everybody has to be in the building.", "icon": "compass_hq"}
	if pc.gate != null and pc.gate.is_open:
		return {"no": 7, "head": "Close the garage gate", "why": "The boss only pays behind closed doors.", "keys": ["[%s] press the switch" % use], "to": _switch(pc), "key": use}
	if pc.front_door != null and pc.front_door.is_open:
		return {"no": 7, "head": "Close the office door", "why": "The boss only pays behind closed doors.", "keys": ["[%s] close the door" % use], "to": pc.front_door, "off": Vector3.UP * 1.2, "key": use}
	return {"no": 7, "head": "Settle the job", "why": "Finish the job on the computer and collect your pay.", "keys": ["[%s] sit down at the computer" % use], "to": pc, "off": pc.screen_center, "key": use}


func _park(no: int) -> Dictionary:
	return {"no": no, "head": "Park by the house", "why": "Back end toward the door, so there's less carrying.", "keys": ["[%s] get out" % Settings.event_text("interact")]}


func _open_back(no: int, van: Van) -> Dictionary:
	var use: String = Settings.event_text("interact")
	return {"no": no, "head": "Open the back of the van", "why": "The lowered door makes a ramp.", "keys": ["[%s] open the back" % use], "to": van, "off": _rear(van), "key": use}


func _turning() -> Array:
	return ["[%s] and [mouse]: rotate what you're holding" % Settings.event_text("rotate")]


## Najbliższa rzecz, której nikt nie niesie. Pinezka nie skacze między dwiema równie bliskimi.
func _nearest(items: Array[Grabbable]) -> Grabbable:
	var best: Grabbable = null
	var least: float = INF
	for it: Grabbable in items:
		if it.holder_count > 0:
			continue
		var d: float = it.global_position.distance_to(player.global_position) - (STAY if _pin != null and _pin.target() == it else 0.0)
		if d < least:
			best = it
			least = d
	return best


## Punkty w układzie celu: nad rzeczą, przy drzwiach paki i przy drzwiach kabiny.
static func _above(it: Grabbable) -> Vector3:
	return it.global_basis.orthonormalized().inverse() * Vector3.UP * 0.55 if it != null else Vector3.ZERO


static func _rear(van: Van) -> Vector3:
	return Vector3(0, Van.CARGO_FLOOR_U + 0.1, Van.CARGO_BACK_U - 0.25) * Van.S if van.net_door_open else Vector3(0, 1.0, Van.CARGO_BACK_U) * Van.S


## Wolne miejsce kierowcy, a gdy ktoś już prowadzi - drzwi pasażera.
static func _cab(van: Van) -> Vector3:
	return Vector3(0.76 if van.net_seats[Van.SEAT_DRIVER] == 0 else -0.76, 1.0, 0.9) * Van.S


static func _switch(pc: JobComputer) -> Node3D:
	return pc.gate.get_parent().get_node_or_null("GateSwitchInside") as Node3D if pc.gate != null else null
