extends Node
## Autoload "Company": konto firmy i ulepszenia dostawczaka.
##
## Stan trzyma i zapisuje host (user://company.cfg), a każdą zmianę rozsyła wszystkim
## (tak jak Ledger). Klient ma tylko kopię do wyświetlania - jego własny zapis wraca,
## gdy sam zostanie hostem (poziom woła load_save() u hosta).
##   money    - konto firmy [zł]; wpływa tu wypłata za każde zakończone zlecenie
##   owned    - {kategoria: [kupione poziomy]} (poziom 0 = fabryczny, jest zawsze)
##   equipped - {kategoria: zamontowany poziom}
##   debt     - ile kredytu na założenie firmy zostało do spłaty (cel gry: zejść do zera)
##   history  - ostatnie operacje na koncie [{t: czas unix, label, amount}] (aplikacja "Konto bankowe")
##   cash     - brudna gotówka spoza konta (w przyszłości: łupy z nocnych włamań, zakupy na darkwebie)
##   stash    - przedmioty kupione na darkwebie {id z DarkwebCatalog: ilość}
##   reviews  - opinie klientów (ReviewWriter), z nich ocena firmy (reputation)
##   jobs_done - ile zleceń firma zrobiła (ranking)
##   rivals   - konkurencja (RivalCatalog): {id: {rep, jobs, taken}} - taken = ile ofert nam podebrali
##   extras   - ustawienia auta bez ceny, np. {"plate_text": "2GUY 1C"} (tekst tablicy)
## Kupno/montaż zgłasza stół warsztatowy (Workbench), który pilnuje, kto przy nim stoi.
## Spłatę kredytu i zakupy na darkwebie zgłasza komputer (request_* -> host); na razie są
## wyłączone flagami REPAY_ENABLED / BLACK_MARKET_ENABLED - cała logika już jest.

signal changed
## Nowa opinia klienta (ReviewWriter) - u wszystkich, zaraz po rozliczeniu zlecenia.
signal review_added(review: Dictionary)

const PATH: String = "user://company.cfg"
const START_MONEY: int = 2000

## Kredyt, który wspólnicy wzięli na start (siedziba, auto, papiery). Spłacenie = cel gry.
const LOAN_TOTAL: int = 250000
const LOAN_PARTS: Array = [
	["Siedziba firmy (magazyn)", 150000],
	["Dostawczak", 65000],
	["Rejestracja, sprzęt i ubezpieczenie", 35000],
]
const LOAN_RATE: float = 0.089          ## oprocentowanie roczne (pod przyszłe raty)
const LOAN_INSTALLMENT: int = 5200      ## orientacyjna rata (pod przyszły kalendarz rat)
const LOAN_BANK: String = "KartonBank S.A."
## Przyciski spłaty w aplikacji banku. Logika (server_repay) działa już teraz.
const REPAY_ENABLED: bool = false
## Zakupy w sklepie na darkwebie (płatne brudną gotówką).
const BLACK_MARKET_ENABLED: bool = false
const HISTORY_MAX: int = 40
## Ile opinii klientów pamiętamy (do pokazania). Ocena firmy liczy się ze WSZYSTKICH opinii -
## osobny licznik gwiazdek (stars_hist), który nie gubi starszych opinii.
const REVIEWS_MAX: int = 40
const DEFAULT_PLATE: String = "2GUY 1C"
const PLATE_MAX: int = 8

var money: int = START_MONEY
var owned: Dictionary = {}
var equipped: Dictionary = {}
var debt: int = LOAN_TOTAL
var history: Array = []
var cash: int = 0
var stash: Dictionary = {}
var extras: Dictionary = {"plate_text": DEFAULT_PLATE}
## Opinie klientów, najnowsza pierwsza: {stars, text, name, variant, look, title, pay, t}.
var reviews: Array = []
## Ile opinii dostało 1..5 gwiazdek (indeks 0 = 1★) - od początku firmy.
var stars_hist: Array = [0, 0, 0, 0, 0]
var jobs_done: int = 0
var rivals: Dictionary = {}


func _ready() -> void:
	load_save()


func owns(cat_id: String, lvl: int) -> bool:
	return lvl == 0 or lvl in (owned.get(cat_id, []) as Array)


