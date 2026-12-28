class_name JobCatalog
extends RefCounted
## Zasady zleceń: wynagrodzenie, kary, rozliczenie. Same zlecenia losuje JobBoard
## (domy ze scen scenes/houses + losowe rzeczy z ItemCatalog).
##
## Pola zlecenia (słownik z JobBoard):
##   id, title, pitch (co mówi klient), level, effort, rival, wait, tender, min_rep - karta na komputerze
##   time_limit  - czas na wykonanie [s]
##   pay_ratio   - jaką część wartości mienia klient płaci firmie (za idealne wykonanie)
##   pickup / dropoff - {scene, layout, name}: scena domu i wylosowany układ
##   items       - rzeczy w domu klienta: {node, slot, dest, required, kind, model, name, mass,
##                 value, durability, label, floor_from, floor_to}
##                 required = false: rzecz zostaje u klienta (szkody liczą się i tak).
##   dest_items  - meble, które już stoją w domu docelowym (te same pola, slot = miejsce
##                 w nowym domu, required = false) - wszystkie sloty poza tymi z konturami.
##   loot        - drobne cenne rzeczy klienta na meblach (lepkie ręce, LootCatalog.roll).
##
## Wypłata (compute_result) jest tu, żeby łatwo ją później zmienić (system pieniędzy,
## premie, opinie klientów...).

const DEFAULT_TIME_LIMIT: float = 900.0   ## 15 minut
const DEFAULT_PAY_RATIO: float = 0.4      ## 40% wartości mienia
## Kara za spóźnienie (część wypłaty).
const LATE_PENALTY: float = 0.25
## Rzecz dowieziona, ale nie postawiona na swoim miejscu (kontur) - tyle jej części wypłaty.
const UNPLACED_FACTOR: float = 0.8


static func get_job(job_id: String) -> Dictionary:
	return HeistCatalog.get_job(job_id) if HeistCatalog.is_heist(job_id) else JobBoard.get_offer(job_id)


## Wagi w katalogu są pod dwóch graczy (lodówka 60-75 kg - razem, bez problemu).
## Jeden gracz: ciężkie rzeczy lżejsze - ponad SOLO_FREE kg liczy się tylko SOLO_KEEP nadwyżki
## (lodówka 75 kg -> 42 kg: da się samemu, ale z zadyszką; kolejność ciężarów zostaje).
## Trzech i więcej: najcięższe (od CREW3_FROM kg) cięższe o CREW3_MULT - lodówkę, szafę czy
## kanapę wygodnie niesie się we trzech (we dwóch da się, ale szybko brakuje tchu).
const SOLO_FREE: float = 25.0
const SOLO_KEEP: float = 0.35
const CREW3_FROM: float = 50.0
const CREW3_MULT: float = 1.35


static func crew_mass(mass: float, crew: int) -> float:
	if crew <= 1 and mass > SOLO_FREE:
		return snappedf(SOLO_FREE + (mass - SOLO_FREE) * SOLO_KEEP, 0.5)
	if crew >= 3 and mass >= CREW3_FROM:
		return snappedf(mass * CREW3_MULT, 0.5)
	return mass


## Kopia zlecenia z wagami dopasowanymi do liczby graczy (crew_mass).
static func for_crew(job: Dictionary, crew: int) -> Dictionary:
	if crew == 2 or job.is_empty():
		return job
	var out: Dictionary = job.duplicate(true)  # (JobBoard trzyma oferty w pamięci)
	for key: String in ["items", "dest_items", "dest_items2"]:
		for it: Dictionary in out.get(key, []):
			it["mass"] = crew_mass(float(it["mass"]), crew)
	return out


## Rzeczy do przewiezienia.
static func required_items(job: Dictionary) -> Array:
	return (job.get("items", []) as Array).filter(func(it: Dictionary) -> bool: return it.get("required", false))


## Wartość mienia do przewiezienia [zł] (od niej liczy się wynagrodzenie).
static func cargo_value(job: Dictionary) -> int:
	var sum: float = 0.0
	for it: Dictionary in required_items(job):
		sum += float(it["value"])
	return roundi(sum)


## Wartość rzeczy z katalogu zlecenia po nazwie węzła (bez szkód). -1 = nie ma takiej.
static func item_value(job: Dictionary, node_name: String) -> float:
	for it: Dictionary in job.get("items", []):
		if it["node"] == node_name:
			return float(it["value"])
	return -1.0


## Ile firma dostanie za idealnie wykonane zlecenie (zaokrąglone do 10 zł).
static func perfect_pay(job: Dictionary) -> int:
	return roundi(cargo_value(job) * float(job.get("pay_ratio", DEFAULT_PAY_RATIO)) / 10.0) * 10


