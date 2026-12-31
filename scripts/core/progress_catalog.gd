class_name ProgressCatalog
extends RefCounted
## Progresja firmy (PLAN_PROGRESJI.md): rangi, za co jest renoma i co się kiedy otwiera. Same dane i obliczenia, stan (renoma) trzyma Company.
##
## Klucze: "house:<scena>", "gear:<id z GearCatalog>", "part:<kategoria>" albo "part:<kategoria>:<poziom>" (UpgradeCatalog),
##   "app:<id aplikacji>", "bank:<usługa>", "rule:<zasada gry>". Czego tu nie ma, jest otwarte od początku - nowy budynek, sprzęt albo część
##   działa więc od razu, a do rangi dopisuje się go jednym kluczem.
## `boss` to dopisek szefa na kartce awansu (RankCard).

## Druga ranga jest zawsze po pierwszym zrobionym zleceniu: 6 to najmniej, ile może ono dać (choć jedna rzecz + nowy adres).
const RANKS: Array[Dictionary] = [
	{"name": "Two Guys and a Couch", "need": 0, "boss": "The van starts on the third try. So do you.", "opens": []},
	{"name": "Company With a Rubber Stamp", "need": 6, "boss": "The stamp's carved out of a potato, but it stamps. The competition's already asking about us.",
		"opens": ["house:galeria", "house:startup", "rule:rivals", "rule:casino", "bank:policy", "gear:smar", "gear:megafon", "gear:wozek", "gear:kask",
			"part:engine:1", "part:suspension:1", "part:horn", "part:livery:5", "part:livery:3"]},
	{"name": "Known in the Building", "need": 100, "boss": "The lady on the first floor knows you by name. That wasn't a compliment.",
		"opens": ["house:tesciowa", "house:winda", "rule:vip", "rule:tender", "bank:deposit", "gear:materac", "gear:pasy", "gear:magnetofon",
			"part:tires:1", "part:tires:2", "part:lights", "part:roof:1", "part:livery:4", "part:livery:10"]},
	{"name": "Jacks of All Trades", "need": 170, "boss": "Somebody called and wouldn't say who. They said nice things about you. Don't call back from the company phone.",
		"opens": ["house:magazyn", "house:rozwod", "rule:casino_basement", "app:darkweb", "rule:crew", "gear:banknoty", "gear:rampa", "gear:golf",
			"part:drive:1", "part:brakes:2", "part:height", "part:bumper:2", "part:livery:33", "part:livery:12"]},
	{"name": "Terror of the Stairs", "need": 250, "boss": "Stairs creak as soon as you get out of the van. So does the competition, so watch your tires.",
		"opens": ["house:chlodnia", "house:fabryka_postep", "rule:sabotage", "gear:suchy_lod", "gear:dmuchawa", "gear:trampolina",
			"part:nitro:1", "part:cargo:2", "part:tailgate:2", "part:livery:7"]},
	{"name": "A Serious Company (Allegedly)", "need": 335, "boss": "I bought a shelf for souvenirs. It looks stupid empty, so get moving.",
		"opens": ["house:dom_pogrzebowy", "rule:casino_salon", "rule:shelf", "gear:rakieta", "part:engine:2", "part:exhaust:1", "part:exhaust:2", "part:spoiler", "part:livery:9"]},
	{"name": "Neighborhood Favorites", "need": 425, "boss": "Kids draw your van on the sidewalk in chalk. In the drawing, the tailgate closes.",
		"opens": ["house:sklep_zoologiczny", "gear:hak", "part:drive:2", "part:neon", "part:roof:4", "part:roof:5", "part:livery:30"]},
	{"name": "Piano Experts", "need": 520, "boss": "A piano up four floors, no elevator. The client asked if we could do it. I said we already had.",
		"opens": ["house:czwarte", "gear:winda", "part:nitro:2", "part:suspension:2", "part:bumper:3", "part:livery:15"]},
	{"name": "Spines of Steel", "need": 620, "boss": "My spine's made of rubber, and I manage. Yours must be steel.",
		"opens": ["house:silownia", "gear:kanapa", "part:finish:3", "part:finish:4", "part:livery:16"]},
	{"name": "Legends of the City", "need": 730, "boss": "A manor on the edge of town. They say it's haunted. They also say it pays.",
		"opens": ["house:stary_dwor", "rule:stamps", "part:nitro:3", "part:exhaust:3", "part:livery:34"]},
]
const MAX_RANK: int = 10

