class_name JobBoard
extends RefCounted
## Losowe zlecenia na komputerze. Tablica (kilka ofert) powstaje z jednego ziarna `board_seed`
## - deterministycznie, więc każdy gracz liczy u siebie to samo, a przez sieć idzie tylko liczba.
## Id oferty to "b<ziarno>_<nr>_<ranga>_<poprzednia ranga>" - z samego id da się odtworzyć całe zlecenie. Bez rang ("b<ziarno>_<nr>",
## zapisy sprzed progresji i testy) w grze są wszystkie budynki.
##
## Tryb kreatywny zna jeszcze "t<ziarno>_<budynek>" (test_id): zlecenie z wybranego budynku, spoza tablicy.
##
## Oferta = dom klienta (scena z scenes/houses + wylosowany układ) -> dom docelowy (inna scena
## lub inny układ). W domu klienta sloty losują rzeczy (ItemCatalog), część z nich jest "do
## przewiezienia" - tylko te, dla których w domu docelowym jest wolny slot tego samego rodzaju
## (tam stanie kontur). Reszta zostaje u klienta.
##
## Tablica to plan jednego dnia (PLAN_ZLECEN.md): DAY_LEVELS mówi, ile jest ofert łatwych, średnich, trudnych i VIP.
## Poziom i stawka wynikają z trudu (effort_of), a nie z samej wartości mebli.

const HOUSES_DIR: String = "res://scenes/houses/"
## Poziomy ofert na dany dzień (kolejność na tablicy).
enum Level { EASY, MEDIUM, HARD, VIP }
const LEVEL_NAMES: Array[String] = ["Easy", "Medium", "Hard", "VIP"]
const DAY_LEVELS: Array[int] = [Level.EASY, Level.EASY, Level.MEDIUM, Level.MEDIUM, Level.HARD, Level.VIP]
## Skład dnia młodej firmy (ProgressCatalog): ranga 1 i 2, od trzeciej DAY_LEVELS. VIP-a widać od pierwszego dnia, żeby było po co się starać.
const YOUNG_LEVELS: Array = [[Level.EASY, Level.EASY, Level.MEDIUM, Level.VIP], [Level.EASY, Level.EASY, Level.MEDIUM, Level.MEDIUM, Level.VIP]]
## Ile razy losuje się zlecenie z nowo otwartego budynku, żeby na pewno był na tablicy pierwszego ranka.
const FRESH_ROLLS: int = 6
const TEST_ROLLS: int = 30             ## to samo dla budynku wybranego w trybie kreatywnym
## Wszystkie budynki i zasady (zapisy sprzed progresji, testy, tryb "Wszystko otwarte").
const ALL: int = ProgressCatalog.MAX_RANK + 1       ## bez rang, więc i bez dodatku za renomę
## Z tylu wylosowanych zleceń układa się dzień; trud, od którego zlecenie jest średnie i trudne.
const ROLLS: int = 16
const EFFORT_MEDIUM: float = 12.0
const EFFORT_HARD: float = 17.5
## Trud: punkty za rzecz, za tyle kg ładunku, tyle kg x piętro i za taką wartość mienia (do RISK_MAX).
const EFFORT_ITEM: float = 0.7
const EFFORT_KG: float = 40.0
const EFFORT_STAIRS: float = 80.0
const EFFORT_VALUE: float = 4500.0
const EFFORT_VALUE_MAX: float = 6.0
## Uciążliwy budynek (JobHouse.mission_pay ponad 0.8) i krótki czas (mission_time poniżej 1).
const EFFORT_RULE: float = 6.0
const EFFORT_SCRAP: float = -3.0      ## na złom można rzucać
## Stawka = PAY_SQ x trud² + PAY_LIN x trud + PAY_CARGO x wartość mienia (za ryzyko), VIP i przetarg płacą więcej.
const PAY_SQ: float = 10.5
const PAY_LIN: float = 45.0
const PAY_CARGO: float = 0.06
const PAY_CARGO_MAX: float = 1500.0
const PAY_MIN: float = 900.0
const PAY_MAX: float = 6500.0
const VIP_PAY: float = 1.4
const VIP_REP: float = 4.0            ## od takiej oceny firmy dostaje się zlecenie VIP
## Ile rzeczy do przewiezienia (losowane z zakresu, o ile domy mają tyle miejsc).
const MIN_ITEMS: int = 4
const MAX_ITEMS: int = 16
const SCRAP_ITEMS := Vector2i(6, 13)  ## na złomowisko
## Czas: podstawa + na każdą rzecz + za każde piętro (w obu domach) [s].
const TIME_BASE: float = 600.0
const TIME_PER_ITEM: float = 75.0
const TIME_PER_FLOOR: float = 25.0
## Wysokość piętra do liczenia, na którym piętrze stoi slot [m].
const FLOOR_HEIGHT: float = 2.6
## Konkurencja (RivalCatalog): po ilu naszych zleceniach zabiera ofertę (rozdane między oferty poza pierwszą łatwą
## i VIP-em, ALL_DAY = czeka do wieczora), jak często jest danego dnia przetarg i ile więcej płaci.
const ALL_DAY: int = 3
const PATIENCE: Array[int] = [1, 1, 2, 2]
const TENDER_CHANCE: float = 0.7
const TENDER_PAY: float = 1.25

