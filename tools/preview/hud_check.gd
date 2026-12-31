extends Node
## Telefon i kartki szefa. Najpierw wszystkie kwestie z CallCatalog w każdym stanie: telefon nie zmienia wielkości, nic nie wychodzi poza ekran,
## czcionka nie robi się mikroskopijna, a drgania są małe i rzadkie. Potem prawdziwe pierwsze zlecenie: przewodnik idzie krok po kroku.
## godot --headless --path . --fixed-fps 60 res://tools/preview/hud_check.tscn -- <port>

const SMALL: int = 14

var bad: int = 0
var tight: int = 99


func _ready() -> void:
	TestCompany.open()
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	get_window().size = Vector2i(1920, 1080)
	_speed()
	await _phone()
	_dares()
	await _guide()
	print("KONIEC, błędów: %d" % bad)
	get_tree().quit(bad)


## F3 i test F2: zdania o karcie z tego, co podają nvidia-smi i Windows.
func _speed() -> void:
	var calm: String = SpeedMeter.card_text("1747, 2100, 63, 24.4, 2300, 4096, 0x0000000000000000")
	var full: String = SpeedMeter.card_text("1747, 2100, 63, 24.4, 3850, 4096, 0x0000000000000000")
	_ok(calm.contains("2.2 of 4.0 GB") and not calm.contains("FULL") and full.contains("CARD MEMORY IS FULL"), "F3 ostrzega, gdy pamięć karty jest pełna")
	var windows: String = "G|10\nG|20\nE|pid_10_luid_0x0_0xAA_phys_0_eng_0_engtype_3D|50\r\nE|pid_10_luid_0x0_0xAA_phys_0_eng_3_engtype_Copy|5\n" \
			+ "E|pid_20_luid_0x0_0xAA_phys_0_eng_0_engtype_3D|30\nE|pid_7_luid_0x0_0xBB_phys_0_eng_0_engtype_3D|9\n" \
			+ "M|pid_10_luid_0x0_0xAA_phys_0|2147483648|104857600\nM|pid_10_luid_0x0_0xBB_phys_0|1048576|0\nM|pid_20_luid_0x0_0xAA_phys_0|1073741824|0"
	var rows: PackedStringArray = SpeedReport.programs_text([windows], 10)
	_ok(rows.size() == 5 and rows[2].contains("50%") and rows[2].contains("2048 MB") and rows[2].contains("100 MB") and rows[3].contains("30%")
			and rows[3].contains("1024 MB") and rows[4].contains("  0%"), "F2 rozdziela kartę na grę, edytor i resztę")
	_ok(SpeedReport.ram_text({"physical": 17179869184, "available": 1610612736}, 2147483648) == "computer memory 16.0 GB, free 1.5 GB, this game about 2.0 GB",
			"F2 podaje zwykłą pamięć")
	_ok(Settings.beyond_screen(0, 60.0) and Settings.beyond_screen(144, 60.0) and not Settings.beyond_screen(60, 59.94) and not Settings.beyond_screen(30, 60.0)
			and not Settings.beyond_screen(144, 144.0) and not Settings.beyond_screen(120, -1.0) and Settings.beyond_screen(0, -1.0), "limit FPS ponad ekran wyłącza czekanie na ekran")
	Lang.use("pl")                                 # F3 po polsku: przetłumaczone i nie zjada klatki
	var f3: String = "FPS: %d   (17.2 ms, worst 27 ms)   limit: 60 FPS\nCPU: scripts 8.7 ms (drawing 2.7), physics 7.2 ms   GPU: 17.0 ms   3D resolution: 60%%   quality: low (auto)\n" \
			+ "Card now: %d of 2100 MHz, 63°C, 24 W, memory of all programs 3.8 of 4.0 GB\n" + (load("res://scripts/core/settings.gd") as GDScript).get_script_constant_map()["TEST_HINT"]
	Settings._in_parts(f3 % [1, 1])
	var from: int = Time.get_ticks_usec()
	for i in 50:
		Settings._in_parts(f3 % [20 + i, 1700 + i])
	var each: float = (Time.get_ticks_usec() - from) / 50000.0
	var polish: String = Settings._in_parts(f3 % [17, 1747])
	Lang.use("en")
	_ok(each < 5.0 and polish.contains("najgorsza 27 ms") and polish.contains("rozdzielczość 3D: 60%   jakość: niska (auto)") and polish.contains("Karta teraz: 1747 z 2100 MHz")
			and polish.contains("F2: test prędkości"), "F3 po polsku: %.2f ms na odświeżenie\n%s" % [each, polish])


