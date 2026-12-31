extends Node
## Autoload "Company": konto firmy i ulepszenia dostawczaka.
##
## Stan trzyma i zapisuje host (jeden z SLOTS zapisów, wybiera go w menu: use_slot), a każdą zmianę rozsyła wszystkim
## (tak jak Ledger). Klient ma tylko kopię do wyświetlania - jego własny zapis wraca,
## gdy sam zostanie hostem (poziom woła load_save() u hosta).
##   money    - konto firmy [zł]; wpływa tu wypłata za każde zakończone zlecenie
##   owned    - {kategoria: [kupione poziomy]} (poziom 0 = fabryczny, jest zawsze)
##   equipped - {kategoria: zamontowany poziom}
##   debt     - ile kredytu na założenie firmy zostało do spłaty (cel gry: zejść do zera)
##   day, day_jobs - który to dzień i ile zleceń dziś zrobionych (JOBS_PER_DAY dziennie, potem trzeba iść spać)
##   bankrupt - zabrakło na ratę: koniec gry, zostaje tylko nowa firma (server_new_company)
##   history  - ostatnie operacje na koncie [{t: czas unix, label, amount}] (aplikacja "Konto bankowe")
##   cash     - brudna gotówka spoza konta (w przyszłości: łupy z nocnych włamań, zakupy na darkwebie)
##   stash    - przedmioty kupione na darkwebie {id z DarkwebCatalog: ilość}
##   loot     - kryjówka: łupy przywiezione ze zleceń (lepkie ręce) [{name, kind, value, price}] -
##              sprzedaje je paser (server_fence), gotówkę pierze pralnia (server_launder)
##   reviews  - opinie klientów (ReviewWriter), z nich ocena firmy (reputation)
##   jobs_done - ile zleceń firma zrobiła (ranking)
##   rivals   - konkurencja (RivalCatalog): {id: {rep, jobs, taken, anger, slow, fix, truce, last}} -
##              taken = ile ofert nam podebrali; reszta to wojna firm (SabotageCatalog): wkurzenie,
##              ile zleceń mają przebite opony, ile przetargów "ustawionych", ile zleceń rozejmu,
##              przy którym naszym zleceniu (jobs_done) ostatnio ich sabotowaliśmy
##   hired_thief - firma, która nasłała złodzieja na następne zlecenie ("" = nikt)
##   hired_crew - firma, która zapowiedziała się ze swoim busem na następne zlecenie (RivalCrew)
##   crew_gap - ile zleceń minęło, odkąd ekipa konkurencji podjechała ostatnio
##   war_log  - ostatnie wydarzenia wojny firm [{t, text, bad}] (Darkweb -> Konkurencja)
##   shop     - co leży na regale w Siedzibie {id z GearCatalog: ile sztuk zostało}, shop_full = ile przyjechało;
##              nowa losowa dostawa po każdym zleceniu
##   kit      - kupiony sprzęt ekipy [{id, uses, tape?, xf?}] (spis robi GearWorld, xf = gdzie leży w Siedzibie)
##   renoma   - punkty progresji (ProgressCatalog), nigdy nie maleją; z nich ranga (rank), a ranga otwiera budynki, sprzęt i zasady gry
##   career   - false = tryb "Wszystko otwarte" (i kreatywny): bez rang, wszystko dostępne od początku
##   chronicle - kronika firmy: {houses: {budynek: {jobs, stars (najlepsza opinia), stamps: [pieczątki]}}, deeds: {wyczyn: licznik}}
##   board_rank - z jaką rangą powstała ostatnia tablica ofert (co doszło od tamtej pory, jest rano "nowością")
##   records  - rekordy minigierek w Siedzibie {gra: {name, score}} (MiniGame)
##   creative - tryb kreatywny (osobny zapis CREATIVE): bez kredytu, konto bez dna, wszystkie części i cały sprzęt od ręki
##   furniture - meble z listy, które stoją w Siedzibie w trybie kreatywnym [{kind, model, xf}] (spis robi BuildWorld)
##   extras   - ustawienia auta bez ceny, np. {"plate_text": "2GUY 1C"} (tekst tablicy), "wallpaper" (tapeta komputera)
## Kupno/montaż zgłasza stół warsztatowy (Workbench), który pilnuje, kto przy nim stoi.
## Spłatę kredytu i zakupy na darkwebie zgłasza komputer (request_* -> host); zakupy na darkwebie są
## na razie wyłączone flagą BLACK_MARKET_ENABLED - cała logika już jest.

signal changed
## Nowa opinia klienta (ReviewWriter) - u wszystkich, zaraz po rozliczeniu zlecenia.
signal review_added(review: Dictionary)
## Noc minęła (u wszystkich): zaczął się nowy dzień, paid = pobrana rata (0 = dziś nie było raty).
signal day_started(paid: int)
## Awans (u wszystkich): z której rangi na którą i ile premii. Po ostatniej randze from == to, a dochodzi kolejna Legenda.
signal ranked_up(from: int, to: int, bonus: int)
## Wyczyn zaliczony (u wszystkich): id z DeedCatalog, okleina jest już w warsztacie.
signal deed_done(id: String)
## Kredyt spłacony do zera (u wszystkich, raz na firmę).
signal loan_paid_off

## Sloty zapisu (menu: Graj). Pierwszy to dawny jedyny zapis.
const SLOTS: Array[String] = ["user://company.cfg", "user://company_2.cfg", "user://company_3.cfg"]
## Tryb kreatywny ma własny zapis obok slotów, więc nie rusza żadnej firmy. Numer w use_slot, slot_info i delete_slot.
const CREATIVE: int = 100
const CREATIVE_PATH: String = "user://company_creative.cfg"
const CREATIVE_MONEY: int = 999999      ## tyle jest na koncie i w gotówce po każdej operacji
var slot: int = 0
var save_path: String = SLOTS[0]        ## testy zapisują gdzie indziej, żeby nie ruszyć konta gracza
const START_MONEY: int = 2000

## Kredyt, który wspólnicy wzięli na start (siedziba, auto, papiery). Spłacenie = cel gry.
const LOAN_TOTAL: int = 100000
const LOAN_PARTS: Array = [
	["HQ (a warehouse, needs work)", 60000],
	["Van, pre-owned", 25000],
	["Paperwork, gear and insurance", 15000],
]
## Rytm gry: tyle zleceń dziennie, a co tyle dni bank ściąga ratę (w nocy, gdy ekipa idzie spać).
const JOBS_PER_DAY: int = 3
const DAYS_PER_RATE: int = 3
## Kolejne raty (razem LOAN_TOTAL). Typowe zlecenie płaci ok. 3500 zł, a na ratę jest 9 zleceń.
## Wpłata przed terminem zalicza się na najbliższe raty, więc nic nie przepada.
const LOAN_RATES: Array[int] = [10000, 15000, 20000, 25000, 30000]
## Usługi banku: lokata (jedna naraz), polisa na jedno zlecenie, odroczenie raty o dzień (raz na firmę).
const DEPOSIT_STEPS: Array[int] = [1000, 3000, 6000]
const DEPOSIT_DAYS: int = 2
const DEPOSIT_RATE: float = 0.08
const POLICY_PRICE: int = 400
const POLICY_PART: float = 0.5          ## polisa oddaje tyle szkód, które zostały na firmie
const DELAY_FEE: float = 0.1            ## opłata za odroczenie: część raty
const LOAN_BANK: String = "CardboardBank Inc."
## Zakupy w sklepie na darkwebie (płatne brudną gotówką).
const BLACK_MARKET_ENABLED: bool = true
const HISTORY_MAX: int = 40
## Ile opinii klientów pamiętamy (do pokazania). Ocena firmy liczy się ze WSZYSTKICH opinii -
## osobny licznik gwiazdek (stars_hist), który nie gubi starszych opinii.
const REVIEWS_MAX: int = 40
const DEFAULT_PLATE: String = "2GUY 1C"
const PLATE_MAX: int = 8

