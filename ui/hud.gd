extends CanvasLayer
## HUD w grze (kreskówkowy chaos): celownik, podpowiedź, straty z komiksowym wybuchem, pasek
## zlecenia, skróty klawiszy, notes (Tab). Dodaje też menu pauzy (Esc). Istnieje tylko dla
## lokalnego gracza.
##
## Wygląd: UITheme.hud_theme() - papierowe karty i kolorowe metki z renderów (RenderBox),
## ikony z assets/ui/hud. Ruch: elementy wskakują z odbiciem, zmienione liczby podskakują
## (_bump), szkoda = wybuch "BUM" z kwotą (Burst) i trzęsienie panelu strat.

const FEED_LINES: int = 4
const FEED_SECONDS: float = 8.0
const ICON: float = 34.0
const ICON_SMALL: float = 24.0
## Po tylu sekundach bez Esc / zmiany klawiszy pasek skrótów przygasa.
const HELP_IDLE: float = 20.0
const HELP_DIM: float = 0.4
const WARN_SECONDS: float = 60.0

@onready var grabber: Grabber = get_node("../Head/Camera3D/Grabber")

var _root: Control
var _crosshair: Crosshair
var _stamina: StaminaArc
var _compass: HudCompass
var _heist: HudHeist

var _prompt_panel: PanelContainer
var _prompt_key: KeyCap
var _prompt_name: Label
var _prompt_mass_box: HBoxContainer
var _prompt_mass: Label
var _prompt_price_box: HBoxContainer
var _prompt_price: Label
var _prompt_extra: KeyText
var _prompt_move: Label  ## plakietka "do przewiezienia"
var _prompt_care: Label
var _care_red: RenderBox = _pill(Color("dd4a38"))
var _care_gray: RenderBox = _pill(Color("6d7a8c"))
var _prompt_steal: Label  ## plakietka "można ukraść"
var _prompt_shown: bool = false
var _prompt_last: String = ""
var _prompt_tween: Tween

var _job_bar: HBoxContainer
var _job_time_chip: PanelContainer
var _job_time: Label
var _job_delivered: Label
var _job_placed: Label
var _job_pay: Label
var _job_text_chip: PanelContainer   ## zapasowy tekst (JobManager bez rozbicia na liczby)
var _job_text: Label
## Nastrój klienta na miejscu (JobClient): buźka + słowo.
var _client_chip: PanelContainer
var _client_face: MoodFace
var _client_mood: Label
var _client_word: String = ""
var _job_chips: Array[PanelContainer] = []
var _job_second: int = -1

## Pasek dnia (w Siedzibie między zleceniami): dzień, zlecenia zrobione dziś, odłożone na ratę.
var _day_bar: HBoxContainer
var _day_chips: Array[PanelContainer] = []
var _day_no: Label
var _day_jobs: Label
var _day_rate: Label

var _help_panel: PanelContainer
var _help_box: HBoxContainer
var _help_idle: float = 0.0
var _help_mode: String = ""          ## który zestaw skrótów widać (_mode)
var _creative_told: bool = false

var _damage_panel: PanelContainer
var _total: Label
var _feed_box: VBoxContainer
## Wpisy listy szkód: {node: Label, expire: float}
var _feed_entries: Array[Dictionary] = []
var _alert_box: VBoxContainer
var _vehicle_hud: HudVehicle


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.hud_theme()
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_root)

	_crosshair = Crosshair.new()
	_crosshair.anchor_left = 0.5
	_crosshair.anchor_right = 0.5
	_crosshair.anchor_top = 0.5
	_crosshair.anchor_bottom = 0.5
	_root.add_child(_crosshair)
	_stamina = StaminaArc.new()
	_stamina.anchor_left = 0.5
	_stamina.anchor_right = 0.5
	_stamina.anchor_top = 0.5
	_stamina.anchor_bottom = 0.5
	_root.add_child(_stamina)
	_build_prompt()
	_compass = HudCompass.new()
	_compass.player = get_parent()
	_root.add_child(_compass)
	_build_job_bar()
	_build_day_bar()
	_build_help()
	_build_damage_panel()
	var pockets := HudPockets.new()
	pockets.player = get_parent() as Player
	_root.add_child(pockets)
	_alert_box = VBoxContainer.new()
	_alert_box.anchor_left = 0.5
	_alert_box.anchor_right = 0.5
	_alert_box.offset_top = 150
	_alert_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_alert_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_alert_box.add_theme_constant_override("separation", 8)
	_root.add_child(_alert_box)
	_vehicle_hud = HudVehicle.new()
	_vehicle_hud.player = get_parent() as Player
	_vehicle_hud.make_keycap = _keycap
	_root.add_child(_vehicle_hud)
	var guide := HudGuide.new()  # pierwsze zlecenie nowej firmy: co teraz
	guide.player = get_parent() as Player
	_root.add_child(guide)
	var notebook := Notebook.new()
	guide.notebook = notebook
	_root.add_child(notebook)
	var stunts := HudStunts.new()
	stunts.notebook = notebook
	stunts.guide = guide
	_root.add_child(stunts)
	_root.add_child(HudDrive.new())
	_heist = HudHeist.new()
	_heist.player = get_parent() as Player
	_root.add_child(_heist)
	var radio := HudRadio.new()
	radio.player = get_parent() as Player
	_root.add_child(radio)
	_root.add_child(HudVoice.new())
	var window := HudPassenger.new()
	window.player = get_parent() as Player
	_root.add_child(window)
	var play := HudMiniGame.new()
	play.player = get_parent() as Player
	_root.add_child(play)
	var phone := HudPhone.new()
	phone.player = get_parent() as Player
	_root.add_child(phone)
	add_to_group("hud")
	UITheme.ignore_mouse(_root)

	add_child(PauseMenu.new())

	Ledger.damage_recorded.connect(_on_damage)
	Settings.changed.connect(_fresh_help)
	Couch.pad(self).switched.connect(_fresh_help)
	_refresh_help()


