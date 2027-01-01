extends Node
## Tryb kreatywny przez sieć: host klika kartę w menu i zaczyna grę, gość dostaje te same zasady. Kasa bez dna, wszystkie części i cały
## sprzęt, brak rat, limitu zleceń, progów oceny i zaufania, a zapisy firm zostają nietknięte.
## godot --headless --path . --audio-driver Dummy res://tools/preview/creative_check.tscn -- host|join   (dwa procesy naraz)

const TEST_JOB: String = "t77_dom_pogrzebowy"

var bad: int = 0
var host: bool


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "CreativeCheck"
	get_tree().current_scene = null
	host = OS.get_cmdline_user_args()[0] == "host"
	if host:
		await _host()
	else:
		await _guest()
	print("WYNIK: ", "OK" if bad == 0 else "BŁĘDY: %d" % bad)
	get_tree().quit(bad)


func _host() -> void:
	# Prawdziwy zapis gracza wraca na koniec na swoje miejsce.
	var kept: PackedByteArray = FileAccess.get_file_as_bytes(Company.CREATIVE_PATH)
	var kept_slot: int = Settings.save_slot
	var firms: Array = _firms()
	DirAccess.remove_absolute(Company.CREATIVE_PATH)

	var view := SubViewport.new()
	view.size = Vector2i(1920, 1080)
	add_child(view)
	var menu: Control = load("res://ui/main_menu.tscn").instantiate()
	view.add_child(menu)
	menu._choose_slot(true)
	await _sec(0.6)
	var cards: Array = menu._cards.get_children().filter(func(n: Node) -> bool: return n is SaveCard)
	var card: SaveCard = cards.back()
	_check("w menu 3 firmy i tryb kreatywny na końcu", cards.size() == 4 and card.index == Company.CREATIVE and card.info.is_empty())
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = card.get_global_rect().get_center()
		e.global_position = e.position
		view.push_input(e)
	await _sec(0.5)
	_check("kliknięta karta otwiera lobby trybu kreatywnego", menu._current == menu.Page.LOBBY and Company.creative and menu._firm_row.get_child(0).index == Company.CREATIVE)
	await _until(func() -> bool: return Net.names.size() == 2, 40.0)
	await _sec(0.5)
	menu._start_button.pressed.emit()
	_check("start gry zakłada zapis", FileAccess.file_exists(Company.CREATIVE_PATH))
	view.queue_free()
	await _until(func() -> bool: return Net.players.size() == 2, 60.0)
	await _sec(1.0)
	var pc: JobComputer = get_tree().get_first_node_in_group("job_computer")
	var rack := get_tree().get_first_node_in_group("gear_rack") as GearRack
	_check("Siedziba wczytana", pc != null and rack != null)
	if bad > 0:
		return
	_check("konto %d, kredyt %d" % [Company.money, Company.debt], Company.money == Company.CREATIVE_MONEY and Company.debt == 0)

	# Warsztat, regał i darkweb.
	var top: Array = _top_part()
	_check("najlepsza część (%s %d) od ręki" % top, Company.owns(top[0], top[1]) and Company.server_equip(top[0], top[1]))
	var missing: Array = GearCatalog.ITEMS.keys().filter(func(id: String) -> bool:
		return not GearCatalog.ITEMS[id].get("black", false) and (rack.spot(id) == Vector3.INF or Company.gear_blocker(id) != ""))
	_check("cały sprzęt na regale, brakuje: %s" % str(missing), missing.is_empty())
	var twice: bool = Company.server_buy_gear("winda") and Company.server_buy_gear("winda")
	_check("towar i kasa się nie kończą", twice and Company.gear_blocker("winda") == "" and Company.money == Company.CREATIVE_MONEY)
	Company.server_add_money(-50000, "Kara")
	_check("kara nie rusza konta", Company.money == Company.CREATIVE_MONEY and Company.history.is_empty())
	_check("darkweb stać na wiertarkę", Company.black_buy_blocker("safe_drill") == "")

	# Bez limitów: zlecenia, oceny, zaufanie, raty.
	for i in 5:
		Company.server_count_job()
	Company.server_end_night()
	_check("VIP bierze firmę bez opinii", Company.good_enough(4.9))
	var closed: Array = pc.market.map(func(e: Dictionary) -> String: return pc.offer_blocker(e["id"])).filter(func(s: String) -> bool: return s != "")
	_check("po 5 zleceniach oferty dalej otwarte %s" % str(closed), closed.is_empty() and not pc.market.is_empty())
	_check("każde włamanie dostępne, nawet tej samej nocy", pc.heist_blocker({"rep": 99}) == "")
	await _any_building(pc)
	for i in 7:
		Company.server_sleep()
	_check("7 nocy bez rat: dzień %d" % Company.day, Company.day == 8 and not Company.bankrupt and Company.debt == 0)
	await _sec(1.0)

	Company.load_save()
	_check("po wczytaniu zapisu to samo", Company.creative and Company.day == 8 and Company.equipped_level(top[0]) == top[1] and Company.money == Company.CREATIVE_MONEY)
	var info: Dictionary = Company.slot_info(Company.CREATIVE)
	_check("karta zna dzień", info.get("day", 0) == 8)
	await _sec(3.0)                                # gość sprawdza swoje
	Net.leave()                                    # jak „Wyjdź do menu”: poziom znika, zanim ktoś wybierze firmę
	get_tree().change_scene_to_file(Net.MENU_SCENE)
	await _sec(1.0)
	Company.use_slot(0)
	_check("powrót do firmy: zwykłe zasady", not Company.creative and Company.save_path == Company.SLOTS[0] and not Company.good_enough(5.1))
	Company.delete_slot(Company.CREATIVE)
	_check("kosz kasuje zapis kreatywny", Company.slot_info(Company.CREATIVE).is_empty())
	_check("zapisy firm nietknięte", _firms() == firms)
	if not kept.is_empty():
		FileAccess.open(Company.CREATIVE_PATH, FileAccess.WRITE).store_buffer(kept)
	Company.use_slot(kept_slot)


