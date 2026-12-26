extends Node
## Szybkie zdjęcia kartek szefa (zakłady, przewodnik) i telefonu na nieruchomym tle: bez miasta, gracza i liczenia 3D.
## godot --path . --fixed-fps 60 --windowed --resolution 1920x1080 res://tools/preview/hud_view.tscn -- <katalog> <tlo.png> [kartki|telefon]

var dir: String
var root: Control
var phone: HudPhone
var guide: HudGuide
var stunts: HudStunts
var calls: JobCalls


func _ready() -> void:
	print("%6.1f s  start" % (Time.get_ticks_msec() / 1000.0))
	var a: PackedStringArray = OS.get_cmdline_user_args()
	dir = a[0]
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().disable_3d = true
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UITheme.hud_theme()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(root)
	var back := TextureRect.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if a.size() > 1:
		back.texture = ImageTexture.create_from_image(Image.load_from_file(a[1]))
	root.add_child(back)
	var session := FakeJob.new()
	session.name = "Job"
	session.job = {}                                 # prawdziwe JobBoard.generate wczytuje wszystkie domy (ponad minutę)
	var watch := StuntWatch.new()
	watch.name = "Stunts"
	watch.setup(session.job, 1)
	session.add_child(watch)
	calls = JobCalls.new()
	calls.name = "Calls"
	session.add_child(calls)
	add_child(session)
	for n: Node in [session, watch, calls]:
		n.set_physics_process(false)
		n.set_process(false)
	guide = HudGuide.new()
	root.add_child(guide)
	guide.set_process(false)
	guide.position.y = 130.0
	stunts = HudStunts.new()
	stunts.guide = guide
	root.add_child(stunts)
	phone = HudPhone.new()
	root.add_child(phone)
	print("%6.1f s  gotowe" % (Time.get_ticks_msec() / 1000.0))
	await _frames(4)
	if not "telefon" in a and not "film" in a:
		await _notes(watch)
	if "film" in a:
		guide.visible = false
		stunts.visible = false
	elif not "kartki" in a:
		await _calls()
	if "film" in a:
		await _film()
		get_tree().quit()
		return
	await _together(watch)
	get_tree().quit()


func _notes(watch: StuntWatch) -> void:
	watch.dares.assign(["baskets", "combo", "tidy"])
	watch.counts = {"basket": 1}
	guide.show_step({})
	await _frames(50)
	await _shot("zaklady_1")
	watch.dares.assign(["drop", "duo", "gentle"])
	watch.done = {"drop": true, "duo": true}
	await _frames(40)
	await _shot("zaklady_2")
	stunts.visible = false
	var steps: Array[Dictionary] = [
		{"no": 1, "head": "Weźcie zlecenie", "why": "Komputer stoi w biurze na dole. Szukajcie żółtej strzałki.", "keys": ["[E] usiądź do komputera"]},
		{"no": 3, "head": "Jedźcie do klienta", "why": "Drogę pokazuje niebieska ikona na pasku u góry.", "icon": "compass_pickup"},
		{"no": 4, "head": "Zapakujcie rzeczy na busa", "why": "Bierzcie to, co świeci. Ciężkie noście we dwóch.", "have": 3, "of": 9, "keys": ["[LPM] trzymaj: łap", "[Tab] lista rzeczy"]},
		{"no": 7, "head": "Wracajcie po wypłatę", "why": "Zaparkujcie w Siedzibie, zamknijcie bramę i drzwi, a potem rozliczcie zlecenie na komputerze.", "icon": "compass_hq"}]
	for s: Dictionary in steps:
		guide.show_step(s)
		await _frames(25)
		await _shot("krok_%d" % s["no"])
		if s["no"] == 3:                                     # ptaszek po zrobionym kroku
			guide.show_step(steps[2])
			await _frames(6)
			await _shot("krok_3_zrobiony")
			guide._praise = 0.0
	guide.show_step({})
	stunts.visible = true


## Telefon klatka po klatce (co 4. klatka = 15 na sekundę): każdy rozmówca, a z Vanessą cała rozmowa od dzwonka do wypłaty.
func _film() -> void:
	for who: Array in [["szwagier", "klakson"], ["zenek", "klakson"], ["szef", "gladko"], ["gwiazda", "taniec"]]:
		_ring(who[0], who[1])
		calls.left = 14.0
		await _frames(70)
		await _shot("kto_" + who[0])
		calls._rpc_end("missed", "", 0)
		await _frames(60)
	_ring("gwiazda", "taniec")
	calls.left = JobCalls.RING_TIME
	for i in 112:
		if i == 48:
			calls._rpc_start(1, 60.0, Vector3.INF)
		elif i in [62, 68, 74, 80, 86]:
			calls.have += 1
			calls.progressed.emit()
		elif i == 88:
			calls._rpc_end("win", CallCatalog.OFFERS["taniec"][0][2], 90)
		await _frames(4)
		calls.left -= 4.0 / 60.0
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().get_region(Rect2i(1530, 430, 390, 650)).save_png(dir.path_join("film_%03d.png" % i))


