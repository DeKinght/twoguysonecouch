extends Node
## Progresja przez sieć: gość widzi tę samą rangę, tablicę, sklep i kronikę co host, dostaje kartkę awansu i nie obejdzie blokad.
## Na koniec prawdziwe zlecenie od przyjęcia do rozliczenia. Dwa procesy naraz:
## godot --headless --path . --fixed-fps 60 res://tools/preview/progress_net_check.tscn -- host|join <port>

var host: bool
var bad: int = 0
var ranked: Array = []
var deeds: Array = []
var _step: int = 0
var _other: int = 0
var _theirs: String = ""


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	reparent(get_tree().root)
	name = "ProgressNetCheck"
	get_tree().current_scene = null
	var a: PackedStringArray = OS.get_cmdline_user_args()
	host = a[0] == "host"
	TestCompany.open(true)
	Company.ranked_up.connect(func(from: int, to: int, bonus: int) -> void: ranked.append([from, to, bonus]))
	Company.deed_done.connect(func(id: String) -> void: deeds.append(id))
	if host:
		Net.host_game(int(a[1]))
		await _until(func() -> bool: return multiplayer.get_peers().size() > 0, 30.0)
		await _sec(0.5)
		Net.level_scene = "res://scenes/levels/hq.tscn"
		Net.start_game()
	else:
		Company.renoma = 9999      # śmieci sprzed dołączenia: ma je zastąpić stan hosta
		await _sec(1.5)
		Net.join_game("127.0.0.1", int(a[1]))
	await _until(func() -> bool: return Net.players.size() == 2, 40.0)
	var pc: JobComputer = null
	await _until(func() -> bool: return get_tree().get_first_node_in_group("job_computer") != null, 20.0)
	pc = get_tree().get_first_node_in_group("job_computer")
	await _until(func() -> bool: return pc.market.size() == 4 and Company.renoma == 0, 10.0)
	_check("start: ranga %d, ofert %d" % [Company.rank(), pc.market.size()], Company.rank() == 1 and pc.market.size() == 4)
	await _same("na starcie", pc)

	# awans i wyczyn od hosta
	if host:
		var plain: Array = pc.market.map(func(e: Dictionary) -> Dictionary: return JobBoard.get_offer(e["id"])).filter(func(o: Dictionary) -> bool: return not o["scrap"])
		var ctx: Dictionary = {"job": plain[0], "result": {"delivered": 4, "total": 4}}
		for i in 3:
			Company.server_add_review({"stars": 5 if i < 2 else 1, "title": "x", "pay": 1, "name": "Test", "text": "x", "variant": 0, "look": 0, "t": 0}, ctx)
		Company.server_add_money(20000)
	await _until(func() -> bool: return not ranked.is_empty() and not deeds.is_empty() and Company.money > 20000, 8.0)
	_check("awans dotarł: %s, wyczyn: %s" % [ranked, deeds], ranked == [[1, 2, 400]] and deeds == ["one_star"])
	await _until(func() -> bool: return get_tree().get_first_node_in_group("rank_screen") != null, 5.0)
	var card := get_tree().get_first_node_in_group("rank_screen") as RankScreen
	_check("kartka awansu u gracza", card != null and card.to == 2 and card.deeds.is_empty())
	card.close()
	await _until(func() -> bool: return get_tree().get_first_node_in_group("rank_screen") == null, 3.0)
	await _until(func() -> bool: return get_tree().get_first_node_in_group("rank_screen") != null, 5.0)
	card = get_tree().get_first_node_in_group("rank_screen") as RankScreen
	_check("po niej kartka o wyczynie", card != null and card.deeds == ["one_star"])
	card.close()
	await _same("po awansie", pc)

	# gość przy warsztacie: zamkniętej części nie kupi, otwartą tak
	var bench := get_tree().root.find_children("*", "Workbench", true, false)[0] as Workbench
	if not host:
		bench.interact()
		await _until(func() -> bool: return bench.user_id == multiplayer.get_unique_id(), 5.0)
		bench.request_buy("engine", 2)
		bench.request_buy("nitro", 1)
		bench.request_buy("livery", 18)
		bench.request_buy("engine", 1)
	await _until(func() -> bool: return Company.owns("engine", 1), 6.0)
	await _sec(0.5)
	_check("silnik kupiony, turbo, nitro i okleina za wyczyn nie", Company.owns("engine", 1) and not Company.owns("engine", 2) and not Company.owns("nitro", 1) and not Company.owns("livery", 18))
	if not host and bench._screen_ui != null:
		bench._screen_ui.close()
	await _sec(1.0)

	# noc: rano u obu te same nowe budynki
	await _sync()
	if not host:
		Company.request_sleep()
	await _until(func() -> bool: return Company.day == 2 and pc.market.size() == 5, 8.0)
	await _sec(4.5)      # ekran nocy
	var fresh: Array = pc.market.filter(func(e: Dictionary) -> bool: return JobBoard.get_offer(e["id"])["fresh"]).map(func(e: Dictionary) -> String: return JobBoard.get_offer(e["id"])["title"])
	_check("rano dwa nowe adresy: %s" % [fresh], fresh.size() == 2)
	await _same("rano", pc)

	# prawdziwe zlecenie: przyjęcie, te same zakłady, rozliczenie z renomą
	await _sync()
	if host:
		pc._broadcast(0, pc.market[0]["id"], 1, 7)
	await _until(func() -> bool: return is_instance_valid(pc.session) and pc.session.is_inside_tree(), 60.0)
	await _sync()
	_check("w drugim zleceniu są już zakłady: %s" % [pc.session.stunts().dares], pc.session.stunts().dares.size() == 3)
	await _match("zakłady i ładunek", str([pc.session.stunts().dares, pc.session.job["title"], pc.session.total_count]))
	var before: int = Company.reviews.size()
	if host:
		pc._broadcast(1, pc.accepted_job, 1, pc.world_seed)
		await _until(func() -> bool: return pc.finish_blocker() == "", 5.0)
		print("   blokada: „%s”" % pc.finish_blocker())
		pc._server_finish(1)
	await _until(func() -> bool: return Company.reviews.size() == before + 1 and get_tree().get_first_node_in_group("summary") != null, 20.0)
	_check("rozliczenie i opinia: %s, renoma %s" % [Company.reviews[0]["stars"], Company.last_gain], Company.reviews.size() == before + 1 and int(Company.last_gain.get("sum", -1)) == 0)
	await _sec(1.0)
	await _same("po zleceniu", pc)
	print("KONIEC, błędów: %d" % bad)
	await _sec(1.0)
	get_tree().quit(bad)


