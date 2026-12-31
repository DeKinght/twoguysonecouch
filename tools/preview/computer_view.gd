extends Node3D
## Zdjęcia całego komputera w biurze: pulpit i każda aplikacja na sztucznych danych. nowa = pierwsza minuta firmy, samouczek = kolejne kroki ComputerGuide, srodek = ranga 4, zlecenie = w trakcie roboty, kreatywny = lista budynków.
## xvfb-run -s "-screen 0 1920x1080x24" godot --path . --fixed-fps 60 --windowed --resolution 1920x1080 --audio-driver Dummy res://tools/preview/computer_view.tscn -- <katalog> [pl] [nowa|srodek|zlecenie|kreatywny ...]

var out: String


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _run() -> void:
	var modes: Array = Array(OS.get_cmdline_user_args()).slice(1)
	Lang.use("pl" if "pl" in modes else "en")
	modes.erase("pl")
	for mode: String in modes if not modes.is_empty() else ["nowa", "srodek", "zlecenie"]:
		TestCompany.open(true)
		Company.creative = mode == "kreatywny"
		Company.career = not Company.creative
		if Company.creative:
			Company.money = Company.CREATIVE_MONEY
			Company.debt = 0
		JobsApp._any = Company.creative
		if mode == "srodek":
			Company.renoma = 190
			Company.jobs_done = 9
			Company.money = 7420
			Company.day = 4
			Company.stars_hist = [1, 1, 2, 2, 3]
			Company.reviews = []
			for i in 9:
				Company.reviews.append({"stars": [5, 4, 1, 5, 3, 4, 2, 5, 3][i], "text": ["The couch is standing, the neighbor's crying, I'm laughing. Would recommend.", "Fine.", "They dropped my fern. Twice. The second time on purpose."][i % 3], "name": ["Miss Doris", "Gary", "Tonya"][i % 3], "variant": [2, 10, 5][i % 3], "look": i, "title": ["Influencer Mansion", "Last Call", "Modern Art"][i % 3], "pay": 1200 + i * 310, "day": 4 - i / 3, "t": int(Time.get_unix_time_from_system()) - i * 90000})
			Company.chronicle = {"houses": {"babcia": {"jobs": 2, "stars": 5, "stamps": []}, "willa": {"jobs": 1, "stars": 4, "stamps": []}, "klub": {"jobs": 1, "stars": 3, "stamps": []}}, "fence": true}
			for e: Array in [["Job: Cozy Studio, 90 Sq Ft", 4200], ["Mod shop: 20-Inch Wheels", -1800], ["Gear: Moving Straps", -350], ["Loan payment 1 of 5", -6000], ["Job: Last Call", 2100]]:
				Company._log(e[0], e[1])
			Company.loot = [{"name": "Gold Watch", "kind": "watch", "value": 900, "price": 400}]
			Company.cash = 640
			Company.board = {}
			Company._save()
		var pc := JobComputer.new()
		pc.name = "Computer" + mode
		add_child(pc)
		pc.setup(Vector2(0.5, 0.3), Vector3.ZERO)
		if mode == "srodek":
			pc._server_after_job(pc.market[0]["id"], 2840)
			Company.day_jobs = 1
		if mode == "zlecenie":
			pc.accepted_job = pc.market[0]["id"]
		var p: Player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
		add_child(p)
		p.process_mode = Node.PROCESS_MODE_DISABLED
		var s := ComputerScreen.new()
		s.player = p
		s.computer = pc
		add_child(s)
		RenderingServer.render_loop_enabled = false
		await _wait(400)
		await _shot(mode + "_0pulpit")
		if mode == "samouczek":
			s.open_app("jobs")
			for step: String in ["oferty", "szczegoly", "przyjmij", "wstan"]:
				await _wait(60)
				await _shot("samouczek_" + step)
				s._guide._read += 1
				if step == "przyjmij":
					pc.accepted_job = pc.market[0]["id"]
					s._app("jobs").refresh()
			s.queue_free()
			p.queue_free()
			pc.queue_free()
			continue
		for id: String in ["jobs", "bank", "darkweb", "reviews", "ranking", "chronicle"]:
			if Company.app_lock(id) != "":
				continue
			s.open_app(id)
			await _wait(240)
			await _shot("%s_%s" % [mode, id])
			if id == "bank" and mode == "srodek":
				for i in range(1, 4):
					s._app("bank")._open_page(i)
					await _wait(60)
					await _shot("%s_bank%d" % [mode, i])
			if id == "darkweb":
				for t: String in ["jobs", "shop", "fence"]:
					s._app("darkweb")._select(t)
					await _wait(60)
					await _shot("%s_dark_%s" % [mode, t])
		s.queue_free()
		pc.queue_free()
		p.queue_free()
		await _wait(5)
	get_tree().quit()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(id: String) -> void:
	RenderingServer.render_loop_enabled = true      # rysują się tylko klatki do zdjęć (wymaga --fixed-fps)
	for i in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out.path_join(id + ".jpg"), 0.92)
	RenderingServer.render_loop_enabled = false
