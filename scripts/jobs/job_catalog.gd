class_name JobCatalog
extends RefCounted
## Zlecenia - wszystkie dane w jednym miejscu. Nowe zlecenie = nowy wpis w JOBS.
##
## Pola zlecenia:
##   id, title, description, image, stars  - karta na komputerze
##   time_limit  - czas na wykonanie [s]
##   pay_ratio   - jaką część wartości mienia klient płaci firmie (za idealne wykonanie)
##   items       - meble i kartony w domu klienta (patrz ITEM_FIELDS)
##   pickup / dropoff - rodzaj domu (na razie "house": dom jednorodzinny z TargetHouse)
##
## Wypłata (compute_result) jest tu, żeby łatwo ją później zmienić (system pieniędzy,
## premie, opinie klientów...).

## Kolejność pól w wierszu `items`:
## [węzeł, model (Kenney Furniture), nazwa w grze, masa, wartość zł, wytrzymałość, x, z, obrót,
##  wysokość podłoża, do przewiezienia?]
## Do przewiezienia = false: rzecz zostaje u klienta (nie liczy się do zlecenia, ale szkody tak).
## Wymagane rzeczy podświetlają się w grze, dopóki ktoś ich nie złapie.
## Opcjonalne 12. pole: miejsce w nowym domu [x, z, obrót, wysokość podłoża] - bez niego
## mebel ma stanąć tam, gdzie stał u klienta (ten sam układ domu).
const ITEM_FIELDS: Array[String] = ["node", "model", "name", "mass", "value", "durability", "x", "z", "rot", "base", "required", "dest"]

const DEFAULT_TIME_LIMIT: float = 900.0   ## 15 minut
const DEFAULT_PAY_RATIO: float = 0.4      ## 40% wartości mienia
## Kara za spóźnienie (część wypłaty).
const LATE_PENALTY: float = 0.25
## Rzecz dowieziona, ale nie postawiona na swoim miejscu (kontur) - tyle jej części wypłaty.
const UNPLACED_FACTOR: float = 0.8

const JOBS: Array[Dictionary] = [
	{
		"id": "test_kawalerka",
		"title": "Przeprowadzka kawalerki",
		"description": "Pani Halina przeprowadza się na drugi koniec osiedla. Kanapa, lodówka, kilkanaście kartonów i bardzo cenny serwis po babci. Winda nie działa.",
		"image": "res://assets/ui/menu_bg.jpg",
		"stars": 0,
		"time_limit": DEFAULT_TIME_LIMIT,
		"pay_ratio": DEFAULT_PAY_RATIO,
		"pickup": "house",
		"dropoff": "house",
		"items": [
			["Kanapa", "loungeSofa", "Kanapa", 40.0, 500.0, 120.0, -1.2, -0.6, -PI * 0.5, 0.0, true],
			["Fotel", "loungeChair", "Fotel", 15.0, 300.0, 100.0, -2.6, -2.5, PI * 0.15, 0.0, true],
			["Stolik", "tableCoffee", "Stolik kawowy", 10.0, 150.0, 100.0, -2.7, -0.6, PI * 0.5, 0.0, false],
			["SzafkaRTV", "cabinetTelevision", "Szafka RTV", 20.0, 250.0, 100.0, -4.7, -0.6, PI * 0.5, 0.0, true],
			["Telewizor", "televisionModern", "Telewizor", 12.0, 600.0, 40.0, -4.7, -0.6, PI * 0.5, 0.62, true],
			["Lodowka", "kitchenFridge", "Lodówka", 60.0, 800.0, 80.0, -0.9, 3.04, PI, 0.0, true],
			["Stol", "tableRound", "Stół", 15.0, 250.0, 100.0, -2.5, 1.5, 0.0, 0.0, true],
			["Krzeslo1", "chairCushion", "Krzesło", 5.0, 60.0, 100.0, -3.3, 1.5, PI * 0.5, 0.0, false],
			["Krzeslo2", "chairCushion", "Krzesło", 5.0, 60.0, 100.0, -1.7, 1.5, -PI * 0.5, 0.0, false],
			["Lampa", "lampSquareFloor", "Lampa", 4.0, 120.0, 50.0, -4.7, -2.9, 0.0, 0.0, false],
			["Lozko", "bedDouble", "Łóżko", 45.0, 600.0, 120.0, 3.6, 2.24, PI, 0.0, true],
			["Komoda", "sideTableDrawers", "Komoda", 18.0, 250.0, 100.0, 4.7, -1.4, -PI * 0.5, 0.0, true],
			["Regal", "bookcaseClosed", "Regał", 25.0, 200.0, 100.0, 4.75, 0.35, -PI * 0.5, 0.0, false],
			["Biurko", "desk", "Biurko", 20.0, 300.0, 100.0, 3.2, -2.85, 0.0, 0.0, true],
			["Karton1", "cardboardBoxClosed", "Karton", 5.0, 80.0, 100.0, 0.7, -2.6, 0.2, 0.0, true],
			["Karton2", "cardboardBoxClosed", "Karton", 5.0, 80.0, 100.0, 1.15, -2.7, -0.1, 0.0, true],
			["Karton3", "cardboardBoxClosed", "Karton (szkło)", 5.0, 250.0, 25.0, 0.9, -2.65, 0.0, 0.58, true,
					[1.6, -2.65, 0.0, 0.0]],  # w nowym domu obok, nie na kartonach
		],
	},
]


static func all() -> Array[Dictionary]:
	return JOBS


static func get_job(job_id: String) -> Dictionary:
	for job: Dictionary in JOBS:
		if job["id"] == job_id:
			return job
	return {}


## Wiersz `items` jako słownik z nazwanymi polami (patrz ITEM_FIELDS).
static func item(row: Array) -> Dictionary:
	var out: Dictionary = {}
	for i in ITEM_FIELDS.size():
		out[ITEM_FIELDS[i]] = row[i]
	return out


## Czy rzecz z wiersza `items` trzeba przewieźć (brak pola = tak).
static func is_required(row: Array) -> bool:
	return row.size() <= 10 or bool(row[10])


## Wiersze rzeczy do przewiezienia.
static func required_rows(job: Dictionary) -> Array:
	return (job.get("items", []) as Array).filter(func(row: Array) -> bool: return is_required(row))


## Wartość mienia do przewiezienia [zł] (od niej liczy się wynagrodzenie).
static func cargo_value(job: Dictionary) -> int:
	var sum: float = 0.0
	for row: Array in required_rows(job):
		sum += float(row[4])
	return roundi(sum)


## Miejsce rzeczy w nowym domu: [x, z, obrót, wysokość podłoża].
static func dest_of(row: Array) -> Array:
	if row.size() > 11 and row[11] is Array:
		return row[11]
	return [row[6], row[7], row[8], row[9]]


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