var creative: bool = false
var money: int = START_MONEY
var owned: Dictionary = {}
var equipped: Dictionary = {}
var debt: int = LOAN_TOTAL
var day: int = 1
var day_jobs: int = 0
var rate_no: int = 0                    ## która rata teraz (0 = pierwsza) i w noc po którym dniu ją biorą
var rate_day: int = DAYS_PER_RATE
var delay_used: bool = false
var deposit: Dictionary = {}            ## {amount, day: rano którego dnia wraca} albo pusty
var policy: bool = false                ## opłacona polisa na najbliższe (trwające) zlecenie
var bankrupt: bool = false
## Oferty na dziś ({seed, market} z JobComputer), {} = rano trzeba wylosować nowe. Tylko host, klientom rozsyła je komputer.
var board: Dictionary = {}
var _closing_down: bool = false         ## nowa firma założona, stary poziom już nic nie zapisuje
var history: Array = []
var cash: int = 0
var stash: Dictionary = {}
var loot: Array = []
## Ile najwyżej łupów mieści kryjówka (nadmiarowe przepadają - paser nie nadąża).
const LOOT_MAX: int = 80
## Półświatek: zaufanie z nocnych robót, ile dziennych zleceń policja jeszcze się przygląda i czy tej nocy już coś było.
var heist_rep: int = 0
var heat: int = 0
var night_done: bool = false
const HEAT_MAX: int = 4
## Dzisiejsze kasyno: {in: ile wymieniono na żetony, all_in, over: bank rozbity, na dziś koniec, bust: wszystko przegrane, bonus: wygrane z premią gry wieczoru, pool: żetony w puli}. Po spaniu puste.
var casino: Dictionary = {}
const CASINO_PART: float = 0.5          ## dzienny limit: taka część najbliższej raty
const CASINO_FREE: int = 15000          ## limit, gdy kredyt spłacony
var records: Dictionary = {}
var extras: Dictionary = {"plate_text": DEFAULT_PLATE}
## Opinie klientów, najnowsza pierwsza: {stars, text, name, variant, look, title, pay, t}.
var reviews: Array = []
## Ile opinii dostało 1..5 gwiazdek (indeks 0 = 1★) - od początku firmy.
var stars_hist: Array = [0, 0, 0, 0, 0]
var jobs_done: int = 0
var rivals: Dictionary = {}
var hired_thief: String = ""
var hired_crew: String = ""
var crew_gap: int = 0
var war_log: Array = []
var shop: Dictionary = {}
var shop_full: Dictionary = {}
var shop_seed: int = 0                  ## gdzie co stoi w sklepie (GearRack losuje z tego miejsca, u wszystkich tak samo)
var kit: Array = []
var renoma: int = 0
var career: bool = true
var chronicle: Dictionary = {}
var board_rank: int = 1
var paid_rank: int = 1            ## do której rangi firma dostała już kartkę awansu i premię (server_late_promotion)
## Renoma z ostatniego zlecenia (do podsumowania): {lines: [[za co, ile]], sum, from, to}. Idzie do graczy razem z opinią w stanie firmy, nie ma jej w zapisie.
var last_gain: Dictionary = {}
var furniture: Array = []
const WAR_LOG_MAX: int = 12


func _ready() -> void:
	use_slot(Settings.save_slot)


func owns(cat_id: String, lvl: int) -> bool:
	return creative or lvl == 0 or lvl in (owned.get(cat_id, []) as Array)


func equipped_level(cat_id: String) -> int:
	return int(equipped.get(cat_id, 0))


## Parametry auta z zamontowanymi częściami.
func van_params() -> Dictionary:
	return UpgradeCatalog.params(equipped)


# --- Progresja (ProgressCatalog) -----------------------------------------------------------------

func rank() -> int:
	return ProgressCatalog.rank_of(renoma) if career else ProgressCatalog.MAX_RANK


## Czy rzecz, budynek albo zasada pod tym kluczem jest już otwarta.
func is_open(key: String) -> bool:
	return not career or ProgressCatalog.rank_for(key) <= rank()


## Pusty tekst = otwarte; inaczej co napisać na kłódce.
func lock_text(key: String) -> String:
	return "" if is_open(key) else "Rank %d and up" % ProgressCatalog.rank_for(key)


## Pierwsze zlecenie w karierze: szef prowadzi za rękę (HudGuide), więc bez telefonów i zakładów.
func is_learning() -> bool:
	return career and jobs_done == 0


## Darkweb otwiera ranga albo pierwsza kradzież - paser sam się odzywa, bo inaczej nie byłoby czym ratować raty.
func app_lock(app_id: String) -> String:
	if app_id == "darkweb" and (chronicle.get("fence", false) or not loot.is_empty() or cash > 0):
		return ""
	return lock_text("app:" + app_id)


## Pusty tekst = klient chce z wami rozmawiać; inaczej czego brakuje (VIP: ranga i ocena).
func offer_blocker(offer: Dictionary) -> String:
	if rank() < int(offer.get("min_rank", 1)):
		return "Rank %d and up" % int(offer["min_rank"])
	return "" if good_enough(float(offer.get("min_rep", 0.0))) else "Rating too low"


## Host: renoma za zlecenie (ctx z JobComputer: job, result, dares, dares_of). Zwraca {lines, sum, from, to}.
func _server_gain(ctx: Dictionary, stars: int) -> Dictionary:
	var job: Dictionary = ctx.get("job", {})
	var result: Dictionary = ctx.get("result", {})
	var house: String = JobBoard.house_id(JobBoard._place(job)) if job.has("pickup") else ""
	var share: float = float(result.get("delivered", 0)) / maxf(float(result.get("total", 1)), 1.0)
	var seen: Dictionary = house_log(house)
	var lines: Array = ProgressCatalog.gain(int(job.get("level", 0)), share, stars, int(ctx.get("dares", 0)), int(ctx.get("dares_of", 0)), int(seen["jobs"]) == 0)
	if house != "" and share > 0.0:
		seen["jobs"] = int(seen["jobs"]) + 1
		seen["stars"] = maxi(int(seen["stars"]), stars)
		var fresh: Array = _new_stamps(seen["stamps"], ctx, stars) if is_open("rule:stamps") else []
		if not fresh.is_empty():
			seen["stamps"] = (seen["stamps"] as Array) + fresh
			lines.append(["Gold Stamps" if fresh.size() > 1 else "Gold Stamp", fresh.size() * ProgressCatalog.STAMP_GAIN])
		(chronicle.get_or_add("houses", {}) as Dictionary)[house] = seen
	var sum: int = 0
	for l: Array in lines:
		sum += int(l[1])
	if sum > 0 and has_old_friends():
		var more: int = ceili(sum * ProgressCatalog.OLD_FRIENDS)
		lines.append(["Old Friends", more])
		sum += more
	var from: int = renoma
	if career:
		_server_raise(sum)
	return {"lines": lines, "sum": sum, "from": from, "to": renoma} if career else {}


## Pieczątki zdobyte tym zleceniem, których budynek jeszcze nie ma: opinia 5★, komplet zakładów, wszystko całe (na złomie: w czasie).
func _new_stamps(had: Array, ctx: Dictionary, stars: int) -> Array:
	var job: Dictionary = ctx.get("job", {})
	var result: Dictionary = ctx.get("result", {})
	var all: bool = int(result.get("delivered", 0)) >= int(result.get("total", 1))
	var clean: bool = not result.get("late", false) if job.get("scrap", false) else int(ctx.get("damage", 0)) <= JobCatalog.cargo_value(job) * 0.05
	var out: Array = []
	for s: Array in [["stars", stars == 5], ["dares", int(ctx.get("dares_of", 0)) > 0 and int(ctx.get("dares", 0)) >= int(ctx["dares_of"])], ["clean", all and clean]]:
		if s[1] and not s[0] in had:
			out.append(s[0])
	return out


## Ile złotych pieczątek ma firma.
func stamp_count() -> int:
	return stamps_in(chronicle)


static func stamps_in(log: Dictionary) -> int:
	var n: int = 0
	for e: Dictionary in (log.get("houses", {}) as Dictionary).values():
		n += (e.get("stamps", []) as Array).size()
	return n


## Po bankructwie (albo w drugiej firmie) renoma rośnie szybciej, aż do rangi, którą ten gracz już kiedyś miał.
func has_old_friends() -> bool:
	return career and rank() < Settings.best_rank


## Najwyższa ranga gracza - tylko z prawdziwych zapisów, testy grają gdzie indziej.
func _note_best() -> void:
	if career and save_path in SLOTS:
		Settings.set_best_rank(rank())


## Wpis kroniki o budynku (kopia).
func house_log(house: String) -> Dictionary:
	var e: Dictionary = ((chronicle.get("houses", {}) as Dictionary).get(house, {}) as Dictionary).duplicate(true)
	return {"jobs": int(e.get("jobs", 0)), "stars": int(e.get("stars", 0)), "stamps": e.get("stamps", [])}


## Host: dolicza renomę, a przy awansie premię. Rozsyłka stanu należy do wołającego.
func _server_raise(points: int) -> void:
	var was: int = rank()
	var legend: int = ProgressCatalog.legend(renoma)
	renoma += maxi(points, 0)
	paid_rank = maxi(paid_rank, rank())
	var bonus: int = 0
	for r in range(was + 1, rank() + 1):
		bonus += r * ProgressCatalog.PROMOTION
	_note_best()
	var more: int = ProgressCatalog.legend(renoma) - maxi(legend, 1)
	if more > 0:
		bonus += more * ProgressCatalog.LEGEND_PAY
	if bonus <= 0:
		return
	money += bonus
	_log("Promotion bonus: %s" % ProgressCatalog.title(renoma), bonus)
	_server_ranked.call_deferred(was, rank(), bonus)  # po rozesłaniu stanu


## Host, po wejściu do Siedziby: próg rangi zmalał między wersjami gry i zapis przeskoczył wyżej sam. Kartka, premia i towar należą się tak samo.
func server_late_promotion() -> void:
	if not multiplayer.is_server() or not career or creative or paid_rank >= rank():
		return
	var was: int = paid_rank
	_roll_shop(was)
	paid_rank = rank()
	var bonus: int = 0
	for r in range(was + 1, paid_rank + 1):
		bonus += r * ProgressCatalog.PROMOTION
	money += bonus
	_log("Promotion bonus: %s" % ProgressCatalog.title(renoma), bonus)
	_server_commit()
	_server_ranked(was, paid_rank, bonus)


func _server_ranked(from: int, to: int, bonus: int) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_ranked(from, to, bonus)
	else:
		_rpc_ranked.rpc(from, to, bonus)


@rpc("authority", "call_local", "reliable")
func _rpc_ranked(from: int, to: int, bonus: int) -> void:
	ranked_up.emit(from, to, bonus)


# Wyczyny (DeedCatalog) - okleiny za głupoty.

func deed_count(id: String) -> float:
	return float((chronicle.get("deeds", {}) as Dictionary).get(id, 0))