func _fresh_help() -> void:
	Couch.as_owner(self, _refresh_help)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_help_idle = 0.0  # podejrzenie (bez przejmowania) - Esc obsługuje menu pauzy




func _process(delta: float) -> void:
	_refresh_crosshair()
	_refresh_prompt()
	_refresh_feed()
	_job_t -= delta
	var due: bool = _job_t <= 0.0      # liczby zmieniają się najwyżej co sekundę, a liczenie zapłaty i układanie paska co klatkę sporo kosztowało
	if due:
		_job_t = JOB_EVERY
		_refresh_job()
	# Pasek zlecenia zjeżdża pod kompas, gdy ten coś pokazuje.
	var job_top: float = 80.0 if _compass.is_showing() else 18.0
	_job_bar.offset_top = move_toward(_job_bar.offset_top, job_top, delta * 200.0)
	if due:
		_refresh_day()
	_day_bar.offset_top = _job_bar.offset_top
	_heist.place(_job_bar.offset_top)
	_alert_box.offset_top = _heist.bottom() + 12.0 if _heist.visible else 150.0
	_help_idle += delta
	if _mode() != _help_mode:
		_refresh_help()
	if Company.creative and not _creative_told and not Settings.input_blocked():
		_creative_told = true
		show_alert("Creative mode.   %s: furniture list     2× %s: fly" % [Settings.event_text("build"), Settings.event_text("jump")], "CartoonGreen")
	var me := get_parent() as Player
	_help_panel.visible = me == null or me.vehicle == null and me.minigame == null  # w aucie i w minigierce jest inny pasek
	var help_alpha: float = 1.0 if _help_idle < HELP_IDLE else HELP_DIM
	if me != null and me.vehicle != null:
		help_alpha = 0.0  # w pojeździe klawisze pokazuje HudVehicle
	_help_panel.modulate.a = move_toward(_help_panel.modulate.a, help_alpha, delta * 1.5)


# --- Klocki ------------------------------------------------------------------------------

func _panel(variation: String = "CartoonPanel", tilt_deg: float = 0.0) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = variation
	panel.rotation_degrees = tilt_deg
	panel.set_meta("tilt", tilt_deg)
	panel.resized.connect(func() -> void: panel.pivot_offset = panel.size * 0.5)
	return panel


