class_name LootCatalog
extends RefCounted
## "Lepkie ręce": drobne cenne rzeczy klienta, które nie jadą w przeprowadzce, ale można je
## podprowadzić. Leżą na meblach w domu klienta (JobBoard.add_loot losuje je razem z ofertą,
## JobHouse.spawn_loot kładzie na blatach, modele - LootModels).
##
## Dwa rodzaje:
##   pocket = true  - drobne (gotówka, koperta, zegarek, telefon): przytrzymaj E, a postać przez
##                    POCKET_TIME chowa rzecz do kieszeni (Pocketing). Klient, który to zobaczy,
##                    robi awanturę (JobClient). Gotówka idzie od razu do brudnej kasy firmy.
##   pocket = false - większe (konsola, szkatułka, whisky, skarbonka): trzeba wynieść w rękach
##                    i przywieźć do Siedziby (albo zostawić w aucie) - po zleceniu trafiają do
##                    kryjówki, skąd zabiera je paser (Darkweb -> Paser).
## Po zleceniu klient może się zorientować, że czegoś brakuje (find_chance) - wtedy potrąca
## wartość z karą z zapłaty (FOUND_FINE), a łup przepada.
##
## Pola rodzaju: name, value [zł od, do], mass [kg], durability, pocket, cash (true = gotówka,
## bez pasera), fence (kategoria z DarkwebCatalog.FENCE), weight (jak często), on (rodzaje
## mebli, na których może leżeć - ItemCatalog.KINDS, także z przedrostkiem "m_"), notice (mnożnik szansy, że klient zauważy).

## Ile sekund trwa chowanie do kieszeni.
const POCKET_TIME: float = 3.0
## Klient, który zauważył brak: potrąca wartość rzeczy razy tyle (zwrot + kara).
const FOUND_FINE: float = 1.25
## Klient widział, jak ktoś niesie jego rzecz - przy rozliczeniu sprawdzi ją na pewno z taką szansą.
const SEEN_CHANCE: float = 0.6
## Klient przyłapał kogoś na chowaniu do kieszeni - potem liczy wszystko (szansa na każdą rzecz).
const CAUGHT_CHANCE: float = 0.8
## Pralnia (Darkweb -> Paser): tyle zostaje z brudnej gotówki wpłaconej na konto firmy.
const LAUNDER_KEEP: float = 0.85

## Meble z płaskim blatem, na których kładziemy łupy.
const TABLES: Array[String] = ["stol", "stol_okragly", "stolik_kawowy", "biurko", "biurko_narozne",
		"biurko_drewniane"]
const CABINETS: Array[String] = ["komoda", "szafka_nocna", "regal_niski"]

const KINDS: Dictionary = {
	"cash": {"name": "Plik banknotów", "value": [40, 180], "mass": 0.2, "durability": 400,
			"pocket": true, "cash": true, "fence": "", "weight": 2.5, "notice": 0.8,
			"on": ["stol", "stol_okragly", "stolik_kawowy", "biurko", "biurko_narozne", "biurko_drewniane",
					"komoda", "szafka_nocna", "regal_niski", "szafka_kuchenna", "szafka_rtv"]},
	"envelope": {"name": "Koperta z kasą", "value": [150, 350], "mass": 0.2, "durability": 400,
			"pocket": true, "cash": true, "fence": "", "weight": 1.5, "notice": 1.2,
			"on": ["komoda", "szafka_nocna", "biurko", "biurko_narozne", "biurko_drewniane", "regal_niski"]},
	"watch": {"name": "Złoty zegarek", "value": [200, 650], "mass": 0.3, "durability": 60,
			"pocket": true, "cash": false, "fence": "Biżuteria i zegarki", "weight": 1.5, "notice": 1.0,
			"on": ["szafka_nocna", "komoda", "biurko", "biurko_narozne", "biurko_drewniane"]},
	"phone": {"name": "Smartfon", "value": [300, 900], "mass": 0.3, "durability": 40,
			"pocket": true, "cash": false, "fence": "Elektronika", "weight": 1.5, "notice": 1.3,
			"on": ["stol", "stol_okragly", "stolik_kawowy", "biurko", "biurko_narozne", "biurko_drewniane",
					"komoda", "szafka_nocna"]},
	"jewelry": {"name": "Szkatułka z biżuterią", "value": [300, 850], "mass": 1.2, "durability": 70,
			"pocket": false, "cash": false, "fence": "Biżuteria i zegarki", "weight": 1.2, "notice": 1.2,
			"on": ["komoda", "szafka_nocna"]},
	"console": {"name": "Konsola do gier", "value": [700, 1400], "mass": 3.5, "durability": 35,
			"pocket": false, "cash": false, "fence": "Elektronika", "weight": 1.3, "notice": 1.3,
			"on": ["szafka_rtv", "stolik_kawowy", "biurko", "biurko_narozne", "biurko_drewniane", "regal_niski"]},
	"whisky": {"name": "Whisky kolekcjonerska", "value": [200, 600], "mass": 1.4, "durability": 15,
			"pocket": false, "cash": false, "fence": "Alkohol kolekcjonerski", "weight": 1.2, "notice": 1.0,
			"on": ["komoda", "stol", "stol_okragly", "stolik_kawowy", "szafka_kuchenna", "regal_niski"]},
	"piggy": {"name": "Skarbonka", "value": [30, 120], "mass": 1.3, "durability": 20,
			"pocket": false, "cash": true, "fence": "", "weight": 0.8, "notice": 0.9,
			"on": ["komoda", "szafka_nocna", "regal_niski", "biurko", "biurko_drewniane"]},
}

