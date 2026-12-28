class_name DarkwebCatalog
extends RefCounted
## Dane "Cichej Nocy" - strony na darkwebie w komputerze firmy.
##
## Na razie tylko do wyświetlania (aplikacja Darkweb). Pod przyszły system włamań:
##   ITEMS     - nielegalne narzędzia; "effect" opisuje, co będą robić w grze
##               (np. opens: rodzaje zamknięć, noise: ile hałasu, use_time: sekundy pracy)
##   contracts - nocne zlecenia (dom do okradzenia + lista łupów), losowane z ziarna
##   FENCE     - paser: jaki procent wartości łupu płaci w gotówce
## Zakupy rozlicza Company (cash / stash), zlecenia przyjmie w przyszłości JobComputer.

## Kiedy działa nocna zmiana (godziny w grze).
const NIGHT_START: int = 22
const NIGHT_END: int = 5
## Zaufanie w półświatku - kolejne progi odblokują trudniejsze roboty.
const REP_LEVELS: Array = [
	[0, "Świeżak"], [3, "Znany z widzenia"], [8, "Fachowiec"], [15, "Legenda dzielnicy"],
]

const CATEGORIES: Array = [
	["tools", "Narzędzia"], ["gear", "Ubiór"], ["tech", "Elektronika"],
]

## glyph = rysunek ikony w aplikacji (DarkwebApp.Glyph).
const ITEMS: Array[Dictionary] = [
	{"id": "lockpick", "name": "Zestaw wytrychów", "cat": "tools", "price": 450, "max": 1,
		"glyph": "lockpick", "desc": "Otwiera zwykłe zamki w drzwiach. Cicho, ale trzeba chwilę podłubać.",
		"effect": {"opens": ["door_lock"], "noise": 0.1, "use_time": 6.0}},
	{"id": "crowbar", "name": "Łom", "cat": "tools", "price": 180, "max": 1,
		"glyph": "crowbar", "desc": "Okna, drzwi tarasowe, skrzynki. Szybko i głośno - sąsiedzi usłyszą.",
		"effect": {"opens": ["window", "door_lock", "crate"], "noise": 0.8, "use_time": 2.0}},
	{"id": "bolt_cutter", "name": "Nożyce do kłódek", "cat": "tools", "price": 320, "max": 1,
		"glyph": "cutter", "desc": "Kłódki na bramach, garażach i szopach przestają być problemem.",
		"effect": {"opens": ["padlock", "chain"], "noise": 0.3, "use_time": 3.0}},
	{"id": "safe_drill", "name": "Wiertarka do sejfów", "cat": "tools", "price": 5200, "max": 1,
		"glyph": "drill", "desc": "Sejf w sypialni? Daj jej pół minuty i dużo cierpliwości.",
		"effect": {"opens": ["safe"], "noise": 0.6, "use_time": 30.0}},
	{"id": "balaclava", "name": "Kominiarka", "cat": "gear", "price": 90, "max": 2,
		"glyph": "mask", "desc": "Kamery i sąsiedzi widzą tylko oczy. Nikt was nie rozpozna.",
		"effect": {"hide_face": true}},
	{"id": "gloves", "name": "Rękawiczki", "cat": "gear", "price": 60, "max": 2,
		"glyph": "gloves", "desc": "Zero odcisków palców. Policja nie powiąże roboty z firmą.",
		"effect": {"no_prints": true}},
	{"id": "loot_bag", "name": "Torba na łupy", "cat": "gear", "price": 150, "max": 2,
		"glyph": "bag", "desc": "Mieści drobne łupy bez noszenia ich po jednym w rękach.",
		"effect": {"slots": 6}},
	{"id": "headlamp", "name": "Latarka czołowa", "cat": "tech", "price": 120, "max": 2,
		"glyph": "lamp", "desc": "Światło tam, gdzie patrzysz, a ręce wolne na łupy.",
		"effect": {"light": true}},
	{"id": "alarm_jammer", "name": "Zagłuszacz alarmu", "cat": "tech", "price": 2400, "max": 1,
		"glyph": "jammer", "desc": "Usypia alarm domu na minutę. Potem trzeba się zwijać.",
		"effect": {"disables": ["alarm"], "duration": 60.0}},
]

