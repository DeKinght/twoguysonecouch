extends Node
## Zdjęcia pełnych ekranów na sztucznych danych: wczytywanie, garderoba, podsumowanie (zwykłe, pełne, włamanie), pismo z banku i koła wyboru.
## xvfb-run godot --path . --fixed-fps 60 --windowed --resolution 1920x1080 res://tools/preview/screens_view.tscn -- <katalog> [wczytywanie|garderoba|podsumowanie|pelne|wlamanie|pismo|kola|zetony]

var out: String = ""


func _ready() -> void:
	var a: Array = Array(OS.get_cmdline_user_args())
	out = a.pop_front()
	DirAccess.make_dir_recursive_absolute(out)
	Company.save_path = "user://test_ekrany_%s.cfg" % "_".join(a)
	RenderingServer.set_default_clear_color(Color("6f7d6c"))
	Company.renoma = 184
	Company.last_gain = {"lines": [["Zlecenie średnie", 14], ["Opinia 4★", 3], ["Zakłady szefa", 2], ["Pierwszy raz pod tym adresem", 5]], "sum": 24, "from": 160, "to": 184}
	for name_: String in (a if not a.is_empty() else ["wczytywanie", "garderoba", "podsumowanie", "pelne", "wlamanie", "pismo", "kola", "zetony"]):
		await call("_" + name_)
	get_tree().quit()


func _shot(name_: String, frames: int, drawn: int = 6) -> void:
	RenderingServer.render_loop_enabled = false      # czekanie bez rysowania (wymaga --fixed-fps); do zdjęcia rysujemy ostatnie klatki
	for i in frames:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in drawn:                                  # podglądy 3D (SubViewport) też muszą się narysować
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(name_ + ".jpg"), 0.92)


func _wczytywanie() -> void:
	var s := LoadingScreen.open("Willa Influencerki")
	await get_tree().process_frame
	s.set_step("Parkujemy na chodniku")
	s.set_progress(0.55)
	await _shot("wczytywanie", 60)
	LoadingScreen.dismiss()
	await get_tree().process_frame


## Scenka 3D liczy się bez karty graficznej kilka sekund na klatkę, więc rysuje się tylko w chwili zdjęcia.
func _garderoba() -> void:
	get_viewport().disable_3d = true
	var s := OutfitScreen.new()
	s.player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	add_child(s.player)
	add_child(s)
	var views: Array = s.find_children("*", "SubViewport", true, false)
	for tab: int in [1, 3]:
		s._open_tab(tab)
		for v: SubViewport in views:
			v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		for i in 60:
			await get_tree().process_frame
		for v: SubViewport in views:
			v.render_target_update_mode = SubViewport.UPDATE_ONCE
		await _shot("garderoba_%d" % tab, 1, 2)
	s.queue_free()
	s.player.queue_free()
	await get_tree().process_frame


func _awards(n: int) -> void:
	var list: Array = []
	for i in n:
		list.append({"peer": 1 + i % 2, "id": AwardCatalog.AWARDS[i * 3]["id"], "value": 120.0})
	AwardTracker.results = {"stats": {}, "names": {1: "Gracz", 2: "Kowalski"}, "awards": list, "team": [AwardCatalog.TEAM_AWARDS[0]["id"]] if n > 2 else []}
	AwardTracker.has_results = true


func _review(title: String, pay: int, text: String) -> void:
	Company.reviews = [{"stars": 4, "text": text, "name": "Pani Halinka", "variant": 2, "look": 1, "title": title, "pay": pay, "day": 3, "t": int(Time.get_unix_time_from_system())}]
	Company.stars_hist = [0, 0, 0, 1, 0]


func _summary(name_: String, data: Dictionary) -> void:
	var s := SummaryScreen.new()
	s.data = data
	add_child(s)
	await _shot(name_, 260)
	s.queue_free()
	await get_tree().process_frame


