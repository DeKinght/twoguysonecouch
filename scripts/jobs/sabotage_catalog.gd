class_name SabotageCatalog
extends RefCounted
## Sabotaż konkurencji (Darkweb -> zakładka "Konkurencja") i wojna firm.
##
## Usługi kupuje się na wybraną firmę z rankingu (RivalCatalog). Płatność idzie z konta firmy
## przez "słupa" - w historii banku jako niewinna faktura (bank_label). Każda usługa może wpaść:
## wtedy grzywna (FINE_MULT x cena), opinia 1★ od "świadka" i dużo większe wkurzenie firmy.
##
## Wojna firm: każda firma ma wkurzenie na nas (0..100). Rośnie od sabotażu, maleje z każdym
## naszym zleceniem. Po zleceniu wkurzona firma może oddać (RETALIATIONS) - im bardziej
## wkurzona, tym częściej. Rozejm (flaszka i koperta) zeruje wkurzenie i daje spokój na
## TRUCE_JOBS zleceń.
## Stan (anger, slow, fix, truce, last) trzyma Company.rivals[id] obok rep/jobs/taken.

## id, name, glyph (ComputerGlyph), price [zł], bust (szansa wpadki), anger (+wkurzenie),
## bank_label (jak to widać w historii konta), desc, effect (opis efektu do karty).
const SERVICES: Array[Dictionary] = [
	{"id": "fake_reviews", "name": "Troll Farm", "glyph": "star", "price": 1500, "bust": 0.15, "anger": 25,
		"bank_label": "Marketing services (invoice)",
		"desc": "A hundred accounts from the middle of nowhere give them one star each. \"They stole my cat and broke my fish tank.\"",
		"effect": "company rating -%s★ (recovers slowly)"},
	{"id": "tires", "name": "Slashed Tires", "glyph": "crowbar", "price": 2500, "bust": 0.25, "anger": 35,
		"bank_label": "Tire Service",
		"desc": "Nails under every wheel they've got. By the time they change the tires, the jobs on the board are gone.",
		"effect": "for %d jobs they grab offers off the board one job later"},
	{"id": "tax_call", "name": "A Call to the IRS", "glyph": "lock", "price": 4000, "bust": 0.2, "anger": 30,
		"bank_label": "Tax consulting",
		"desc": "An anonymous tip and a three-week audit. Instead of bidding, their CEO counts receipts.",
		"effect": "you win the next bid against them, guaranteed"},
]

## Efekty usług.
const FAKE_REVIEW_DROP: float = 0.6
const SLOW_JOBS: int = 3
const SLOW_WAIT: int = 1              ## oferty, na które czyha ta firma, czekają o tyle naszych zleceń dłużej
## Wpadka: grzywna = cena x FINE_MULT, wkurzenie + anger x BUST_ANGER_MULT.
const FINE_MULT: float = 1.5
const BUST_ANGER_MULT: float = 1.6
## Wkurzenie: spadek po każdym naszym zleceniu, od ilu to już "wojna", szansa odwetu po zleceniu
## = anger x RETALIATE_RATE (anger 60 -> 30%), po odwecie wkurzenie spada o tyle.
const ANGER_DECAY: int = 8
const WAR_AT: int = 50
const RETALIATE_RATE: float = 0.005
const VENT: int = 20
## Rozejm: cena = TRUCE_BASE + wkurzenie x TRUCE_PER, spokój na TRUCE_JOBS zleceń.
const TRUCE_BASE: int = 500
const TRUCE_PER: int = 40
const TRUCE_JOBS: int = 3
## Ile sekund po rozliczeniu zlecenia przychodzi odwet (po podsumowaniu, osobny komunikat).
const RETALIATE_DELAY: float = 9.0