## Premia za awans: tyle razy numer nowej rangi [zł]. Łatwiejszy początek płaci gorzej, to wyrównuje.
const PROMOTION: int = 200
## Znana firma bierze więcej: o tyle rosną z każdą rangą stawki za łatwe i średnie zlecenia (trudne i VIP płacą dobrze od początku).
## Po drugiej racie zarobki inaczej stały w miejscu, a raty rosły; dobrane w tools/balans/ekonomia.py.
const PAY_STEP: float = 0.04
## Po ostatniej randze: co tyle renomy kolejna "Legenda" i tyle zł.
const LEGEND_STEP: int = 150
const LEGEND_PAY: int = 2000
## Zapis sprzed progresji: tyle renomy za każde zrobione zlecenie (typowa ekipa ma rangę 10 po ok. 39).
const OLD_JOB: int = 19
## Tyle renomy chciała kiedyś druga ranga: zapis poniżej tego progu nie dostał jeszcze za nią premii.
const OLD_SECOND: int = 35

## Renoma za zlecenie (poziomy JobBoard.Level), za opinię (gwiazdki 0-5), za zakłady szefa i za pierwszy raz w budynku.
const JOB_GAIN: Array[int] = [10, 14, 18, 24]
const STAR_GAIN: Array[int] = [0, 0, 0, 1, 3, 5]
const DARE_GAIN: int = 1
const DARES_ALL: int = 2
const FIRST_GAIN: int = 5
## Złota pieczątka (od ostatniej rangi, trzy na budynek) i dodatek dla firmy po bankructwie: tyle renomy więcej, aż dojdzie do rangi, którą host już miał.
const STAMP_GAIN: int = 5
const OLD_FRIENDS: float = 0.5

## Tytuły zleceń z budynków (JobHouse.mission_title) - żeby kartka awansu nie musiała wczytywać scen.
const HOUSES: Dictionary = {
	"babcia": "Grandma Keeps Everything", "mikro": "Cozy Studio, 90 Sq Ft", "willa": "Influencer Mansion", "klub": "Last Call",
	"zlomowisko": "Scrap It All", "galeria": "Modern Art", "startup": "Startup, Shut Down", "tesciowa": "Mother-in-Law's Back at Six",
	"winda": "Elevator, As Is", "magazyn": "Don't Ask What's Inside", "rozwod": "Express Divorce", "chlodnia": "Perishable Goods",
	"fabryka_postep": "The Chairman's Safe", "dom_pogrzebowy": "The Final Move", "sklep_zoologiczny": "The Pet Shop",
	"czwarte": "Fourth Floor, No Elevator", "silownia": "Miracle Diet", "stary_dwor": "Haunted Bargain",
}
## Zasady gry, aplikacje i usługi banku: [nazwa, jedno zdanie na kartkę awansu].
const TEXTS: Dictionary = {
	"rule:rivals": ["Competition", "Other companies take jobs off the board. Watch what disappears after your next one."],
	"rule:casino": ["The Golden Couch Casino", "It's somewhere else in the city every day. Look for searchlights over the rooftops. They take furniture too."],
	"rule:casino_basement": ["Casino Basement", "The bouncer unhooks the rope downstairs. Dice, cups, a busy street, and a lottery out of a cement mixer."],
	"rule:casino_salon": ["Card Lounge", "The best tables in the casino are upstairs. Stairs are left of the entrance."],
	"bank:policy": ["Insurance", "The bank pays back half the damage from one job. You buy it before you start."],
	"rule:vip": ["Hard Jobs and VIPs", "Hard jobs show up on the board. VIPs pay best, but they want a 4.0★ company."],
	"rule:tender": ["Bidding", "The client picks between you and the competition. Your rating counts."],
	"bank:deposit": ["Business Deposit", "Money away for two nights, 8% profit."],
	"app:darkweb": ["Dark Web", "A new icon on the computer. A fence, a laundry, and night work."],
	"rule:crew": ["Rival Crew", "They can show up in their own van and grab the furniture. Chase them off."],
	"rule:sabotage": ["Sabotage", "On the dark web you can make life hard for the competition. They know how too."],
	"rule:shelf": ["Souvenir Shelf", "Your first 5★ in every building puts a figurine in HQ."],
	"rule:stamps": ["Gold Stamps", "Three per building: 5★, every wager won, and low damage."],
}