func _guest() -> void:
	await _sec(4.0)
	Net.join_game("127.0.0.1")
	await _until(func() -> bool: return Net.players.size() == 2, 90.0)
	await _until(func() -> bool:
		var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
		return pc != null and pc.accepted_job == TEST_JOB and is_instance_valid(pc.session), 60.0)
	print("  odcisk ", _print_of(TEST_JOB))
	await _until(func() -> bool: return Company.creative and Company.day == 8, 30.0)
	var top: Array = _top_part()
	_check("gość: tryb kreatywny, konto %d, dzień %d" % [Company.money, Company.day], Company.creative and Company.money == Company.CREATIVE_MONEY and Company.day == 8)
	_check("gość: części odblokowane", Company.owns(top[0], top[1]) and Company.equipped_level(top[0]) == top[1])


## Wybrany budynek: zlecenie z każdego, tylko w trybie kreatywnym, i jedno puszczone naprawdę (miasto, zakończenie, tablica bez zmian).
func _any_building(pc: JobComputer) -> void:
	var wrong: Array = []
	var small: Array = []
	for h: Dictionary in JobBoard.test_houses():
		for s in range(1, 6):
			var id: String = JobBoard.test_id(s, JobBoard.house_id(h["path"]))
			var job: Dictionary = JobBoard.get_offer(id)
			if job.is_empty() or JobBoard._place(job) != h["path"] or pc.offer_blocker(id) != "" or JobCatalog.perfect_pay(job) <= 0:
				wrong.append(id)
			elif int(job["required_count"]) < JobBoard.MIN_ITEMS:
				small.append(id)
	_check("%d budynków do wyboru, złe: %s, za małe: %s" % [JobBoard.test_houses().size(), wrong, small], JobBoard.test_houses().size() >= 18 and wrong.is_empty() and small.is_empty())
	Company.creative = false
	_check("poza trybem kreatywnym nie da się wybrać", pc.offer_blocker(TEST_JOB) != "")
	Company.creative = true
	_check("nieznany budynek odrzucony", pc.offer_blocker("t5_nie_ma") != "" and pc.offer_blocker("tablica") != "")
	var board: Array = pc.market.duplicate(true)
	pc.interact()
	pc.request_accept(TEST_JOB)
	var level: Node = get_tree().current_scene
	await _until(func() -> bool: return is_instance_valid(pc.session), 60.0)
	_check("zlecenie z wybranego budynku ruszyło: %s" % pc.session.job.get("title", "-"), pc.accepted_job == TEST_JOB and JobBoard._place(pc.session.job).ends_with("dom_pogrzebowy.tscn"))
	print("  odcisk ", _print_of(TEST_JOB))
	await _sec(6.0)                                # gość porównuje swoje
	pc.interact()
	pc.request_finish()
	await _sec(2.0)
	_check("zakończone, tablica bez zmian (%s)" % pc.finish_blocker(), pc.accepted_job == "" and pc.market == board and level == get_tree().current_scene)


func _print_of(id: String) -> int:
	return hash(str(JobBoard.get_offer(id)))


## Kategoria z największą liczbą poziomów kupowanych po kolei i jej ostatni poziom.
func _top_part() -> Array:
	var best: Array = ["", 0]
	for cat: Dictionary in UpgradeCatalog.CATEGORIES:
		if cat["tiered"]:
			var n: int = 0
			while not UpgradeCatalog.level(cat["id"], n + 1).is_empty():
				n += 1
			if n > int(best[1]):
				best = [cat["id"], n]
	return best


func _firms() -> Array:
	return Company.SLOTS.map(func(path: String) -> PackedByteArray: return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray())


func _until(done: Callable, limit: float) -> void:
	var end: int = Time.get_ticks_msec() + int(limit * 1000.0)
	while not done.call() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	if not done.call():
		_check("czekanie przekroczyło %d s" % limit, false)


func _sec(time: float) -> void:
	await get_tree().create_timer(time).timeout


func _check(what: String, ok: bool) -> void:
	print(("  OK   " if ok else "  ŹLE  ") + what)
	bad += int(not ok)
