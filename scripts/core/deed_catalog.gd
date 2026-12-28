class_name DeedCatalog
extends RefCounted
## Wyczyny (PLAN_PROGRESJI.md): okleiny busa, których w karierze się nie kupuje, tylko dostaje za głupoty. Liczy je host (Company._server_deed),
## liczniki są w kronice firmy (Company.chronicle["deeds"]). W trybie "Wszystko otwarte" te okleiny są po prostu w sprzedaży.
##
## livery: numer poziomu w UpgradeCatalog "livery"; goal: ile trzeba; unit: dopisek do licznika; done: co mówi szef, gdy się uda.

const DEEDS: Array[Dictionary] = [
	{"id": "one_star", "livery": 14, "goal": 1, "text": "Get your first 1★ review", "done": "It can't get any worse. Let's put it on the van."},
	{"id": "scrap", "livery": 18, "goal": 3, "text": "Do 3 scrapyard jobs", "done": "The scrapyard boss asked if you're leaving the van too."},
	{"id": "drift", "livery": 13, "goal": 60, "unit": " s", "text": "Go sideways for 60 seconds in total", "done": "The grandmas at the bus stop held up a sign."},
	{"id": "punctual", "livery": 11, "goal": 10, "text": "Do 10 jobs in a row without being late", "done": "Faster than an ambulance. The ambulance is offended."},
	{"id": "fast", "livery": 2, "goal": 3, "text": "Win the \"Done in half the time\" wager three times", "done": "The stopwatch wanted to come along. It didn't make it."},
	{"id": "rivals", "livery": 8, "goal": 3, "text": "Chase off a rival crew three times", "done": "I hear they changed their route to work. And their work."},
	{"id": "clean_port", "livery": 21, "goal": 1, "text": "Do a job from the port without a single ticket", "done": "No patrol car saw anything. Neither did we."},
	{"id": "hamster", "livery": 20, "goal": 1, "text": "Get 5★ at the pet shop", "done": "The hamster wrote you a reference. It's a little chewed."},
	{"id": "burglar", "livery": 1, "goal": 1, "text": "Pull off a night job", "done": "I know nothing and I'm saying nothing. Nice van, though."},
	{"id": "stash", "livery": 31, "goal": 10000, "unit": "$", "text": "Have $10,000 in dirty cash at once", "done": "The office couch got strangely lumpy."},
	{"id": "laundry", "livery": 32, "goal": 10000, "unit": "$", "text": "Launder $10,000", "done": "It smells like lavender. The accountant's crying, she's so moved."},
	{"id": "casino", "livery": 35, "goal": 1, "text": "Break the bank at the casino", "done": "The Golden Couch sent flowers. And a bouncer."},
	{"id": "everywhere", "livery": 19, "goal": 18, "text": "Do a job in every one of the 18 buildings", "done": "We're out of addresses. We're not out of stickers."},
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


## Postęp do pokazania: "2 of 3", "41 s of 60 s", "$200 of $10,000"; przy jednorazowych pusty.
static func progress(d: Dictionary, have: float) -> String:
	if int(d["goal"]) <= 1:
		return ""
	var unit: String = d.get("unit", "")
	var now: int = mini(floori(have), int(d["goal"]))
	if unit == "$":
		return "%s of %s" % [ComputerScreen._money(now), ComputerScreen._money(int(d["goal"]))]
	return "%d%s of %d%s" % [now, unit, d["goal"], unit]
