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
## Część rzeczy leży w szufladach i szafkach (Storage, pole "in"). Pamiątki (keep = true: album, sztuczna szczęka, pilot...)
## to przede wszystkim rzeczy do przeniesienia: odwiezione do nowego domu dają premię za uczciwość (reward), a kto woli,
## może je podprowadzić. To samo dotyczy każdego innego łupu, tylko premia jest mniejsza.
## Po zleceniu klient może się zorientować, że czegoś brakuje (find_chance) - wtedy potrąca
## wartość z karą z zapłaty (FOUND_FINE), a łup przepada.
##
## Pola rodzaju: name, value [zł od, do], mass [kg], durability, pocket, cash (true = gotówka,
## bez pasera), fence (kategoria z DarkwebCatalog.FENCE), weight (jak często), on (rodzaje
## mebli, na których może leżeć - ItemCatalog.KINDS, także z przedrostkiem "m_"), notice (mnożnik szansy, że klient zauważy).

## Ile sekund trwa chowanie do kieszeni.
const POCKET_TIME: float = 3.0
## Ile rzeczy mieści się w kieszeniach jednej osoby.
const POCKET_MAX: int = 3
## Zręczne palce: puszczenie E w zielonym polu kółka kończy chowanie od razu. Szerokość pola (część POCKET_TIME).
const QUICK_WIDTH: float = 0.11
## Zamówienie pasera: jak często jest i ile razy lepiej płaci za tę jedną rzecz.
const WISH_CHANCE: float = 0.5
const WISH_MULT: float = 2.5
## W ilu zleceniach w ogóle jest co ukraść.
const THEFT_CHANCE: float = 0.75
## Szansa, że łup z listy "small" leży w szufladzie, a nie na wierzchu.
const DRAWER_CHANCE: float = 0.55
## Odwieziony klientowi drobiazg: taka część wartości, co najmniej REWARD_MIN.
const REWARD_PART: float = 0.12
const REWARD_MIN: int = 20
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
	"cash": {"name": "Wad of Cash", "value": [40, 180], "mass": 0.2, "durability": 400,
			"pocket": true, "cash": true, "fence": "", "weight": 2.5, "small": true, "notice": 0.8,
			"on": ["stol", "stol_okragly", "stolik_kawowy", "biurko", "biurko_narozne", "biurko_drewniane",
					"komoda", "szafka_nocna", "regal_niski", "szafka_kuchenna", "szafka_rtv"]},
	"envelope": {"name": "Envelope of Cash", "value": [150, 350], "mass": 0.2, "durability": 400,
			"pocket": true, "cash": true, "fence": "", "weight": 1.5, "small": true, "notice": 1.2,
			"on": ["komoda", "szafka_nocna", "biurko", "biurko_narozne", "biurko_drewniane", "regal_niski"]},
	"watch": {"name": "Gold Watch", "value": [200, 650], "mass": 0.3, "durability": 60,
			"pocket": true, "cash": false, "fence": "Jewelry and Watches", "weight": 1.5, "small": true, "notice": 1.0,
			"on": ["szafka_nocna", "komoda", "biurko", "biurko_narozne", "biurko_drewniane"]},
	"phone": {"name": "Smartphone", "value": [300, 900], "mass": 0.3, "durability": 40,
			"pocket": true, "cash": false, "fence": "Electronics", "weight": 1.5, "small": true, "notice": 1.3,
			"on": ["stol", "stol_okragly", "stolik_kawowy", "biurko", "biurko_narozne", "biurko_drewniane",
					"komoda", "szafka_nocna"]},
	"jewelry": {"name": "Jewelry Box", "value": [300, 850], "mass": 1.2, "durability": 70,
			"pocket": false, "cash": false, "fence": "Jewelry and Watches", "weight": 1.2, "notice": 1.2,
			"on": ["komoda", "szafka_nocna"]},
	"console": {"name": "Game Console", "value": [700, 1400], "mass": 3.5, "durability": 35,
			"pocket": false, "cash": false, "fence": "Electronics", "weight": 1.3, "notice": 1.3,
			"on": ["szafka_rtv", "stolik_kawowy", "biurko", "biurko_narozne", "biurko_drewniane", "regal_niski"]},
	"whisky": {"name": "Collectible Whiskey", "value": [200, 600], "mass": 1.4, "durability": 15,
			"pocket": false, "cash": false, "fence": "Collectible Liquor", "weight": 1.2, "notice": 1.0,
			"on": ["komoda", "stol", "stol_okragly", "stolik_kawowy", "szafka_kuchenna", "regal_niski"]},
	"piggy": {"name": "Piggy Bank", "value": [30, 120], "mass": 1.3, "durability": 20,
			"pocket": false, "cash": true, "fence": "", "weight": 0.8, "notice": 0.9,
			"on": ["komoda", "szafka_nocna", "regal_niski", "biurko", "biurko_drewniane"]},
	"album": {"name": "Family Photo Album", "value": [60, 140], "mass": 0.8, "durability": 200, "keep": true, "reward": 90,
			"pocket": true, "cash": false, "fence": "Paintings and Antiques", "weight": 1.2, "notice": 1.8, "small": true, "on": []},
	"teeth": {"name": "Set of Dentures", "value": [40, 90], "mass": 0.4, "durability": 25, "keep": true, "reward": 80,
			"pocket": true, "cash": false, "fence": "Paintings and Antiques", "weight": 1.0, "notice": 2.0, "small": true, "on": []},
	"remote": {"name": "Universal Remote", "value": [30, 80], "mass": 0.2, "durability": 80, "keep": true, "reward": 60,
			"pocket": true, "cash": false, "fence": "Electronics", "weight": 1.3, "notice": 1.5, "small": true, "on": []},
	"keys": {"name": "Bunch of Keys to Nothing", "value": [20, 60], "mass": 0.2, "durability": 400, "keep": true, "reward": 50,
			"pocket": true, "cash": false, "fence": "Paintings and Antiques", "weight": 1.2, "notice": 1.2, "small": true, "on": []},
	"teddy": {"name": "Teddy Bear", "value": [40, 100], "mass": 0.3, "durability": 300, "keep": true, "reward": 100,
			"pocket": true, "cash": false, "fence": "Paintings and Antiques", "weight": 1.0, "notice": 1.9, "small": true, "on": []},
}