static var _ranks: Dictionary = {}      ## klucz -> ranga (z RANKS)


static func rank_of(renoma: int) -> int:
	var r: int = 1
	for i in RANKS.size():
		if renoma >= int(RANKS[i]["need"]):
			r = i + 1
	return r


## Od której rangi jest otwarte (1 = od początku). Część: najpierw jej poziom, potem cała kategoria.
static func rank_for(key: String) -> int:
	if _ranks.is_empty():
		for i in RANKS.size():
			for k: String in RANKS[i]["opens"]:
				_ranks[k] = i + 1
	if _ranks.has(key):
		return _ranks[key]
	return int(_ranks.get(key.get_slice(":", 0) + ":" + key.get_slice(":", 1), 1)) if key.begins_with("part:") else 1


static func part(cat_id: String, lvl: int) -> String:
	return "part:%s:%d" % [cat_id, lvl]


## Dodatek do stawki za renomę: 0 na pierwszej randze, 0,36 na ostatniej.
static func pay_bonus(rank: int) -> float:
	return PAY_STEP * (clampi(rank, 1, MAX_RANK) - 1)


static func rank_name(rank: int) -> String:
	return String(RANKS[clampi(rank, 1, MAX_RANK) - 1]["name"])


static func need(rank: int) -> int:
	return int(RANKS[clampi(rank, 1, MAX_RANK) - 1]["need"])


## Która to Legenda (0 = jeszcze nie ostatnia ranga, 1 = Legenda, 2 = Legenda II...).
static func legend(renoma: int) -> int:
	return 0 if rank_of(renoma) < MAX_RANK else 1 + floori(float(renoma - need(MAX_RANK)) / LEGEND_STEP)


## Nazwa rangi z numerem kolejnej Legendy.
static func title(renoma: int) -> String:
	var n: int = legend(renoma)
	return rank_name(rank_of(renoma)) + (" " + roman(n) if n > 1 else "")


static func roman(n: int) -> String:
	var out: String = ""
	for p: Array in [[100, "C"], [90, "XC"], [50, "L"], [40, "XL"], [10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]:
		while n >= int(p[0]):
			out += p[1]
			n -= int(p[0])
	return out


## [od ilu renomy, do ilu] - odcinek, na którym teraz jest firma (pasek postępu).
static func stretch(renoma: int) -> Vector2i:
	var r: int = rank_of(renoma)
	if r < MAX_RANK:
		return Vector2i(need(r), need(r + 1))
	var from: int = need(MAX_RANK) + (legend(renoma) - 1) * LEGEND_STEP
	return Vector2i(from, from + LEGEND_STEP)


## Renoma za zlecenie: [[za co, ile], ...]. share = część dowiezionych rzeczy.
static func gain(level: int, share: float, stars: int, dares: int, dares_of: int, first: bool) -> Array:
	var out: Array = []
	if share <= 0.0:
		return out
	out.append(["%s job" % ["easy", "medium", "hard", "VIP"][clampi(level, 0, 3)], maxi(1, roundi(JOB_GAIN[clampi(level, 0, 3)] * clampf(share, 0.0, 1.0)))])
	if STAR_GAIN[clampi(stars, 0, 5)] > 0:
		out.append(["%d★ review" % stars, STAR_GAIN[clampi(stars, 0, 5)]])
	if dares > 0:
		out.append(["Boss's wagers", dares * DARE_GAIN + (DARES_ALL if dares >= dares_of else 0)])
	if first:
		out.append(["First time at this address", FIRST_GAIN])
	return out


## Nazwa rzeczy pod kluczem (kartka awansu, kłódki).
static func label(key: String) -> String:
	var bits: PackedStringArray = key.split(":")
	match bits[0]:
		"house":
			return String(HOUSES.get(bits[1], bits[1]))
		"gear":
			return GearCatalog.label(bits[1])
		"part":
			var cat: String = String(UpgradeCatalog.category(bits[1]).get("name", bits[1]))
			return cat if bits.size() < 3 else "%s: %s" % [cat, UpgradeCatalog.level(bits[1], int(bits[2])).get("name", "?")]
	return String((TEXTS.get(key, [key]) as Array)[0])