func equipped_level(cat_id: String) -> int:
	return int(equipped.get(cat_id, 0))


## Parametry auta z zamontowanymi częściami.
func van_params() -> Dictionary:
	return UpgradeCatalog.params(equipped)


## Pusty tekst = można kupić; inaczej powód, dla którego nie.
func buy_blocker(cat_id: String, lvl: int) -> String:
	var info: Dictionary = UpgradeCatalog.level(cat_id, lvl)
	if info.is_empty():
		return "Nie ma takiej części"
	if owns(cat_id, lvl):
		return "Już kupione"
	if UpgradeCatalog.category(cat_id)["tiered"] and not owns(cat_id, lvl - 1):
		return "Najpierw kup: %s" % UpgradeCatalog.level(cat_id, lvl - 1)["name"]
	if money < int(info["price"]):
		return "Za mało pieniędzy (brakuje %d zł)" % (int(info["price"]) - money)
	return ""


# --- Tylko host ----------------------------------------------------------------------------

## Kupno od razu montuje część.
func server_buy(cat_id: String, lvl: int) -> bool:
	if not multiplayer.is_server() or buy_blocker(cat_id, lvl) != "":
		return false
	var info: Dictionary = UpgradeCatalog.level(cat_id, lvl)
	money -= int(info["price"])
	_log("Warsztat: %s" % info.get("name", "część"), -int(info["price"]))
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
func server_add_money(amount: int, label: String = "Wpływ") -> void:
	if not multiplayer.is_server() or amount == 0:
		return
	money += amount
	_log(label, amount)
	_server_commit()


# --- Kredyt --------------------------------------------------------------------------------

## Ile kredytu już spłacono (0..1).
func loan_progress() -> float:
	return 1.0 - float(debt) / float(LOAN_TOTAL)


## Pusty tekst = można spłacić tyle; inaczej powód.
func repay_blocker(amount: int) -> String:
	if not REPAY_ENABLED:
		return "Spłaty ruszą w jednej z kolejnych aktualizacji"
	if debt <= 0:
		return "Kredyt spłacony!"
	if amount <= 0:
		return "Podaj kwotę"
	if money < mini(amount, debt):
		return "Za mało pieniędzy na koncie"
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
	_log("Spłata kredytu (%s)" % LOAN_BANK, -paid)
	_server_commit()
	return true


# --- Czarny rynek (darkweb) ------------------------------------------------------------------

func stash_count(item_id: String) -> int:
	return int(stash.get(item_id, 0))


func black_buy_blocker(item_id: String) -> String:
	var item: Dictionary = DarkwebCatalog.item(item_id)
	if item.is_empty():
		return "Nie ma takiego towaru"
	if not BLACK_MARKET_ENABLED:
		return "Sprzedawca chwilowo offline"
	if stash_count(item_id) >= int(item.get("max", 1)):
		return "Masz już tego dość"
	if cash < int(item["price"]):
		return "Za mało gotówki (brakuje %d zł)" % (int(item["price"]) - cash)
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
	stash[item_id] = stash_count(item_id) + 1
	_server_commit()
	return true


## Brudna gotówka (np. łup sprzedany paserowi). Nie trafia do historii banku - po to jest brudna.
func server_add_cash(amount: int) -> void:
	if not multiplayer.is_server() or amount == 0:
		return
	cash = maxi(0, cash + amount)
	_server_commit()


# --- Synchronizacja ---------------------------------------------------------------------------

func _log(label: String, amount: int) -> void:
	history.push_front({"t": int(Time.get_unix_time_from_system()), "label": label, "amount": amount})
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


## Stan konkurencyjnej firmy {rep, jobs, taken} (domyślny z RivalCatalog, jeśli brak w zapisie).
func rival_state(rival_id: String) -> Dictionary:
	if rivals.has(rival_id):
		return rivals[rival_id]
	var info: Dictionary = RivalCatalog.find(rival_id)
	return {"rep": float(info.get("rep", 3.0)), "jobs": int(info.get("jobs", 0)), "taken": 0}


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
		var rep: float = lerpf(float(st["rep"]), float(info["rep"]), 0.2) + randf_range(-0.25, 0.25)
		st["rep"] = snappedf(clampf(rep, 1.5, 4.9), 0.01)
		rivals[info["id"]] = st