## Pusty tekst = nie jest za wyczyn (albo już kupiona); inaczej za co się ją dostaje i ile już jest.
func deed_text(cat_id: String, lvl: int) -> String:
	var d: Dictionary = DeedCatalog.for_part(cat_id, lvl)
	if not career or d.is_empty() or owns(cat_id, lvl):
		return ""
	var have: String = DeedCatalog.progress(d, deed_count(d["id"]))
	return "For the feat: %s%s" % [d["text"], " (%s)" % have if have != "" else ""]


## Host: licznik wyczynu na `value` (add = dolicza). Po dojściu do celu okleina jest wasza. Rozsyłka stanu należy do wołającego.
func _server_deed(id: String, value: float, add: bool = true) -> void:
	var d: Dictionary = DeedCatalog.find(id)
	var have: float = deed_count(id)
	if not career or have >= float(d["goal"]):
		return
	var now: float = have + value if add else value
	(chronicle.get_or_add("deeds", {}) as Dictionary)[id] = snappedf(now, 0.1)
	if now < float(d["goal"]):
		return
	var list: Array = (owned.get("livery", []) as Array).duplicate()
	if not int(d["livery"]) in list:
		list.append(int(d["livery"]))
		owned["livery"] = list
	_server_deed_done.call_deferred(id)  # po rozesłaniu stanu


func _server_deed_done(id: String) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_deed(id)
	else:
		_rpc_deed.rpc(id)


@rpc("authority", "call_local", "reliable")
func _rpc_deed(id: String) -> void:
	deed_done.emit(id)


## Host: wyczyny ze zlecenia (ctx jak w _server_gain, do tego stats, events i fast z JobComputer).
func _server_job_deeds(ctx: Dictionary, stars: int) -> void:
	var job: Dictionary = ctx.get("job", {})
	var result: Dictionary = ctx.get("result", {})
	var events: Dictionary = ctx.get("events", {})
	var some: bool = int(result.get("delivered", 0)) > 0
	var all: bool = some and int(result.get("delivered", 0)) >= int(result.get("total", 1))
	if stars == 1:
		_server_deed("one_star", 1)
	if job.get("scrap", false) and some:
		_server_deed("scrap", 1)
	_server_deed("drift", float((ctx.get("stats", {}) as Dictionary).get("drift_time", 0.0)))
	if some and not result.get("late", false):
		_server_deed("punctual", 1)
	else:
		_server_deed("punctual", 0, false)
	if ctx.get("fast", false):
		_server_deed("fast", 1)
	if int(events.get("rival_beaten", 0)) > 0:
		_server_deed("rivals", 1)
	if job.get("contraband", false) and all and int(events.get("police_fines", 0)) == 0:
		_server_deed("clean_port", 1)
	if stars == 5 and job.has("pickup") and JobBoard.house_id(JobBoard._place(job)) == "sklep_zoologiczny":
		_server_deed("hamster", 1)
	_server_deed("everywhere", (chronicle.get("houses", {}) as Dictionary).size(), false)


## Host (F4, do testów): od razu następna ranga.
func server_next_rank() -> void:
	if multiplayer.is_server() and career:
		_server_raise(ProgressCatalog.stretch(renoma).y - renoma)
		_server_commit()


## Pusty tekst = można kupić; inaczej powód, dla którego nie.
func buy_blocker(cat_id: String, lvl: int) -> String:
	var info: Dictionary = UpgradeCatalog.level(cat_id, lvl)
	if info.is_empty():
		return "No such part"
	if owns(cat_id, lvl):
		return "Already bought"
	if not is_open(ProgressCatalog.part(cat_id, lvl)):
		return lock_text(ProgressCatalog.part(cat_id, lvl))
	if deed_text(cat_id, lvl) != "":
		return deed_text(cat_id, lvl)
	if UpgradeCatalog.category(cat_id)["tiered"] and not owns(cat_id, lvl - 1):
		return "Buy this first: %s" % UpgradeCatalog.level(cat_id, lvl - 1)["name"]
	if money < int(info["price"]):
		return "Not enough money ($%s short)" % CasinoCatalog.money(int(info["price"]) - money)
	return ""


# --- Tylko host ----------------------------------------------------------------------------

## Kupno od razu montuje część.
func server_buy(cat_id: String, lvl: int) -> bool:
	if not multiplayer.is_server() or buy_blocker(cat_id, lvl) != "":
		return false
	var info: Dictionary = UpgradeCatalog.level(cat_id, lvl)
	money -= int(info["price"])
	_log("Mod shop: %s" % info.get("name", "part"), -int(info["price"]))
	var list: Array = owned.get(cat_id, []).duplicate()
	list.append(lvl)
	owned[cat_id] = list
	equipped[cat_id] = lvl
	_server_commit()
	return true


func server_equip(cat_id: String, lvl: int) -> bool:
	if not multiplayer.is_server() or not owns(cat_id, lvl) or UpgradeCatalog.level(cat_id, lvl).is_empty():
		return false
	equipped[cat_id] = lvl
	_server_commit()
	return true


## Tapeta na firmowym komputerze (DesktopWallpaper.LIST), wspólna dla ekipy.
func wallpaper() -> String:
	return String(extras.get("wallpaper", DesktopWallpaper.LIST[0][0]))