static func time_limit(job: Dictionary) -> float:
	return float(job.get("time_limit", DEFAULT_TIME_LIMIT))


## Klient (JobClient): zadowolony daje napiwek (do TIP_MAX przy nastroju 100, od TIP_FROM),
## wkurzony obcina zapłatę (do CUT_MAX przy nastroju 0, poniżej CUT_FROM). Premie z charakteru.
const TIP_FROM: float = 70.0
const TIP_MAX: float = 0.1
const CUT_FROM: float = 40.0
const CUT_MAX: float = 0.2
const BONUS_FAST: float = 0.15      ## nerwus: skończone, gdy zostało FAST_LEFT czasu
const FAST_LEFT: float = 0.35
const BONUS_PLACED: float = 0.15    ## pedant: wszystko na swoim miejscu
const BONUS_BEER: float = 0.1       ## gaduła: zadowolony (BEER_MOOD) daje na piwo
const BEER_MOOD: float = 70.0
const SWAP_PART: float = 0.25       ## rozwód: kara za rzecz pod złym adresem (część wartości)
const STINGY_DAMAGE: float = 0.5    ## sknera: szkody liczy x1,5 (dopłata 50% szkód)


## Ubezpieczenie ładunku: szkody do INSURED_FROM pełnej zapłaty płaci firma, z nadwyżki tylko 25%.
## Jedno stłuczone dzieło sztuki boli, ale nie kasuje całego zlecenia.
const INSURED_FROM: float = 0.35
const INSURED_PART: float = 0.75


static func insurance(base: int, damage: int) -> int:
	return maxi(roundi((damage - base * INSURED_FROM) * INSURED_PART), 0)


static func _r10(x: float) -> int:
	return roundi(x / 10.0) * 10


