extends Node
## Zdjęcia ekranów progresji na nieruchomym tle: kartka awansu, podsumowanie z renomą, giełda, karty zapisu, noc,
## a na życzenie prawdziwa Siedziba: sklep, warsztat, biuro z półką i pulpit komputera (dużo wolniej).
## godot --path . --fixed-fps 60 --windowed --resolution 1920x1080 res://tools/preview/progress_view.tscn -- <katalog> [awans|wyczyny|podsumowanie|gielda|kronika|karty|noc|komornik|sklep|warsztat|biuro|pulpit]

var dir: String


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	dir = a[0]
	DirAccess.make_dir_recursive_absolute(dir)
	reparent(get_tree().root)
	get_tree().current_scene = null
	Company.save_path = "user://test_progress_view.cfg"
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()
	for what: String in (a.slice(1) if a.size() > 1 else PackedStringArray(["awans", "podsumowanie", "gielda", "karty", "noc"])):
		await call("_" + what)
	get_tree().quit()


func _awans() -> void:
	for r: Array in [[1, 2], [3, 4], [5, 6], [9, 10], [1, 4], [10, 10]]:
		Company.renoma = ProgressCatalog.need(r[1]) + (320 if r[0] == 10 else 5)
		var s := RankScreen.new()
		s.from = r[0]
		s.to = r[1]
		s.bonus = 200 * int(r[1])
		add_child(s)
		await _shot("awans_%d_%d" % r, 40)
		s.queue_free()
		await get_tree().process_frame


func _wyczyny() -> void:
	for list: Array in [["drift"], ["one_star", "scrap", "hamster"]]:
		var s := RankScreen.new()
		s.deeds.assign(list)
		add_child(s)
		await _shot("wyczyny_%d" % list.size(), 40)
		s.queue_free()
		await get_tree().process_frame


func _podsumowanie() -> void:
	Company.renoma = 184
	Company.last_gain = {"lines": [["Zlecenie średnie", 14], ["Opinia 4★", 3], ["Zakłady szefa", 2], ["Pierwszy raz pod tym adresem", 5]], "sum": 24, "from": 160, "to": 184}
	var review: Dictionary = {"stars": 4, "text": "Kanapa stoi, sąsiad płacze, ja się śmieję. Polecam.", "name": "Pani Halinka", "variant": 2, "look": 1, "title": "Willa Influencerki", "pay": 2840,
			"day": 3, "sub": "Willa Influencerki", "t": int(Time.get_unix_time_from_system())}
	Company.reviews = [review]
	Company.stars_hist = [0, 0, 0, 1, 0]
	AwardTracker.results = {"stats": {}, "names": {1: "Gracz"}, "awards": [{"peer": 1, "id": "olx", "value": 420.0}], "team": []}
	AwardTracker.has_results = true
	var s := SummaryScreen.new()
	s.data = {"title": "Willa Influencerki", "delivered": 7, "total": 7, "placed": 6, "total_pay": 2840, "lines": [["Zapłata za idealne wykonanie", 2900], ["Szkody w mieniu klienta", -240],
			["Zakłady szefa (2 z 3)", 230]]}
	add_child(s)
	await _shot("podsumowanie", 200)
	s.queue_free()
	await get_tree().process_frame


## Kartka komputera bez monitora: sama aplikacja na całym ekranie.
func _gielda() -> void:
	for r: int in [1, 2, 10]:
		Company.renoma = ProgressCatalog.need(r) + 12
		var pc := JobComputer.new()
		pc.board_seed = 977
		for job: Dictionary in JobBoard.generate(977, r, maxi(r - 1, 1)):
			pc.market.append({"id": job["id"], "left": job["wait"], "taken": "", "done": false, "pay": 0})
		var app := JobsApp.new()
		app.computer = pc
		var root := Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.theme = UITheme.get_theme()
		add_child(root)
		root.add_child(app)
		app.set_anchors_preset(Control.PRESET_FULL_RECT)
		app.build()
		await _shot("gielda_%d" % r, 20)
		root.queue_free()
		pc.free()
		await get_tree().process_frame


func _kronika() -> void:
	for v: Array in [[60, true], [760, true], [0, false]]:
		Company.renoma = v[0]
		Company.career = v[1]
		Company.chronicle = {"houses": {}, "deeds": {"scrap": 2, "drift": 41.3, "stash": 3400}}
		Company.owned = {"livery": [14, 20] if v[0] > 100 else [14]}
		for i in (16 if v[0] > 100 else 5):
			Company.chronicle["houses"][TrophyShelf.TROPHIES[i][0]] = {"jobs": 1 + i % 3, "stars": 3 + i % 3, "stamps": ["stars", "dares", "clean"].slice(0, i % 4) if v[0] > 100 else []}
		var app: ComputerApp = (load("res://ui/computer/chronicle_app.gd") as GDScript).new()
		var root := Control.new()
		root.size = Vector2(1872, 950)
		root.theme = UITheme.get_theme()
		add_child(root)
		root.add_child(app)
		app.size = root.size
		app.build()
		await _shot("kronika_%d" % v[0], 20)
		root.queue_free()
		await get_tree().process_frame
	Company.career = true