func _icon(icon_name: String, side: float = ICON) -> TextureRect:
	var r := TextureRect.new()
	r.texture = UITheme.hud_icon(icon_name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(side, side)
	return r


## Ikona + liczba w jednym rzędzie (dodany do `parent`); zwraca etykietę liczby.
func _stat(parent: Control, icon_name: String, side: float = ICON, variation: String = "") -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(row)
	if UITheme.hud_icon(icon_name) != null:
		row.add_child(_icon(icon_name, side))
	var label := Label.new()
	label.theme_type_variation = variation
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.resized.connect(func() -> void: label.pivot_offset = label.size * 0.5)
	row.add_child(label)
	return label


## Klawisz z obrysem (np. "E", "LPM", "Tab"); z akcją wciska się razem z prawdziwym.
func _keycap(text: String, action: String = "") -> KeyCap:
	return KeyCap.make(text, action)


## Podskok z "plaśnięciem" - przy zmianie liczby albo pojawieniu się elementu.
func _bump(c: Control, amount: float = 1.25) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2(amount, 2.0 - amount)
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _set_number(label: Label, text: String) -> void:
	if label.text != text:
		var first: bool = label.text == ""
		label.text = text
		if not first:
			_bump(label)


## Metka przy nazwie rzeczy (render barwiony na kolor).
static func _pill(tint: Color) -> RenderBox:
	return RenderBox.make("etykieta", tint, 10.0, 1.0)


# --- Podpowiedź (dół ekranu) -------------------------------------------------------------

func _build_prompt() -> void:
	_prompt_panel = _panel("HelpPanel")
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.offset_top = -218  # nad kieszeniami
	_prompt_panel.offset_bottom = -218
	_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt_panel.visible = false
	_root.add_child(_prompt_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_prompt_panel.add_child(row)
	_prompt_key = _keycap("")
	row.add_child(_prompt_key)
	_prompt_name = Label.new()
	_prompt_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_prompt_name)
	_prompt_mass = _stat(row, "weight", ICON_SMALL, "HudSmallLabel")
	_prompt_mass_box = _prompt_mass.get_parent() as HBoxContainer
	_prompt_price = _stat(row, "coins", ICON_SMALL, "HudSmallLabel")
	_prompt_price_box = _prompt_price.get_parent() as HBoxContainer
	_prompt_extra = KeyText.new()
	row.add_child(_prompt_extra)
	# Rzecz ze zlecenia (do przewiezienia) - zielona plakietka przy nazwie.
	_prompt_move = Label.new()
	_prompt_move.text = "TO MOVE"
	_prompt_move.theme_type_variation = "HudSmallLabel"
	_prompt_move.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_move.add_theme_color_override("font_color", Color(1, 1, 1))
	_prompt_move.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prompt_move.add_theme_stylebox_override("normal", _pill(Color("3f9f4c")))
	_prompt_move.visible = false
	row.add_child(_prompt_move)
	row.move_child(_prompt_move, _prompt_name.get_index() + 1)
	_prompt_care = _prompt_move.duplicate()
	row.add_child(_prompt_care)
	row.move_child(_prompt_care, _prompt_move.get_index() + 1)
	_prompt_steal = _prompt_move.duplicate()
	_prompt_steal.text = "CAN BE STOLEN"
	_prompt_steal.add_theme_stylebox_override("normal", _pill(Color("8748bd")))
	row.add_child(_prompt_steal)
	row.move_child(_prompt_steal, _prompt_move.get_index() + 1)


func _refresh_prompt() -> void:
	var key: String = ""
	var title: String = ""
	var mass: float = -1.0
	var price: float = -1.0
	var extra: String = ""
	var to_move: bool = false
	var player := get_parent() as Player
	var work: HeistWork = HeistWork.busy(player)
	if work != null:
		title = work.title()
		extra = work.hint()
	elif player != null and player.builder != null and player.builder.active():  # mebel z listy pod celownikiem
		key = Settings.event_text("grab") if player.builder.fits else ""
		title = player.builder.choice["name"]
		extra = "put it down" if player.builder.fits else "won't fit in there"
	elif player != null and (player.vehicle != null or player.minigame != null):
		pass  # w pojeździe wszystko pokazuje HudVehicle (prędkościomierz + klawisze)
	elif player != null and player.car_pick != null and player.car_pick.aimed != null:  # zaparkowane auto na celowniku
		title = player.car_pick.car_title()
		extra = player.car_pick.car_note()
		if player.car_pick.ready_to_pick():
			key = Settings.event_text("interact")
	elif player != null and not player.gear.prompt().is_empty():  # sprzęt z kieszeni w ręku
		var tool: Array = player.gear.prompt()
		key = tool[0]
		title = tool[1]
		extra = tool[2]
	elif grabber.held != null and is_instance_valid(grabber.held):
		var h: Grabbable = grabber.held
		title = h.item_name
		mass = h.mass
		price = h.value if h.has_value() else -1.0
		if grabber.partner_winding() and grabber.charge < 0.0:
			extra = "YOUR BUDDY'S WINDING UP! Hold [%s] and let go together" % Settings.event_text("throw")
		elif grabber.charge >= 0.0:
			extra = "let go of [%s]: throw" % Settings.event_text("throw")
		elif grabber.is_turning():
			extra = "[mouse]: rotate   [wheel]: tilt"
		else:
			extra = "[%s] + [mouse]: rotate   hold [%s]: throw" % [Settings.event_text("rotate"), Settings.event_text("throw")]
			if h is GearItem and GearCatalog.is_big((h as GearItem).id()):
				extra = "hold [%s]: %s" % [Settings.event_text("interact"), GearCatalog.info((h as GearItem).id())["e"]]
		to_move = h.required
		if _stealable(h):
			extra = _honest(h) + ("" if HeistSession.live != null else "   |   HQ: loot")
	elif player != null and player.pocketing != null and player.pocketing.is_active():
		title = "Pocketing it..."
		extra = "let go of [%s] in the green: lightning grab" % Settings.event_text("interact")
	elif is_instance_valid(grabber.looked_at):  # przedmiot mógł właśnie zostać zniszczony
		var l: Grabbable = grabber.looked_at
		key = Settings.event_text("grab")
		title = l.item_name
		mass = l.mass
		price = l.value if l.has_value() else -1.0
		to_move = l.required  # widać też, gdy podświetlenie już zgasło (ktoś ją ruszył)
		if player != null and player.pocketing != null and player.pocketing.can_start_on(l):
			extra = "pockets full" if not player.pocketing.has_room() \
					else "hold [%s]: steal it into your pocket" % Settings.event_text("interact") if player.pocketing.in_reach(l) else "get closer to pocket it"
			extra += "   |   " + _honest(l)
		elif _stealable(l):
			extra = _honest(l) if HeistSession.live != null else "take it to HQ: loot   |   " + _honest(l)
		var on_it: Node = _usable()
		if on_it is GearItem or on_it is GearState or on_it is Storage or on_it is KickBall:
			extra = "[%s] %s" % [Settings.event_text("interact"), String(on_it.interact_text()).to_lower()]
		if Company.creative and l.has_meta("furniture"):
			extra = (extra + "   " if extra != "" else "") + "[%s]: remove" % Settings.event_text("build_remove")
	elif _usable() != null:
		key = Settings.event_text("interact")
		title = _usable().interact_text()
		if _usable().has_method("gear_note"):
			extra = _usable().gear_note()
	elif player != null and player.interact_hint != "":
		title = player.interact_hint
		# "[E]  Wsiądź" -> klawisz + tekst
		if title.begins_with("[") and title.find("]") > 0:
			key = title.substr(1, title.find("]") - 1)
			title = title.substr(title.find("]") + 1).strip_edges()

	var shown: bool = title != ""
	if shown:
		_prompt_key.visible = key != ""
		_prompt_key.text = key
		_prompt_name.text = title
		_prompt_mass_box.visible = mass >= 0.0
		_prompt_mass.text = "%.0f kg" % mass if mass >= 1.0 else "%d g" % roundi(mass * 1000.0)
		_prompt_price_box.visible = price >= 0.0
		_prompt_price.text = "$%.0f" % price
		_prompt_extra.visible = extra != ""
		_prompt_extra.text = extra
		_prompt_move.visible = to_move
		var target: Grabbable = grabber.held if is_instance_valid(grabber.held) else (grabber.looked_at if is_instance_valid(grabber.looked_at) else null)
		_prompt_steal.visible = target != null and _stealable(target)
		if target != null and HeistSession.live != null and String(target.name) == String((HeistSession.live.job["prize"] as Dictionary).get("node", "")):
			_prompt_steal.text = "ON ORDER!"
		else:
			_prompt_steal.text = "FENCE WANTS IT!" if target != null and target.wanted else "CAN BE STOLEN"
		_show_care()
	if shown != _prompt_shown:
		_prompt_shown = shown
		_animate_prompt(shown)
	elif shown and title != _prompt_last:
		_bump(_prompt_panel, 1.06)  # inny cel - lekkie drgnięcie
	_prompt_last = title


## Drobiazg klienta, który można odwieźć albo podprowadzić (LootCatalog) - tylko w trakcie zlecenia.
func _stealable(item: Grabbable) -> bool:
	if HeistSession.live != null:
		return item.has_value() and (item.loot != "" or HeistSession.price_of(item) >= 150)
	return item.loot != "" and LootTracker.of(get_tree()) != null


func _honest(item: Grabbable) -> String:
	if HeistSession.live != null:
		return "cash" if item.loot != "" and LootCatalog.is_cash(item.loot) else "fence pays $%s" % CasinoCatalog.money(HeistSession.price_of(item))
	return "return it to the client: +$%d" % LootCatalog.reward(item.loot, roundi(item.value))


## Plakietka "KRUCHE" / "WYTRZYMAŁE" przy rzeczy w ręku albo pod celownikiem.
func _show_care() -> void:
	var item: Grabbable = grabber.held if is_instance_valid(grabber.held) else null
	if item == null and is_instance_valid(grabber.looked_at):
		item = grabber.looked_at
	_prompt_care.visible = item != null and (item.is_fragile() or item.is_sturdy())
	if _prompt_care.visible:
		_prompt_care.text = "FRAGILE" if item.is_fragile() else "TOUGH"
		_prompt_care.add_theme_stylebox_override("normal", _care_red if item.is_fragile() else _care_gray)


func _animate_prompt(shown: bool) -> void:
	if _prompt_tween != null:
		_prompt_tween.kill()
	_prompt_tween = _prompt_panel.create_tween().set_parallel()
	if shown:
		_prompt_panel.visible = true
		_prompt_panel.modulate.a = 0.0
		_prompt_panel.scale = Vector2(0.8, 0.8)
		_prompt_tween.tween_property(_prompt_panel, "modulate:a", 1.0, 0.1)
		_prompt_tween.tween_property(_prompt_panel, "scale", Vector2.ONE, 0.3) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_prompt_tween.tween_property(_prompt_panel, "modulate:a", 0.0, 0.12)
		_prompt_tween.tween_property(_prompt_panel, "scale", Vector2(0.9, 0.9), 0.12)
		_prompt_tween.chain().tween_callback(func() -> void: _prompt_panel.visible = false)


## To, na co patrzy gracz i czego może użyć klawiszem E (drzwi, brama...), albo null.
func _usable() -> Node:
	var player := get_parent() as Player
	if player == null or player.interactor == null:
		return null
	var target: Node = player.interactor.looked_at
	return target if is_instance_valid(target) else null


# --- Celownik ----------------------------------------------------------------------------

func _refresh_crosshair() -> void:
	var player := get_parent() as Player
	if player != null:
		_stamina.set_value(player.stamina, player.exhausted)
	var in_vehicle: bool = player != null and player.vehicle != null
	_crosshair.visible = not in_vehicle and (player == null or player.minigame == null) and (player == null or player.emotes == null or not player.emotes.is_playing())
	var holding: bool = is_instance_valid(grabber.held)
	_crosshair.set_state(is_instance_valid(grabber.looked_at) or _usable() != null, holding)
	_crosshair.progress = player.pocketing.progress() if player != null and player.pocketing != null else -1.0
	_crosshair.zone = player.pocketing.zone() if _crosshair.progress >= 0.0 else Vector2.ZERO
	_refresh_watch(player)
	var work: HeistWork = HeistWork.busy(player)
	if work != null:
		_crosshair.progress = work.progress
		_crosshair.zone = work.zone
		_crosshair.rotation = sin(work.shake * 40.0) * 0.35 * work.shake
	else:
		_crosshair.rotation = 0.0
	if holding and grabber.charge >= 0.0:
		_crosshair.progress = grabber.charge


## Oko klienta i kieszenie: widać, gdy jest co ukraść na celowniku, trwa chowanie albo coś już siedzi w kieszeni.
var _watch: Watch
var _watch_t: float = 0.0


func _refresh_watch(player: Player) -> void:
	_watch_t -= get_process_delta_time()
	if _watch_t > 0.0:
		return
	_watch_t = 0.12
	if _watch == null:
		_watch = Watch.new()
		_watch.set_anchors_preset(Control.PRESET_CENTER)
		_watch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_watch.scale = Vector2(1.45, 1.45)
		_crosshair.get_parent().add_child(_watch)
	var tracker: LootTracker = LootTracker.of(get_tree())
	var client: JobClient = (tracker.get_parent() as JobSession).client() if tracker != null and tracker.get_parent() is JobSession else null
	if player == null or tracker == null or player.vehicle != null:
		_watch.visible = false
		return
	var me: int = player.get_multiplayer_authority()
	_watch.count = tracker.count_of(me)
	_watch.room = LootTracker.room_of(me)
	_watch.worth = tracker.worth_of(me)
	_watch.level = client.watch_level(player) if client != null else 0
	_watch.left = client.listen_left() if client != null else 0.0
	var tempting: bool = is_instance_valid(grabber.looked_at) and _stealable(grabber.looked_at)
	_watch.visible = _watch.count > 0 or player.pocketing.is_active() or tempting
	_watch.queue_redraw()


## Oko (zamknięte / przymknięte / otwarte) z podpisem, pod nim trzy kieszenie.
class Watch extends Control:
	const COLORS: Array[Color] = [Color(0.75, 0.78, 0.82), Color(0.45, 0.85, 0.45), Color(1.0, 0.8, 0.25), Color(1.0, 0.32, 0.26), Color(0.45, 0.85, 0.45)]
	const TEXTS: Array[String] = ["the client's not here", "the client's not looking", "the client's close", "THE CLIENT SEES YOU", "zagadany"]
	var level: int = 0
	var left: float = 0.0
	var count: int = 0
	var room: int = 3
	var worth: int = 0
	var _open: float = 0.0

	func _draw() -> void:
		var c: Color = COLORS[level]
		var at := Vector2(0, 84)
		_open = lerpf(_open, [0.0, 0.0, 0.45, 1.0, 0.0][level], 0.6)
		var lid := PackedVector2Array()
		var low := PackedVector2Array()
		for i in 17:
			var t: float = i / 16.0
			var y: float = sin(t * PI) * 13.0
			lid.append(at + Vector2(lerpf(-24, 24, t), -y * _open + (1.0 - _open) * y * 0.45))
			low.append(at + Vector2(lerpf(24, -24, t), y * maxf(_open, 0.45)))
		if _open > 0.12:
			draw_colored_polygon(lid + low.slice(1, 16), Color.WHITE)
			draw_circle(at, 9.0 * minf(1.0, _open + 0.25), c.darkened(0.15))
			draw_circle(at, 4.0, UITheme.INK)
		for line: PackedVector2Array in [lid, low]:
			draw_polyline(line, UITheme.INK, 8.0, true)
			draw_polyline(line, c, 4.0, true)
		if _open < 0.2:
			for i in 5:         # rzęsy zamkniętego oka
				var p: Vector2 = low[3 + i * 2 + 1]
				var out: Vector2 = (p - at + Vector2(0, 4)).normalized() * 8.0
				draw_line(p, p + out, UITheme.INK, 6.0, true)
				draw_line(p, p + out, c, 3.0, true)
		var font: Font = ThemeDB.fallback_font if get_theme_default_font() == null else get_theme_default_font()
		var text: String = TEXTS[level] + (" %d s" % ceili(left) if level == 4 else "")
		if HeistSession.live != null:
			text = ""
		_label(font, text, at + Vector2(0, 38), 17, c)
		var pocket: Texture2D = RenderBox.texture("kieszen")
		for i in room:
			var full: Vector2 = pocket.get_size() * RenderBox.SCALE * 0.34
			var mid := at + Vector2(-13.5 * room + 13.5 + i * 27, 61)
			if i < count:       # coś z niej wystaje
				draw_circle(mid + Vector2(0, -9), 7.0, UITheme.HUD_YELLOW, true, -1.0, true)
			draw_texture_rect(pocket, Rect2(mid - full * 0.5, full), false, Color.WHITE if i < count else Color(0.75, 0.75, 0.82, 0.85))
		if count > 0:
			_label(font, "in your pockets: $%s" % CasinoCatalog.money(worth), at + Vector2(0, 92), 16, UITheme.HUD_YELLOW)

	func _label(font: Font, text: String, at: Vector2, px: int, color: Color) -> void:
		var w: float = font.get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string_outline(font, at - Vector2(w * 0.5, 0), Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px, 7, UITheme.INK)
		draw_string(font, at - Vector2(w * 0.5, 0), Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


## Biała kropka z obrysem; nad czymś do złapania / użycia rośnie i żółknie (z "plaśnięciem");
## przy trzymaniu - żółty pierścień.
class Crosshair extends Control:
	## Postęp czynności trwającej chwilę (chowanie do kieszeni) 0..1, -1 = brak.
	var progress: float = -1.0
	## Zielone pole (początek, koniec) na kółku postępu.
	var zone: Vector2 = Vector2.ZERO
	var _active: bool = false
	var _holding: bool = false
	var _radius: float = 4.5
	var _ring: float = 0.0
	var _color: Color = Color.WHITE

	func set_state(active: bool, holding: bool) -> void:
		if active != _active or holding != _holding:
			scale = Vector2(1.4, 0.65)
			create_tween().tween_property(self, "scale", Vector2.ONE, 0.35) \
					.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_active = active
		_holding = holding

	func _process(delta: float) -> void:
		var k: float = 1.0 - exp(-delta * 16.0)
		_radius = lerpf(_radius, 8.0 if _active and not _holding else 4.5, k)
		_ring = lerpf(_ring, 1.0 if _holding else 0.0, k)
		_color = _color.lerp(UITheme.HUD_YELLOW if (_active or _holding) else Color.WHITE, k)
		queue_redraw()

	func _draw() -> void:
		var ink: Color = UITheme.INK
		if _ring > 0.02:
			var r: float = lerpf(_radius, 11.0, _ring)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, ink, 8.0, true)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, _color, 4.0, true)
		var dot: float = _radius * (1.0 - _ring)
		if dot > 0.5:
			draw_circle(Vector2.ZERO, dot + 2.5, ink)
			draw_circle(Vector2.ZERO, dot, _color)
		if progress >= 0.0:
			var big: bool = zone.y > zone.x       # chowanie do kieszeni: większe kółko, bo liczy się refleks
			var r: float = 40.0 if big else 20.0
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(ink, 0.75 if big else 0.6), 17.0 if big else 9.0, true)
			if big:
				var hot: bool = progress >= zone.x and progress <= zone.y
				draw_arc(Vector2.ZERO, r, -PI * 0.5 + TAU * zone.x, -PI * 0.5 + TAU * zone.y, 20, Color(0.35, 0.98, 0.42) if not hot else Color.WHITE, 19.0 if hot else 14.0, true)
			if progress > 0.005:
				draw_arc(Vector2.ZERO, r, -PI * 0.5, -PI * 0.5 + TAU * progress, 64, UITheme.HUD_YELLOW, 5.0, true)
			if big:
				var tip := Vector2.UP.rotated(TAU * progress) * r
				draw_circle(tip, 8.0, ink)
				draw_circle(tip, 5.0, Color.WHITE)


