extends Node
## Giełda zleceń (JobBoard, JobComputer): skład dnia, stawki, konkurencja w turach, VIP, limit dnia, zapis.
## godot --headless --path . --audio-driver Dummy res://tools/preview/board_check.tscn

const DAYS: int = 40
var bad: int = 0


func _ready() -> void:
	Company.save_path = "user://test_board.cfg"
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()  # w pamięci jest jeszcze slot gracza
	Company.career = false  # bez rang: sprawdzamy zasady, nie progresję (ta ma progress_check)
	Company._roll_shop()
	_days()
	_clients()
	await _market()
	print("KONIEC, błędów: ", bad)
	get_tree().quit(bad)


## Do każdego budynku trafiają tylko pasujący klienci, a gdy pasuje kilku, to każdy z nich.
func _clients() -> void:
	var grannies: Dictionary = {}
	var seen: Dictionary = {}
	var names: Dictionary = {}
	for h: Dictionary in JobBoard.test_houses():
		for s in 40:
			var job: Dictionary = JobBoard.get_offer(JobBoard.test_id(s + 1, JobBoard.house_id(h["path"])))
			var v: int = job["client"]["variant"]
			(seen.get_or_add(job["pickup"]["scene"], {}) as Dictionary)[Pedestrian.VARIANTS[v]["name"]] = true
			names[job["client"]["name"]] = true
			if v in Pedestrian.GRANNIES:
				grannies[v] = int(grannies.get(v, 0)) + 1
			if not job["client"]["name"] in ClientPersona.names_for(v) or v == ClientLines.DZIADEK and job["client"]["trait"] == "sknera":
				_check("klient %s" % job["client"], false)
	for h: Dictionary in JobBoard.houses():
		if h["pickup"]:
			var want: Array = []
			for who: String in (h["client"] as String).split(",", false):    # wpisany kilka razy = częstszy
				if not who in want:
					want.append(who)
			if "babcia" in want:                # jedna z dwóch babć
				want.append("moherowa")
			var got: Array = (seen[h["path"]] as Dictionary).keys()
			want.sort()
			got.sort()
			_check("%s: %s" % [JobBoard.house_id(h["path"]), ", ".join(got)], not want.is_empty() and want == got)
	var two: float = float(grannies.get(ClientLines.BABCIA, 0)) / maxi(int(grannies.get(ClientLines.BABCIA, 0)) + int(grannies.get(ClientLines.MOHEROWA, 0)), 1)
	_check("babcie na zmianę: %s (%.0f%% z laską)" % [grannies, two * 100.0], absf(two - 0.5) < 0.12)
	_check("ksywek w obiegu: %d" % names.size(), names.size() > 100)


func _days() -> void:
	var houses: Dictionary = {}
	var short: int = 0
	var wrong: int = 0
	var twice: int = 0
	var tests: int = 0
	var tenders: int = 0
	var first: int = 0
	var pays: Array = [[], [], [], []]
	for d in DAYS:
		var day: Array[Dictionary] = JobBoard.generate(d * 977 + 3)
		short += int(day.size() != JobBoard.DAY_LEVELS.size())
		var seen: Dictionary = {}
		var t: int = 0
		for i in day.size():
			var o: Dictionary = day[i]
			wrong += int(o["level"] != JobBoard.DAY_LEVELS[i])
			seen[JobBoard._place(o)] = true
			t += int(o["tender"])
			pays[o["level"]].append(JobCatalog.perfect_pay(o))
			for end: String in ["pickup", "dropoff", "dropoff2"]:
				if o.has(end):
					houses[o[end]["scene"]] = true
					tests += int(o[end]["scene"].get_file() in ["domek.tscn", "domek2.tscn", "dom_pietrowy.tscn"])
		twice += int(seen.size() != day.size())
		tenders += t
		first += int(day[0]["tender"] or day[0]["wait"] < JobBoard.ALL_DAY or t > 1)
	_check("%d dni po 6 ofert, poziomy na swoich miejscach" % DAYS, short == 0 and wrong == 0)
	_check("budynki nie powtarzają się w ciągu dnia (%d dni z powtórką)" % twice, twice == 0)
	_check("domy testowe nie wpadają do zleceń, budynków w obiegu: %d" % houses.size(), tests == 0 and houses.size() == JobBoard.houses().size())
	_check("pierwsza oferta czeka cały dzień, najwyżej jeden przetarg (razem %d)" % tenders, first == 0 and tenders > 0)
	var mid: Array = pays.map(func(p: Array) -> int: p.sort(); return p[p.size() / 2])
	_check("stawki rosną z poziomem: mediany %s, od %s do %s" % [mid, pays.map(func(p: Array) -> int: return p[0]), pays.map(func(p: Array) -> int: return p[-1])],
			mid[0] < mid[1] and mid[1] < mid[2] and mid[2] < mid[3])


