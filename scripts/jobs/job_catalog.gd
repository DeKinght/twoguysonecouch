class_name JobCatalog
extends RefCounted
## Zasady zleceń: wynagrodzenie, kary, rozliczenie. Same zlecenia losuje JobBoard
## (domy ze scen scenes/houses + losowe rzeczy z ItemCatalog).
##
## Pola zlecenia (słownik z JobBoard):
##   id, title, description, image, stars  - karta na komputerze
##   time_limit  - czas na wykonanie [s]
##   pay_ratio   - jaką część wartości mienia klient płaci firmie (za idealne wykonanie)
##   pickup / dropoff - {scene, layout, name}: scena domu i wylosowany układ
##   items       - rzeczy w domu klienta: {node, slot, dest, required, kind, model, name, mass,
##                 value, durability, label, floor_from, floor_to}
##                 required = false: rzecz zostaje u klienta (szkody liczą się i tak).
##   dest_items  - meble, które już stoją w domu docelowym (te same pola, slot = miejsce
##                 w nowym domu, required = false) - wszystkie sloty poza tymi z konturami.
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
	return JobBoard.get_offer(job_id)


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
	for key: String in ["items", "dest_items"]:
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


## Rozliczenie zlecenia. stats (z JobSession): delivered, placed, total, delivered_value,
## placed_value - liczba i wartość mienia dowiezionego do nowego domu / postawionego na swoim
## miejscu. Zwraca pozycje do pokazania (lines) i sumę (total_pay).
static func compute_result(job: Dictionary, stats: Dictionary, damage: int, time_left: float) -> Dictionary:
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
	var lines: Array = [
		["Zapłata za idealne wykonanie", base],
	]
	if missing > 0:
		lines.append(["Niedowiezione (%d z %d szt.)" % [total - delivered, total], -missing])
	if unplaced > 0:
		lines.append(["Nie na swoim miejscu (%d szt.)" % (delivered - placed), -unplaced])
	if damage > 0:
		lines.append(["Szkody w mieniu klienta", -damage])
	if late > 0:
		lines.append(["Spóźnienie (−%d%%)" % roundi(LATE_PENALTY * 100.0), -late])
	return {
		"title": job.get("title", "Zlecenie"),
		"delivered": delivered,
		"placed": placed,
		"total": total,
		"late": time_left <= 0.0,
		"lines": lines,
		"total_pay": base - missing - unplaced - damage - late,
	}