## Kondycja: łuk pod celownikiem - widać go tylko, gdy nie jest pełna; czerwienieje
## i pulsuje przy wyczerpaniu.
class StaminaArc extends Control:
	const RADIUS: float = 24.0
	const SPAN: float = deg_to_rad(110.0)
	var _value: float = 1.0
	var _shown: float = 1.0
	var _alpha: float = 0.0
	var _exhausted: bool = false
	var _t: float = 0.0

	func set_value(v: float, exhausted: bool) -> void:
		_value = v
		_exhausted = exhausted

	func _process(delta: float) -> void:
		_t += delta
		_shown = move_toward(_shown, _value, delta * 2.0)
		var want: float = 1.0 if _value < 0.995 or _exhausted else 0.0
		_alpha = move_toward(_alpha, want, delta * (4.0 if want > _alpha else 1.5))
		queue_redraw()

	func _draw() -> void:
		if _alpha <= 0.01:
			return
		var a0: float = PI * 0.5 + SPAN * 0.5  # od lewej do prawej, przez dół
		var ink := Color(UITheme.INK, 0.75 * _alpha)
		draw_arc(Vector2.ZERO, RADIUS, a0, a0 - SPAN, 32, ink, 7.0, true)
		if _exhausted:  # zadyszka: cały łuk pulsuje na czerwono
			var pulse := Color(UITheme.HUD_RED, (0.25 + 0.25 * sin(_t * 9.0)) * _alpha)
			draw_arc(Vector2.ZERO, RADIUS, a0, a0 - SPAN, 32, pulse, 4.0, true)
		var low: bool = _exhausted or _value < 0.25
		var col: Color = UITheme.HUD_RED if low else UITheme.HUD_YELLOW
		if _exhausted:
			col.a = 0.55 + 0.45 * sin(_t * 9.0)
		col.a *= _alpha
		if _shown > 0.005:
			draw_arc(Vector2.ZERO, RADIUS, a0, a0 - SPAN * _shown, 32, col, 4.0, true)