## To samo u obu: ranga, kronika, oferty (każdy wylicza je sam z id), sklep.
func _same(when: String, pc: JobComputer) -> void:
	await _match(when, str([Company.rank(), Company.renoma, Company.career, Company.chronicle, Company.owned, Company.shop_full, pc.market.map(func(e: Dictionary) -> Array:
		var o: Dictionary = JobBoard.get_offer(e["id"])
		return [o["title"], JobCatalog.perfect_pay(o), o["fresh"], o["tender"], e["left"], pc.offer_blocker(e["id"])])]))


func _match(what: String, mine: String) -> void:
	_theirs = ""
	await _sync()
	_rpc_facts.rpc(mine)
	await _until(func() -> bool: return _theirs != "", 10.0)
	_check("host i gość widzą to samo: %s" % what, _theirs == mine)
	if _theirs != mine:
		print("   ja:  ", mine.left(900), "\n   oni: ", _theirs.left(900))
	await _sync()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_facts(text: String) -> void:
	_theirs = text


func _sync() -> void:
	_step += 1
	_rpc_step.rpc(_step)
	await _until(func() -> bool: return _other >= _step, 40.0)
	await _sec(0.2)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_step(n: int) -> void:
	_other = n


func _until(ok: Callable, limit: float) -> void:
	var from: int = Time.get_ticks_msec()
	while not ok.call() and Time.get_ticks_msec() - from < limit * 1000.0:
		await get_tree().process_frame


func _sec(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _check(what: String, ok: bool) -> void:
	bad += int(not ok)
	print("OK  " if ok else "ZLE ", what)