const REASONS: Array[String] = ["Moving to the other side of town.", "Trading up to a bigger place.",
		"Moving closer to work.", "Moving in with family.", "A new place, fresh from the renovation.",
		"The lease is up. Everything has to be gone today.", "A smaller place, but it has a balcony.",
		"Inherited from an aunt. Time to move in."]

static var _houses: Array = []
static var _houses_loaded: bool = false
static var _boards: Dictionary = {}
static var _tests: Dictionary = {}          ## id -> zlecenie z wybranego budynku


# --- Domy -----------------------------------------------------------------------------------

## Sceny domów (bez plików zaczynających się od "_", np. _szablon.tscn).
static func house_paths() -> Array[String]:
	var out: Array[String] = []
	var files: PackedStringArray = ResourceLoader.list_directory(HOUSES_DIR)
	for f: String in files:
		if f.ends_with(".tscn") and not f.begins_with("_"):
			out.append(HOUSES_DIR + f)
	out.sort()
	return out


## Opis domów: nazwa, waga, układy i ich sloty (czytane raz ze scen).
static func houses() -> Array:
	if _houses_loaded:
		return _houses
	_houses_loaded = true
	for path: String in house_paths():
		var info: Dictionary = _read_house(path)
		if not info.is_empty():
			_houses.append(info)
	return _houses


static func house_district(path: String) -> int:
	for h: Dictionary in houses():
		if h["path"] == path:
			return h["district"]
	return 0


static func _read_house(path: String) -> Dictionary:
	var scene := load(path) as PackedScene
	if scene == null:
		return {}
	var house := scene.instantiate() as JobHouse
	if house == null:
		push_warning("JobBoard: %s nie ma skryptu JobHouse na korzeniu" % path)
		return {}
	if not house.in_jobs:
		house.free()
		return {}
	var info: Dictionary = {"path": path, "name": house.display_name, "weight": house.weight, "district": house.district,
			"pickup": house.can_be_pickup, "dest": house.can_be_destination, "layouts": [], "mission": house.mission_title,
			"mission_text": house.mission_text, "mission_time": house.mission_time, "mission_pay": house.mission_pay,
			"client": house.mission_client, "client_name": house.mission_client_name,
			"kitchen": _kitchen_parts(house), "scrap": house.scrapyard, "contraband": house.contraband, "his": house.his_slots.split(",", false)}
	for layout: Node3D in house.layout_nodes():
		var slots: Array = []
		for slot: ItemSlot in JobHouse.slots_in(layout):
			if not ItemCatalog.has_kind(slot.kind):
				push_warning("JobBoard: %s - nieznany rodzaj '%s'" % [path, slot.kind])
				continue
			var sup: ItemSlot = slot.support_slot()
			var y: float = _local_to(slot, house).origin.y
			slots.append({"path": house._relative_path(slot), "kind": slot.kind, "fill": slot.fill_chance,
					"support": house._relative_path(sup) if sup != null else "",
					"only": slot.only_models, "floor": maxi(0, floori((y + 0.5) / FLOOR_HEIGHT)), "y": y,
					"door": ItemShapes.narrowest_door(path.get_file().get_basename(), String(slot.name))})
		var ground: Dictionary = {}  # piętro -> najniższy slot
		for s: Dictionary in slots:
			ground[s["floor"]] = minf(float(ground.get(s["floor"], INF)), s["y"])
		for s: Dictionary in slots:  # na półce, gzymsie, blacie - a nie na podłodze
			s["raised"] = s["y"] > float(ground[s["floor"]]) + 0.4
		# Najpierw sloty "na podłodze", potem te, które stoją na innych (ich podstawa musi już być).
		var ordered: Array = slots.filter(func(s: Dictionary) -> bool: return s["support"] == "")
		ordered.append_array(slots.filter(func(s: Dictionary) -> bool: return s["support"] != ""))
		(info["layouts"] as Array).append({"name": String(layout.name), "slots": ordered})
	house.free()
	if (info["layouts"] as Array).is_empty():
		push_warning("JobBoard: %s nie ma układów (Layouts/...)" % path)
		return {}
	return info


