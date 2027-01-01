extends Node
## Progresja firmy (ProgressCatalog, Company, JobBoard): klucze, skład dnia każdej rangi, blokady u hosta, awans i premia, zapis, stare zapisy.
## godot --headless --path . --audio-driver Dummy res://tools/preview/progress_check.tscn [-- firma | dni <od> <do>]
## Bez argumentu wszystko (ok. dwie minuty). "dni" to układanie tablic dla podanych rang - można puścić po kawałku naraz.

const DAYS: int = 40
var bad: int = 0


func _ready() -> void:
	Company.save_path = "user://test_progress_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()  # w pamięci jest jeszcze slot gracza
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty() or args[0] == "firma":
		_catalog()
		await _company()
		_rules()
		await _deeds()
		await _legend()
		await _computer()
		_saves()
	if args.is_empty() or args[0] == "dni":
		for r in range(int(args[1]) if args.size() > 1 else 1, (int(args[2]) if args.size() > 2 else ProgressCatalog.MAX_RANK) + 1):
			_days(r)
	DirAccess.remove_absolute(Company.save_path)
	print("KONIEC, błędów: ", bad)
	get_tree().quit(bad)


func _catalog() -> void:
	var wrong: PackedStringArray = []
	var seen: Dictionary = {}
	var ids: Array = JobBoard.houses().map(func(h: Dictionary) -> String: return JobBoard.house_id(h["path"]))
	var last: int = -1
	for r: Dictionary in ProgressCatalog.RANKS:
		if int(r["need"]) <= last:
			wrong.append("próg %s" % r["name"])
		last = r["need"]
		for key: String in r["opens"]:
			var bits: PackedStringArray = key.split(":")
			var ok: bool = not seen.has(key)
			match bits[0]:
				"house":
					ok = ok and bits[1] in ids
				"gear":
					ok = ok and GearCatalog.ITEMS.has(bits[1]) and not GearCatalog.info(bits[1]).get("black", false)
				"part":
					ok = ok and not UpgradeCatalog.category(bits[1]).is_empty() and (bits.size() == 2 or not UpgradeCatalog.level(bits[1], int(bits[2])).is_empty())
				_:
					ok = ok and ProgressCatalog.TEXTS.has(key)
			seen[key] = true
			if not ok:
				wrong.append(key)
	_check("wszystkie klucze rang istnieją i są po razie %s" % ", ".join(wrong), wrong.is_empty() and ProgressCatalog.RANKS.size() == ProgressCatalog.MAX_RANK)
	var names: Array = JobBoard.houses().filter(func(h: Dictionary) -> bool: return ProgressCatalog.HOUSES.get(JobBoard.house_id(h["path"]), "") != h["mission"])
	_check("tytuły budynków zgodne ze scenami %s" % [names.map(func(h: Dictionary) -> String: return h["path"].get_file())], names.is_empty() and ids.size() == ProgressCatalog.HOUSES.size())
	var bare: PackedStringArray = []
	for r: Dictionary in ProgressCatalog.RANKS:
		for key: String in r["opens"]:
			var pic: Control = RankScreen.picture(key)
			if pic is TextureRect and (pic as TextureRect).texture == null:
				bare.append(key)
			pic.free()
	for kind: String in ItemCatalog.KINDS:
		for m: String in ItemCatalog.models_for(kind):
			if not ResourceLoader.exists(JobsApp.ITEM_ART % m):
				bare.append(m)
	_check("każda nagroda i każda rzecz ze zleceń ma obrazek, poza: %s" % ", ".join(bare), bare.is_empty())
	_check("część bez wpisu otwarta od początku, poziom ważniejszy od kategorii", ProgressCatalog.rank_for("part:paint_cab:3") == 1 and ProgressCatalog.rank_for("part:horn:2") == 2
			and ProgressCatalog.rank_for("part:engine:2") == 6 and ProgressCatalog.rank_for("house:nowy_dom") == 1)
	_check("Legenda: %s" % ProgressCatalog.title(1040), ProgressCatalog.title(730) == "Legends of the City" and ProgressCatalog.title(1040) == "Legends of the City III" and ProgressCatalog.stretch(1040) == Vector2i(1030, 1180))
	var tiers: PackedStringArray = []
	for c: Dictionary in UpgradeCatalog.CATEGORIES:
		if c["tiered"]:
			for l in range(2, (c["levels"] as Array).size()):
				if ProgressCatalog.rank_for(ProgressCatalog.part(c["id"], l)) < ProgressCatalog.rank_for(ProgressCatalog.part(c["id"], l - 1)):
					tiers.append("%s:%d" % [c["id"], l])
	_check("lepsza część nigdy nie otwiera się przed gorszą %s" % ", ".join(tiers), tiers.is_empty())