# --- Pasek zlecenia (góra, środek): trzy przekrzywione naklejki --------------------------

func _build_job_bar() -> void:
	_job_bar = HBoxContainer.new()
	_job_bar.add_theme_constant_override("separation", 10)
	_job_bar.anchor_left = 0.5
	_job_bar.anchor_right = 0.5
	_job_bar.offset_top = 18
	_job_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_job_bar.visible = false
	_root.add_child(_job_bar)
	# Kontener przy układaniu zeruje obrót dzieci - przekrzywienie wraca po każdym ułożeniu.
	_job_bar.sort_children.connect(func() -> void:
		for chip in _job_chips:
			chip.rotation_degrees = chip.get_meta("tilt", 0.0))

	_job_time_chip = _panel("CartoonYellow", -2.0)
	_job_bar.add_child(_job_time_chip)
	_job_time = _stat(_job_time_chip, "clock")
	_job_time.add_theme_font_size_override("font_size", 30)
	_job_time.custom_minimum_size.x = 72  # cyfry nie skaczą przy odliczaniu

	var progress := _panel("CartoonPanel", 1.5)
	_job_bar.add_child(progress)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	progress.add_child(row)
	_job_delivered = _stat(row, "box")
	_job_placed = _stat(row, "check")

	var pay := _panel("CartoonGreen", -1.5)
	_job_bar.add_child(pay)
	_job_pay = _stat(pay, "coins")

	_client_chip = _panel("CartoonPanel", 2.0)
	_job_bar.add_child(_client_chip)
	var mood_row := HBoxContainer.new()
	mood_row.add_theme_constant_override("separation", 8)
	_client_chip.add_child(mood_row)
	_client_face = MoodFace.new()
	_client_face.custom_minimum_size = Vector2(32, 32)
	_client_face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mood_row.add_child(_client_face)
	_client_mood = Label.new()
	_client_mood.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED      # ksywka i nastrój tłumaczone osobno
	_client_mood.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mood_row.add_child(_client_mood)
	_client_chip.visible = false

	_job_text_chip = _panel("CartoonPanel")
	_job_bar.add_child(_job_text_chip)
	_job_text = Label.new()
	_job_text_chip.add_child(_job_text)
	_job_chips = [_job_time_chip, progress, pay, _client_chip]