## Rozliczenie zlecenia. stats (z JobSession): delivered, placed, total, delivered_value,
## placed_value - liczba i wartość mienia dowiezionego do nowego domu / postawionego na swoim
## miejscu. client (JobClient.state, może być pusty): trait, mood. Zwraca pozycje do pokazania
## (lines) i sumę (total_pay).
static func compute_result(job: Dictionary, stats: Dictionary, damage: int, time_left: float,
		client: Dictionary = {}) -> Dictionary:
	var base: int = perfect_pay(job)
	var cargo: float = maxf(float(cargo_value(job)), 1.0)
	var delivered: int = stats.get("delivered", 0)
	var placed: int = stats.get("placed", 0)
	var total: int = stats.get("total", 0)
	var delivered_share: float = clampf(float(stats.get("delivered_value", 0.0)) / cargo, 0.0, 1.0)
	var placed_share: float = clampf(float(stats.get("placed_value", 0.0)) / cargo, 0.0, delivered_share)
	var missing: int = roundi(base * (1.0 - delivered_share))
	var unplaced: int = roundi(base * (delivered_share - placed_share) * (1.0 - UNPLACED_FACTOR))
	var late: int = roundi(base * LATE_PENALTY) if time_left <= 0.0 else 0
	var trait_id: String = String(client.get("trait", ""))
	if trait_id == "sknera" and late > 0:
		late = roundi(late * 0.5)
	var lines: Array = [
		["Pay for perfect work", base],
	]
	if missing > 0:
		lines.append(["Not delivered (%d of %d items)" % [total - delivered, total], -missing])
	if unplaced > 0:
		lines.append(["Not in the right place (%d items)" % (delivered - placed), -unplaced])
	if damage > 0:
		lines.append(["Damage to client's property", -damage])
	var insured: int = insurance(base, damage)
	if insured > 0:
		lines.append(["Insurance covers the rest of the damage (%d%%)" % roundi(INSURED_PART * 100.0), insured])
	var policy: int = 0  # polisa z banku: połowa tego, co zostało po zwykłym ubezpieczeniu
	if stats.get("policy", false) and damage > insured:
		policy = roundi((damage - insured) * Company.POLICY_PART)
		lines.append(["Bank insurance pays back", policy])
	if late > 0:
		lines.append(["Late (−%d%%)" % roundi(LATE_PENALTY * 100.0 * (0.5 if trait_id == "sknera" else 1.0)), -late])
	var extra: int = 0
	# Lepkie ręce: klient doliczył się braków (LootTracker.server_settle) - zwrot z karą.
	var theft: Dictionary = stats.get("theft", {})
	var fine: int = int(theft.get("fine", 0))
	if fine > 0:
		var names: PackedStringArray = []
		for nm in theft.get("found", []):
			names.append(ClientLines.lower_name(String(nm)))
		lines.append(["The client noticed what's missing: %s (refund + penalty)" % ", ".join(names), -fine])
		extra -= fine
	var honest: int = int(theft.get("reward", 0))
	if honest > 0:
		var things: PackedStringArray = []
		for nm in theft.get("returned", []):
			things.append(ClientLines.lower_name(String(nm)))
		lines.append(["Small things returned: %s" % ", ".join(things), honest])
		extra += honest
	var swapped: int = int(stats.get("swapped", 0))
	if swapped > 0:
		var swap_fine: int = _r10(float(stats.get("swapped_value", 0.0)) * SWAP_PART)
		lines.append(["Things at the wrong ex's place (%d items)" % swapped, -swap_fine])
		extra -= swap_fine
	var police: int = int(stats.get("police", 0))
	if police > 0:
		lines.append(["Tickets (cargo inspection)", -police])
		extra -= police
	# Numery i zakłady szefa (StuntWatch). Zakłady płacą się dopiero, gdy coś dojechało.
	var show: Dictionary = stats.get("stunts", {})
	var style: int = int(show.get("style", 0)) if delivered > 0 else 0
	if style > 0:
		lines.append(["Stunt bonus (%d, best combo x%s)" % [show["stunts"], String.num(show["best"], 1)], style])
		extra += style
	var won: int = int(show.get("dares", 0)) if delivered > 0 else 0
	if won > 0:
		var all: bool = won >= int(show["of"])
		var bet: int = _r10(base * (won * DareCatalog.PAY + (DareCatalog.ALL_PAY if all else 0.0)))
		lines.append(["Boss's wagers (%d of %d%s)" % [won, show["of"], ", full set!" if all else ""], bet])
		extra += bet
	var ride: int = int((stats.get("drive", {}) as Dictionary).get("earned", 0)) if delivered > 0 else 0
	if ride > 0:
		lines.append(["Driving with style", ride])
		extra += ride
	# Telefon służbowy (JobCalls): fuchy płacą się jak numery, przegrany zakład trzeba oddać zawsze.
	var phone: Dictionary = stats.get("calls", {})
	var side: int = int(phone.get("earned", 0)) if delivered > 0 else 0
	if side > 0:
		lines.append(["Side jobs from the phone (%d)" % phone["won"], side])
		extra += side
	var lost_bet: int = int(phone.get("fines", 0))
	if lost_bet > 0:
		lines.append(["Bet lost to the competition", -lost_bet])
		extra -= lost_bet
	if not client.is_empty() and delivered > 0:
		var mood: float = float(client.get("mood", 60.0))
		var trait_name: String = String(ClientPersona.trait_info(trait_id)["name"]).to_lower()
		if trait_id == "sknera" and damage > 0:
			var more: int = roundi((damage - insured) * STINGY_DAMAGE)
			lines.append(["Tightwad's extra for damage (x1.5)", -more])
			extra -= more
		if mood >= TIP_FROM and trait_id != "sknera":
			var tip: int = _r10(base * TIP_MAX * (mood - TIP_FROM) / (100.0 - TIP_FROM) * (0.5 if trait_id == "wyluz" else 1.0))
			if tip > 0:
				lines.append(["Client's tip (%s)" % JobClient.mood_word(mood).to_lower(), tip])
				extra += tip
		elif mood < CUT_FROM:
			var cut: int = _r10(base * CUT_MAX * (CUT_FROM - mood) / CUT_FROM)
			if cut > 0:
				lines.append(["Client cut your pay (%s)" % JobClient.mood_word(mood).to_lower(), -cut])
				extra -= cut
		match trait_id:
			"nerwus":
				if delivered >= total and time_left >= time_limit(job) * FAST_LEFT:
					var b: int = _r10(base * BONUS_FAST)
					lines.append(["Speed bonus (%s)" % trait_name, b])
					extra += b
			"pedant":
				if total > 0 and placed >= total:
					var b: int = _r10(base * BONUS_PLACED)
					lines.append(["Bonus: everything in the right place (%s)" % trait_name, b])
					extra += b
			"gadula":
				if mood >= BEER_MOOD:
					var b: int = _r10(base * BONUS_BEER)
					lines.append(["A round of beer from the chatterbox", b])
					extra += b
	return {
		"title": job.get("title", "Job"),
		"theft": theft,
		"delivered": delivered,
		"placed": placed,
		"total": total,
		"late": time_left <= 0.0,
		"lines": lines,
		"total_pay": base - missing - unplaced - damage + insured + policy - late + extra,
	}