## Charakter klienta (ClientPersona.TRAITS) -> bazowa szansa, że zauważy brak jednej rzeczy.
const TRAIT_NOTICE: Dictionary = {"sknera": 0.3, "pedant": 0.22, "nerwus": 0.14, "gadula": 0.08,
		"pomocny": 0.07, "wyluz": 0.04}
## Wygląd klienta (Pedestrian.VARIANTS): babcia liczy wszystko, grubasowi nie chce się wstać,
## nerd ma wszystko spisane w arkuszu, Tonya widzi wszystko, szef patrzy i milczy, taryfiarz zerka w lusterko,
## turysta ma zdjęcia każdej rzeczy, ważniak ma wszystko w protokole, Janusz
## w kosztach, influ na zdjęciach, mafiozo sam z tego żył, dziadek zna każdy mebel po głosie, a diler nie śpi i patrzy na ręce.
const VARIANT_NOTICE: Array[float] = [0.0, 0.0, 0.06, -0.03, 0.05, 0.04, 0.03, 0.0, 0.08, 0.05, 0.07, 0.06, 0.1, 0.06, 0.09, -0.05, -0.02, 0.05, 0.08, 0.08, 0.1, 0.04, 0.06, 0.12]


static func info(kind: String) -> Dictionary:
	return KINDS.get(kind, {})


static func is_pocket(kind: String) -> bool:
	return bool(info(kind).get("pocket", false))


## Zielone pole kółka dla tej rzeczy: (początek, koniec) jako część POCKET_TIME - to samo u gracza i hosta.
static func quick_zone(item_name: String) -> Vector2:
	var at: float = 0.34 + 0.30 * float(absi(hash(item_name + "palce")) % 1000) / 1000.0
	return Vector2(at, at + QUICK_WIDTH)


static func is_cash(kind: String) -> bool:
	return bool(info(kind).get("cash", false))


## Ile paser płaci za tę rzecz [zł] (gotówka: cała wartość).
static func fence_price(kind: String, value: int) -> int:
	if is_cash(kind):
		return value
	return roundi(value * DarkwebCatalog.fence_rate(String(info(kind).get("fence", ""))))


static func is_keepsake(kind: String) -> bool:
	return bool(info(kind).get("keep", false))


## Premia, gdy rzecz wróci do klienta w nowym domu.
static func reward(kind: String, value: int) -> int:
	return int(info(kind).get("reward", maxi(REWARD_MIN, roundi(value * REWARD_PART / 10.0) * 10)))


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