func _days(rank: int) -> void:
	var from: int = maxi(rank - 1, 1)
	var fresh: Array = JobBoard.houses().filter(func(h: Dictionary) -> bool: return JobBoard.is_open(h, rank) and not JobBoard.is_open(h, from)).map(func(h: Dictionary) -> String: return h["path"])
	var levels: Array = JobBoard.day_levels(rank)
	var short: int = 0
	var twice: int = 0
	var closed: int = 0
	var missing: int = 0
	var early: int = 0
	var same: int = 0
	var three: int = 0
	var pays: Array = [[], [], [], []]
	for d in DAYS:
		var day: Array[Dictionary] = JobBoard.generate(d * 977 + 3, rank, from)
		short += int(day.map(func(o: Dictionary) -> int: return o["level"]) != levels)
		var places: Array = day.map(func(o: Dictionary) -> String: return JobBoard._place(o))
		twice += int(places.any(func(p: String) -> bool: return places.count(p) > 1))
		missing += int(fresh.any(func(p: String) -> bool: return not p in places))
		for o: Dictionary in day:
			pays[o["level"]].append(JobCatalog.perfect_pay(o))
			for end: String in ["pickup", "dropoff", "dropoff2"]:
				closed += int(o.has(end) and ProgressCatalog.rank_for("house:" + JobBoard.house_id(o[end]["scene"])) > rank)
			early += int(o["tender"] and rank < 3) + int(rank == 1 and o["wait"] != JobBoard.ALL_DAY) + int(o["fresh"] and (o["tender"] or o["wait"] != JobBoard.ALL_DAY))
			same += int(JobBoard.get_offer(o["id"]).get("title", "?") != o["title"])
		three += int(day.filter(func(o: Dictionary) -> bool: return int(o["min_rank"]) <= rank and o["level"] != JobBoard.Level.VIP).size() < Company.JOBS_PER_DAY)
	var best: Array = JobBoard.generate(977 + 3, rank, from)
	_check("  stawka za renomę +%d%%: łatwe i średnie, nie trudne i VIP" % roundi(ProgressCatalog.pay_bonus(rank) * 100.0), is_equal_approx(ProgressCatalog.pay_bonus(rank), 0.04 * (rank - 1))
			and best.all(func(o: Dictionary) -> bool: return is_equal_approx(o["renown"], ProgressCatalog.pay_bonus(rank) if o["level"] <= JobBoard.Level.MEDIUM else 0.0)))
	var mid: Array = pays.map(func(p: Array) -> int: p.sort(); return p[p.size() / 2] if not p.is_empty() else 0)
	_check("ranga %d: %d dni po %d ofert, mediany %s, nowości %s" % [rank, DAYS, levels.size(), mid, fresh.map(func(p: String) -> String: return JobBoard.house_id(p))], short == 0 and three == 0)
	_check("  bez powtórek (%d), tylko otwarte budynki (%d), nowość zawsze jest (brak w %d dniach)" % [twice, closed, missing], twice == 0 and closed == 0 and missing == 0)
	_check("  przetargi i konkurencja od swojej rangi, z id da się odtworzyć ofertę", early == 0 and same == 0)