func _build_day_bar() -> void:
	_day_bar = HBoxContainer.new()
	_day_bar.add_theme_constant_override("separation", 10)
	_day_bar.anchor_left = 0.5
	_day_bar.anchor_right = 0.5
	_day_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_day_bar.visible = false
	_root.add_child(_day_bar)
	_day_bar.sort_children.connect(func() -> void:
		for chip in _day_chips:
			chip.rotation_degrees = chip.get_meta("tilt", 0.0))
	_day_chips = [_panel("CartoonYellow", -2.0), _panel("CartoonPanel", 1.5), _panel("CartoonPanel", -1.5)]
	for chip in _day_chips:
		_day_bar.add_child(chip)
	_day_no = Label.new()
	_day_no.add_theme_font_size_override("font_size", 26)
	_day_chips[0].add_child(_day_no)
	_day_jobs = _stat(_day_chips[1], "check")
	_day_rate = _stat(_day_chips[2], "coins")


## Zielony = na ratę już jest, czerwony = dziś termin i brakuje.
func _refresh_day() -> void:
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	_day_bar.visible = not _job_bar.visible and pc != null and pc.accepted_job == "" and Company.debt > 0
	if not _day_bar.visible:
		return
	_set_number(_day_no, "Day %d" % Company.day)
	_set_number(_day_jobs, "%d/%d" % [Company.day_jobs, Company.JOBS_PER_DAY])
	var due: int = Company.rate_due()
	var ready: bool = Company.funds() >= due
	_set_number(_day_rate, "payment covered" if due <= 0 else "%s / %s  %s" % [ComputerScreen._money(clampi(Company.funds(), 0, due)),
			ComputerScreen._money(due), Company.when_text(Company.days_to_rate())])
	var style: String = "CartoonGreen" if ready else ("CartoonRed" if Company.days_to_rate() == 0 else "CartoonPanel")
	if _day_chips[2].theme_type_variation != style:
		_day_chips[2].theme_type_variation = style
		_day_rate.theme_type_variation = "HudLightLabel" if style == "CartoonRed" else ""


const JOB_EVERY: float = 0.1
var _job_t: float = 0.0


