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
	[0, "Newbie"], [3, "Familiar Face"], [8, "Professional"], [15, "Local Legend"],
]

const CATEGORIES: Array = [
	["tools", "Tools"], ["gear", "Clothing"], ["tech", "Electronics"],
]

## glyph = rysunek ikony w aplikacji (DarkwebApp.Glyph).
const ITEMS: Array[Dictionary] = [
	{"id": "lockpick", "name": "Lockpick Set", "cat": "tools", "price": 450, "max": 1,
		"glyph": "lockpick", "desc": "Opens regular door locks. It's quiet, but you have to fiddle for a while.",
		"effect": {"opens": ["door_lock"], "noise": 0.1, "use_time": 6.0}},
	{"id": "crowbar", "name": "Crowbar", "cat": "tools", "price": 180, "max": 1,
		"glyph": "crowbar", "desc": "Windows, patio doors, crates. Fast and loud. The neighbors will hear.",
		"effect": {"opens": ["window", "door_lock", "crate"], "noise": 0.8, "use_time": 2.0}},
	{"id": "bolt_cutter", "name": "Bolt Cutters", "cat": "tools", "price": 320, "max": 1,
		"glyph": "cutter", "desc": "Padlocks on gates, garages and sheds stop being a problem.",
		"effect": {"opens": ["padlock", "chain"], "noise": 0.3, "use_time": 3.0}},
	{"id": "safe_drill", "name": "Safe Drill", "cat": "tools", "price": 5200, "max": 1,
		"glyph": "drill", "desc": "A safe in the bedroom? Give it half a minute and a lot of patience.",
		"effect": {"opens": ["safe"], "noise": 0.6, "use_time": 30.0}},
	{"id": "balaclava", "name": "Ski Mask", "cat": "gear", "price": 90, "max": 2,
		"glyph": "mask", "desc": "Cameras and neighbors only see your eyes. Nobody will recognize you.",
		"effect": {"hide_face": true}},
	{"id": "gloves", "name": "Gloves", "cat": "gear", "price": 60, "max": 2,
		"glyph": "gloves", "desc": "Zero fingerprints. The police won't connect the job to the company.",
		"effect": {"no_prints": true}},
	{"id": "loot_bag", "name": "Loot Bag", "cat": "gear", "price": 150, "max": 2,
		"glyph": "bag", "desc": "Holds small loot, so you don't carry it out one piece at a time.",
		"effect": {"slots": 6}},
	{"id": "headlamp", "name": "Headlamp", "cat": "tech", "price": 120, "max": 2,
		"glyph": "lamp", "desc": "Light wherever you look, and both hands free for the loot.",
		"effect": {"light": true}},
	{"id": "alarm_jammer", "name": "Alarm Jammer", "cat": "tech", "price": 2400, "max": 1,
		"glyph": "jammer", "desc": "Puts the house alarm to sleep for a minute. After that, be gone.",
		"effect": {"disables": ["alarm"], "duration": 60.0}},
]

## Paser: [kategoria łupu, procent wartości].
const FENCE: Array = [
	["Jewelry and Watches", 0.45], ["Electronics", 0.35], ["Cash From a Safe", 1.0],
	["Paintings and Antiques", 0.25], ["Collectible Liquor", 0.4], ["Bikes and Gear", 0.3],
]

const _TARGETS: Array = [
	["Villa With a Pool", "A dentist on vacation in the Bahamas. The house is empty till Sunday."],
	["Row House", "The owner works nights. There's no dog, and the cat doesn't count."],
	["Mansion on the Hill", "An art collector. Alarm, cameras and a safe. One for professionals."],
	["Duplex by the Park", "Newlyweds, and the registry was generous."],
	["Family House", "The old lady's at the hot springs. A neighbor waters the plants in the morning."],
	["Developer's New Villa", "Freshly staged for sale. Everything's still in plastic."],
]
const _STREETS: Array = ["Linden", "Sunny", "Acacia", "Garden", "Blossom", "Meadow",
		"Pine", "Cherry", "Maple", "Jasmine"]
const _LOOT: Array = ["OLED TV", "konsola", "gold watch", "jewelry", "oil painting",
		"laptop", "whiskey collection", "road bike", "safe full of cash", "camera", "antique vase",
		"hi-fi speakers"]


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
		if "safe full of cash" in loot or risk >= 5:
			tools.append("safe_drill")
		var value: int = roundi(rng.randf_range(3000.0, 6000.0) * risk / 100.0) * 100
		out.append({
			"id": "n%d_%d" % [seed_value, i], "title": t[0], "note": t[1],
			"address": "{0} {1} Street".format([rng.randi_range(2, 48), _STREETS[rng.randi_range(0, _STREETS.size() - 1)]]),
			"loot": loot, "value": value, "risk": risk, "tools": tools,
			"fee": roundi(value * 0.15 / 100.0) * 100, "rep": int(REP_LEVELS[mini(risk - 2, REP_LEVELS.size() - 1)][0]) if risk > 2 else 0,
		})
	return out