func _podsumowanie() -> void:
	_awards(2)
	_review("Willa Influencerki", 2840, "Kanapa stoi, sąsiad płacze, ja się śmieję. Polecam.")
	await _summary("podsumowanie", {"title": "Willa Influencerki", "delivered": 7, "total": 7, "placed": 6, "total_pay": 2840,
			"lines": [["Zapłata za idealne wykonanie", 2900], ["Szkody w mieniu klienta", -240], ["Zakłady szefa (2 z 3)", 230]]})


## Najdłuższy możliwy rachunek: jazda, szkody, lepkie ręce, spóźnienie i długi tytuł.
func _pelne() -> void:
	_awards(5)
	_review("Teściowa Wraca o 18 i Lepiej Zdążyć", 940, "Panowie wnieśli szafę przez okno, bo drzwi były zamknięte. Drzwi były otwarte. Okna już nie ma. Szafa za to stoi i nawet się domyka.")
	Ledger.record(1, "Wazon", 120)
	Ledger.record(1, "Telewizor", 900)
	Ledger.record(2, "Szafa", 220)
	var img := Image.create(HelmetCam.SIZE.x, HelmetCam.SIZE.y, false, Image.FORMAT_RGB8)
	img.fill(Color("7a94a8"))
	HelmetCam.best = {"who": "Kowalski", "text": "zlot ze schodów z pralką", "frames": [img.save_jpg_to_buffer()]}
	await _summary("pelne", {"title": "Teściowa Wraca o 18 i Lepiej Zdążyć", "delivered": 6, "total": 9, "placed": 3, "late": true, "total_pay": 940,
			"lines": [["Zapłata za idealne wykonanie", 2900], ["Szkody w mieniu klienta", -1240], ["Niedowiezione (3 szt.)", -720], ["Po czasie", -200], ["Zakłady szefa (1 z 3)", 200]],
			"ride": {"chain": 1240, "drift": 3.4, "air": 1.2, "near": 7, "top": 92.0, "shortcuts": 2, "mail": 5, "whole": 0.84, "new": ["chain", "top"]},
			"theft": {"cash": 180, "hideout": [{"name": "Srebrna łyżeczka"}], "taken": 2}})


func _wlamanie() -> void:
	Company.heat = 2
	await _summary("wlamanie", {"title": "Nocna robota: Teściowa", "heist": true, "headline": "Złodzieje wynieśli maszynę do szycia. Teściowa: „Oddajcie, ja szyję!”", "total_pay": 1350,
			"lines": [["Fanty: 4 szt.", 1550], ["Mandat za kapcie", -200]]})


func _pismo() -> void:
	var s := LoanScreen.new()
	s.kind = "won"
	add_child(s)
	await _shot("pismo", 150)
	s.queue_free()
	await get_tree().process_frame


## Koło emotek, rozmowa z przechodniem i wymówki dla policji (same napisy).
func _kola() -> void:
	var excuses: Array = HeistCatalog.EXCUSES.keys().map(func(id: String) -> Dictionary: return {"id": id, "name": HeistCatalog.EXCUSES[id], "fx": ""})
	for q: Array in [["emotki", null, Vector2.ZERO], ["emotki_wybor", null, Vector2(120, -40)], ["wymowki", excuses, Vector2(0, -100)]]:
		var w := EmoteWheel.new()
		add_child(w)
		w.items.assign(q[1] if q[1] != null else _emotes())
		w.open()
		w.aim(q[2])
		await _shot(q[0], 30)
		w.queue_free()
		await get_tree().process_frame


func _emotes() -> Array:
	return (load("res://scripts/player/emotes.gd") as GDScript).get_script_constant_map()["LIST"]


## Kupowanie żetonów w kasie kasyna.
func _zetony() -> void:
	Company.money = 6400
	Company.casino = {"in": 1000}
	var desk := CasinoDesk.new()
	desk.bank = CasinoBank.new()
	desk.left = 300.0
	add_child(desk.bank)
	var s := ChipsScreen.new()
	s.desk = desk
	add_child(s)
	s.set_process(false)                             # bez gracza kartka sama by się zamknęła
	for i in 5:
		s.change(1)
	await _shot("zetony", 20)
	s.queue_free()
	await get_tree().process_frame