func request_wallpaper(id: String) -> void:
	if multiplayer.is_server():
		_rpc_request_wallpaper(id)
	else:
		_rpc_request_wallpaper.rpc_id(1, id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_wallpaper(id: String) -> void:
	if multiplayer.is_server() and id != wallpaper() and DesktopWallpaper.LIST.any(func(w: Array) -> bool: return w[0] == id):
		extras["wallpaper"] = id
		_server_commit()


## Tekst tablicy rejestracyjnej (wielkie litery, cyfry, spacja i myślnik, do PLATE_MAX znaków).
func server_set_plate_text(text: String) -> bool:
	var clean: String = clean_plate(text)
	if not multiplayer.is_server() or clean == "":
		return false
	extras["plate_text"] = clean
	_server_commit()
	return true


static func clean_plate(text: String) -> String:
	var out: String = ""
	for ch in text.to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == " " or ch == "-":
			out += ch
	return out.strip_edges().substr(0, PLATE_MAX)


## Wypłata za zlecenie (może być ujemna - kary za szkody).
func server_add_money(amount: int, label: String = "Income") -> void:
	if not multiplayer.is_server() or amount == 0:
		return
	money += amount
	_log(label, amount)
	_server_commit()


# --- Sprzęt z regału --------------------------------------------------------------------------

## Pusty tekst = można kupić; inaczej powód, dla którego nie.
func gear_blocker(id: String) -> String:
	if not is_open("gear:" + id):
		return lock_text("gear:" + id)
	if int(shop.get(id, 0)) <= 0:
		return "Sold out. New delivery after the next job"
	if money < GearCatalog.price(id):
		return "Not enough money ($%s short)" % CasinoCatalog.money(GearCatalog.price(id) - money)
	return ""


func server_buy_gear(id: String) -> bool:
	if not multiplayer.is_server() or gear_blocker(id) != "":
		return false
	if not creative:                    # w trybie kreatywnym towar się nie kończy
		shop[id] = int(shop[id]) - 1
	money -= GearCatalog.price(id)
	_log("Gear: %s" % GearCatalog.label(id), -GearCatalog.price(id))
	_server_commit()
	return true


## Nowa dostawa na regał (po każdym zleceniu, server_add_review): losuje z tego, co otwarte. from = ranga sprzed zlecenia: co doszło od niej, na pewno przyjedzie.
func _roll_shop(from: int = ProgressCatalog.MAX_RANK) -> void:
	if creative:                        # cały asortyment naraz, zawsze na tych samych miejscach
		shop_full = {}
		for id: String in GearCatalog.ITEMS:
			if not GearCatalog.ITEMS[id].get("black", false):
				shop_full[id] = 1
		shop = shop_full.duplicate()
		shop_seed = 1
		return
	var fresh: Array = []
	for r in range(from + 1, rank() + 1):
		fresh.append_array(ProgressCatalog.RANKS[r - 1]["opens"])
	shop_full = GearCatalog.roll_stock(shop_full, rank(), fresh)
	shop = shop_full.duplicate()
	shop_seed = randi()


## Spis sprzętu ekipy: sam zapis, bez rozsyłania (gracze i tak widzą rzeczy na świecie).
func server_set_kit(list: Array) -> void:
	if multiplayer.is_server() and list != kit and not _closing_down:
		kit = list
		_save()


## Meble trybu kreatywnego: sam zapis, bez rozsyłania (jak server_set_kit).
func server_set_furniture(list: Array) -> void:
	if multiplayer.is_server() and creative and not _closing_down:
		furniture = list
		_save()


# --- Kredyt --------------------------------------------------------------------------------

## Ile kredytu już spłacono (0..1).
func loan_progress() -> float:
	return 1.0 - float(debt) / float(LOAN_TOTAL)


## Pusty tekst = można spłacić tyle; inaczej powód.
func repay_blocker(amount: int) -> String:
	if debt <= 0:
		return "Loan paid off!"
	if amount <= 0:
		return "Enter an amount"
	if money < mini(amount, debt):
		return "Not enough money in the account"
	return ""


## Prośba z komputera (każdy gracz) - decyduje host.
func request_repay(amount: int) -> void:
	if multiplayer.is_server():
		server_repay(amount)
	else:
		_rpc_request_repay.rpc_id(1, amount)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_repay(amount: int) -> void:
	server_repay(amount)


## Nadpłata większa niż dług jest przycinana.
func server_repay(amount: int) -> bool:
	if not multiplayer.is_server() or repay_blocker(amount) != "":
		return false
	var paid: int = mini(amount, debt)
	money -= paid
	debt -= paid
	_log("Loan Prepayment", -paid)
	if debt <= 0:
		_break_deposit()
	_server_commit()
	if debt <= 0:
		_server_event(true, 0)
	return true


# --- Dni i raty ------------------------------------------------------------------------------

## Ile bank ściągnie przy najbliższym terminie (wpłaty przed terminem już odjęte; 0 = rata z głowy).
func rate_due() -> int:
	var until: int = 0
	for i in mini(rate_no + 1, LOAN_RATES.size()):
		until += LOAN_RATES[i]
	return clampi(until - (LOAN_TOTAL - debt), 0, debt)


## Za ile dni rata (0 = dziś w nocy).
func days_to_rate() -> int:
	return maxi(rate_day - day, 0)


## Pieniądze, po które bank może sięgnąć: konto i lokata (w razie czego sam ją zerwie).
func funds() -> int:
	return money + int(deposit.get("amount", 0))


## Ile brakuje na dzisiejszą ratę (0 = starczy albo rata nie dziś).
func rate_short() -> int:
	return maxi(rate_due() - funds(), 0) if days_to_rate() == 0 and rate_due() > 0 else 0


static func when_text(days: int) -> String:
	return "today" if days <= 0 else ("tomorrow" if days == 1 else "in %d days" % days)


## Zlecenia na dziś zrobione - pora spać. Po spłacie kredytu nikt już nie liczy zleceń.
func day_over() -> bool:
	return debt > 0 and day_jobs >= JOBS_PER_DAY


## Pusty tekst = można iść spać (kończy dzień całej ekipie); inaczej powód. Wolno o każdej porze, byle nie w trakcie zlecenia.
func sleep_blocker() -> String:
	var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
	if pc != null and pc.accepted_job != "":
		return "Come back from the city first" if pc.is_free_roam() else "Finish the job first"
	return ""


## Ile zleceń można jeszcze dziś wziąć (po spłacie kredytu nikt tego nie liczy).
func jobs_left() -> int:
	return maxi(JOBS_PER_DAY - day_jobs, 0) if debt > 0 else 0


## Host: tablica ofert na dziś (JobComputer) - żeby wyjście z gry jej nie odświeżało.
func server_save_board(b: Dictionary) -> void:
	if multiplayer.is_server():
		board = b.duplicate(true)
		_save()


## Host: zlecenie rozliczone - liczy się do dzisiejszych.
func server_count_job() -> void:
	if multiplayer.is_server():
		policy = false  # polisa była na to jedno zlecenie
		day_jobs += 1 if debt > 0 else 0
		heat = maxi(0, heat - 1)
		_server_commit()


func request_sleep() -> void:
	if multiplayer.is_server():
		server_sleep()
	else:
		_rpc_request_sleep.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_sleep() -> void:
	server_sleep()


## Host: noc. W dniu raty bank sam bierze ją z konta; jak nie ma z czego - koniec firmy.
func server_sleep() -> bool:
	if not multiplayer.is_server() or bankrupt or sleep_blocker() != "":
		return false
	var last_day: bool = days_to_rate() == 0
	var due: int = rate_due() if last_day else 0
	if due > 0 and funds() < due:
		bankrupt = true
		_server_commit()
		return true
	if due > 0:
		if money < due:
			_break_deposit()
		money -= due
		debt -= due
		_log("Loan payment %d of %d" % [rate_no + 1, LOAN_RATES.size()], -due)
	if last_day and (due > 0 or debt > 0):
		rate_no += 1
		rate_day = day + DAYS_PER_RATE
	night_done = false
	day += 1
	day_jobs = 0
	casino = {}
	board = {}  # rano nowe oferty (JobComputer)
	if debt <= 0:
		_break_deposit()
	elif not deposit.is_empty() and day >= int(deposit["day"]):
		var back: int = deposit_payout(int(deposit["amount"]))
		money += back
		_log("Deposit with interest", back)
		deposit = {}
	_server_commit()
	_server_event(debt <= 0 and due > 0, due)
	return true


# --- Kasyno (CasinoDesk) ---------------------------------------------------------------------

## Ile dziś najwyżej można wymienić na żetony: połowa najbliższej raty.
func casino_limit() -> int:
	if debt <= 0 or rate_no >= LOAN_RATES.size():
		return CASINO_FREE
	return roundi(LOAN_RATES[rate_no] * CASINO_PART)


## Ile z limitu jeszcze zostało.
func casino_room() -> int:
	return maxi(casino_limit() - int(casino.get("in", 0)), 0)


## Host: zmiana stanu dzisiejszego kasyna; `move` = o tyle zmienia się konto (minus = kupione żetony).
func server_casino(change: Dictionary, move: int = 0, label: String = "") -> void:
	if not multiplayer.is_server():
		return
	casino.merge(change, true)
	if move != 0:
		money += move
		_log(label, move)
	_server_commit()


## Host: ekipa opróżniła sejf kasyna (stan rozsyła zaraz potem server_casino albo wypłata).
func server_bank_broken() -> void:
	if multiplayer.is_server():
		_server_deed("casino", 1)
		_server_commit()


## Host: żetony w puli i wykorzystane premie, tylko do zapisu (gdyby ktoś zamknął grę w środku partii).
func server_casino_note(pool: int, bonus: int) -> void:
	if multiplayer.is_server():
		casino["pool"] = pool
		casino["bonus"] = bonus
		_save()


# --- Usługi banku ----------------------------------------------------------------------------

static func deposit_payout(amount: int) -> int:
	return amount + roundi(amount * DEPOSIT_RATE / 10.0) * 10


## Zerwana lokata oddaje wpłatę bez odsetek.
func _break_deposit() -> void:
	if deposit.is_empty():
		return
	money += int(deposit["amount"])
	_log("Broken Deposit", int(deposit["amount"]))
	deposit = {}


## Ile kosztuje odroczenie najbliższej raty.
func delay_fee() -> int:
	return roundi(rate_due() * DELAY_FEE / 10.0) * 10


## Pusty tekst = usługa dostępna; inaczej powód. Usługi: "deposit" (amount), "break", "policy", "delay".
func service_blocker(id: String, amount: int = 0) -> String:
	if bankrupt:
		return "Account seized"
	if not is_open("bank:" + id):
		return lock_text("bank:" + id)
	match id:
		"deposit":
			if debt <= 0:
				return "Deposits are for borrowers only"
			if not deposit.is_empty():
				return "You already have a deposit"
			if not amount in DEPOSIT_STEPS or money < amount:
				return "Not enough money in the account"
		"break":
			if deposit.is_empty():
				return "You don't have a deposit"
		"policy":
			var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
			if policy:
				return "Your insurance is waiting for a job"
			if pc != null and pc.accepted_job != "" and not pc.is_free_roam():
				return "You buy insurance before the job"
			if money < POLICY_PRICE:
				return "Not enough money in the account"
		"delay":
			if debt <= 0:
				return "There's nothing left to extend"
			if delay_used:
				return "The bank only extends a payment once"
			if rate_due() <= 0:
				return "The next payment's already covered"
		_:
			return "No such service"
	return ""


func request_service(id: String, amount: int = 0) -> void:
	if multiplayer.is_server():
		server_service(id, amount)
	else:
		_rpc_request_service.rpc_id(1, id, amount)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_service(id: String, amount: int) -> void:
	server_service(id, amount)


func server_service(id: String, amount: int = 0) -> bool:
	if not multiplayer.is_server() or service_blocker(id, amount) != "":
		return false
	match id:
		"deposit":
			money -= amount
			deposit = {"amount": amount, "day": day + DEPOSIT_DAYS}
			_log("Deposit", -amount)
		"break":
			_break_deposit()
		"policy":
			money -= POLICY_PRICE
			policy = true
			_log("Job Insurance", -POLICY_PRICE)
		"delay":  # opłata może zrobić debet - to ostatnia deska ratunku
			var fee: int = delay_fee()
			money -= fee
			delay_used = true
			rate_day += 1
			_log("One-day payment extension", -fee)
	_server_commit()
	return true


func _server_event(paid_off: bool, paid: int) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_event(paid_off, paid)
	else:
		_rpc_event.rpc(paid_off, paid)


@rpc("authority", "call_local", "reliable")
func _rpc_event(paid_off: bool, paid: int) -> void:
	if paid_off:
		loan_paid_off.emit()
	else:
		day_started.emit(paid)


## Host: wszystko od zera (konto, auto, sprzęt, opinie, kredyt) i poziom wczytany na nowo u wszystkich.
func server_new_company() -> void:
	if not multiplayer.is_server():
		return
	var mode: bool = career
	SafeConfig.wipe(save_path)
	load_save()
	career = mode
	_roll_shop()
	_save()
	_closing_down = true  # do load_save() w nowym poziomie
	Net.restart_level()


# --- Czarny rynek (darkweb) ------------------------------------------------------------------

## Sprzęt z darkwebu to zwykłe przedmioty (GearItem): leżą w Siedzibie, w kieszeniach albo na kimś.
func stash_count(item_id: String) -> int:
	var gear := GearWorld.of(get_tree())
	return gear._count_of(item_id) if gear != null else int(stash.get(item_id, 0))


func black_buy_blocker(item_id: String) -> String:
	var item: Dictionary = DarkwebCatalog.item(item_id)
	if item.is_empty():
		return "No such item"
	if not BLACK_MARKET_ENABLED:
		return "Seller is temporarily offline"
	if stash_count(item_id) >= int(item.get("max", 1)):
		return "You've got enough of those"
	if cash < int(item["price"]):
		return "Not enough cash ($%s short)" % CasinoCatalog.money(int(item["price"]) - cash)
	return ""


func request_black_buy(item_id: String) -> void:
	if multiplayer.is_server():
		server_black_buy(item_id)
	else:
		_rpc_request_black_buy.rpc_id(1, item_id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_black_buy(item_id: String) -> void:
	server_black_buy(item_id)


func server_black_buy(item_id: String) -> bool:
	if not multiplayer.is_server() or black_buy_blocker(item_id) != "":
		return false
	cash -= int(DarkwebCatalog.item(item_id)["price"])
	var gear := GearWorld.of(get_tree())
	if gear != null:
		gear.server_spawn({"id": item_id, "uses": 0}, gear._home_spot(item_id))
		_server_alert("There's a package by the gear rack: %s" % DarkwebCatalog.item(item_id)["name"], "CartoonGreen")
	_server_commit()
	return true


## Brudna gotówka (np. łup sprzedany paserowi). Nie trafia do historii banku - po to jest brudna.
func server_add_cash(amount: int) -> void:
	if not multiplayer.is_server() or amount == 0:
		return
	cash = maxi(0, cash + amount)
	_server_commit()


# --- Lepkie ręce: kryjówka, paser, pralnia ------------------------------------------------------

## Host, po zleceniu (LootTracker.outcome): gotówka do brudnej kasy, fanty do kryjówki.
func server_add_loot(outcome: Dictionary) -> void:
	if not multiplayer.is_server() or outcome.is_empty():
		return
	var any: bool = false
	if int(outcome.get("cash", 0)) > 0:
		cash += int(outcome["cash"])
		any = true
	for it: Dictionary in outcome.get("hideout", []):
		if loot.size() < LOOT_MAX:
			loot.append(it.duplicate())
			any = true
	if any and app_lock("darkweb") == "" and not is_open("app:darkweb") and not chronicle.get("fence", false):
		chronicle["fence"] = true
		get_tree().create_timer(SabotageCatalog.RETALIATE_DELAY).timeout.connect(_server_alert.bind(
				"Unknown number: \"Something stick to your fingers? Get in touch, use the computer.\" There's a dark web icon on the desktop", "CartoonGreen"))
	if any:
		_server_commit()


## Ile paser da za wszystko w kryjówce.
func fence_total() -> int:
	var sum: int = 0
	for it: Dictionary in loot:
		sum += int(it.get("price", 0))
	return sum


func fence_blocker() -> String:
	return "Nothing in the stash" if loot.is_empty() else ""


func request_fence() -> void:
	if multiplayer.is_server():
		server_fence()
	else:
		_rpc_request_fence.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_fence() -> void:
	server_fence()


## Paser zabiera wszystko z kryjówki i płaci gotówką.
func server_fence() -> bool:
	if not multiplayer.is_server() or fence_blocker() != "":
		return false
	var paid: int = fence_total()
	cash += paid
	loot.clear()
	_server_alert("The fence took the loot: +$%s in cash" % CasinoCatalog.money(paid), "CartoonGreen")
	_server_commit()
	return true


## Host, po włamaniu (HeistSession.server_settle): gotówka, fanty do kryjówki, zaufanie i uwaga policji.
func server_heist_result(r: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var owed: int = int(r["bail"])
	cash += int(r["cash"])
	var from_cash: int = mini(cash, owed)
	cash -= from_cash
	if owed > from_cash:
		money -= owed - from_cash
		_log("Bail and fines", from_cash - owed)
	for it: Dictionary in r["hideout"]:
		if loot.size() < LOOT_MAX:
			loot.append(it)
	if r["ok"]:
		_server_deed("burglar", 1)
		heist_rep += 2 if r["prize"] else 1
	heat = mini(HEAT_MAX, heat + int(r["heat"]))
	_server_commit()


## Host: po nocnej robocie dzień się kończy - zostaje tylko sen.
func server_end_night() -> void:
	night_done = true
	if debt > 0:
		day_jobs = maxi(day_jobs, JOBS_PER_DAY)
	_server_commit()


func launder_blocker() -> String:
	return "No dirty cash" if cash <= 0 else ""


## Ile wróci na konto z wypranej gotówki.
func launder_amount() -> int:
	return floori(cash * LootCatalog.LAUNDER_KEEP)


func request_launder() -> void:
	if multiplayer.is_server():
		server_launder()
	else:
		_rpc_request_launder.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_launder() -> void:
	server_launder()


## Pralnia: brudna gotówka wraca na konto jako faktura "za doradztwo" (pralnia bierze swoje).
func server_launder() -> bool:
	if not multiplayer.is_server() or launder_blocker() != "":
		return false
	var clean: int = launder_amount()
	_server_deed("laundry", cash)
	cash = 0
	money += clean
	_log("Invoice: consulting services (Golden Handshake Consulting)", clean)
	_server_commit()
	return true


# --- Sabotaż i wojna firm (SabotageCatalog) ------------------------------------------------

## Pusty tekst = można kupić tę usługę na tę firmę; inaczej powód.
func sabotage_blocker(rival_id: String, service_id: String) -> String:
	var sv: Dictionary = SabotageCatalog.service(service_id)
	if sv.is_empty() or RivalCatalog.find(rival_id).is_empty():
		return "No such service"
	if not is_open("rule:sabotage"):
		return lock_text("rule:sabotage")
	if rival_value(rival_id, "last") == jobs_done:
		return "You've messed with them enough for one day. Wait till after your next job"
	if service_id == "tires" and rival_value(rival_id, "slow") > 0:
		return "They're still driving on spares"
	if service_id == "tax_call" and rival_value(rival_id, "fix") > 0:
		return "The IRS is already sitting in their office"
	if money < int(sv["price"]):
		return "Not enough money in the account ($%s short)" % CasinoCatalog.money(int(sv["price"]) - money)
	return ""


func request_sabotage(rival_id: String, service_id: String) -> void:
	if multiplayer.is_server():
		server_sabotage(rival_id, service_id)
	else:
		_rpc_request_sabotage.rpc_id(1, rival_id, service_id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_sabotage(rival_id: String, service_id: String) -> void:
	server_sabotage(rival_id, service_id)


## Host: zapłata (przez słupa - w banku niewinna faktura), potem efekt albo wpadka.
func server_sabotage(rival_id: String, service_id: String) -> bool:
	if not multiplayer.is_server() or sabotage_blocker(rival_id, service_id) != "":
		return false
	var sv: Dictionary = SabotageCatalog.service(service_id)
	var price: int = int(sv["price"])
	var firm: String = RivalCatalog.display_name(rival_id)
	money -= price
	_log(String(sv["bank_label"]), -price)
	var st: Dictionary = rival_state(rival_id).duplicate()
	st["last"] = jobs_done
	st["truce"] = 0  # rozejm zerwany
	var busted: bool = randf() < float(sv["bust"])
	if busted:
		var fine: int = roundi(price * SabotageCatalog.FINE_MULT / 100.0) * 100
		money -= fine
		_log("Fine: unfair competition", -fine)
		st["anger"] = mini(100, int(st.get("anger", 0)) + roundi(int(sv["anger"]) * SabotageCatalog.BUST_ANGER_MULT))
		rivals[rival_id] = st
		var names: Array[String] = SabotageCatalog.BUST_NAMES
		var lines: Array = SabotageCatalog.BUST_REVIEWS[service_id]
		_server_fake_review(lines[randi() % lines.size()],
				names[randi() % names.size()], "Video on the internet")
		_war_event("BUSTED doing \"%s\" to %s. That's a $%d fine, and they know it was you." % [sv["name"], firm, fine], true)
		_server_alert("Busted! Your sabotage of %s got out, that's a $%d fine" % [firm, fine], "CartoonRed")
		_server_commit()
		return true
	st["anger"] = mini(100, int(st.get("anger", 0)) + int(sv["anger"]))
	match service_id:
		"fake_reviews":
			st["rep"] = snappedf(maxf(1.5, float(st["rep"]) - SabotageCatalog.FAKE_REVIEW_DROP), 0.01)
			_war_event("The troll farm did its thing: %s drops to %s★." % [firm, RivalCatalog.fmt(st["rep"])], false)
		"tires":
			st["slow"] = SabotageCatalog.SLOW_JOBS
			var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
			if pc != null:
				pc.server_slow_rival.call_deferred(rival_id)  # po zapisie stanu (rival_value już > 0)
			_war_event("%s is on flat tires. They'll grab jobs slower for %d jobs." % [firm, SabotageCatalog.SLOW_JOBS], false)
		"tax_call":
			st["fix"] = 1
			_war_event("The IRS walked into %s. The next bid against them is yours." % firm, false)
	rivals[rival_id] = st
	_server_alert("Sabotage successful: %s (%s)" % [sv["name"], firm], "CartoonGreen")
	_server_commit()
	return true


## Pusty tekst = można kupić rozejm; inaczej powód.
func truce_blocker(rival_id: String) -> String:
	if RivalCatalog.find(rival_id).is_empty():
		return "No such company"
	var anger: int = rival_value(rival_id, "anger")
	if anger <= 0:
		return "They don't hold a grudge against you"
	if money < SabotageCatalog.truce_price(anger):
		return "Not enough money in the account"
	return ""


func request_truce(rival_id: String) -> void:
	if multiplayer.is_server():
		server_truce(rival_id)
	else:
		_rpc_request_truce.rpc_id(1, rival_id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_truce(rival_id: String) -> void:
	server_truce(rival_id)


func server_truce(rival_id: String) -> bool:
	if not multiplayer.is_server() or truce_blocker(rival_id) != "":
		return false
	var st: Dictionary = rival_state(rival_id).duplicate()
	var price: int = SabotageCatalog.truce_price(int(st.get("anger", 0)))
	money -= price
	_log("Business entertainment (alcohol)", -price)
	st["anger"] = 0
	st["truce"] = SabotageCatalog.TRUCE_JOBS
	rivals[rival_id] = st
	if hired_thief == rival_id:
		hired_thief = ""
	if hired_crew == rival_id:
		hired_crew = ""
	_war_event("Truce with %s: a bottle, an envelope and a handshake. Peace for %d jobs." % [
			RivalCatalog.display_name(rival_id), SabotageCatalog.TRUCE_JOBS], false)
	_server_commit()
	return true


## Host: po zleceniu każda wkurzona firma (bez rozejmu) może oddać.
## `from` = firma, która wtedy grała: host mógł w międzyczasie wyjść do menu i wczytać inny zapis.
func _server_retaliations(from: int = slot) -> void:
	if not multiplayer.is_server() or from != slot:
		return
	var any: bool = false
	for info: Dictionary in RivalCatalog.RIVALS:
		var id: String = info["id"]
		var st: Dictionary = rival_state(id).duplicate()
		var anger: int = int(st.get("anger", 0))
		if anger <= 0 or int(st.get("truce", 0)) > 0 or randf() >= anger * SabotageCatalog.RETALIATE_RATE:
			continue
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var kind: String = SabotageCatalog.roll_retaliation(rng)
		if (kind == "thief" and hired_thief != "") or (kind == "crew" and hired_crew != ""):
			kind = "bad_review"
		_server_retaliate(id, kind)
		st = rival_state(id).duplicate()
		st["anger"] = maxi(0, int(st.get("anger", 0)) - SabotageCatalog.VENT)
		rivals[id] = st
		any = true
	if any:
		_server_commit()


func _server_retaliate(rival_id: String, kind: String) -> void:
	var firm: String = RivalCatalog.display_name(rival_id)
	match kind:
		"bad_review":
			var names: Array[String] = SabotageCatalog.TROLL_NAMES
			_server_fake_review(SabotageCatalog.TROLL_REVIEWS[randi() % SabotageCatalog.TROLL_REVIEWS.size()] % firm,
					names[randi() % names.size()], "Online review")
			_war_event("%s hits back: a fake 1★ review about you." % firm, true)
			_server_alert("%s left you a fake 1★ review" % firm, "CartoonRed")
		"steal_offer":
			var pc := get_tree().get_first_node_in_group("job_computer") as JobComputer
			if pc == null or not pc.server_rival_steal(rival_id):
				_server_retaliate(rival_id, "bad_review")
				return
			_war_event("%s poached a client off your job board." % firm, true)
		"break_in":
			var loss: int = mini(maxi(money, 0), roundi(randi_range(SabotageCatalog.BREAK_IN.x, SabotageCatalog.BREAK_IN.y) / 10.0) * 10)
			if loss <= 0:
				_server_retaliate(rival_id, "bad_review")
				return
			money -= loss
			_log("HQ break-in (cash box)", -loss)
			_war_event("HQ break-in! A cash box with $%d is gone. There's a %s sticker on the door." % [loss, firm], true)
			_server_alert("HQ break-in! $%d stolen (signed: %s)" % [loss, firm], "CartoonRed")
		"thief":
			hired_thief = rival_id
			_war_event("Word is that %s is sending a thief to your next job." % firm, true)
			_server_alert("Rumor: %s is sending a thief to your next job" % firm, "CartoonYellow")
		"crew":
			hired_crew = rival_id
			_war_event("The %s crew says they'll do your next job for you. With their van." % firm, true)
			_server_alert("Rumor: the %s crew will show up with a van at your next job" % firm, "CartoonYellow")


## Host: przetarg wygrany dzięki kontroli skarbowej u konkurencji.
func server_use_fix(rival_id: String) -> void:
	if not multiplayer.is_server():
		return
	var st: Dictionary = rival_state(rival_id).duplicate()
	st["fix"] = 0
	rivals[rival_id] = st
	_server_commit()


## Host: złodziej nasłany przez konkurencję wyruszył (PedThief) - plotka się spełniła.
func server_take_hired_thief() -> String:
	if not multiplayer.is_server() or hired_thief == "":
		return ""
	var id: String = hired_thief
	hired_thief = ""
	_server_commit()
	return id


## Host, na starcie zlecenia: numer firmy (RivalCatalog.RIVALS), której ekipa podjedzie podbierać meble
## (RivalCrew), albo -1. Im dawniej ktoś był i im bardziej wkurzona konkurencja, tym pewniej.
func server_rival_crew(job: Dictionary) -> int:
	if not multiplayer.is_server() or job.get("scrap", false) or jobs_done < SabotageCatalog.CREW_FROM_JOB or not is_open("rule:crew"):
		return -1
	crew_gap += 1
	var weights: Array[float] = []
	var total: float = 0.0
	var angriest: int = 0
	for info: Dictionary in RivalCatalog.RIVALS:
		var id: String = info["id"]
		var w: float = 0.0
		if rival_value(id, "truce") <= 0:
			var anger: int = rival_value(id, "anger")
			angriest = maxi(angriest, anger)
			w = 1.0 + anger * 0.05 + (1.5 if String(job.get("rival", "")) == id else 0.0)
		weights.append(w)
		total += w
	if hired_crew != "":
		return RivalCatalog.index_of(hired_crew)
	if total <= 0.0 or randf() >= SabotageCatalog.crew_chance(crew_gap, angriest):
		return -1
	var x: float = randf() * total
	for i in weights.size():
		x -= weights[i]
		if x < 0.0 and weights[i] > 0.0:
			return i
	return -1


## Host: ich bus właśnie wyruszył.
func server_rival_crew_came() -> void:
	if not multiplayer.is_server():
		return
	crew_gap = 0
	hired_crew = ""
	_server_commit()


## Host: jak im poszło - ile rzeczy wywieźli (0 = pogoniliście ich).
func server_rival_crew_done(rival_id: String, count: int, loss: int) -> void:
	if not multiplayer.is_server():
		return
	var firm: String = RivalCatalog.display_name(rival_id)
	var st: Dictionary = rival_state(rival_id).duplicate()
	var anger: int = int(st.get("anger", 0))
	if count > 0:
		st["anger"] = maxi(0, anger - SabotageCatalog.VENT)
		_war_event("The %s crew showed up at your job and drove off with $%d worth of stuff (%d items)." % [firm, loss, count], true)
	else:
		st["anger"] = mini(100, anger + SabotageCatalog.CREW_BEATEN_ANGER)
		_war_event("The %s crew tried to take your furniture. They went home with an empty van and bruises." % firm, false)
	rivals[rival_id] = st
	_server_commit()


## Opinia spoza zlecenia (troll konkurencji, świadek wpadki) - liczy się do oceny firmy.
func _server_fake_review(text: String, author: String, title: String) -> void:
	var review: Dictionary = {"stars": 1, "text": text, "name": author, "variant": Pedestrian.housed(randi()),  # wygląd autora
			"look": randi_range(0, 3), "title": title, "pay": 0, "day": day, "sub": title + "  •  no job",
			"t": int(Time.get_unix_time_from_system())}
	reviews.push_front(review)
	stars_hist[0] += 1
	if reviews.size() > REVIEWS_MAX:
		reviews.resize(REVIEWS_MAX)


func _war_event(text: String, bad: bool) -> void:
	war_log.push_front({"t": int(Time.get_unix_time_from_system()), "text": text, "bad": bad})
	if war_log.size() > WAR_LOG_MAX:
		war_log.resize(WAR_LOG_MAX)


func _server_alert(text: String, style: String) -> void:
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_alert(text, style)
	else:
		_rpc_alert.rpc(text, style)


@rpc("authority", "call_local", "reliable")
func _rpc_alert(text: String, style: String) -> void:
	get_tree().call_group("hud", "show_alert", text, style)


# --- Synchronizacja ---------------------------------------------------------------------------

func _log(label: String, amount: int) -> void:
	if creative:                        # konto i tak zaraz wraca do pełna
		return
	history.push_front({"t": int(Time.get_unix_time_from_system()), "label": label, "amount": amount, "day": day})
	if history.size() > HISTORY_MAX:
		history.resize(HISTORY_MAX)


## Ocena firmy: średnia gwiazdek z ostatnich opinii (0 = jeszcze żadnej).
func reputation() -> float:
	var n: int = review_total()
	if n == 0:
		return 0.0
	var sum: float = 0.0
	for i in 5:
		sum += float(int(stars_hist[i]) * (i + 1))
	return sum / n


## Liczba wszystkich opinii (także tych starszych niż pamiętane REVIEWS_MAX).
func review_total() -> int:
	var n: int = 0
	for c in stars_hist:
		n += int(c)
	return n


## Ile opinii po 5 gwiazdek z rzędu podniesie średnią do `target`. 0 = już jest.
func fives_to(target: float) -> int:
	var n: int = review_total()
	if n == 0:
		return 0 if rating() >= target else 1
	return maxi(0, ceili(n * (target - reputation()) / maxf(5.0 - target, 0.01) - 0.001))


## Licznik gwiazdek z pamiętanych opinii (stary zapis bez licznika albo uszkodzony).
func _hist_from_reviews() -> Array:
	var hist: Array = [0, 0, 0, 0, 0]
	for r: Dictionary in reviews:
		hist[clampi(int(r.get("stars", 1)), 1, 5) - 1] += 1
	return hist


static func _sum(a: Array) -> int:
	var n: int = 0
	for c in a:
		n += int(c)
	return n


## Ocena do porównań z konkurencją (przetargi, ranking): bez opinii - jak nowa firma.
func rating() -> float:
	return reputation() if not reviews.is_empty() else RivalCatalog.NEW_COMPANY_REP


## Czy klient, który wymaga takiej oceny (VIP), weźmie naszą firmę.
func good_enough(min_rep: float) -> bool:
	return creative or rating() >= min_rep


## Stan konkurencyjnej firmy {rep, jobs, taken} (domyślny z RivalCatalog, jeśli brak w zapisie).
func rival_state(rival_id: String) -> Dictionary:
	if rivals.has(rival_id):
		return rivals[rival_id]
	var info: Dictionary = RivalCatalog.find(rival_id)
	return {"rep": float(info.get("rep", 3.0)), "jobs": int(info.get("jobs", 0)), "taken": 0}


## Pole stanu firmy z domyślną wartością (stare zapisy nie mają pól wojny firm).
func rival_value(rival_id: String, key: String) -> int:
	return int(rival_state(rival_id).get(key, -1 if key == "last" else 0))


## Host: konkurencja zgarnęła nam ofertę (minął czas albo przegrany przetarg).
func server_rival_took(rival_id: String) -> void:
	if not multiplayer.is_server() or RivalCatalog.find(rival_id).is_empty():
		return
	var st: Dictionary = rival_state(rival_id).duplicate()
	st["jobs"] = int(st["jobs"]) + 1
	st["taken"] = int(st["taken"]) + 1
	rivals[rival_id] = st
	_server_commit()


## Host: konkurencja też pracuje - po każdym naszym zleceniu robi kilka swoich, a jej ocena
## waha się wokół jej poziomu (RivalCatalog.rep).
func _server_rivals_work() -> void:
	for info: Dictionary in RivalCatalog.RIVALS:
		var st: Dictionary = rival_state(info["id"]).duplicate()
		st["jobs"] = int(st["jobs"]) + randi_range(0, 3)
		st["anger"] = maxi(0, int(st.get("anger", 0)) - SabotageCatalog.ANGER_DECAY)
		st["slow"] = maxi(0, int(st.get("slow", 0)) - 1)
		st["truce"] = maxi(0, int(st.get("truce", 0)) - 1)
		var rep: float = lerpf(float(st["rep"]), float(info["rep"]), 0.2) + randf_range(-0.25, 0.25)
		st["rep"] = snappedf(clampf(rep, 1.5, 4.9), 0.01)
		rivals[info["id"]] = st


## Host: zapisuje opinię klienta (= zlecenie zakończone) i pokazuje ją wszystkim. Z opinii liczy się renoma, a po awansie
## przyjeżdża już nowy sprzęt, więc dostawa na regał też jest dopiero tu.
func server_add_review(review: Dictionary, ctx: Dictionary = {}) -> void:
	if not multiplayer.is_server():
		return
	var was: int = rank()
	last_gain = _server_gain(ctx, clampi(int(review.get("stars", 1)), 1, 5))
	_server_job_deeds(ctx, clampi(int(review.get("stars", 1)), 1, 5))
	_roll_shop(was)
	jobs_done += 1
	_server_rivals_work()
	reviews.push_front(review)
	stars_hist[clampi(int(review.get("stars", 1)), 1, 5) - 1] += 1
	if reviews.size() > REVIEWS_MAX:
		reviews.resize(REVIEWS_MAX)
	_server_commit()
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		_rpc_review(review)
	else:
		_rpc_review.rpc(review)
	# Wojna firm: wkurzona konkurencja oddaje chwilę po rozliczeniu (osobny komunikat).
	get_tree().create_timer(SabotageCatalog.RETALIATE_DELAY).timeout.connect(_server_retaliations.bind(slot))


@rpc("authority", "call_local", "reliable")
func _rpc_review(review: Dictionary) -> void:
	review_added.emit(review)


## Wyślij stan graczowi, który właśnie wczytał poziom.
func server_send_to(peer_id: int) -> void:
	if multiplayer.is_server() and peer_id != multiplayer.get_unique_id():
		_rpc_set_state.rpc_id(peer_id, _state())


func _state() -> Dictionary:
	return {"creative": creative, "money": money, "owned": owned, "equipped": equipped, "debt": debt,
			"day": day, "day_jobs": day_jobs, "rate_no": rate_no, "rate_day": rate_day, "delay_used": delay_used,
			"deposit": deposit, "policy": policy, "bankrupt": bankrupt, "history": history, "cash": cash, "stash": stash, "loot": loot, "extras": extras, "reviews": reviews,
			"renoma": renoma, "career": career, "chronicle": chronicle, "last_gain": last_gain,
			"casino": casino, "heist_rep": heist_rep, "heat": heat, "night_done": night_done,
			"stars_hist": stars_hist, "jobs_done": jobs_done, "rivals": rivals,
			"hired_thief": hired_thief, "hired_crew": hired_crew, "war_log": war_log, "shop": shop, "shop_full": shop_full, "shop_seed": shop_seed, "records": records}


## Host: wynik minigierki. true = pobity rekord (lower = mniej znaczy lepiej).
func server_record(id: String, who: String, score: int, lower: bool = false) -> bool:
	var old: Dictionary = records.get(id, {})
	if not old.is_empty() and (score >= int(old["score"]) if lower else score <= int(old["score"])):
		return false
	server_set_record(id, who, score)
	return true


func server_set_record(id: String, who: String, score: int) -> void:
	records[id] = {"name": who, "score": score}
	_server_commit()


func _server_commit() -> void:
	if cash > deed_count("stash"):
		_server_deed("stash", cash, false)
	_top_up()
	_save()
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		changed.emit()
	else:
		_rpc_set_state.rpc(_state())
		changed.emit()


## Tryb kreatywny: pieniądze się nie kończą, kredytu nie ma.
func _top_up() -> void:
	if creative:
		money = CREATIVE_MONEY
		cash = CREATIVE_MONEY
		debt = 0


@rpc("authority", "call_remote", "reliable")
func _rpc_set_state(state: Dictionary) -> void:
	creative = bool(state.get("creative", false))
	money = int(state.get("money", money))
	owned = state.get("owned", owned)
	equipped = state.get("equipped", equipped)
	debt = int(state.get("debt", debt))
	day = int(state.get("day", day))
	day_jobs = int(state.get("day_jobs", day_jobs))
	rate_no = int(state.get("rate_no", rate_no))
	rate_day = int(state.get("rate_day", rate_day))
	delay_used = bool(state.get("delay_used", delay_used))
	deposit = state.get("deposit", deposit)
	policy = bool(state.get("policy", policy))
	bankrupt = bool(state.get("bankrupt", bankrupt))
	history = state.get("history", history)
	cash = int(state.get("cash", cash))
	stash = state.get("stash", stash)
	loot = state.get("loot", loot)
	renoma = int(state.get("renoma", renoma))
	career = bool(state.get("career", career))
	chronicle = state.get("chronicle", chronicle)
	last_gain = state.get("last_gain", last_gain)
	heist_rep = int(state.get("heist_rep", heist_rep))
	heat = int(state.get("heat", heat))
	casino = state.get("casino", casino)
	night_done = bool(state.get("night_done", night_done))
	extras = state.get("extras", extras)
	records = state.get("records", records)
	reviews = state.get("reviews", reviews)
	stars_hist = state.get("stars_hist", stars_hist)
	jobs_done = int(state.get("jobs_done", jobs_done))
	rivals = state.get("rivals", rivals)
	hired_thief = String(state.get("hired_thief", hired_thief))
	hired_crew = String(state.get("hired_crew", hired_crew))
	war_log = state.get("war_log", war_log)
	shop = state.get("shop", shop)
	shop_full = state.get("shop_full", shop_full)
	shop_seed = int(state.get("shop_seed", shop_seed))
	changed.emit()


# --- Zapis ---------------------------------------------------------------------------------

static func slot_path(index: int) -> String:
	return CREATIVE_PATH if index == CREATIVE else SLOTS[index]


## Przełącza na zapis nr `index` (albo CREATIVE). Nowa firma powstaje na dysku dopiero przy starcie gry (ensure_saved).
func use_slot(index: int) -> void:
	slot = index if index == CREATIVE else clampi(index, 0, SLOTS.size() - 1)
	save_path = slot_path(slot)
	Settings.set_save_slot(slot)
	load_save()
	_note_best()  # też firma sprzed progresji


## Tryb nowej firmy (menu), zanim powstanie jej zapis: kariera albo wszystko otwarte od początku.
func set_mode(with_ranks: bool) -> void:
	career = with_ranks
	_roll_shop()


func ensure_saved() -> void:
	if not SafeConfig.exists(save_path):
		_save()


func delete_slot(index: int) -> void:
	SafeConfig.wipe(slot_path(index))
	if index == slot:
		load_save()


## Skrót zapisu do menu; {} = pusty slot.
static func slot_info(index: int) -> Dictionary:
	var cfg := SafeConfig.read(slot_path(index))
	if cfg == null:
		return {}
	var stars: Variant = cfg.get_value("company", "stars_hist", [])
	var reviews_list: Variant = cfg.get_value("company", "reviews", [])
	var rated: int = 0
	var sum: int = 0
	if stars is Array:
		for i in stars.size():
			rated += int(stars[i])
			sum += int(stars[i]) * (i + 1)
	return {"day": maxi(int(cfg.get_value("loan", "day", 1)), 1), "money": int(cfg.get_value("company", "money", START_MONEY)),
		"debt": clampi(int(cfg.get_value("loan", "debt", LOAN_TOTAL)), 0, LOAN_TOTAL),
		"bankrupt": bool(cfg.get_value("loan", "bankrupt", false)), "rating": float(sum) / rated if rated > 0 else 0.0,
		"jobs": maxi(int(cfg.get_value("company", "jobs_done", 0)), reviews_list.size() if reviews_list is Array else 0),
		"plate": String((cfg.get_value("van", "extras", {}) as Dictionary).get("plate_text", DEFAULT_PLATE)),
		"career": bool(cfg.get_value("progress", "career", true)),
		"stamps": stamps_in(cfg.get_value("progress", "chronicle", {})),
		"renoma": int(cfg.get_value("progress", "renoma", int(cfg.get_value("company", "jobs_done", 0)) * ProgressCatalog.OLD_JOB)),
		"time": FileAccess.get_modified_time(slot_path(index))}


func load_save() -> void:
	var cfg := SafeConfig.read(save_path)
	var ok: bool = cfg != null
	creative = save_path == CREATIVE_PATH
	money = int(cfg.get_value("company", "money", START_MONEY)) if ok else START_MONEY
	owned = cfg.get_value("van", "owned", {}) if ok else {}
	equipped = cfg.get_value("van", "equipped", {}) if ok else {}
	debt = clampi(int(cfg.get_value("loan", "debt", LOAN_TOTAL)), 0, LOAN_TOTAL) if ok else LOAN_TOTAL
	day = maxi(int(cfg.get_value("loan", "day", 1)), 1) if ok else 1
	day_jobs = int(cfg.get_value("loan", "day_jobs", 0)) if ok else 0
	rate_no = int(cfg.get_value("loan", "rate_no", 0)) if ok else 0
	rate_day = int(cfg.get_value("loan", "rate_day", DAYS_PER_RATE)) if ok else DAYS_PER_RATE
	delay_used = bool(cfg.get_value("loan", "delay_used", false)) if ok else false
	deposit = cfg.get_value("loan", "deposit", {}) if ok else {}
	policy = bool(cfg.get_value("loan", "policy", false)) if ok else false
	bankrupt = bool(cfg.get_value("loan", "bankrupt", false)) if ok else false
	board = cfg.get_value("jobs", "board", {}) if ok else {}
	_closing_down = false
	history = cfg.get_value("company", "history", []) if ok else []
	cash = int(cfg.get_value("black", "cash", 0)) if ok else 0
	stash = cfg.get_value("black", "stash", {}) if ok else {}
	loot = cfg.get_value("black", "loot", []) if ok else []
	heist_rep = int(cfg.get_value("black", "heist_rep", 0)) if ok else 0
	heat = int(cfg.get_value("black", "heat", 0)) if ok else 0
	night_done = bool(cfg.get_value("black", "night_done", false)) if ok else false
	casino = cfg.get_value("company", "casino", {}) if ok else {}
	if float(casino.get("left", 1.0)) <= 0.0:      # zapis sprzed zniesienia limitu czasu: kasyno zamknął wtedy zegar, nie rozbity bank
		casino.erase("over")
	casino.erase("left")
	if int(casino.get("pool", 0)) > 0:      # gra zamknięta w środku partii: żetony wracają na konto
		money += int(casino["pool"])
		casino["pool"] = 0
	extras = cfg.get_value("van", "extras", {}) if ok else {}
	records = cfg.get_value("company", "records", {}) if ok else {}
	reviews = cfg.get_value("company", "reviews", []) if ok else []
	stars_hist = cfg.get_value("company", "stars_hist", []) if ok else []
	if not stars_hist is Array or stars_hist.size() != 5 or _sum(stars_hist) < reviews.size():
		stars_hist = _hist_from_reviews()
	jobs_done = maxi(int(cfg.get_value("company", "jobs_done", 0)) if ok else 0, reviews.size())
	career = not creative and (bool(cfg.get_value("progress", "career", true)) if ok else true)
	renoma = maxi(int(cfg.get_value("progress", "renoma", jobs_done * ProgressCatalog.OLD_JOB)), 0) if ok else 0  # zapis sprzed progresji: ze zrobionych zleceń
	chronicle = cfg.get_value("progress", "chronicle", {}) if ok else {}
	board_rank = int(cfg.get_value("progress", "board_rank", rank())) if ok else 1
	paid_rank = int(cfg.get_value("progress", "paid_rank", 1 if renoma < ProgressCatalog.OLD_SECOND else rank())) if ok else 1
	last_gain = {}
	rivals = cfg.get_value("rivals", "state", {}) if ok else {}
	hired_thief = String(cfg.get_value("rivals", "hired_thief", "")) if ok else ""
	hired_crew = String(cfg.get_value("rivals", "hired_crew", "")) if ok else ""
	crew_gap = int(cfg.get_value("rivals", "crew_gap", 0)) if ok else 0
	war_log = cfg.get_value("rivals", "war_log", []) if ok else []
	shop = _known_gear(cfg.get_value("gear", "shop", {}) if ok else {})
	shop_full = _known_gear(cfg.get_value("gear", "shop_full", {}) if ok else {})
	shop_seed = int(cfg.get_value("gear", "shop_seed", 0)) if ok else 0
	kit = (cfg.get_value("gear", "kit", []) if ok else []).filter(func(d: Dictionary) -> bool: return GearCatalog.ITEMS.has(d.get("id", "")))
	furniture = (cfg.get_value("creative", "furniture", []) if ok and creative else []).filter(func(d: Variant) -> bool:
		return d is Dictionary and d.get("xf") is Transform3D and FurnitureCatalog.has(d.get("kind"), d.get("model")))
	if creative or shop_full.is_empty() or not shop_full.keys().all(func(id: String) -> bool: return is_open("gear:" + id)):
		_roll_shop()  # nowa firma albo zapis sprzed progresji z towarem, na który jeszcze za wcześnie
	for id: String in GearCatalog.ALWAYS:      # zapis sprzed tej rzeczy
		if not shop_full.has(id):
			shop_full[id] = 1
			shop[id] = 1
	if not extras.has("plate_text"):
		extras["plate_text"] = DEFAULT_PLATE
	# Zapis z innej wersji gry: wyrzucamy części, których już nie ma w katalogu.
	for cat_id: String in equipped.keys():
		if UpgradeCatalog.level(cat_id, int(equipped[cat_id])).is_empty() or not owns(cat_id, int(equipped[cat_id])):
			equipped.erase(cat_id)
	_top_up()
	changed.emit()


## Zapis z innej wersji gry: bez rzeczy, których już nie ma w katalogu.
func _known_gear(d: Dictionary) -> Dictionary:
	for id: Variant in d.keys():
		if not GearCatalog.ITEMS.has(id):
			d.erase(id)
	return d


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("company", "money", money)
	cfg.set_value("van", "owned", owned)
	cfg.set_value("van", "equipped", equipped)
	cfg.set_value("loan", "debt", debt)
	cfg.set_value("loan", "day", day)
	cfg.set_value("jobs", "board", board)
	cfg.set_value("loan", "day_jobs", day_jobs)
	cfg.set_value("loan", "bankrupt", bankrupt)
	cfg.set_value("loan", "rate_no", rate_no)
	cfg.set_value("loan", "rate_day", rate_day)
	cfg.set_value("loan", "delay_used", delay_used)
	cfg.set_value("loan", "deposit", deposit)
	cfg.set_value("loan", "policy", policy)
	cfg.set_value("company", "history", history)
	cfg.set_value("company", "casino", casino)
	cfg.set_value("black", "cash", cash)
	cfg.set_value("black", "stash", stash)
	cfg.set_value("black", "loot", loot)
	cfg.set_value("black", "heist_rep", heist_rep)
	cfg.set_value("black", "heat", heat)
	cfg.set_value("black", "night_done", night_done)
	cfg.set_value("van", "extras", extras)
	cfg.set_value("company", "records", records)
	cfg.set_value("company", "reviews", reviews)
	cfg.set_value("company", "stars_hist", stars_hist)
	cfg.set_value("company", "jobs_done", jobs_done)
	cfg.set_value("progress", "career", career)
	cfg.set_value("progress", "renoma", renoma)
	cfg.set_value("progress", "chronicle", chronicle)
	cfg.set_value("progress", "board_rank", board_rank)
	cfg.set_value("progress", "paid_rank", paid_rank)
	cfg.set_value("rivals", "state", rivals)
	cfg.set_value("rivals", "hired_thief", hired_thief)
	cfg.set_value("rivals", "hired_crew", hired_crew)
	cfg.set_value("rivals", "crew_gap", crew_gap)
	cfg.set_value("rivals", "war_log", war_log)
	cfg.set_value("gear", "shop", shop)
	cfg.set_value("gear", "shop_full", shop_full)
	cfg.set_value("gear", "shop_seed", shop_seed)
	cfg.set_value("gear", "kit", kit)
	if creative:
		cfg.set_value("creative", "furniture", furniture)
	SafeConfig.write(cfg, save_path)