## Odwet konkurencji: id, waga.
##   bad_review - opinia 1★ od ich trolla
##   steal_offer - podkupują klienta: zabierają ofertę z naszej giełdy
##   break_in - włamanie do siedziby: znika gotówka z kasetki (część konta)
##   thief - na następnym zleceniu nasyłają złodzieja (szybko i śmielej niż zwykle)
##   crew - na następne zlecenie podjeżdżają swoim busem i podbierają meble (RivalCrew)
const RETALIATIONS: Array = [["bad_review", 1.0], ["steal_offer", 1.0], ["break_in", 0.7], ["thief", 1.2], ["crew", 1.2]]
## Ekipa konkurencji na zleceniu (RivalCrew) - także bez zapowiedzi: od którego zlecenia, wkurzenie, gdy ją
## pogonicie, i szansa: `gap` - które to zlecenie od ich ostatniej wizyty, `anger` - najbardziej wkurzona firma.
## Średnio co 5 zleceń, gdy nikt nie ma do was pretensji, co 3 przy wkurzeniu 50 i co 2 przy 100.
const CREW_FROM_JOB: int = 2
const CREW_BEATEN_ANGER: int = 10


static func crew_chance(gap: int, anger: int) -> float:
	return minf(0.03 + 0.07 * (gap - 1) + anger * 0.004, 0.9)


const BREAK_IN := Vector2i(400, 1600)

## Opinie od świadka wpadki (sabotujemy -> ktoś nas nagrał), osobno dla każdej usługi.
const BUST_REVIEWS: Dictionary = {
	"fake_reviews": [
		"They wrote themselves a hundred reviews from one IP. The DA already knows, and so do I. Avoid at all costs.",
		"A troll from their farm mixed up his tabs and praised himself from a competitor's account. Embarrassing. 1/5.",
	],
	"tires": [
		"I saw their guy in a ski mask slashing the competition's tires. The ski mask had the company logo on it. Geniuses.",
		"I have a recording of one of them asking the other if the nails for the competition's tires go on the invoice. They do.",
	],
	"tax_call": [
		"They called the IRS on the competition from the company phone. THE COMPANY PHONE. 1/5 for intelligence.",
		"They signed the anonymous tip about the competition with their own company stamp. The audit came. To them.",
	],
}
const BUST_NAMES: Array[String] = ["State's Witness", "Neighbor With Cameras", "Anonymous Citizen", "Randall From the Tax Office"]
## Opinie od trolli konkurencji (odwet). %s = nazwa firmy konkurencji.
const TROLL_REVIEWS: Array[String] = [
	"They scratched my wardrobe and ate the sandwiches out of my fridge. Next time I'm calling %s.",
	"The couch arrived without its legs. The legs \"stayed in the van,\" apparently. I recommend %s, they don't steal.",
	"One of them slept in a box, the other one drank my beer. Honestly? %s does it better, and cheaper.",
	"Three hours late and a hole in my wall. My brother-in-law from %s would've done it in an hour.",
]
const TROLL_NAMES: Array[String] = ["Satisfied Customer", "Doris Across the Street", "Gary, Entrepreneur", "Real Customer 100%"]


static func service(service_id: String) -> Dictionary:
	for s: Dictionary in SERVICES:
		if s["id"] == service_id:
			return s
	return {}


## Opis efektu z liczbami.
static func effect_text(s: Dictionary) -> String:
	match String(s["id"]):
		"fake_reviews":
			return String(s["effect"]) % RivalCatalog.fmt(FAKE_REVIEW_DROP)
		"tires":
			return String(s["effect"]) % SLOW_JOBS
	return String(s["effect"])


static func truce_price(anger: int) -> int:
	return TRUCE_BASE + anger * TRUCE_PER


## Nazwa poziomu wkurzenia.
static func mood_name(anger: int) -> String:
	if anger >= 80:
		return "blood feud"
	if anger >= WAR_AT:
		return "wojna"
	if anger >= 25:
		return "wkurzeni"
	if anger > 0:
		return "podejrzliwi"
	return "at peace"


static func roll_retaliation(rng: RandomNumberGenerator) -> String:
	var total: float = 0.0
	for r: Array in RETALIATIONS:
		total += float(r[1])
	var x: float = rng.randf() * total
	for r: Array in RETALIATIONS:
		x -= float(r[1])
		if x <= 0.0:
			return r[0]
	return RETALIATIONS.back()[0]