## Losuje drobiazgi do oferty: items = rzeczy z domu klienta (JobBoard - pola node, kind, model, slot), supports = ścieżki
## slotów, na których coś stoi (tam nic nie kładziemy), kitchen = ile szuflad i drzwiczek ma kuchnia w domu.
## Każdy: {node, kind, name, value, mass, durability, on (node mebla albo HOUSE), in (numer szuflady, -1 = na blacie),
## off (x, z w -1..1 dostępnego blatu), yaw}.
const HOUSE: String = "@dom"


static func roll(rng: RandomNumberGenerator, items: Array, supports: Dictionary, kitchen: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var free: Array = items.filter(func(it: Dictionary) -> bool:
		return not supports.has(it["slot"]))
	var drawers: Array = []             # [node mebla, numer części]
	for it: Dictionary in items:
		for i in int(Storage.MODELS.get(String(it["model"]), 0)):
			drawers.append([it["node"], i])
	for i in kitchen:
		drawers.append([HOUSE, i])
	var used: Dictionary = {}           # mebel -> true (jeden łup na blat)
	var count: int = 0
	if rng.randf() < THEFT_CHANCE:
		count = 1 + int(rng.randf() < 0.55) + int(rng.randf() < 0.2)
	for i in count:
		# Pierwszy łup to zwykle gotówka (najczęstsza pokusa), następne - losowo z wagami.
		# Rzecz, która nie mieści się na żadnym wolnym meblu - losujemy jeszcze raz.
		var kind: String = ""
		var spots: Array = []
		var hidden: bool = false
		for attempt in 4:
			kind = _pick_kind(rng, i == 0 and attempt == 0)
			hidden = not drawers.is_empty() and bool(KINDS[kind].get("small", false)) and rng.randf() < DRAWER_CHANCE
			spots = free.filter(func(it: Dictionary) -> bool:
				return not used.has(it["node"]) and String(it["kind"]).trim_prefix("m_") in (KINDS[kind]["on"] as Array) \
						and _fits(kind, String(it["model"])))
			if hidden or not spots.is_empty():
				break
		if hidden:
			out.append(_entry(rng, out.size(), kind, drawers.pop_at(rng.randi_range(0, drawers.size() - 1))))
		elif not spots.is_empty():
			var spot: Dictionary = spots[rng.randi_range(0, spots.size() - 1)]
			used[spot["node"]] = true
			out.append(_entry(rng, out.size(), kind, [spot["node"], -1]))
	# Pamiątki w szufladach: im więcej szuflad, tym więcej warto zajrzeć.
	var kinds: Array = KINDS.keys().filter(func(k: String) -> bool: return is_keepsake(k))
	for i in 3:
		if drawers.size() >= 2 + i * 3 and rng.randf() < 0.62 - 0.12 * i:
			var kind: String = kinds.pop_at(rng.randi_range(0, kinds.size() - 1))
			out.append(_entry(rng, out.size(), kind, drawers.pop_at(rng.randi_range(0, drawers.size() - 1))))
	var wanted: Array = out.filter(func(lt: Dictionary) -> bool: return not is_cash(lt["kind"]))
	if not wanted.is_empty() and rng.randf() < WISH_CHANCE:
		wanted[rng.randi_range(0, wanted.size() - 1)]["wish"] = true
	return out


static func _entry(rng: RandomNumberGenerator, index: int, kind: String, at: Array) -> Dictionary:
	var k: Dictionary = KINDS[kind]
	return {
		"node": "loot_%d" % (index + 1), "kind": kind, "name": k["name"],
		"value": roundi(rng.randi_range(int(k["value"][0]), int(k["value"][1])) / 10.0) * 10,
		"mass": float(k["mass"]), "durability": float(k["durability"]), "on": at[0], "in": at[1],
		"off": Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)),
		"yaw": rng.randf() * TAU if int(at[1]) < 0 else rng.randf_range(-0.35, 0.35),
	}


static func _pick_kind(rng: RandomNumberGenerator, first: bool) -> String:
	if first:
		return "cash" if rng.randf() < 0.65 else ("envelope" if rng.randf() < 0.6 else "piggy")
	var kinds: Array = KINDS.keys().filter(func(k: String) -> bool: return not is_keepsake(k))
	var total: float = 0.0
	for kind: String in kinds:
		total += float(KINDS[kind]["weight"])
	var r: float = rng.randf() * total
	for kind: String in kinds:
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