## Host: zapisuje opinię klienta (= zlecenie zakończone) i pokazuje ją wszystkim.
func server_add_review(review: Dictionary) -> void:
	if not multiplayer.is_server():
		return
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


@rpc("authority", "call_local", "reliable")
func _rpc_review(review: Dictionary) -> void:
	review_added.emit(review)


## Wyślij stan graczowi, który właśnie wczytał poziom.
func server_send_to(peer_id: int) -> void:
	if multiplayer.is_server() and peer_id != multiplayer.get_unique_id():
		_rpc_set_state.rpc_id(peer_id, _state())


func _state() -> Dictionary:
	return {"money": money, "owned": owned, "equipped": equipped, "debt": debt,
			"history": history, "cash": cash, "stash": stash, "extras": extras, "reviews": reviews,
			"stars_hist": stars_hist, "jobs_done": jobs_done, "rivals": rivals}


func _server_commit() -> void:
	_save()
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		changed.emit()
	else:
		_rpc_set_state.rpc(_state())
		changed.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_set_state(state: Dictionary) -> void:
	money = int(state.get("money", money))
	owned = state.get("owned", owned)
	equipped = state.get("equipped", equipped)
	debt = int(state.get("debt", debt))
	history = state.get("history", history)
	cash = int(state.get("cash", cash))
	stash = state.get("stash", stash)
	extras = state.get("extras", extras)
	reviews = state.get("reviews", reviews)
	stars_hist = state.get("stars_hist", stars_hist)
	jobs_done = int(state.get("jobs_done", jobs_done))
	rivals = state.get("rivals", rivals)
	changed.emit()


# --- Zapis ---------------------------------------------------------------------------------

func load_save() -> void:
	var cfg := ConfigFile.new()
	var ok: bool = cfg.load(PATH) == OK
	money = int(cfg.get_value("company", "money", START_MONEY)) if ok else START_MONEY
	owned = cfg.get_value("van", "owned", {}) if ok else {}
	equipped = cfg.get_value("van", "equipped", {}) if ok else {}
	debt = clampi(int(cfg.get_value("loan", "debt", LOAN_TOTAL)), 0, LOAN_TOTAL) if ok else LOAN_TOTAL
	history = cfg.get_value("company", "history", []) if ok else []
	cash = int(cfg.get_value("black", "cash", 0)) if ok else 0
	stash = cfg.get_value("black", "stash", {}) if ok else {}
	extras = cfg.get_value("van", "extras", {}) if ok else {}
	reviews = cfg.get_value("company", "reviews", []) if ok else []
	stars_hist = cfg.get_value("company", "stars_hist", []) if ok else []
	if not stars_hist is Array or stars_hist.size() != 5 or _sum(stars_hist) < reviews.size():
		stars_hist = _hist_from_reviews()
	jobs_done = maxi(int(cfg.get_value("company", "jobs_done", 0)) if ok else 0, reviews.size())
	rivals = cfg.get_value("rivals", "state", {}) if ok else {}
	if not extras.has("plate_text"):
		extras["plate_text"] = DEFAULT_PLATE
	# Zapis z innej wersji gry: wyrzucamy części, których już nie ma w katalogu.
	for cat_id: String in equipped.keys():
		if UpgradeCatalog.level(cat_id, int(equipped[cat_id])).is_empty() or not owns(cat_id, int(equipped[cat_id])):
			equipped.erase(cat_id)
	changed.emit()


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("company", "money", money)
	cfg.set_value("van", "owned", owned)
	cfg.set_value("van", "equipped", equipped)
	cfg.set_value("loan", "debt", debt)
	cfg.set_value("company", "history", history)
	cfg.set_value("black", "cash", cash)
	cfg.set_value("black", "stash", stash)
	cfg.set_value("van", "extras", extras)
	cfg.set_value("company", "reviews", reviews)
	cfg.set_value("company", "stars_hist", stars_hist)
	cfg.set_value("company", "jobs_done", jobs_done)
	cfg.set_value("rivals", "state", rivals)
	cfg.save(PATH)