func _company() -> void:
	_check("nowa firma: ranga 1, %s" % ProgressCatalog.title(Company.renoma), Company.rank() == 1 and Company.career and Company.renoma == 0)
	_check("w sklepie tylko to, na co pora (%d rodzajów)" % Company.shop_full.size(), Company.shop_full.keys().all(func(id: String) -> bool: return Company.is_open("gear:" + id)) and Company.shop_full.size() >= 10)
	Company.money = 100000
	_check("część z wyższej rangi: %s" % Company.buy_blocker("engine", 1), Company.buy_blocker("engine", 1) == "Rank 2 and up" and not Company.server_buy("engine", 1))
	_check("maty na pakę od razu", Company.server_buy("cargo", 1))
	Company.shop["hak"] = 1
	_check("sprzęt z wyższej rangi: %s" % Company.gear_blocker("hak"), Company.gear_blocker("hak") == "Rank 7 and up" and not Company.server_buy_gear("hak"))
	var got: Array = []
	Company.ranked_up.connect(func(from: int, to: int, bonus: int) -> void: got.append([from, to, bonus]))
	var job: Dictionary = JobBoard.generate(5, 1, 1)[0]
	var ctx: Dictionary = {"job": job, "result": {"delivered": 4, "total": 4}, "dares": 3, "dares_of": 3}
	var cash: int = Company.money
	Company.server_add_review({"stars": 5, "title": "x", "pay": 1}, ctx)
	_check("pierwsze łatwe na 5★ z kompletem zakładów i nowym adresem: %s" % [Company.last_gain], Company.renoma == 10 + 5 + 5 + 5 and Company.last_gain["sum"] == 25)
	await get_tree().process_frame
	_check("po pierwszym zleceniu ranga 2 z premią 400 zł: %s" % [got], got == [[1, 2, 400]] and Company.money == cash + 400 and Company.rank() == 2)
	_check("nowy sprzęt jest w sklepie zaraz po awansie", ["smar", "megafon", "wozek", "kask"].all(func(id: String) -> bool: return Company.shop.has(id)))
	var least: int = 99
	for level in 4:                       # najgorsze, co może wyjść z pierwszego zlecenia: jedna rzecz ze stu i jedna gwiazdka
		least = mini(least, ProgressCatalog.gain(level, 0.01, 1, 0, 3, true).reduce(func(sum: int, l: Array) -> int: return sum + int(l[1]), 0))
	_check("nawet najgorsze pierwsze zlecenie (%d) wystarcza na rangę 2 (%d)" % [least, ProgressCatalog.need(2)], ProgressCatalog.rank_of(least) == 2)
	Company.server_add_review({"stars": 1, "title": "x", "pay": 1}, {"job": job, "result": {"delivered": 0, "total": 4}, "dares": 0, "dares_of": 3})
	_check("nic nie dowiezione = zero renomy, ale nic nie ubywa", Company.renoma == 25)
	Company.server_add_review({"stars": 4, "title": "x", "pay": 1}, {"job": job, "result": {"delivered": 2, "total": 4}, "dares": 0, "dares_of": 3})
	_check("połowa rzeczy = połowa renomy, drugi raz bez premii za adres (%d)" % Company.renoma, Company.renoma == 25 + 5 + 3)
	Company._roll_shop()
	_check("silnik otwarty, turbo nie: %s" % Company.buy_blocker("engine", 2), Company.server_buy("engine", 1) and Company.buy_blocker("engine", 2) == "Rank 6 and up")
	_check("VIP: %s" % Company.offer_blocker({"min_rank": 3, "min_rep": 4.0}), Company.offer_blocker({"min_rank": 3, "min_rep": 4.0}) == "Rank 3 and up")
	got.clear()
	Company.renoma = 700
	Company._server_raise(400)
	await get_tree().process_frame
	_check("przeskok na ostatnią rangę i dalej: %s, %s" % [got, ProgressCatalog.title(Company.renoma)], got.size() == 1 and got[0][1] == 10 and int(got[0][2]) == 10 * 200 + 2 * 2000)