func _karty() -> void:
	var back := ColorRect.new()
	back.color = Color("f4ead6")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var box := VBoxContainer.new()
	box.theme = UITheme.paper_theme()
	box.position = Vector2(100, 100)
	box.custom_minimum_size.x = 690
	box.add_theme_constant_override("separation", 14)
	back.add_child(box)
	for i in 4:
		var card := SaveCard.new()
		box.add_child(card)
		if i in [1, 2]:
			card.info = {"day": 9, "money": 18400, "debt": 55000, "bankrupt": i == 2, "rating": 4.2, "jobs": 25, "career": true, "renoma": 430 if i == 2 else 1100, "stamps": 12 * int(i == 1), "plate": "2GUY 1C", "time": 1766700000}
			card._fill()
		if i == 3:
			card._set_choosing(true)
	await _shot("karty", 10)
	back.queue_free()


func _noc() -> void:
	Company.renoma = 110
	var pc := JobComputer.new()
	pc.set_script(preload("res://scripts/interact/job_computer.gd"))
	pc.add_to_group("job_computer")
	for job: Dictionary in JobBoard.generate(31, 3, 2):
		pc.market.append({"id": job["id"], "left": 3, "taken": "", "done": false, "pay": 0})
	add_child(pc)
	Company.day = 4
	var s := LoanScreen.new()
	add_child(s)
	await _shot("noc", 60)
	s.queue_free()
	pc.queue_free()


func _komornik() -> void:
	Company.renoma = 340
	Company.jobs_done = 21
	Company.day = 9
	var s := LoanScreen.new()
	s.kind = "bankrupt"
	add_child(s)
	await _shot("komornik", 60)
	s.queue_free()
	await get_tree().process_frame


func _pulpit() -> void:
	var hq: Node3D = await _hq(60)
	(get_tree().get_first_node_in_group("job_computer") as JobComputer).interact()
	await _shot("pulpit", 400)
	hq.queue_free()
	await get_tree().process_frame


func _hq(renoma: int) -> Node3D:
	Company.renoma = renoma
	Company._save()
	RenderingServer.render_loop_enabled = false      # bez karty graficznej każda klatka Siedziby to sekundy
	get_viewport().scaling_3d_scale = 0.6
	var hq: Node3D = load("res://scenes/levels/hq.tscn").instantiate()
	add_child(hq)
	for i in 30:
		await get_tree().process_frame
	return hq


func _sklep() -> void:
	var hq: Node3D = await _hq(40)
	var cam := Camera3D.new()
	hq.add_child(cam)
	cam.fov = 60.0
	var soon: Node3D = null
	for n: Node in hq.find_children("*", "StaticBody3D", true, false):
		if n is GearRack.Soon:
			soon = n
	print("karton: ", (soon as GearRack.Soon).text if soon != null else "BRAK")
	if soon != null:
		cam.global_position = soon.global_transform * Vector3(0.0, 0.35, 2.0)
		cam.look_at(soon.global_transform * Vector3(0, 0.15, 0))
	cam.make_current()
	await _shot("sklep", 30)
	hq.queue_free()
	await get_tree().process_frame


func _biuro() -> void:
	Company.chronicle = {"houses": {}}
	for i in TrophyShelf.TROPHIES.size():
		if not i in [4, 12, 16, 17]:
			Company.chronicle["houses"][TrophyShelf.TROPHIES[i][0]] = {"jobs": 1, "stars": 5}
	var hq: Node3D = await _hq(530)
	var cam := Camera3D.new()
	hq.add_child(cam)
	cam.fov = 60.0
	var shelf: Node3D = hq.find_children("*", "TrophyShelf", true, false)[0]
	for v: Array in [["biuro_blisko", Vector3(0.0, -0.75, 2.6), Vector3(0, 0.0, 0)], ["biuro_pokoj", Vector3(0.6, -0.8, 5.0), Vector3(0, -0.5, 0)]]:
		cam.global_position = shelf.global_transform * (v[1] as Vector3)
		cam.look_at(shelf.global_transform * (v[2] as Vector3))
		cam.make_current()
		await _shot(v[0], 20)
	hq.queue_free()
	await get_tree().process_frame


func _warsztat() -> void:
	var hq: Node3D = await _hq(40)
	var bench := hq.find_children("*", "Workbench", true, false)[0] as Workbench
	bench.interact()
	for i in 120:
		await get_tree().process_frame
	var menu: ModShopMenu = bench._screen_ui
	menu._accept()
	await _shot("warsztat_1", 60)
	menu._accept()
	menu._move(1)
	await _shot("warsztat_2", 60)
	menu._move(1)
	await _shot("warsztat_3", 30)
	hq.queue_free()
	await get_tree().process_frame


## Czas gry płynie bez rysowania - wymaga --fixed-fps 60.
func _shot(shot_name: String, frames: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in frames:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(shot_name + ".png"))
	print("OK ", shot_name)