func _phone() -> void:
	var root := Control.new()
	root.theme = UITheme.hud_theme()
	root.size = Vector2(1920, 1080)
	add_child(root)
	var session := JobSession.new()
	session.setup(JobBoard.generate(3)[0], null, [])
	var calls := JobCalls.new()
	session.add_child(calls)
	add_child(session)
	for n: Node in [session, calls]:
		n.set_physics_process(false)
		n.set_process(false)
	var ui := HudPhone.new()
	root.add_child(ui)
	await _frames(3)
	var most: float = 0.0
	var moving: int = 0
	var shapes: Dictionary = {}
	var screens: int = 0
	for id: String in CallCatalog.OFFERS:
		for o: Array in CallCatalog.OFFERS[id]:
			var fill: Dictionary = {"n": CallCatalog.KINDS[id]["goal"], "m": 350, "item": "Fotel rozkładany z podnóżkiem", "rival": "Przeprowadzki u Zbyszka"}
			calls._rpc_ring({"id": id, "who": o[0], "name": "Miss Monique" if o[0] == "klient" else String(CallCatalog.PEOPLE[o[0]]["name"]).format(fill),
					"offer": String(o[1]).format(fill), "win": o[2], "lose": o[3], "task": String(CallCatalog.KINDS[id]["task"]).format(fill),
					"goal": fill["n"], "time": 95.0, "reward": 1240, "fine": 1120, "node": ""})
			for k in 40:
				await get_tree().process_frame
				shapes[[ui._phone.size.snappedf(0.1), ui._phone.scale]] = true
				var turn: float = absf(ui._phone.rotation_degrees)
				most = maxf(most, turn)
			_fits(ui, id)
			calls._rpc_start(1, 95.0, Vector3.INF)
			await _frames(4)
			shapes[[ui._phone.size.snappedf(0.1), ui._phone.scale]] = true
			_fits(ui, id)
			for win: bool in [true, false]:
				calls._rpc_end("win" if win else "lose", o[2] if win else o[3], 1240 if win else -1120)
				await _frames(3)
				shapes[[ui._phone.size.snappedf(0.1), ui._phone.scale]] = true
				_fits(ui, id)
			screens += 4
	_ok(shapes.size() == 1, "%d ekranów, a telefon ma jeden kształt: %s" % [screens, shapes.keys()])
	_ok(tight >= SMALL, "najmniejsza czcionka: %d" % tight)
	_ok(most < 1.0, "drgania najwyżej %.2f stopnia" % most)
	# w spokoju: ile czasu drga przy długim dzwonieniu
	calls._rpc_ring(calls.call_data)
	moving = 0
	for k in 600:
		await get_tree().process_frame
		moving += int(absf(ui._phone.rotation_degrees) > 0.05)
	_ok(moving < 150, "w 10 s dzwonienia drga %.1f s" % (moving / 60.0))
	session.queue_free()
	root.queue_free()
	await _frames(3)


func _fits(ui: HudPhone, id: String) -> void:
	var glass := Rect2(Vector2.ZERO, HudPhone.GLASS.size).grow(1.0)
	var back: Transform2D = ui._screen.get_global_transform().affine_inverse()
	for n: Node in ui._screen.find_children("*", "Control", true, false):
		var c := n as Control
		var at := Rect2(back * c.global_position, c.size)
		if not glass.encloses(at):
			_ok(false, "%s: %s wychodzi poza ekran %s" % [id, c.get_class(), at])
		if c is Label and (c as Label).text != "":
			var l := c as Label
			tight = mini(tight, l.get_theme_font_size("font_size"))
			if l.autowrap_mode != TextServer.AUTOWRAP_OFF and l.get_line_count() * l.get_line_height() > l.size.y + 2.0:
				_ok(false, "%s: za długie „%s”" % [id, l.text])