## Charakter klienta (ClientPersona.TRAITS) -> bazowa szansa, że zauważy brak jednej rzeczy.
const TRAIT_NOTICE: Dictionary = {"sknera": 0.3, "pedant": 0.22, "nerwus": 0.14, "gadula": 0.08,
		"pomocny": 0.07, "wyluz": 0.04}
## Wygląd klienta (Pedestrian.VARIANTS): babcia liczy wszystko, grubasowi nie chce się wstać,
## nerd ma wszystko spisane w arkuszu, Tonya widzi wszystko, szef patrzy i milczy, taryfiarz zerka w lusterko,
## turysta ma zdjęcia każdej rzeczy.
const VARIANT_NOTICE: Array[float] = [0.0, 0.0, 0.06, -0.03, 0.05, 0.04, 0.03, 0.0, 0.08]


static func info(kind: String) -> Dictionary:
	return KINDS.get(kind, {})


static func is_pocket(kind: String) -> bool:
	return bool(info(kind).get("pocket", false))


static func is_cash(kind: String) -> bool:
	return bool(info(kind).get("cash", false))


## Ile paser płaci za tę rzecz [zł] (gotówka: cała wartość).
static func fence_price(kind: String, value: int) -> int:
	if is_cash(kind):
		return value
	return roundi(value * DarkwebCatalog.fence_rate(String(info(kind).get("fence", ""))))


## Szansa, że klient po zleceniu zauważy brak tej rzeczy.
## seen - widział, jak ktoś ją niesie; caught - przyłapał kogoś na chowaniu do kieszeni.
static func find_chance(kind: String, trait_id: String, variant: int, seen: bool, caught: bool) -> float:
	var p: float = float(TRAIT_NOTICE.get(trait_id, 0.1))
	p += VARIANT_NOTICE[clampi(variant, 0, VARIANT_NOTICE.size() - 1)]
	p = clampf(p, 0.02, 0.6) * float(info(kind).get("notice", 1.0))
	if seen:
		p = maxf(p, SEEN_CHANCE)
	if caught:
		p = maxf(p, CAUGHT_CHANCE)
	return clampf(p, 0.0, 0.95)


## Losuje łupy do oferty: items = rzeczy z domu klienta (JobBoard - pola node, kind, model,
## slot), supports = ścieżki slotów, na których coś stoi (tam nic nie kładziemy).
## Każdy łup: {node, kind, name, value, mass, durability, on (node mebla), off (x, z w -1..1
## dostępnego blatu), yaw}.
static func roll(rng: RandomNumberGenerator, items: Array, supports: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var free: Array = items.filter(func(it: Dictionary) -> bool:
		return not supports.has(it["slot"]))
	if free.is_empty():
		return out
	var count: int = 1
	if rng.randf() < 0.55:
		count += 1
	if rng.randf() < 0.2:
		count += 1
	var used: Dictionary = {}  # mebel -> true (jeden łup na mebel)
	for i in count:
		# Pierwszy łup to zwykle gotówka (najczęstsza pokusa), następne - losowo z wagami.
		# Rzecz, która nie mieści się na żadnym wolnym meblu - losujemy jeszcze raz.
		var kind: String = ""
		var spots: Array = []
		for attempt in 4:
			kind = _pick_kind(rng, i == 0 and attempt == 0)
			spots = free.filter(func(it: Dictionary) -> bool:
				return not used.has(it["node"]) and String(it["kind"]).trim_prefix("m_") in (KINDS[kind]["on"] as Array) \
						and _fits(kind, String(it["model"])))
			if not spots.is_empty():
				break
		if spots.is_empty():
			continue
		var spot: Dictionary = spots[rng.randi_range(0, spots.size() - 1)]
		used[spot["node"]] = true
		var k: Dictionary = KINDS[kind]
		var value: int = roundi(rng.randi_range(int(k["value"][0]), int(k["value"][1])) / 10.0) * 10
		out.append({
			"node": "loot_%d" % (out.size() + 1), "kind": kind, "name": k["name"], "value": value,
			"mass": float(k["mass"]), "durability": float(k["durability"]), "on": spot["node"],
			"off": Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)),
			"yaw": rng.randf() * TAU,
		})
	return out


static func _pick_kind(rng: RandomNumberGenerator, first: bool) -> String:
	if first:
		return "cash" if rng.randf() < 0.65 else ("envelope" if rng.randf() < 0.6 else "piggy")
	var total: float = 0.0
	for kind: String in KINDS:
		total += float(KINDS[kind]["weight"])
	var r: float = rng.randf() * total
	for kind: String in KINDS:
		r -= float(KINDS[kind]["weight"])
		if r <= 0.0:
			return kind
	return "cash"


## Mieści się na blacie mebla (z zapasem na brzegi)?
static func _fits(kind: String, furniture_model: String) -> bool:
	var top: Vector3 = ItemCatalog.model_size(furniture_model)
	var size: Vector3 = LootModels.size(kind)
	var foot: float = maxf(size.x, size.z)  # obrócony dowolnie - liczymy najdłuższy bok
	return top.x >= foot + 0.08 and top.z >= foot + 0.08 and top.y <= 1.3
