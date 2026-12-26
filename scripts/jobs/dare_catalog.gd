class_name DareCatalog
extends RefCounted
## Zakłady szefa: trzy małe wyzwania losowane do każdego zlecenia (ten sam wynik u każdego gracza).
##
## Pola: text; goal - ile trzeba; stat - licznik w StuntWatch.counts, który to mierzy, albo
## check - warunek sprawdzany przy rozliczeniu (nie da się go zaliczyć wcześniej, bo można go jeszcze zepsuć).
## need: "crew" (minimum graczy), "floors" (coś stoi na piętrze), "fits" (całość wejdzie na pakę), "guides" (nie na złom).

const COUNT: int = 3
const PAY: float = 0.04         ## premia za jeden zakład (część pełnej zapłaty)
const ALL_PAY: float = 0.08     ## dopłata za komplet

const DARES: Array[Dictionary] = [
	{"id": "far", "text": "Rzuć czymś na 7 m i nie zepsuj", "stat": "far", "goal": 1},
	{"id": "baskets", "text": "Wrzuć na pakę 3 rzeczy z daleka", "stat": "basket", "goal": 3},
	{"id": "combo", "text": "Combo x3: 5 numerów pod rząd", "stat": "combo_max", "goal": 1},
	{"id": "drift", "text": "Zrób 3 drifty z ładunkiem", "stat": "drift", "goal": 3},
	{"id": "one_trip", "text": "Zabierz wszystko jednym kursem", "stat": "one_trip", "goal": 1, "need": {"fits": true}},
	{"id": "drop", "text": "Zrzuć coś z piętra i nie zepsuj", "stat": "drop", "goal": 1, "need": {"floors": true}},
	{"id": "pass", "text": "Złap 3 podania od kumpla", "stat": "pass", "goal": 3, "need": {"crew": 2}},
	{"id": "duo", "text": "Rzućcie czymś we dwóch 2 razy", "stat": "duo", "goal": 2, "need": {"crew": 2}},
	{"id": "tidy", "text": "Postaw wszystko na konturach", "check": "tidy", "need": {"guides": true}},
	{"id": "gentle", "text": "Zepsuj najwyżej 5% wartości", "check": "gentle", "need": {"guides": true}},
	{"id": "fast", "text": "Skończ w połowie czasu", "check": "fast"},
]


static func info(id: String) -> Dictionary:
	for d: Dictionary in DARES:
		if d["id"] == id:
			return d
	return {}


## Trzy zakłady do zlecenia; najwyżej jeden sprawdzany dopiero na końcu, żeby było co robić po drodze.
static func pick(job: Dictionary, crew: int) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("zaklady|" + String(job.get("id", "")) + String(job.get("title", "")))
	var upstairs: bool = false
	for it: Dictionary in JobCatalog.required_items(job):
		upstairs = upstairs or int(it.get("floor_from", 0)) > 0
	var pool: Array[Dictionary] = []
	for d: Dictionary in DARES:
		var need: Dictionary = d.get("need", {})
		if int(need.get("crew", 1)) > crew or (need.has("floors") and not upstairs) \
				or (need.has("fits") and not _fits_van(job)) \
				or (need.has("guides") and job.get("scrap", false)):
			continue
		pool.append(d)
	var out: Array[String] = []
	var late: int = 0
	while out.size() < COUNT and not pool.is_empty():
		var d: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		if d.has("check"):
			if late >= 1:
				continue
			late += 1
		out.append(d["id"])
	return out


## Rzeczy zajmują najwyżej połowę paki - resztę zje nieporządek.
static func _fits_van(job: Dictionary) -> bool:
	var sum: float = 0.0
	for it: Dictionary in JobCatalog.required_items(job):
		var size: Vector3 = ItemCatalog.model_size(it["model"])
		sum += size.x * size.y * size.z
	var half: float = Van.CARGO_HALF_W_U * (Van.CARGO_CEIL_U - Van.CARGO_FLOOR_U) * (Van.CARGO_FRONT_U - Van.CARGO_BACK_U)
	return sum < half * pow(Van.S, 3.0)