## Zasady gry, które dochodzą z rangami (blokady u hosta).
func _rules() -> void:
	Company.save_path = "user://test_progress_rules_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()
	Company.money = 50000
	_check("pierwsze zlecenie bez telefonów i zakładów", Company.is_learning())
	_check("bank w randze 1: polisa „%s”, lokata „%s”, odroczenie działa" % [Company.service_blocker("policy"), Company.service_blocker("deposit", 1000)],
			not Company.server_service("policy") and not Company.server_service("deposit", 1000) and Company.service_blocker("delay") == "")
	_check("darkweb zamknięty: %s" % Company.app_lock("darkweb"), Company.app_lock("darkweb") == "Rank 4 and up" and Company.app_lock("bank") == "")
	Company.jobs_done = 20
	_check("ekipa konkurencji nie przyjedzie przed rangą 4", range(200).all(func(_i: int) -> bool: return Company.server_rival_crew({"scrap": false}) == -1))
	Company.server_add_loot({"hideout": [{"name": "Gold Watch", "kind": "watch", "value": 900, "price": 400}]})
	_check("pierwsza kradzież otwiera darkweb", Company.app_lock("darkweb") == "")
	Company.server_fence()
	Company.server_launder()
	_check("i zostaje otwarty, gdy kryjówka jest pusta", Company.loot.is_empty() and Company.cash == 0 and Company.app_lock("darkweb") == "")
	_check("sabotaż dalej zamknięty: %s" % Company.sabotage_blocker("meblotrans", "tires"), Company.sabotage_blocker("meblotrans", "tires") == "Rank 5 and up" and not Company.server_sabotage("meblotrans", "tires"))
	Company.renoma = ProgressCatalog.need(3)
	_check("ranga 3: polisa i lokata", Company.service_blocker("policy") == "" and Company.server_service("deposit", 1000))
	Company.renoma = ProgressCatalog.need(5)
	_check("ranga 5: sabotaż i ekipa konkurencji", Company.sabotage_blocker("meblotrans", "tires") == "" and range(200).any(func(_i: int) -> bool: return Company.server_rival_crew({"scrap": false}) >= 0))
	DirAccess.remove_absolute(Company.save_path)