static func _local_to(node: Node, ancestor: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != ancestor:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


# --- Tablica ofert -----------------------------------------------------------------------------

## Skład dnia firmy o tej randze.
static func day_levels(rank: int) -> Array:
	return DAY_LEVELS if rank > YOUNG_LEVELS.size() else YOUNG_LEVELS[maxi(rank, 1) - 1]


## Czy budynek jest otwarty dla firmy o tej randze.
static func is_open(house: Dictionary, rank: int) -> bool:
	return ProgressCatalog.rank_for("house:" + house_id(house["path"])) <= rank


static func house_id(path: String) -> String:
	return path.get_file().get_basename()


## Tablica na dzień. rank = ranga firmy rano, from = ranga, z którą powstała poprzednia tablica: budynki otwarte od tamtej pory
## są "nowością" i na pewno się pojawiają. Obie liczby siedzą w id oferty, więc każdy gracz wylicza to samo.
static func generate(board_seed: int, rank: int = ALL, from: int = ALL) -> Array[Dictionary]:
	var tail: String = "" if rank >= ALL and from >= ALL else "_%d_%d" % [rank, from]
	var key: String = str(board_seed) + tail
	if _boards.has(key):
		return _boards[key]
	var offers: Array[Dictionary] = _pick_day(board_seed, rank, from)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([board_seed, "dzien"])
	var waits: Array[int] = PATIENCE.duplicate()
	for i in range(waits.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = waits[i]
		waits[i] = waits[j]
		waits[j] = tmp
	var tender: int = rng.randi_range(2, 4) if rng.randf() < TENDER_CHANCE else -1  # średnie albo trudne
	var rivals: bool = rank >= ProgressCatalog.rank_for("rule:rivals")
	for i in offers.size():
		var offer: Dictionary = offers[i]
		var level: int = offer["level"]
		offer["rival"] = String(RivalCatalog.roll(rng)["id"])
		# Nowość czeka do wieczora i nie przepada w przetargu.
		offer["wait"] = ALL_DAY if i == 0 or level == Level.VIP or waits.is_empty() or not rivals or offer["fresh"] else waits.pop_back()
		offer["tender"] = i == tender and level != Level.VIP and not offer["fresh"] and rank >= ProgressCatalog.rank_for("rule:tender")
		offer["min_rep"] = VIP_REP if level == Level.VIP else 0.0
		offer["min_rank"] = ProgressCatalog.rank_for("rule:vip") if level == Level.VIP else 1
		offer["renown"] = ProgressCatalog.pay_bonus(rank) if rank < ALL and level in [Level.EASY, Level.MEDIUM] else 0.0
		_set_pay(offer, rng)
		offer["id"] = "b%d_%d%s" % [board_seed, i, tail]
		# Łupy (lepkie ręce) z osobnego ziarna - nie zmieniają reszty oferty.
		var loot_rng := RandomNumberGenerator.new()
		loot_rng.seed = hash([board_seed, i, "lupy"])
		offer["loot"] = _roll_loot(offer, loot_rng)
	_boards[key] = offers
	return offers


## Oferty na dzień: z ROLLS wylosowanych zleceń takie, które pasują trudem do składu dnia (w razie braku najbliższe).
## Ten sam budynek trafia się raz dziennie, a nowo otwarty na pewno.
static func _pick_day(board_seed: int, rank: int = ALL, from: int = ALL) -> Array[Dictionary]:
	var levels: Array = day_levels(rank)
	var pool: Array[Dictionary] = []
	for i in ROLLS:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([board_seed, i, "oferta"])
		var offer: Dictionary = _make_offer(rng, rank)
		if not offer.is_empty():
			pool.append(offer)
	var picked: Dictionary = {}   # miejsce na tablicy -> oferta
	var seen: Dictionary = {}     # budynki, które już są
	for h: Dictionary in houses():
		if not is_open(h, from) and is_open(h, rank) and h["weight"] > 0.0:
			_place_fresh(h, board_seed, rank, levels, picked, seen)
	var order: Array = range(levels.size())  # najpierw skrajne - środek najłatwiej dobrać
	order.sort_custom(func(a: int, b: int) -> bool:
		var ka: int = -levels[a] if levels[a] >= Level.HARD else 0
		var kb: int = -levels[b] if levels[b] >= Level.HARD else 0
		return a < b if ka == kb else ka < kb)
	for i: int in order:
		if picked.has(i):
			continue
		var level: int = levels[i]
		var best: Dictionary = {}
		var best_off: float = INF
		for offer: Dictionary in pool:
			var off: float = _level_miss(offer["effort"], level) + (100.0 if seen.has(_place(offer)) else 0.0)
			if off < best_off:
				best_off = off
				best = offer
		if best.is_empty():
			break
		pool.erase(best)
		seen[_place(best)] = true
		best["level"] = level
		best["fresh"] = false
		picked[i] = best
	var out: Array[Dictionary] = []
	for i in levels.size():
		if picked.has(i):
			out.append(picked[i])
	return out


## Nowo otwarty budynek: kilka losowań i miejsce na tablicy (poza VIP-em), do którego najlepiej pasuje trudem.
static func _place_fresh(house: Dictionary, board_seed: int, rank: int, levels: Array, picked: Dictionary, seen: Dictionary) -> void:
	var best: Dictionary = {}
	var best_at: int = -1
	var best_off: float = INF
	for k in FRESH_ROLLS:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([board_seed, house_id(house["path"]), k, "nowosc"])
		var offer: Dictionary = _make_offer(rng, rank, house)
		if offer.is_empty() or _place(offer) != house["path"]:
			continue
		for i in levels.size():
			var off: float = _level_miss(offer["effort"], levels[i])
			if levels[i] != Level.VIP and not picked.has(i) and off < best_off:
				best_off = off
				best_at = i
				best = offer
	if best_at < 0:
		return
	best["level"] = levels[best_at]
	best["fresh"] = true
	picked[best_at] = best
	seen[house["path"]] = true


## O ile trud mija się z poziomem (0 = pasuje).
static func _level_miss(effort: float, level: int) -> float:
	match level:
		Level.EASY:
			return maxf(effort - EFFORT_MEDIUM, 0.0)
		Level.MEDIUM:
			return maxf(EFFORT_MEDIUM - effort, 0.0) + maxf(effort - EFFORT_HARD, 0.0)
	return maxf(EFFORT_HARD - effort, 0.0)


## Budynek, który nadaje ton zleceniu (złomowisko albo dom klienta).
static func _place(offer: Dictionary) -> String:
	return offer["dropoff"]["scene"] if offer["scrap"] else offer["pickup"]["scene"]


## Jak ciężka jest robota: liczba i waga rzeczy, dźwiganie po schodach, wartość (jest co stłuc) i zasady budynku.
static func effort_of(required: Array[Dictionary], mission: Dictionary) -> float:
	var kg: float = 0.0
	var stairs: float = 0.0
	var value: float = 0.0
	for it: Dictionary in required:
		kg += float(it["mass"])
		stairs += float(it["mass"]) * (int(it["floor_from"]) + int(it["floor_to"]))
		value += float(it["value"])
	var effort: float = required.size() * EFFORT_ITEM + kg / EFFORT_KG + stairs / EFFORT_STAIRS
	effort += (float(mission["mission_pay"]) - 0.8 + maxf(1.0 - float(mission["mission_time"]), 0.0)) * EFFORT_RULE
	return effort + (EFFORT_SCRAP if mission["scrap"] else minf(value / EFFORT_VALUE, EFFORT_VALUE_MAX))


## Stawka z trudu; pay_ratio, bo rozliczenie (JobCatalog) liczy udział każdej rzeczy od jej wartości.
static func _set_pay(offer: Dictionary, rng: RandomNumberGenerator) -> void:
	var e: float = offer["effort"]
	var cargo: float = maxf(float(JobCatalog.cargo_value(offer)), 1.0)
	var pay: float = PAY_SQ * e * e + PAY_LIN * e + (0.0 if offer["scrap"] else minf(cargo * PAY_CARGO, PAY_CARGO_MAX))
	pay = clampf(pay, PAY_MIN, PAY_MAX) * rng.randf_range(0.92, 1.1)
	pay *= VIP_PAY if offer["level"] == Level.VIP else (TENDER_PAY if offer["tender"] else 1.0)
	pay *= 1.0 + float(offer["renown"])
	offer["pay_ratio"] = roundf(pay / 50.0) * 50.0 / cargo


# --- Wybrany budynek (tryb kreatywny) ----------------------------------------------------------

## Budynki, z których da się wziąć zlecenie, w kolejności, w jakiej otwierają je rangi.
static func test_houses() -> Array:
	var out: Array = houses().filter(func(h: Dictionary) -> bool: return h["weight"] > 0.0 and (h["pickup"] or h["scrap"]))
	var key := func(h: Dictionary) -> String: return "%02d%s" % [ProgressCatalog.rank_for("house:" + house_id(h["path"])), h["path"]]
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return key.call(a) < key.call(b))
	return out


static func test_id(test_seed: int, house: String) -> String:
	return "t%d_%s" % [test_seed, house]


static func is_test(offer_id: String) -> bool:
	return offer_id.begins_with("t") and offer_id.get_slice("_", 0).substr(1).is_valid_int()


## Zlecenie z wybranego budynku: ziarno losuje rzeczy, układ i drugi adres. Bez konkurencji, ocen i rang.
static func _test_offer(offer_id: String) -> Dictionary:
	if _tests.has(offer_id):
		return _tests[offer_id]
	var place: String = offer_id.substr(offer_id.find("_") + 1)
	var found: Array = test_houses().filter(func(h: Dictionary) -> bool: return house_id(h["path"]) == place)
	if found.is_empty():
		return {}
	var house: Dictionary = found[0]
	var offer: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	for k in TEST_ROLLS:
		rng.seed = hash([offer_id, k])
		var o: Dictionary = _make_offer(rng, ALL, {}, house) if house["scrap"] else _make_offer(rng, ALL, house)
		if not o.is_empty() and (offer.is_empty() or o["required_count"] > offer["required_count"]):
			offer = o
		if not offer.is_empty() and offer["required_count"] >= MIN_ITEMS:
			break
	if offer.is_empty():
		return {}
	offer["id"] = offer_id
	offer["level"] = Level.HARD if offer["effort"] >= EFFORT_HARD else (Level.MEDIUM if offer["effort"] >= EFFORT_MEDIUM else Level.EASY)
	offer["rival"] = String(RivalCatalog.roll(rng)["id"])
	offer.merge({"fresh": false, "wait": ALL_DAY, "tender": false, "min_rep": 0.0, "min_rank": 1, "renown": 0.0})
	_set_pay(offer, rng)
	offer["loot"] = _roll_loot(offer, rng)
	_tests[offer_id] = offer
	return offer


static func get_offer(offer_id: String) -> Dictionary:
	if is_test(offer_id):
		return _test_offer(offer_id)
	if not offer_id.begins_with("b") or not "_" in offer_id:
		return {}
	var parts: PackedStringArray = offer_id.substr(1).split("_")
	if not parts.size() in [2, 4] or not Array(parts).all(func(p: String) -> bool: return p.is_valid_int()):
		return {}
	var day: Array[Dictionary] = generate(parts[0].to_int()) if parts.size() == 2 else generate(parts[0].to_int(), parts[2].to_int(), parts[3].to_int())
	for offer: Dictionary in day:
		if offer["id"] == offer_id:
			return offer
	return {}


## Drobne cenne rzeczy klienta na meblach w jego domu (LootCatalog) - nie na tych, na których
## coś stoi (telewizor na szafce RTV, lampka na szafce nocnej).
## Ile szuflad i drzwiczek ma zabudowa kuchni w domu (Storage) - z nazw węzłów modelu.
static func _kitchen_parts(house: JobHouse) -> int:
	var n: int = 0
	for node: Node in house.find_children("*", "WalkinShell", true, false):
		var state: SceneState = (node as WalkinShell).model.get_state() if (node as WalkinShell).model != null else null
		for i in (state.get_node_count() if state != null else 0):
			var part: String = String(state.get_node_name(i))
			if part.begins_with("Szuflada_") or part.begins_with("Drzwiczki_"):
				n += 1
	return n


static func _roll_loot(offer: Dictionary, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var supports: Dictionary = {}
	var filled: Dictionary = {}
	var kitchen: int = 0
	for it: Dictionary in offer.get("items", []):
		filled[it["slot"]] = true
	for h: Dictionary in houses():
		if h["path"] != offer["pickup"]["scene"]:
			continue
		kitchen = int(h.get("kitchen", 0))
		var layouts: Array = h["layouts"]
		var li: int = int(offer["pickup"]["layout"])
		if li < layouts.size():
			for s: Dictionary in layouts[li]["slots"]:
				if s["support"] != "" and filled.has(s["path"]):
					supports[s["support"]] = true
	return LootCatalog.roll(rng, offer.get("items", []), supports, kitchen)


## Ile rzeczy z domu `a` ma w domu `b` slot tej samej rodziny (najlepsza para układów).
static func shared_slots(a: Dictionary, b: Dictionary) -> int:
	var best: int = 0
	for la: Dictionary in a["layouts"]:
		var have: Dictionary = {}
		for s: Dictionary in la["slots"]:
			var fam: String = ItemCatalog.family(s["kind"])
			have[fam] = int(have.get(fam, 0)) + 1
		for lb: Dictionary in b["layouts"]:
			var left: Dictionary = have.duplicate()
			var n: int = 0
			for s: Dictionary in lb["slots"]:
				var fam: String = ItemCatalog.family(s["kind"])
				if int(left.get(fam, 0)) > 0:
					left[fam] -= 1
					n += 1
			best = maxi(best, n)
	return best


## Rozwód: sloty drugiego adresu mają w zleceniu ten przedrostek.
const SECOND: String = "2|"
const TIME_SECOND: float = 150.0   ## dodatkowy czas na drugi adres
const SIDES: Array[String] = ["jej", "jego"]


## Slot, na który ma trafić rzecz, jeśli jedzie pod ten adres (prefix "" albo SECOND). "" = nie tu.
static func dest_slot(it: Dictionary, prefix: String) -> String:
	var to: String = it.get("dest", "")
	if not it.get("required", false) or to == "" or to.begins_with(SECOND) != (prefix == SECOND):
		return ""
	return to.trim_prefix(SECOND)


## Sloty drugiego adresu - z przedrostkiem, żeby nie myliły się z pierwszym.
static func _second_slots(slots: Array) -> Array:
	return slots.map(func(s: Dictionary) -> Dictionary:
		var c: Dictionary = s.duplicate()
		c["path"] = SECOND + s["path"]
		c["support"] = SECOND + s["support"] if s["support"] != "" else ""
		return c)


## Rzeczy na zmianę: jej, jego, jej... - oba adresy dostają podobnie dużo.
static func _alternate(list: Array[Dictionary]) -> Array[Dictionary]:
	var hers: Array = list.filter(func(it: Dictionary) -> bool: return it["side"] == 0)
	var his: Array = list.filter(func(it: Dictionary) -> bool: return it["side"] == 1)
	var out: Array[Dictionary] = []
	for i in maxi(hers.size(), his.size()):
		if i < hers.size():
			out.append(hers[i])
		if i < his.size():
			out.append(his[i])
	return out


## Czy rzecz zmieści się w slocie przeznaczonym na inny rodzaj mebla. Na podłodze liczy się obrys, a na
## półce, gzymsie albo innym meblu także wysokość - i musi tam pasować dokładniej.
static func _slot_fits(model: String, s: Dictionary) -> bool:
	if ItemCatalog.flag(s["kind"], "own_spot"):   # flaming pływa w basenie, reszta by utonęła
		return false
	var need: Vector3 = ItemCatalog.model_size(model)
	var high: bool = s["support"] != "" or s["raised"]
	var slack: float = 0.05 if high else 0.2
	for m: String in ItemCatalog.models_for(s["kind"], s["only"]):
		var size: Vector3 = ItemCatalog.model_size(m)
		if size.x >= need.x - slack and size.z >= need.z - slack and (not high or size.y >= need.y - 0.15):
			return true
	return false


## Na złom jadą zwykłe graty - nie rzeczy, o które chodzi w innym zleceniu (sejf, mamut, skrzynie).
static func _scrappable(house: Dictionary) -> bool:
	for l: Dictionary in house["layouts"]:
		for s: Dictionary in l["slots"]:
			if ItemCatalog.flag(s["kind"], "signature"):
				return false
	return true


## `match_house` - dom klienta: cel musi mieć miejsca na jego rzeczy (domy ze zleceń mają inne meble niż domki Kenney).
static func _pick_house(rng: RandomNumberGenerator, role: String, avoid: String = "", match_house: Dictionary = {}, scrap: bool = true,
		rank: int = ALL) -> Dictionary:
	var pool: Array = houses().filter(func(h: Dictionary) -> bool:
		return h[role] and is_open(h, rank) and (scrap or not h["scrap"]) and h["weight"] > 0.0 and (match_house.is_empty()
				or (_scrappable(match_house) if h["scrap"] else shared_slots(match_house, h) >= MIN_ITEMS)))
	if pool.size() > 1 and avoid != "":
		var others: Array = pool.filter(func(h: Dictionary) -> bool: return h["path"] != avoid)
		if rng.randf() < 0.75 and not others.is_empty():  # najczęściej inny dom niż klienta (ale ten sam też się zdarza)
			pool = others
	if pool.is_empty():
		return {}
	var total: float = 0.0
	for h: Dictionary in pool:
		total += float(h["weight"])
	var r: float = rng.randf() * total
	for h: Dictionary in pool:
		r -= float(h["weight"])
		if r <= 0.0:
			return h
	return pool.back()


## rank = tylko budynki otwarte od tej rangi, only = konkretny dom klienta (nowość na tablicy), to = konkretne złomowisko.
static func _make_offer(rng: RandomNumberGenerator, rank: int = ALL, only: Dictionary = {}, to: Dictionary = {}) -> Dictionary:
	var best: Dictionary = {}
	for attempt in 8:
		var pickup: Dictionary = only if not only.is_empty() and only["pickup"] else _pick_house(rng, "pickup", "", {}, true, rank)
		var dest: Dictionary = _pick_house(rng, "dest", pickup.get("path", ""), pickup, only.is_empty() or only["scrap"], rank)
		if not to.is_empty():
			dest = to if not pickup.is_empty() and _scrappable(pickup) else {}
		if pickup.is_empty():
			return {}
		if dest.is_empty():
			continue
		var pl: int = rng.randi_range(0, (pickup["layouts"] as Array).size() - 1)
		var dl: int = rng.randi_range(0, (dest["layouts"] as Array).size() - 1)
		if dest["path"] == pickup["path"] and (dest["layouts"] as Array).size() > 1:
			while dl == pl:
				dl = rng.randi_range(0, (dest["layouts"] as Array).size() - 1)
		var second: Dictionary = {}
		var l2: int = 0
		if not (pickup["his"] as PackedStringArray).is_empty() and not dest["scrap"]:
			second = _pick_house(rng, "dest", dest["path"], pickup, false, rank)
			if second.is_empty():
				continue
			l2 = rng.randi_range(0, (second["layouts"] as Array).size() - 1)
		var offer: Dictionary = _fill(rng, pickup, pl, dest, dl, second, l2)
		if offer.is_empty():
			continue
		if best.is_empty() or offer["required_count"] > best["required_count"]:
			best = offer
		if best["required_count"] >= MIN_ITEMS:
			break
	return best if not best.is_empty() and best["required_count"] > 0 else {}


## Galeria: jedna z identycznych rzeczy rodzaju z polem "decoy" to zwykły śmietnik (lekki i za 10 zł).
static func _plant_decoys(rng: RandomNumberGenerator, items: Array[Dictionary]) -> void:
	var same: Dictionary = {}  # rodzaj -> rzeczy
	for it: Dictionary in items:
		if (ItemCatalog.KINDS[it["kind"]] as Dictionary).has("decoy"):
			(same.get_or_add(it["kind"], []) as Array).append(it)
	for kind: String in same:
		var list: Array = same[kind]
		if list.size() > 1:
			(list[rng.randi_range(0, list.size() - 1)] as Dictionary).merge(ItemCatalog.KINDS[kind]["decoy"], true)


## Losuje rzeczy w domu klienta i dobiera im miejsca w domu docelowym.
static func _fill(rng: RandomNumberGenerator, pickup: Dictionary, pl: int, dest: Dictionary, dl: int,
		second: Dictionary = {}, l2: int = 0) -> Dictionary:
	var p_slots: Array = pickup["layouts"][pl]["slots"]
	var d_slots: Array = dest["layouts"][dl]["slots"]
	var split: bool = not second.is_empty()   # rozwód: jej rzeczy pod pierwszy adres, jego pod drugi
	var sides: Array = [d_slots]
	if split:
		sides.append(_second_slots(second["layouts"][l2]["slots"]))
		d_slots = sides[0] + sides[1]
	# 1. Co stoi u klienta: cały układ umeblowany (każdy slot), jedzie tylko część rzeczy.
	var filled: Dictionary = {}  # slot -> rzecz
	var items: Array[Dictionary] = []
	var counter: Dictionary = {}
	for s: Dictionary in p_slots:
		if s["support"] != "" and not filled.has(s["support"]):
			continue
		var it: Dictionary = ItemCatalog.roll_item(s["kind"], rng, s["only"])
		if it.is_empty():
			continue
		counter[s["kind"]] = int(counter.get(s["kind"], 0)) + 1
		it["node"] = "%s_%d" % [s["kind"], counter[s["kind"]]]
		it["slot"] = s["path"]
		it["floor_from"] = s["floor"]
		it["stuck"] = not ItemShapes.passes(it["model"], s["door"])   # nie wyniesie się przez drzwi - zostaje
		it["required"] = false
		it["dest"] = ""
		if split:
			it["side"] = int(String(s["path"]).get_file() in (pickup["his"] as PackedStringArray))
			it["name"] = "%s (%s)" % [it["name"], SIDES[it["side"]]]
		filled[s["path"]] = it
		items.append(it)
	_plant_decoys(rng, items)
	# 2. Co z tego jedzie: losowa kolejność, każda rzecz dostaje wolny slot tej samej rodziny.
	var order: Array[Dictionary] = items.filter(func(it: Dictionary) -> bool: return not it["stuck"])
	for i in range(order.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Dictionary = order[i]
		order[i] = order[j]
		order[j] = tmp
	# Rzeczy, o które chodzi w zleceniu (sejf, dziwne skrzynie, trzy kosze), jadą zawsze - na początek kolejki.
	var stars: Array[Dictionary] = order.filter(func(it: Dictionary) -> bool: return ItemCatalog.flag(it["kind"], "signature"))
	order = stars + order.filter(func(it: Dictionary) -> bool: return not it in stars)
	if split:
		order = _alternate(order)
	var target: int = rng.randi_range(MIN_ITEMS, MAX_ITEMS)
	var taken: Dictionary = {}  # slot docelowy -> true
	var count: int = 0
	if dest["scrap"]:  # złomowisko: bierzemy, co popadnie, bez konturów
		for it: Dictionary in order.slice(0, rng.randi_range(SCRAP_ITEMS.x, SCRAP_ITEMS.y)):
			it["required"] = true
			it["floor_to"] = 0
			count += 1
	var holds: Dictionary = {}                 # sloty, na których coś ma stać: nie dla mebli z czymś na stałe na blacie
	for s: Dictionary in d_slots:
		holds[s["support"]] = true
	for pass_i in (0 if dest["scrap"] else 2):  # drugi przebieg: rzeczy na innych rzeczach (ich podstawa już przydzielona)
		for it: Dictionary in order:
			if count >= target or it["required"]:
				continue
			var options: Array = []
			var slots: Array = sides[int(it.get("side", 0))]
			for s: Dictionary in slots:
				var same: bool = s["kind"] == it["kind"]
				if ItemCatalog.family(s["kind"]) != ItemCatalog.family(it["kind"]) or taken.has(s["path"]):
					continue
				if s["support"] != "" and not taken.has(s["support"]):
					continue
				if holds.has(s["path"]) and ItemCatalog.flag(it["kind"], "no_top"):
					continue
				var only: PackedStringArray = s["only"]
				if same and not only.is_empty() and not it["model"] in only:
					continue
				if not ItemShapes.passes(it["model"], s["door"]):
					continue
				if not same and not _slot_fits(it["model"], s):
					continue
				options.append(s)
			if options.is_empty() and ItemCatalog.flag(it["kind"], "signature"):
				options = _room_for(it, slots, taken)
			if options.is_empty():
				continue
			var d: Dictionary = options[rng.randi_range(0, options.size() - 1)]
			taken[d["path"]] = true
			it["required"] = true
			it["dest"] = d["path"]
			it["floor_to"] = d["floor"]
			count += 1
	# 3. Co już stoi w nowym domu: każdy slot, który nie czeka na rzecz klienta (ani nie stoi
	# na takiej - podstawa dojedzie dopiero z przeprowadzką).
	var dest_items: Array[Dictionary] = []
	var d_filled: Dictionary = {}  # slot -> true
	var d_counter: Dictionary = {}
	for s: Dictionary in d_slots:
		if taken.has(s["path"]):
			continue
		if s["support"] != "" and not d_filled.has(s["support"]):
			continue
		var it: Dictionary = ItemCatalog.roll_item(s["kind"], rng, s["only"])
		if it.is_empty():
			continue
		d_counter[s["kind"]] = int(d_counter.get(s["kind"], 0)) + 1
		it["node"] = "dest_%s_%d" % [s["kind"], d_counter[s["kind"]]]
		it["slot"] = s["path"]
		it["floor_from"] = s["floor"]
		it["required"] = false
		it["dest"] = ""
		d_filled[s["path"]] = true
		dest_items.append(it)
	# 4. Karta zlecenia.
	var time: float = TIME_BASE
	if split:
		time += TIME_SECOND
	var required: Array[Dictionary] = []
	for it: Dictionary in items:
		if it["required"]:
			required.append(it)
			time += TIME_PER_ITEM + TIME_PER_FLOOR * (int(it["floor_from"]) + int(it["floor_to"]))
	if split:  # rozwód: każde z nich musi coś dostać
		var hers: int = required.filter(func(it: Dictionary) -> bool: return String(it["dest"]).begins_with(SECOND)).size()
		if mini(hers, required.size() - hers) < 2:
			return {}
	var mission: Dictionary = dest if dest["scrap"] else pickup  # kto narzuca zasady zlecenia
	var title: String = "Small Move" if count <= 6 else ("Moving Job" if count <= 11 else "Big Move")
	if mission["mission"] != "":
		title = mission["mission"]
	var time_limit: float = ceilf(time * float(mission["mission_time"]) / 30.0) * 30.0
	var client: Dictionary = ClientPersona.cast(ClientPersona.roll(rng), pickup["client"], pickup["client_name"])
	if client["trait"] == "wyluz":
		time_limit = ceilf(time_limit * ClientPersona.CALM_TIME / 30.0) * 30.0  # wyluzowany: nigdzie się nie spieszy
	var job: Dictionary = {
		"title": title,
		"pitch": String(mission["mission_text"]) if mission["mission_text"] != "" else REASONS[rng.randi_range(0, REASONS.size() - 1)],
		"client": client,
		"effort": effort_of(required, mission),
		"time_limit": time_limit,
		"pickup": {"scene": pickup["path"], "layout": pl, "name": pickup["name"], "district": pickup["district"]},
		"dropoff": {"scene": dest["path"], "layout": dl, "name": dest["name"], "district": dest["district"]},
		"items": items,
		"dest_items": dest_items,
		"required_count": count,
		"scrap": dest["scrap"],
		"contraband": pickup["contraband"] and not dest["scrap"],
	}
	if split:
		job["dropoff2"] = {"scene": second["path"], "layout": l2, "name": second["name"], "district": second["district"]}
		var here: Array[Dictionary] = []
		var there: Array[Dictionary] = []
		for it: Dictionary in dest_items:
			(there if String(it["slot"]).begins_with(SECOND) else here).append(it)
			it["slot"] = String(it["slot"]).trim_prefix(SECOND)
		job["dest_items"] = here
		job["dest_items2"] = there
	return job


## Gdzie jeszcze zmieści się rzecz bez własnego miejsca w nowym domu: wolne sloty na podłodze
## (na parterze, jeśli się da), w których mieści się coś co najmniej tak dużego.
static func _room_for(it: Dictionary, d_slots: Array, taken: Dictionary) -> Array:
	var need: Vector3 = ItemCatalog.model_size(it["model"])
	var held: Dictionary = {}  # sloty, na których coś ma stać
	for s: Dictionary in d_slots:
		held[s["support"]] = true
	var best: Array = []
	var lowest: int = 99
	for s: Dictionary in d_slots:
		if s["support"] != "" or s["raised"] or not ItemShapes.passes(it["model"], s["door"]) or ItemCatalog.flag(s["kind"], "own_spot") or taken.has(s["path"]) or held.has(s["path"]) or int(s["floor"]) > lowest:
			continue
		var fits: bool = false
		for model: String in ItemCatalog.models_for(s["kind"], s["only"]):
			var size: Vector3 = ItemCatalog.model_size(model)
			fits = fits or (size.x >= need.x - 0.12 and size.z >= need.z - 0.12)
		if not fits:
			continue
		if int(s["floor"]) < lowest:
			lowest = int(s["floor"])
			best.clear()
		best.append(s)
	return best


static func _plural(n: int, one: String, many: String) -> String:
	return one if n == 1 else many
