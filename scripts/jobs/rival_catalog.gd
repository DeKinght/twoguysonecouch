class_name RivalCatalog
extends RefCounted
## Konkurencyjne firmy przeprowadzkowe w mieście. Walczą z nami o zlecenia na tablicy:
##  - na każdą ofertę czyha jakaś firma i zabiera ją po naszym pierwszym, drugim albo trzecim zleceniu dnia;
##  - przetarg: klient wybiera firmę z lepszą oceną (szansa z różnicy ocen, tender_chance).
## Stan firm (ocena, liczba zleceń, ile nam podebrały) trzyma Company.rivals; tu są stałe dane.
##   id, name, slogan, rep (ocena startowa i "prawdziwy poziom", wokół którego się waha),
##   jobs (zleceń na start), weight (jak często się pojawiają),
##   color (kafelek w rankingu)

const RIVALS: Array[Dictionary] = [
	{"id": "meblotrans", "name": "MebloTrans", "slogan": "Profesjonalnie od 1997 roku. Podobno.",
			"rep": 4.2, "jobs": 412, "weight": 1.0, "color": Color(0.2, 0.45, 0.85)},
	{"id": "szybki_karton", "name": "Szybki Karton", "slogan": "Szybko, tanio, jakoś to będzie.",
			"rep": 3.5, "jobs": 268, "weight": 1.3, "color": Color(0.95, 0.55, 0.15)},
	{"id": "dzwigacze", "name": "Dźwigacze Sp. z o.o.", "slogan": "Dźwigniemy wszystko. Prawie wszystko.",
			"rep": 3.1, "jobs": 157, "weight": 1.0, "color": Color(0.35, 0.65, 0.3)},
	{"id": "tragarze24", "name": "Tragarze 24h", "slogan": "Dzwoń o każdej porze, przyjedziemy po piwie.",
			"rep": 2.6, "jobs": 96, "weight": 0.8, "color": Color(0.7, 0.25, 0.65)},
]

## Ocena "nowej firmy" bez żadnych opinii (do przetargów i rankingu).
const NEW_COMPANY_REP: float = 3.0
## Szansa na wygranie przetargu: 50% przy równych ocenach, RATE za każdą gwiazdkę różnicy.
const TENDER_RATE: float = 0.4
const TENDER_MIN: float = 0.1
const TENDER_MAX: float = 0.9


static func find(rival_id: String) -> Dictionary:
	for r: Dictionary in RIVALS:
		if r["id"] == rival_id:
			return r
	return {}


static func display_name(rival_id: String) -> String:
	return String(find(rival_id).get("name", "konkurencja"))


## Losuje firmę (wagi `weight`) - rng zlecenia, więc u wszystkich ta sama.
static func roll(rng: RandomNumberGenerator) -> Dictionary:
	var total: float = 0.0
	for r: Dictionary in RIVALS:
		total += float(r["weight"])
	var x: float = rng.randf() * total
	for r: Dictionary in RIVALS:
		x -= float(r["weight"])
		if x <= 0.0:
			return r
	return RIVALS.back()


## Szansa na wygranie przetargu (nasza ocena vs ocena konkurencji).
static func tender_chance(ours: float, theirs: float) -> float:
	return clampf(0.5 + (ours - theirs) * TENDER_RATE, TENDER_MIN, TENDER_MAX)


## Ocena z przecinkiem ("4,2").
static func fmt(rep: float) -> String:
	return ("%.1f" % rep).replace(".", ",")


## Numer firmy na liście (-1 = nie ma takiej).
static func index_of(id: String) -> int:
	for i in RIVALS.size():
		if RIVALS[i]["id"] == id:
			return i
	return -1