## Wyczyny: okleiny za głupoty, liczniki i półka pamiątek.
func _deeds() -> void:
	_fresh("wyczyny")
	var wrong: Array = DeedCatalog.DEEDS.filter(func(d: Dictionary) -> bool: return UpgradeCatalog.level("livery", d["livery"]).is_empty() or ProgressCatalog.rank_for(ProgressCatalog.part("livery", d["livery"])) != 1)
	var liveries: Array = range(1, UpgradeCatalog.level_count("livery"))
	var free: int = liveries.filter(func(l: int) -> bool: return DeedCatalog.for_part("livery", l).is_empty() and ProgressCatalog.rank_for(ProgressCatalog.part("livery", l)) == 1).size()
	_check("13 oklein za wyczyn, %d od początku, %d z rangami" % [free, liveries.size() - 13 - free], wrong.is_empty() and DeedCatalog.DEEDS.size() == 13 and free == 10 and liveries.size() == 35)
	Company.money = 100000
	_check("okleiny za wyczyn się nie kupi: %s" % Company.buy_blocker("livery", 18), Company.buy_blocker("livery", 18).begins_with("For the feat") and not Company.server_buy("livery", 18))
	_check("zwykłą się kupi", Company.server_buy("livery", 22))
	var got: Array = []
	Company.deed_done.connect(func(id: String) -> void: got.append(id))
	var scrap: Dictionary = {"pickup": {"scene": "res://scenes/houses/babcia.tscn"}, "dropoff": {"scene": "res://scenes/houses/zlomowisko.tscn"}, "scrap": true, "level": 0}
	for i in 3:
		_job(scrap, 1 if i == 0 else 3, {"stats": {"drift_time": 25.0}, "events": {"rival_beaten": 1}, "fast": true})
	await get_tree().process_frame
	_check("trzy złomy z driftem, zakładem i pogonioną ekipą: %s" % [got], ["one_star", "scrap", "drift", "fast", "rivals"].all(func(id: String) -> bool: return id in got) and got.size() == 5)
	_check("okleina jest wasza i da się ją założyć", Company.owns("livery", 18) and Company.server_equip("livery", 18) and Company.buy_blocker("livery", 18) == "Already bought")
	_check("licznik punktualności: %d" % Company.deed_count("punctual"), Company.deed_count("punctual") == 3)
	_job(scrap, 3, {}, true)
	_check("spóźnienie go zeruje", Company.deed_count("punctual") == 0)
	got.clear()
	Company.server_add_cash(6000)
	Company.server_launder()
	_check("6000 zł to jeszcze nie majątek", got.is_empty() and Company.deed_count("stash") == 6000 and Company.deed_count("laundry") == 6000)
	Company.server_add_cash(10500)
	Company.server_launder()
	await get_tree().process_frame
	_check("10 000 zł naraz i 10 000 zł wyprane: %s" % [got], "stash" in got and "laundry" in got)
	got.clear()
	_job(_at("sklep_zoologiczny"), 5, {})
	_job(_at("magazyn", {"contraband": true}), 4, {"events": {"police_fines": 1}})
	await get_tree().process_frame
	_check("chomik za 5★, port z mandatem się nie liczy: %s" % [got], got == ["hamster"])
	_job(_at("magazyn", {"contraband": true}), 4, {})
	for id: String in ProgressCatalog.HOUSES:
		_job(_at(id), 5, {})
	await get_tree().process_frame
	_check("czysty port, dziesięć punktualnych z rzędu i wszystkie adresy: %s" % [got], got == ["hamster", "clean_port", "punctual", "everywhere"])
	# półka pamiątek
	var shelf := TrophyShelf.new()
	add_child(shelf)
	_check("półka ma miejsce na każdy budynek i modele istnieją", TrophyShelf.TROPHIES.size() == 18 and TrophyShelf.TROPHIES.all(func(t: Array) -> bool:
		return ProgressCatalog.HOUSES.has(t[0]) and ResourceLoader.exists(String(t[1]) % t[2])))
	var models: int = shelf.find_children("*", "StaticBody3D", true, false).size()
	Company.renoma = 0
	Company.changed.emit()
	await get_tree().process_frame
	_check("figurek %d, a przed rangą 6 półki nie ma" % TrophyShelf.count(), TrophyShelf.count() == 18 and models == 18 and shelf.find_children("*", "StaticBody3D", true, false).is_empty())
	shelf.queue_free()
	Company.career = false
	_check("w trybie „Wszystko otwarte” te okleiny są w sprzedaży", Company.deed_text("livery", 1) == "" and Company.buy_blocker("livery", 1) == "")
	DirAccess.remove_absolute(Company.save_path)


## Złote pieczątki, kolejne Legendy i stare znajomości po bankructwie.
func _legend() -> void:
	_fresh("legenda")
	var job: Dictionary = _at("babcia")
	_job(job, 5, {"dares": 3, "dares_of": 3})
	_check("przed rangą 10 pieczątek nie ma", Company.stamp_count() == 0 and Company.house_log("babcia")["stars"] == 5)
	Company.renoma = ProgressCatalog.need(10)
	_job(job, 5, {"dares": 1, "dares_of": 3, "damage": 999999})
	_check("sama opinia 5★ to jedna pieczątka: %s" % [Company.last_gain["lines"]], Company.house_log("babcia")["stamps"] == ["stars"] and ["Gold Stamp", 5] in Company.last_gain["lines"])
	_job(job, 5, {"dares": 3, "dares_of": 3})
	_job(job, 5, {"dares": 3, "dares_of": 3})
	_check("trzy na budynek i ani jednej więcej (%d)" % Company.stamp_count(), Company.stamp_count() == 3)
	var best: int = Settings.best_rank
	_fresh("znajomosci")
	Settings.best_rank = 3        # tylko w pamięci
	_job(_at("mikro"), 5, {})
	_check("po bankructwie renoma rośnie o połowę szybciej: %s" % [Company.last_gain["lines"]], Company.renoma == 30 and ["Old Friends", 10] in Company.last_gain["lines"])
	Company.renoma = ProgressCatalog.need(3)
	_job(_at("mikro"), 5, {})
	_check("ale tylko do dawnej rangi", Company.renoma == ProgressCatalog.need(3) + 15)
	Settings.best_rank = best
	await get_tree().process_frame        # awans z pierwszego zlecenia ma dojść jeszcze tutaj, a nie do Siedziby z następnej części
	DirAccess.remove_absolute(Company.save_path)