## Pasek zlecenia: JobSession (z rozbiciem na liczby) albo inny węzeł "job" z hud_text().
func _refresh_job() -> void:
	var job: Node = get_tree().get_first_node_in_group("job")
	var shown: bool = job != null and (job is JobSession or job.has_method("hud_text"))
	if shown and not _job_bar.visible:
		_job_bar.visible = true
		for chip in _job_chips:
			_bump(chip, 1.2)
	_job_bar.visible = shown
	if not shown:
		return
	var session := job as JobSession
	for chip in _job_chips:
		chip.visible = session != null
	var notice: String = session.notice() if session != null else ""
	_job_text_chip.visible = session == null or notice != ""
	if session == null:
		_job_text.text = job.hud_text()
		return
	_job_text.text = notice
	var alarm: String = "CartoonRed" if session.police() != null and session.police().watched else "CartoonYellow"
	if _job_text_chip.theme_type_variation != alarm:
		_job_text_chip.theme_type_variation = alarm
		_job_text.theme_type_variation = "HudLightLabel" if alarm == "CartoonRed" else ""
		_bump(_job_text_chip, 1.2)

	var late: bool = session.time_left <= 0.0
	var warn: bool = not late and session.time_left <= WARN_SECONDS
	var variation: String = "CartoonRed" if late else "CartoonYellow"
	if _job_time_chip.theme_type_variation != variation:
		_job_time_chip.theme_type_variation = variation
		_job_time.theme_type_variation = "HudLightLabel" if late else ""
		_bump(_job_time_chip, 1.2)
	_job_time.text = "OVERTIME" if late else JobSession.format_time(session.time_left)
	if warn:
		_job_time.add_theme_color_override("font_color", Color("c0261a"))
	else:
		_job_time.remove_theme_color_override("font_color")
	var second: int = ceili(session.time_left)
	if warn and second != _job_second:
		_bump(_job_time, 1.2)  # tyka
	_job_second = second
	var total: int = session.total_count
	_set_number(_job_delivered, "%d/%d" % [session.delivered_count, total])
	_set_number(_job_placed, "%d/%d" % [session.placed_count, total])
	_set_number(_job_pay, "$%s" % CasinoCatalog.money(session.projected_pay()))
	var client: JobClient = session.client()
	_client_chip.visible = client != null
	if client != null:
		_client_face.mood = client.mood
		var word: String = JobClient.mood_word(client.mood)
		if word != _client_word:
			_client_word = word
			_client_mood.text = "%s: %s" % [Lang.t(String(client.client.get("name", "Client"))), Lang.t(word.to_lower())]
			_client_chip.theme_type_variation = "CartoonGreen" if client.mood >= 65.0 \
					else ("CartoonPanel" if client.mood >= 45.0 else ("CartoonYellow" if client.mood >= 25.0 else "CartoonRed"))
			_bump(_client_chip, 1.2)


# --- Skróty klawiszy (prawy dolny róg) ---------------------------------------------------

func _build_help() -> void:
	_help_panel = _panel("HelpPanel")
	_help_panel.anchor_left = 0.5
	_help_panel.anchor_right = 0.5
	_help_panel.anchor_top = 1.0
	_help_panel.anchor_bottom = 1.0
	_help_panel.offset_top = -20
	_help_panel.offset_bottom = -20
	_help_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_help_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_help_panel)
	_help_box = HBoxContainer.new()
	_help_box.add_theme_constant_override("separation", 6)
	_help_panel.add_child(_help_box)


## Zestaw skrótów na pasku: "" = zwykły, w trybie kreatywnym "creative", w locie "fly", ze stawianym meblem "build".
func _mode() -> String:
	var p := get_parent() as Player
	if p == null or not Company.creative:
		return ""
	if p.builder != null and p.builder.active():
		return "build"
	return "fly" if p.flying else "creative"


func _refresh_help() -> void:
	_help_idle = 0.0
	_help_mode = _mode()
	for c in _help_box.get_children():
		c.queue_free()
	var entries: Array = [
		[["grab"], "grab"], [["rotate"], "rotate"], [["throw"], "throw"], [["interact"], "use"], [["pocket_1", "pocket_2"], "gear"],
		[["drop_gear"], "drop"], [["shove"], "shove"], [["flop"], "play dead"], [["emote"], "emotes"], [["notes"], "notes"], [[], "menu"],
	]
	match _help_mode:
		"creative":
			entries = [[["build"], "furniture"], [["build_remove"], "remove furniture"], [["jump", "jump"], "fly"], [["grab"], "grab"], [["rotate"], "rotate"], [["throw"], "throw"],
				[["interact"], "use"], [["pocket_1", "pocket_2"], "gear"], [["emote"], "emotes"], [[], "menu"]]
		"fly":
			entries = [[["jump"], "up"], [["crouch"], "down"], [["sprint"], "faster"], [["jump", "jump"], "stop flying"], [["build"], "furniture"], [["build_remove"], "remove furniture"],
				[["grab"], "grab"], [["interact"], "use"], [[], "menu"]]
		"build":
			entries = [[["grab"], "put down"], [["wheel"], "rotate"], [["rotate"], "put away"], [["build"], "furniture list"], [["build_remove"], "remove furniture"]]
	for i in entries.size():
		if i > 0:
			var gap := Control.new()
			gap.custom_minimum_size.x = 7
			_help_box.add_child(gap)
		for action: String in entries[i][0]:
			var known: bool = InputMap.has_action(action)
			_help_box.add_child(_keycap(Settings.event_text(action) if known else action, action if known else ""))
		if (entries[i][0] as Array).is_empty():
			_help_box.add_child(_keycap("Esc"))
		var label := Label.new()
		label.add_theme_font_size_override("font_size", 18)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.text = entries[i][1]
		_help_box.add_child(label)
	UITheme.ignore_mouse(_help_box)


# --- Straty (prawy górny róg) + komiksowy wybuch ----------------------------------------