## Paser: [kategoria łupu, procent wartości].
const FENCE: Array = [
	["Biżuteria i zegarki", 0.45], ["Elektronika", 0.35], ["Gotówka z sejfu", 1.0],
	["Obrazy i antyki", 0.25], ["Alkohol kolekcjonerski", 0.4], ["Rowery i sprzęt", 0.3],
]

const _TARGETS: Array = [
	["Willa z basenem", "Dentysta na urlopie w Chorwacji. Dom stoi pusty do niedzieli."],
	["Dom szeregowy", "Właściciel pracuje na nocne zmiany. Psa nie ma, kot się nie liczy."],
	["Rezydencja na wzgórzu", "Kolekcjoner sztuki. Alarm, kamery i sejf - robota dla fachowców."],
	["Bliźniak przy parku", "Młode małżeństwo, właśnie dostali drogi sprzęt na wesele."],
	["Dom jednorodzinny", "Starsza pani wyjechała do sanatorium. Sąsiad podlewa kwiatki rano."],
	["Nowa willa dewelopera", "Świeżo urządzona pod sprzedaż. Wszystko jeszcze w folii."],
]
const _STREETS: Array = ["Lipowa", "Słoneczna", "Akacjowa", "Ogrodowa", "Kwiatowa", "Polna",
		"Sosnowa", "Wiśniowa", "Klonowa", "Jaśminowa"]
const _LOOT: Array = ["telewizor OLED", "konsola", "złoty zegarek", "biżuteria", "obraz olejny",
		"laptop", "kolekcja whisky", "rower szosowy", "sejf z gotówką", "aparat foto", "antyczna waza",
		"głośniki hi-fi"]


## Ile paser płaci za łup tej kategorii (część wartości) - 0, gdy nie ma takiej kategorii.
static func fence_rate(category: String) -> float:
	for entry: Array in FENCE:
		if entry[0] == category:
			return float(entry[1])
	return 0.0


static func item(item_id: String) -> Dictionary:
	for it: Dictionary in ITEMS:
		if it["id"] == item_id:
			return it
	return {}


static func items_in(cat_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it: Dictionary in ITEMS:
		if it["cat"] == cat_id:
			out.append(it)
	return out


static func reputation_name(points: int) -> String:
	var title: String = REP_LEVELS[0][1]
	for lvl: Array in REP_LEVELS:
		if points >= int(lvl[0]):
			title = lvl[1]
	return title


## Czy podana godzina (0..23) jest w oknie nocnej zmiany.
static func is_night(hour: int) -> bool:
	return hour >= NIGHT_START or hour < NIGHT_END


## Nocne zlecenia na dziś (te same dla wszystkich graczy przy tym samym ziarnie).
## Każde: id, title, address, note, loot (lista), value (szacowany łup), risk 1..5,
## tools (id z ITEMS, wymagane), fee (prowizja zleceniodawcy), rep (wymagane zaufanie).
static func contracts(seed_value: int, count: int = 4) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array[Dictionary] = []
	var targets: Array = _TARGETS.duplicate()
	for i in count:
		var t: Array = targets.pop_at(rng.randi_range(0, targets.size() - 1))
		var risk: int = clampi(1 + i + rng.randi_range(-1, 1), 1, 5)
		var loot: Array = []
		var pool: Array = _LOOT.duplicate()
		for k in 2 + floori(risk / 2.0):
			loot.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
		var tools: Array = ["gloves", "lockpick"]
		if risk >= 2:
			tools.append("balaclava")
		if risk >= 3:
			tools.append("alarm_jammer")
		if "sejf z gotówką" in loot or risk >= 5:
			tools.append("safe_drill")
		var value: int = roundi(rng.randf_range(3000.0, 6000.0) * risk / 100.0) * 100
		out.append({
			"id": "n%d_%d" % [seed_value, i], "title": t[0], "note": t[1],
			"address": "{0} {1} Street".format([rng.randi_range(2, 48), _STREETS[rng.randi_range(0, _STREETS.size() - 1)]]),
			"loot": loot, "value": value, "risk": risk, "tools": tools,
			"fee": roundi(value * 0.15 / 100.0) * 100, "rep": int(REP_LEVELS[mini(risk - 2, REP_LEVELS.size() - 1)][0]) if risk > 2 else 0,
		})
	return out