func _fresh(name_: String) -> void:
	Company.save_path = "user://test_progress_%s_%d.cfg" % [name_, OS.get_process_id()]
	DirAccess.remove_absolute(Company.save_path)
	Company.load_save()


func _at(house: String, more: Dictionary = {}) -> Dictionary:
	var scene: String = "res://scenes/houses/%s.tscn" % house
	var scrap: bool = house == "zlomowisko"
	return ({"pickup": {"scene": "res://scenes/houses/babcia.tscn" if scrap else scene}, "dropoff": {"scene": scene if scrap else "res://scenes/houses/willa.tscn"}, "scrap": scrap,
			"level": 0, "items": [{"node": "a", "required": true, "value": 1000.0}]} as Dictionary).merged(more, true)


func _job(job: Dictionary, stars: int, more: Dictionary, late: bool = false) -> void:
	Company.server_add_review({"stars": stars, "title": "x", "pay": 1}, ({"job": job, "result": {"delivered": 4, "total": 4, "late": late}} as Dictionary).merged(more, true))


func _computer() -> void:
	Company.save_path = "user://test_progress_pc_%d.cfg" % OS.get_process_id()
	Company.load_save()
	add_child(load("res://scenes/levels/hq.tscn").instantiate())
	for i in 20:
		await get_tree().process_frame
	var pc: JobComputer = get_tree().get_first_node_in_group("job_computer")
	_check("nowa firma: cztery oferty, w tym zamknięty VIP: %s" % pc.offer_blocker(pc.market[3]["id"]), pc.market.size() == 4 and pc.offer_blocker(pc.market[3]["id"]) == "Rank 3 and up")
	var ids: Array = pc.market.map(func(e: Dictionary) -> String: return e["id"])
	pc._server_after_job(ids[0], 100)
	pc._server_after_job(ids[1], 100)
	_check("w randze 1 nikt nie zabiera ofert", pc.market.all(func(e: Dictionary) -> bool: return e["taken"] == ""))
	# kartka awansu czeka, aż gracz zamknie podsumowanie
	var summary := Node.new()
	summary.add_to_group("summary")
	add_child(summary)
	Company.server_next_rank()
	await get_tree().create_timer(0.8).timeout
	_check("przy otwartym podsumowaniu kartki awansu nie ma", get_tree().get_first_node_in_group("rank_screen") == null)
	summary.free()
	await get_tree().create_timer(0.8).timeout
	var card := get_tree().get_first_node_in_group("rank_screen") as RankScreen
	_check("potem jest jedna, z rangą 2 i premią", card != null and card.from == 1 and card.to == 2 and card.bonus == 400 and Net.input_locked)
	if card != null:
		card.close()
	await get_tree().process_frame
	_check("po zamknięciu gracz znowu się rusza", not Net.input_locked and get_tree().get_nodes_in_group("rank_screen").is_empty())
	_check("awans w ciągu dnia nie podmienia tablicy", pc.market.map(func(e: Dictionary) -> String: return e["id"]) == ids)
	Company.server_sleep()
	await get_tree().process_frame
	var today: Array = pc.market.map(func(e: Dictionary) -> String: return JobBoard.house_id(JobBoard._place(JobBoard.get_offer(e["id"]))))
	_check("rano pięć ofert z oboma nowymi budynkami: %s" % [today], today.size() == 5 and "galeria" in today and "startup" in today)
	Company.server_sleep()
	await get_tree().process_frame
	_check("następnego dnia nowości już nie ma", pc.market.all(func(e: Dictionary) -> bool: return not JobBoard.get_offer(e["id"])["fresh"]))
	pc.get_parent().queue_free()
	DirAccess.remove_absolute(Company.save_path)