func _ring(who: String, id: String) -> void:
	var o: Array = CallCatalog.OFFERS[id][0]
	for kind: String in CallCatalog.OFFERS:           # pierwsza kwestia tej osoby, najchętniej z podanego rodzaju
		for x: Array in CallCatalog.OFFERS[kind]:
			if x[0] == who and (o[0] != who or kind == id):
				o = x
	for kind: String in CallCatalog.OFFERS:
		if o in CallCatalog.OFFERS[kind]:
			id = kind
	var fill: Dictionary = {"n": CallCatalog.KINDS[id]["goal"], "m": 300, "item": "Fotel", "rival": "Szybki Karton"}
	calls._rpc_ring({"id": id, "who": who, "name": String(CallCatalog.PEOPLE[who]["name"]).format(fill), "offer": String(o[1]).format(fill), "win": o[2], "lose": o[3],
			"task": String(CallCatalog.KINDS[id]["task"]).format(fill), "goal": fill["n"], "time": 60.0, "reward": 90, "fine": 0, "node": ""})
	calls.have = 0


## Wszystko naraz: otwarty notes, przewodnik pod nim, zakłady obok, telefon w trakcie fuchy i nad prędkościomierzem.
func _together(watch: StuntWatch) -> void:
	var notes := Notebook.new()
	root.add_child(notes)
	guide.notebook = notes
	stunts.notebook = notes
	watch.dares.assign(["far", "one_trip", "tidy"])
	watch.done = {"far": true}
	notes._open = true
	notes.set_process(false)
	notes._slide = 1.0
	notes.position.x = Notebook.MARGIN.x
	notes.visible = true
	for n: Array in [["Kanapa pomarańczowa", 1, 1, 0], ["Krzesło", 4, 2, 0], ["Lodówka z magnesami", 1, 0, 1], ["Paproć Zdzisława", 1, 0, 0], ["Telewizor kineskopowy", 1, 0, 0]]:
		var struck: bool = n[2] == n[1]
		notes._rows.append({"name": n[0], "total": n[1], "delivered": n[3], "placed": n[2], "destroyed": 0, "struck": struck, "red": false, "progress": 1.0 if struck else 0.0})
	notes.queue_redraw()
	guide.show_step({"no": 5, "head": "Jedźcie pod nowy adres", "why": "Najpierw zamknijcie pakę. Drogę pokazuje zielona ikona na pasku u góry.", "icon": "compass_delivery"})
	guide._wait = 999.0
	guide.set_process(true)
	calls._rpc_ring({"id": "taniec", "who": "gwiazda", "name": "Vanessa (500 tys. obs.)", "offer": "Hejka! Robię rolkę o ludziach pracy. Zatańczcie wszyscy naraz przez 5 sekund, płacę!",
			"win": "Mega!", "lose": "Dobra.", "task": "Tańczcie razem przez 5 sekund", "goal": 5, "time": 60.0, "reward": 90, "fine": 0, "node": ""})
	calls._rpc_start(1, 60.0, Vector3.INF)
	calls.have = 2
	calls.progressed.emit()
	await _frames(90)
	await _shot("razem")
	Settings.notebook_skin = 1                         # plastelinowy, bez zapisywania
	notes._dress()
	for i in 9:
		notes._rows.append({"name": "Karton nr %d" % (i + 1), "total": 1, "delivered": 0, "placed": 0, "destroyed": 0, "struck": false, "red": false, "progress": 0.0})
	await _frames(5)
	await _shot("razem_plastelina")
	Settings.notebook_skin = 0
	notes._dress()
	await _frames(5)
	await _shot("razem_dluga")


func _calls() -> void:
	var n: int = 0
	for id: String in ["zaklad", "klakson", "gladko", "pilne"]:
		var o: Array = CallCatalog.OFFERS[id].back() if id != "pilne" else CallCatalog.OFFERS[id][1]
		var fill: Dictionary = {"n": CallCatalog.KINDS[id]["goal"], "m": 300, "item": "Fotel rozkładany z podnóżkiem", "rival": "Szybki Karton"}
		calls._rpc_ring({"id": id, "who": o[0], "name": String(CallCatalog.PEOPLE[o[0]]["name"]).format(fill), "offer": String(o[1]).format(fill),
				"win": o[2], "lose": o[3], "task": String(CallCatalog.KINDS[id]["task"]).format(fill), "goal": fill["n"], "time": 95.0,
				"reward": 240, "fine": 120 if id == "zaklad" else 0, "node": ""})
		await _frames(80)
		calls.left = 13.0
		await _frames(2)
		await _shot("tel_%d_%s_a" % [n, id])
		calls._rpc_start(1, 95.0, Vector3.INF)
		calls.have = {"gladko": 140, "klakson": 1}.get(id, 0)
		calls.progressed.emit()
		calls.left = 62.0
		await _frames(60)
		await _shot("tel_%d_%s_b" % [n, id])
		calls._rpc_end("win" if n % 2 == 1 else "lose", o[2] if n % 2 == 1 else o[3], 240 if n % 2 == 1 else (-120 if id == "zaklad" else 0))
		await _frames(60)
		await _shot("tel_%d_%s_c" % [n, id])
		n += 1


## Czas gry płynie bez rysowania - wymaga --fixed-fps 60.
func _frames(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true


func _shot(shot_name: String) -> void:
	var sums: Array[String] = ["+60 zł", "+120 zł"]     # udawane zlecenie nic nie płaci
	for l: Node in stunts.find_children("*", "Label", true, false):
		if (l as Label).text == "+0 zł":
			(l as Label).text = sums.pop_front()
	print("%6.1f s  %s" % [Time.get_ticks_msec() / 1000.0, shot_name])
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(shot_name + ".png"))


class FakeJob extends JobSession:
	func _ready() -> void:
		add_to_group("job")