func _market() -> void:
	add_child(load("res://scenes/levels/hq.tscn").instantiate())
	for i in 20:
		await get_tree().process_frame
	var pc: JobComputer = get_tree().get_first_node_in_group("job_computer")
	var ids: Array = pc.market.map(func(e: Dictionary) -> String: return e["id"])
	_check("rano sześć ofert, tablica zapisana", ids.size() == 6 and Company.board.get("seed") == pc.board_seed)
	_check("VIP zamknięty dla nowej firmy: %s" % pc.offer_blocker(ids[5]), pc.offer_blocker(ids[5]) != "")
	pc.user_id = 1
	pc.request_accept(ids[5])
	_check("VIP-a nie da się przyjąć z pominięciem przycisku", pc.accepted_job == "")
	var tight: Array = pc.market.filter(func(e: Dictionary) -> bool: return e["left"] == 1).map(func(e: Dictionary) -> String: return e["id"])
	pc._server_after_job(ids[0], 1234)
	Company.server_count_job()
	_check("zrobiona: %s, kwota zostaje" % pc.offer_blocker(ids[0]), pc.offer_blocker(ids[0]) == "Done" and pc.market_entry(ids[0])["pay"] == 1234)
	_check("po 1. zleceniu konkurencja zabrała %d" % tight.size(), tight.size() == 2 and tight.all(func(id: String) -> bool: return pc.market_entry(id)["taken"] != ""))
	_check("zostały wolne oferty: %d" % pc.offers().size(), pc.offers().size() == 3)
	# wyjście z gry i powrót: ta sama tablica
	var before: Array = pc.market.duplicate(true)
	Company.board = {}
	Company.load_save()
	pc.board_seed = 0
	pc._server_sync_board()
	_check("po wczytaniu zapisu ta sama tablica", pc.market == before)
	Company.server_count_job()
	Company.server_count_job()
	pc.user_id = 1
	pc.request_accept(pc.offers()[0]["id"])
	_check("po trzech zleceniach host odmawia czwartego", pc.accepted_job == "")
	_check("po trzech zleceniach koniec: %s" % pc.offer_blocker(ids[1]), Company.day_over() and pc.offers().all(func(o: Dictionary) -> bool: return pc.offer_blocker(o["id"]) == "That's It for Today"))
	var old: int = pc.board_seed
	Company.server_sleep()
	await get_tree().process_frame
	pc.user_id = 1
	pc.request_accept(pc.market[0]["id"])
	_check("trzy zlecenia da się zrobić w każdej kolejności", _any_order(pc))
	_check("rano pierwszą ofertę da się wziąć", pc.accepted_job == pc.market[0]["id"])
	_check("po spaniu nowy dzień i nowa tablica", pc.board_seed != old and pc.offers().size() == 6 and Company.day == 2 and pc.offer_blocker(pc.market[1]["id"]) == "You're on a job")


## Wszystkie kolejności brania ofert przy nowej firmie: zawsze zostaje coś na drugie i trzecie zlecenie.
func _any_order(pc: JobComputer) -> bool:
	var start: Array = pc.market.duplicate(true)
	var ok: bool = true
	for a in 5:
		for b in 5:
			pc.market = start.duplicate(true)
			for k: int in [a, b]:
				var open: Array = range(5).filter(func(i: int) -> bool: return JobComputer._is_free(pc.market[i]))
				ok = ok and not open.is_empty()
				if not open.is_empty():
					pc._server_after_job(pc.market[open[k % open.size()]]["id"], 0)
			ok = ok and range(5).any(func(i: int) -> bool: return JobComputer._is_free(pc.market[i]))
	pc.market = start
	return ok


func _check(what: String, ok: bool) -> void:
	bad += int(not ok)
	print("OK  " if ok else "ZLE ", what)