func _saves() -> void:
	Company.save_path = "user://test_progress_%d.cfg" % OS.get_process_id()
	Company.load_save()
	Company.renoma = 180
	Company.chronicle = {"houses": {"babcia": {"jobs": 2, "stars": 5, "stamps": []}}}
	Company.board_rank = 3
	Company._save()
	Company.renoma = 0
	Company.chronicle = {}
	Company.load_save()
	_check("zapis pamięta renomę, kronikę i rangę tablicy", Company.renoma == 180 and Company.house_log("babcia")["stars"] == 5 and Company.board_rank == 3 and Company.rank() == 4)
	# zapis sprzed obniżenia progu drugiej rangi: kartka i premia raz, przy pierwszym wejściu
	var late := ConfigFile.new()
	late.set_value("company", "money", 500)
	late.set_value("company", "jobs_done", 1)
	late.set_value("progress", "renoma", 25)
	late.save(Company.save_path)
	var got: Array = []
	var on_rank := func(from: int, to: int, bonus: int) -> void: got.append([from, to, bonus])
	Company.ranked_up.connect(on_rank)
	Company.load_save()
	Company.server_late_promotion()
	_check("zapis z 25 renomy: zaległy awans %s, konto %d" % [got, Company.money], got == [[1, 2, 400]] and Company.money == 900 and Company.shop.has("smar"))
	Company.load_save()
	Company.server_late_promotion()
	_check("i tylko raz", got.size() == 1 and Company.money == 900)
	late.set_value("progress", "renoma", 60)
	late.save(Company.save_path)
	Company.load_save()
	Company.server_late_promotion()
	_check("kto miał drugą rangę wcześniej, nie dostaje jej drugi raz", got.size() == 1 and Company.money == 500 and Company.rank() == 2)
	Company.ranked_up.disconnect(on_rank)
	# zapis sprzed progresji
	var cfg := ConfigFile.new()
	cfg.set_value("company", "money", 500)
	cfg.set_value("company", "jobs_done", 12)
	cfg.set_value("van", "owned", {"nitro": [1, 2]})
	cfg.set_value("van", "equipped", {"nitro": 2})
	cfg.set_value("gear", "shop_full", {"hak": 1, "folia": 2, "wytrych": 1})
	cfg.set_value("gear", "shop", {"hak": 1, "folia": 2, "wytrych": 1})
	cfg.set_value("jobs", "board", {"seed": 42, "market": [{"id": "b42_0", "left": 3, "taken": "", "done": false, "pay": 0}]})
	cfg.save(Company.save_path)
	Company.load_save()
	_check("stary zapis po 12 zleceniach: ranga %d, nitro zostaje" % Company.rank(), Company.renoma == 228 and Company.rank() == 4 and Company.equipped_level("nitro") == 2 and Company.owns("nitro", 2))
	_check("stara tablica dalej działa, a zamknięty towar zniknął z półek", not JobBoard.get_offer("b42_0").is_empty() and not Company.shop_full.has("hak"))
	Company.career = false
	_check("tryb „Wszystko otwarte”", Company.rank() == 10 and Company.buy_blocker("nitro", 3) == "Not enough money ($7,000 short)" and Company.is_open("app:darkweb"))
	Company.server_add_review({"stars": 5, "title": "x", "pay": 1}, {"job": JobBoard.generate(5)[0], "result": {"delivered": 4, "total": 4}})
	_check("bez rang nie ma renomy", Company.renoma == 228 and Company.last_gain.is_empty())


func _check(what: String, ok: bool) -> void:
	bad += int(not ok)
	print("OK  " if ok else "ZLE ", what)
