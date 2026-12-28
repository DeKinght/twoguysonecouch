class_name DeedCatalog
extends RefCounted
## Wyczyny (PLAN_PROGRESJI.md): okleiny busa, których w karierze się nie kupuje, tylko dostaje za głupoty. Liczy je host (Company._server_deed),
## liczniki są w kronice firmy (Company.chronicle["deeds"]). W trybie "Wszystko otwarte" te okleiny są po prostu w sprzedaży.
##
## livery: numer poziomu w UpgradeCatalog "livery"; goal: ile trzeba; unit: dopisek do licznika; done: co mówi szef, gdy się uda.

const DEEDS: Array[Dictionary] = [
	{"id": "one_star", "livery": 14, "goal": 1, "text": "Dostańcie pierwszą opinię 1★", "done": "Gorzej już nie będzie. Powieśmy to na busie."},
	{"id": "scrap", "livery": 18, "goal": 3, "text": "Zróbcie 3 zlecenia na złom", "done": "Szef złomu pytał, czy zostawicie też busa."},
	{"id": "drift", "livery": 13, "goal": 60, "unit": " s", "text": "Jedźcie bokiem razem przez 60 sekund", "done": "Babcie z przystanku trzymały transparent."},
	{"id": "punctual", "livery": 11, "goal": 10, "text": "Zróbcie 10 zleceń z rzędu bez spóźnienia", "done": "Szybciej niż karetka. Karetka się obraziła."},
	{"id": "fast", "livery": 2, "goal": 3, "text": "Trzy razy wygrajcie zakład „Skończ w połowie czasu”", "done": "Zegarek też chciał jechać z wami. Nie zdążył."},
	{"id": "rivals", "livery": 8, "goal": 3, "text": "Trzy razy pogońcie ekipę konkurencji", "done": "Podobno zmienili trasę do pracy. I pracę."},
	{"id": "clean_port", "livery": 21, "goal": 1, "text": "Zróbcie zlecenie z portu bez ani jednego mandatu", "done": "Żaden radiowóz nic nie widział. My też nie."},
	{"id": "hamster", "livery": 20, "goal": 1, "text": "Zdobądźcie 5★ w sklepie zoologicznym", "done": "Chomik napisał list polecający. Trochę pogryziony."},
	{"id": "burglar", "livery": 1, "goal": 1, "text": "Zróbcie udaną nocną robotę", "done": "Nic nie wiem i nic nie mówię. Ale ładny bus."},
	{"id": "stash", "livery": 31, "goal": 10000, "unit": " zł", "text": "Miejcie naraz 10 000 zł brudnej gotówki", "done": "Kanapa w biurze zrobiła się dziwnie wypchana."},
	{"id": "laundry", "livery": 32, "goal": 10000, "unit": " zł", "text": "Wypierzcie w pralni 10 000 zł", "done": "Pachnie lawendą. Księgowa płacze ze wzruszenia."},
	{"id": "casino", "livery": 35, "goal": 1, "text": "Rozbijcie bank w kasynie", "done": "Złota Kanapa przysłała kwiaty. I ochroniarza."},
	{"id": "everywhere", "livery": 19, "goal": 18, "text": "Zróbcie zlecenie w każdym z 18 budynków", "done": "Skończyły się adresy. Naklejek nie."},
]


static func find(id: String) -> Dictionary:
	for d: Dictionary in DEEDS:
		if d["id"] == id:
			return d
	return {}


## Wyczyn, za który jest ta okleina, albo {}.
static func for_part(cat_id: String, lvl: int) -> Dictionary:
	if cat_id == "livery":
		for d: Dictionary in DEEDS:
			if d["livery"] == lvl:
				return d
	return {}


static func livery_name(d: Dictionary) -> String:
	return String(UpgradeCatalog.level("livery", int(d["livery"])).get("name", "?"))


## Postęp do pokazania: "2 z 3", "41 s z 60 s"; przy jednorazowych pusty.
static func progress(d: Dictionary, have: float) -> String:
	if int(d["goal"]) <= 1:
		return ""
	var unit: String = d.get("unit", "")
	return "%d%s z %d%s" % [mini(floori(have), int(d["goal"])), unit, d["goal"], unit]