func _build_damage_panel() -> void:
	_damage_panel = _panel("CartoonPanel", 2.0)
	_damage_panel.anchor_left = 1.0
	_damage_panel.anchor_right = 1.0
	_damage_panel.offset_left = -24
	_damage_panel.offset_right = -24
	_damage_panel.offset_top = 22
	_damage_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_damage_panel.visible = false
	_root.add_child(_damage_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	_damage_panel.add_child(box)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(head)
	_total = _stat(head, "vase")
	_total.add_theme_color_override("font_color", Color("c0261a"))
	_feed_box = VBoxContainer.new()
	_feed_box.add_theme_constant_override("separation", -4)
	box.add_child(_feed_box)


var _burst: Burst = null


func _on_damage(peer_id: int, item_name: String, loss: int) -> void:
	var label := Label.new()
	label.theme_type_variation = "HudSmallLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.text = "%s: %s  −$%s" % [Ledger.display_name(peer_id), item_name, CasinoCatalog.money(loss)]
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed_box.add_child(label)
	_feed_entries.append({"node": label, "expire": Time.get_ticks_msec() / 1000.0 + FEED_SECONDS})
	while _feed_entries.size() > FEED_LINES:
		(_feed_entries.pop_front()["node"] as Node).queue_free()
	# Sterta spadających mebli to kilkanaście szkód naraz: dopisują się do świeżego dymka zamiast mnożyć nowe.
	if is_instance_valid(_burst) and _burst.add(loss):
		return
	_shake(_damage_panel)
	var burst := Burst.new()
	burst.add(loss)
	_burst = burst
	# Pod panelem strat, trochę losowo - kilka szkód naraz nie nakłada się idealnie.
	burst.position = Vector2(_root.size.x - 150.0 + randf_range(-40, 20), 170.0 + randf_range(-10, 40))
	_root.add_child(burst)


## Komunikat na środku u góry (np. złodziej - PedThief): wskakuje, wisi kilka sekund, znika.
## style: wariant naklejki (CartoonRed, CartoonGreen, CartoonYellow...).
func show_alert(text: String, style: String = "CartoonYellow") -> void:
	Couch.as_owner(self, _pop_alert.bind(text, style))


## Napis ze świata (grupa "hud"). Na podzielonym ekranie są dwa HUD-y: to, co dotyczy jednego gracza, czyta tylko on.
func tell(text: String, style: String = "CartoonYellow") -> void:
	if not Couch.split() or not Couch.who in [Couch.ONE, Couch.TWO] or Couch.who == Couch.whose(self):
		show_alert(text, style)


func _pop_alert(text: String, style: String) -> void:
	var panel := _panel(style, randf_range(-2.0, 2.0))
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 26)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if style == "CartoonRed":
		label.theme_type_variation = "HudLightLabel"
	panel.add_child(label)
	UITheme.ignore_mouse(panel)
	_alert_box.add_child(panel)
	while _alert_box.get_child_count() > 3:
		_alert_box.get_child(0).free()
	panel.pivot_offset = panel.get_combined_minimum_size() * 0.5
	panel.scale = Vector2(0.3, 0.3)
	var tw := panel.create_tween()
	tw.tween_property(panel, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(4.5)
	tw.tween_property(panel, "modulate:a", 0.0, 0.5)
	tw.tween_callback(panel.queue_free)


## Trzęsienie panelu strat przy nowej szkodzie (wokół jego stałego przechyłu).
func _shake(c: Control) -> void:
	var base: float = 2.0
	var tw := c.create_tween()
	for a: float in [-5.0, 4.0, -2.5, 1.2, 0.0]:
		tw.tween_property(c, "rotation_degrees", base + a, 0.05)


func _refresh_feed() -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	while not _feed_entries.is_empty() and _feed_entries[0]["expire"] <= now:
		var label: Label = _feed_entries.pop_front()["node"]
		var tw := label.create_tween()
		tw.tween_property(label, "modulate:a", 0.0, 0.25)
		tw.tween_callback(label.queue_free)
	var lost: int = Ledger.total_lost()
	_set_number(_total, "Losses: $%s" % CasinoCatalog.money(lost))
	# Tylko w trakcie zlecenia - po jego końcu (powrót do bazy) Ledger trzyma jeszcze szkody
	# do podsumowania i opinii, ale w rogu już ich nie pokazujemy.
	var in_job: bool = get_tree().get_first_node_in_group("job") != null
	var shown: bool = in_job and (lost > 0 or not _feed_entries.is_empty())
	if shown and not _damage_panel.visible:
		_damage_panel.visible = true
		_bump(_damage_panel, 1.2)
	_damage_panel.visible = shown


## Komiksowy wybuch z kwotą: wyskakuje z obrotem, chwilę wisi, odpływa w górę i znika.
class Burst extends Control:
	const FRESH: int = 350             ## tyle po pojawieniu się dolicza kolejne szkody [ms]
	var text: String = ""
	var _loss: int = 0
	var _born: int = Time.get_ticks_msec()

	## false = dymek już odpływa, szkoda potrzebuje nowego.
	func add(loss: int) -> bool:
		if _loss > 0 and Time.get_ticks_msec() - _born > FRESH:
			return false
		_loss += loss
		text = "−$%s" % CasinoCatalog.money(_loss)
		queue_redraw()
		return true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		rotation_degrees = randf_range(-14.0, 14.0)
		scale = Vector2(0.2, 0.2)
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.9)
		tw.set_parallel()
		tw.tween_property(self, "position:y", position.y - 40.0, 0.4).set_ease(Tween.EASE_IN)
		tw.tween_property(self, "modulate:a", 0.0, 0.4).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(queue_free)

	func _draw() -> void:
		var star: Texture2D = RenderBox.texture("wybuch")
		var full: Vector2 = star.get_size() * RenderBox.SCALE
		draw_texture_rect(star, Rect2(-full * 0.5, full), false, Color("ee5a48"))
		var font: Font = UITheme.hud_font(800)
		var w: float = font.get_string_size(Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		draw_string(font, Vector2(-w * 0.5, 10.5), Lang.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("fff6ea"))