func _dares() -> void:
	var font: Font = UITheme.app_font(700, -4)
	for d: Dictionary in DareCatalog.DARES:
		var note: float = font.get_string_size("at the end" if d.has("check") else ("3 z 3" if int(d["goal"]) > 1 else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var w: float = font.get_string_size(d["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 44.0 + note + (12.0 if note > 0.0 else 0.0)
		if w > 430.0:
			_ok(false, "zakład nie mieści się w wierszu (%d px): %s" % [roundi(w), d["text"]])
	_ok(true, "zakłady: %d w katalogu" % DareCatalog.DARES.size())


func _guide() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	Net.host_game(int(a[0]) if a.size() > 0 else 7841)
	Net.level_scene = "res://scenes/levels/hq.tscn"
	Net.start_game()
	await _until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.has_method("_start_session") and Net.get_player(1) != null, 60.0)
	await _frames(30)
	var guide: HudGuide = get_tree().root.find_children("*", "HudGuide", true, false)[0]
	if Company.debt <= 0:
		Company.debt = 1000
	Company.jobs_done = 0
	var me: Player = Net.get_player(1)
	await _expect(guide, 1, "przed zleceniem: komputer")
	var pc: JobComputer = get_tree().current_scene.find_children("*", "JobComputer", true, false)[0]
	_ok(guide._pin.target() == pc and guide.position.x > 0.0, "pinezka na komputerze, kartka na ekranie")
	var pick: Dictionary = {}
	for o: Dictionary in pc.offers():
		if pick.is_empty() and not o["scrap"] and not o["contraband"] and JobCatalog.required_items(o).size() >= 4 and not String(o["title"]).contains("Divorce"):
			pick = o
	pc._broadcast(0, pick["id"], 1, 7)
	await _until(func() -> bool: return get_tree().get_first_node_in_group("job") is JobSession, 60.0)
	await _expect(guide, 2, "zlecenie przyjęte: bus")
	me.global_position = pc.global_position + pc.global_basis.z * 1.5 + Vector3.DOWN * 0.7
	await _part(guide, "Open the garage gate", pc.gate.get_parent().get_node("GateSwitchInside"))
	pc.gate.is_open = true
	var session := get_tree().get_first_node_in_group("job") as JobSession
	var world := session.get_parent() as WorldGenerator
	var van: Van = null
	for v: Node in get_tree().get_nodes_in_group("vehicles"):
		if v is Van and (v as Van).is_company_van():
			van = v as Van
	await _part(guide, "Get in the van", van)
	me.global_position = world.pickup_house.global_position.lerp(pc.global_position, 0.5) + Vector3.UP * 3.0
	await _expect(guide, 3, "w drodze do klienta")
	me.global_position = world.pickup_house.global_position + Vector3(0, 1.0, -9.0)
	await _expect(guide, 4, "pod domem klienta")
	await _part(guide, "Open the back of the van", van)
	van.net_door_open = true
	await _part(guide, "Load the van")
	var thing := guide._pin.target() as Grabbable
	_ok(thing != null and thing.required and not van.is_in_cargo(thing.global_position), "pinezka na rzeczy do zabrania: %s" % [thing])
	me.grabber.held = thing                       # na chwilę „w rękach”
	await _part(guide, "Put it in the van", van)
	me.grabber.held = null
	await _part(guide, "Load the van")
	_ok(guide._load_row.visible and guide._load._of == session.total_count, "licznik rzeczy: 0 z %d" % guide._load._of)
	await _cards(guide)
	await _new_home(guide, session, world, van, me)
	session.delivered_count = session.total_count
	session.set_physics_process(false)
	await _expect(guide, 7, "wszystko dowiezione: powrót")
	me.global_position = pc.global_position + pc.global_basis.z * 1.5 + Vector3.DOWN * 0.7
	await _part(guide, "Close the garage gate", pc.gate.get_parent().get_node("GateSwitchInside"))
	pc.gate.is_open = false
	await _part(guide, "Settle the job", pc)
	me.global_position = world.pickup_house.global_position + Vector3(0, 1.0, -9.0)
	var speed: HudVehicle = get_tree().root.find_children("*", "HudVehicle", true, false)[0]
	var hud: Node = speed.get_parent()
	while not "_damage_panel" in hud:
		hud = hud.get_parent()
	for i in 4:                                    # telefon w aucie: między panelem strat a prędkościomierzem
		hud._on_damage(1, "Recliner", 120)
	await _frames(40)
	var panel: PanelContainer = hud._damage_panel
	var dial: Control = speed._dial
	var top: float = 1080.0 - HudPhone.ABOVE_DIAL - HudPhone.SIZE.y * HudPhone.SCALE
	var under: float = panel.get_viewport_rect().size.y - dial.global_position.y
	_ok(panel.position.y + panel.size.y <= top and under + 8.0 <= HudPhone.ABOVE_DIAL,
			"telefon w aucie od %d px (straty kończą się na %d), %d px od dołu (zegar ma %d)" % [top, panel.position.y + panel.size.y, HudPhone.ABOVE_DIAL, under])
	var pause: PauseMenu = get_tree().root.find_children("*", "PauseMenu", true, false)[0]
	pause.open()                                   # menu pod Esc w prawdziwym zleceniu
	await _frames(30)
	var report: JobReport = pause._report
	_ok(report._job.visible and report._count.text == "%d of %d" % [session.delivered_count, session.total_count] and report._crew.get_child_count() == Net.names.size(),
			"stan roboty: „%s”, %s (w zleceniu %d z %d), wypłata %s, ekipa %d z %d" % [report._name.text, report._count.text, session.delivered_count, session.total_count,
			report._pay.text, report._crew.get_child_count(), Net.names.size()])
	pause.close()
	Company.jobs_done = 1
	await _frames(60)
	_ok(not guide.visible and guide._pin.target() == null, "po pierwszym rozliczeniu nie ma kartki ani pinezki")


## Samouczek, zakłady i notes naraz: nic na siebie nie zachodzi i wszystko mieści się na ekranie 16:9, w obu wyglądach notesu.
func _cards(guide: HudGuide) -> void:
	var stunts: HudStunts = get_tree().root.find_children("*", "HudStunts", true, false)[0]
	var notes: Notebook = guide.notebook
	var skin: int = Settings.notebook_skin
	for open: bool in [false, true]:
		notes._open = open
		stunts._card_left = 60.0
		await _frames(120)
		var screen := Rect2(Vector2.ZERO, guide.get_viewport_rect().size)
		var a := Rect2(guide.position, guide.size * guide.scale)
		var b := Rect2(stunts._card.position, stunts._card.size * stunts._card.scale)
		_ok(stunts._card.visible and screen.encloses(a) and screen.encloses(b) and not a.intersects(b), "%s: samouczek %s, zakłady %s, ekran %s" % ["z notesem" if open else "bez notesu", a, b, screen.size])
		if open:
			var n := Rect2(notes.position, notes.size)
			_ok(notes.visible and not n.intersects(a) and not n.intersects(b), "notes %s osobno" % n)
			_ok(notes._rows.size() > 0, "w notesie rzeczy ze zlecenia: %d" % notes._rows.size())
			for i in Notebook.SKINS.size():
				Settings.notebook_skin = i
				notes._dress()
				await _frames(3)
				_ok(notes._tex != null, "wygląd notesu: %s" % Settings.NOTEBOOK_NAMES[i])
	Settings.notebook_skin = skin
	notes._dress()
	notes._open = false


## Wszystko na pace, a potem nowy dom: mebel w rękach prowadzi na swój kontur, na złomowisku na taśmę zgniatarki.
func _new_home(guide: HudGuide, session: JobSession, world: WorldGenerator, van: Van, me: Player) -> void:
	var items: Array[Grabbable] = session.live_items()
	van.freeze = true
	for i in items.size():
		items[i].freeze = true
		items[i].global_position = van.to_global(Vector3(0.0, 1.5, -0.4 * Van.S + i * 0.05))
	await _part(guide, "Close the back of the van", van)
	van.net_door_open = false
	await _expect(guide, 5, "załadowane")
	await _part(guide, "Get in the van", van)
	me.global_position = world.destination_house.global_position + Vector3(0, 1.0, -9.0)
	await _expect(guide, 6, "pod nowym domem")
	await _part(guide, "Open the back of the van", van)
	van.net_door_open = true
	await _part(guide, "Set everything up in the house")
	me.grabber.held = items[0]
	await _part(guide, "Put it on its outline")
	var goal := guide._pin.target() as PlacementGuide
	_ok(goal != null and goal.model_path == items[0].model.resource_path, "pinezka na konturze tego mebla: %s" % [goal])
	var press := Crusher.new()
	world.destination_house.add_child(press)
	session.job["scrap"] = true
	await _part(guide, "Throw it on the belt", press)
	me.grabber.held = null
	await _part(guide, "Scrap everything")
	session.job["scrap"] = false
	press.queue_free()


## Kroczek w kroku: nagłówek i to, na czym stoi pinezka.
func _part(guide: HudGuide, head: String, at: Node3D = null) -> void:
	await _until(func() -> bool: return guide._step.text == head and (at == null or guide._pin.target() == at), 6.0)
	_ok(guide._step.text == head and (at == null or guide._pin.target() == at), "  „%s”, pinezka: %s" % [guide._step.text, guide._pin.target()])


func _expect(guide: HudGuide, no: int, what: String) -> void:
	await _until(func() -> bool: return guide.visible and guide._at == no and guide._praise <= 0.0 and not guide._check.visible, 6.0)
	_ok(guide.visible and guide._at == no and guide.size.y < 460.0, "krok %d (%s): „%s”, kartka %s" % [guide._at, what, guide._step.text, guide.size])


func _until(what: Callable, limit: float) -> void:
	var end: int = Time.get_ticks_msec() + int(limit * 1000.0)      # zegar, nie klatki: przy --fixed-fps lecą szybciej, niż wczytuje się poziom
	while Time.get_ticks_msec() < end and not what.call():
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ok(good: bool, text: String) -> void:
	bad += int(not good)
	print(("  OK   " if good else "  ŹLE  ") + text)
