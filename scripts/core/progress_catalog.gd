class_name ProgressCatalog
extends RefCounted
## Progresja firmy (PLAN_PROGRESJI.md): rangi, za co jest renoma i co się kiedy otwiera. Same dane i obliczenia, stan (renoma) trzyma Company.
##
## Klucze: "house:<scena>", "gear:<id z GearCatalog>", "part:<kategoria>" albo "part:<kategoria>:<poziom>" (UpgradeCatalog),
##   "app:<id aplikacji>", "bank:<usługa>", "rule:<zasada gry>". Czego tu nie ma, jest otwarte od początku - nowy budynek, sprzęt albo część
##   działa więc od razu, a do rangi dopisuje się go jednym kluczem.
## `boss` to dopisek szefa na kartce awansu (RankCard).

const RANKS: Array[Dictionary] = [
	{"name": "Dwóch gości i kanapa", "need": 0, "boss": "Bus odpala za trzecim razem. Wy podobnie.", "opens": []},
	{"name": "Firma z pieczątką", "need": 35, "boss": "Pieczątka jest z kartofla, ale odbija. Konkurencja już o nas pyta.",
		"opens": ["house:galeria", "house:startup", "rule:rivals", "rule:casino", "bank:policy", "gear:smar", "gear:megafon", "gear:wozek", "gear:kask",
			"part:engine:1", "part:suspension:1", "part:horn", "part:livery:5", "part:livery:3"]},
	{"name": "Znani na klatce", "need": 100, "boss": "Sąsiadka z parteru zna was po imieniu. To nie był komplement.",
		"opens": ["house:tesciowa", "house:winda", "rule:vip", "rule:tender", "bank:deposit", "gear:materac", "gear:pasy", "gear:magnetofon",
			"part:tires:1", "part:tires:2", "part:lights", "part:roof:1", "part:livery:4", "part:livery:10"]},
	{"name": "Firma od wszystkiego", "need": 170, "boss": "Dzwonił ktoś, kto się nie przedstawił. Chwalił was. Nie oddzwaniajcie z firmowego.",
		"opens": ["house:magazyn", "house:rozwod", "rule:casino_basement", "app:darkweb", "rule:crew", "gear:banknoty", "gear:rampa", "gear:golf",
			"part:drive:1", "part:brakes:2", "part:height", "part:bumper:2", "part:livery:33", "part:livery:12"]},
	{"name": "Postrach schodów", "need": 250, "boss": "Schody skrzypią, jak tylko wysiadacie z busa. Konkurencja też, więc pilnujcie opon.",
		"opens": ["house:chlodnia", "house:fabryka_postep", "rule:sabotage", "gear:suchy_lod", "gear:dmuchawa", "gear:trampolina",
			"part:nitro:1", "part:cargo:2", "part:tailgate:2", "part:livery:7"]},
	{"name": "Poważna firma (podobno)", "need": 335, "boss": "Kupiłem półkę na pamiątki. Pusta wygląda głupio, więc ruszcie się.",
		"opens": ["house:dom_pogrzebowy", "rule:casino_salon", "rule:shelf", "gear:rakieta", "part:engine:2", "part:exhaust:1", "part:exhaust:2", "part:spoiler", "part:livery:9"]},
	{"name": "Ulubieńcy dzielnicy", "need": 425, "boss": "Dzieciaki rysują wasz bus kredą na chodniku. Klapa się na rysunku domyka.",
		"opens": ["house:sklep_zoologiczny", "gear:hak", "part:drive:2", "part:neon", "part:roof:4", "part:roof:5", "part:livery:30"]},
	{"name": "Eksperci od pianin", "need": 520, "boss": "Pianino na czwarte bez windy. Klient pytał, czy damy radę. Powiedziałem, że już daliśmy.",
		"opens": ["house:czwarte", "gear:winda", "part:nitro:2", "part:suspension:2", "part:bumper:3", "part:livery:15"]},
	{"name": "Kręgosłupy ze stali", "need": 620, "boss": "Mój kręgosłup jest z gumy, a jakoś żyję. Wasz najwyraźniej ze stali.",
		"opens": ["house:silownia", "gear:kanapa", "part:finish:3", "part:finish:4", "part:livery:16"]},
	{"name": "Legenda miasta", "need": 730, "boss": "Dwór na skraju miasta. Mówią, że nawiedzony. Mówią też, że płacą.",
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
	"babcia": "Babcia Nie Wyrzuca", "mikro": "Mikroapartament 9 m²", "willa": "Willa Influencerki", "klub": "Ostatnia Kolejka",
	"zlomowisko": "Wszystko Na Złom", "galeria": "Sztuka Nowoczesna", "startup": "Startup Się Skończył", "tesciowa": "Teściowa Wraca o 18",
	"winda": "Winda Jaka Jest, Każdy Widzi", "magazyn": "Nie Pytaj, Co W Środku", "rozwod": "Rozwód Ekspresowy", "chlodnia": "Towar Wrażliwy",
	"fabryka_postep": "Sejf Prezesa", "dom_pogrzebowy": "Ostatnia Przeprowadzka", "sklep_zoologiczny": "Zwierzyniec",
	"czwarte": "Czwarte Bez Windy", "silownia": "Dieta Cud", "stary_dwor": "Nawiedzona Okazja",
}
## Zasady gry, aplikacje i usługi banku: [nazwa, jedno zdanie na kartkę awansu].
const TEXTS: Dictionary = {
	"rule:rivals": ["Konkurencja", "Inne firmy zabierają oferty z giełdy. Patrzcie, co zniknie po następnym zleceniu."],
	"rule:casino": ["Kasyno Złota Kanapa", "Codziennie stoi gdzie indziej w mieście. Szukajcie reflektorów nad dachami. Meble też przyjmują."],
	"rule:casino_basement": ["Piwnica kasyna", "Ochroniarz odpina sznur na dół: kości, kubki, ruchliwa ulica i lotto z betoniarki."],
	"rule:casino_salon": ["Salon kart", "Najlepsze stoły w kasynie są na piętrze. Schody na lewo od wejścia."],
	"bank:policy": ["Polisa", "Bank zwraca połowę szkód z jednego zlecenia. Kupuje się ją przed robotą."],
	"rule:vip": ["Trudne i VIP", "Na giełdę wchodzą zlecenia trudne. VIP płaci najlepiej, ale chce firmy z oceną 4,0★."],
	"rule:tender": ["Przetargi", "Klient wybiera między wami a konkurencją. Liczy się ocena."],
	"bank:deposit": ["Lokata", "Pieniądze na dwie noce, 8% zysku."],
	"app:darkweb": ["Darkweb", "Nowa ikona na komputerze: paser, pralnia i nocne roboty."],
	"rule:crew": ["Ekipa konkurencji", "Potrafi podjechać swoim busem i podbierać meble. Gońcie ich."],
	"rule:sabotage": ["Sabotaż", "Na darkwebie można napsuć krwi konkurencji. Ona też umie."],
	"rule:shelf": ["Półka pamiątek", "Pierwsze 5★ w każdym budynku stawia figurkę w Siedzibie."],
	"rule:stamps": ["Złote pieczątki", "Trzy na budynek: 5★, komplet zakładów i mało szkód."],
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
	out.append(["Zlecenie %s" % ["łatwe", "średnie", "trudne", "VIP"][clampi(level, 0, 3)], maxi(1, roundi(JOB_GAIN[clampi(level, 0, 3)] * clampf(share, 0.0, 1.0)))])
	if STAR_GAIN[clampi(stars, 0, 5)] > 0:
		out.append(["Opinia %d★" % stars, STAR_GAIN[clampi(stars, 0, 5)]])
	if dares > 0:
		out.append(["Zakłady szefa", dares * DARE_GAIN + (DARES_ALL if dares >= dares_of else 0)])
	if first:
		out.append(["Pierwszy raz pod tym adresem", FIRST_GAIN])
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
