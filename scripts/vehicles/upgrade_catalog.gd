class_name UpgradeCatalog
extends RefCounted
## Ulepszenia dostawczaka (stół warsztatowy w Siedzibie). Same dane i obliczenia - stan
## (co kupione, co zamontowane, kasa) trzyma autoload Company.
##
## Kategoria = jedna część auta. Poziom 0 to część fabryczna (darmowa, zawsze jest).
## Części "stopniowane" (tiered) kupuje się po kolei: poziom 2 dopiero po poziomie 1.
## Lakier (osobno kabina i paka) nie jest stopniowany - każdy kolor kupuje się osobno;
## poziomy lakierów (fabryczny + PAINT_COLORS) dopisuje _static_init.
##
## `mods` poziomu zmienia parametry auta (patrz BASE):
##   "+nazwa": dodaj,  "*nazwa": pomnóż,  "=nazwa": ustaw.
## Kupioną część można zamontować i zdjąć za darmo (np. wrócić do fabrycznego zawieszenia).

## Parametry fabrycznego auta (te same co domyślne w van.gd).
const BASE: Dictionary = {
	"max_speed_kmh": 70.0,
	"engine_force_max": 3000.0,
	"brake_strength": 45.0,
	"susp_stiffness": 30.0,      ## twardość zawieszenia (mniej = łagodniej dla ładunku, więcej przechyłu)
	"max_steer": 0.6,
	"high_speed_steer": 0.14,
	"cargo_damage_mult": 1.0,    ## mnożnik szkód przedmiotów jadących w pace
	"cargo_threshold_mult": 1.0, ## mnożnik progu uderzenia, od którego przedmiot w pace się psuje
	"cab_color": Color(0, 0, 0, 0),  ## lakier kabiny (alfa 0 = fabryczny, z tekstury modelu)
	"box_color": Color(0, 0, 0, 0),  ## lakier paki
	"rim_color": Color(0, 0, 0, 0),  ## kolor felg (alfa 0 = fabryczne)
	"livery": "",                    ## okleina paki (ścieżka tekstury, "" = brak)
	"tint": Color(0, 0, 0, 0),       ## kolor szyb (alfa 0 = fabryczne)
	"lights": Color(0, 0, 0, 0),     ## kolor reflektorów (alfa 0 = zgaszone, jak w modelu)
	"plate": 0,                      ## styl tablicy (VanStyle.PLATE_STYLES)
	"horn": "horn_stock",            ## dźwięk klaksonu (assets/audio/workshop/<nazwa>.wav)
}

static var CATEGORIES: Array[Dictionary] = [  # zmienna, bo lakiery dopisuje _static_init
	{
		"id": "engine", "name": "Silnik", "tiered": true,
		"focus": 0.0,  ## z której strony kamera pokazuje auto (kąt wokół auta, 0 = przód)
		"levels": [
			{"name": "Fabryczny", "price": 0, "desc": "Wysłużony diesel. Dowiezie, ale bez pośpiechu.", "mods": {}},
			{"name": "Po tuningu", "price": 1500, "desc": "Nowy filtr, przeczyszczony wtrysk i mapa silnika. Szybciej się rozpędza.",
				"mods": {"*engine_force_max": 1.15, "+max_speed_kmh": 8.0}},
			{"name": "Turbo", "price": 4200, "desc": "Turbosprężarka. Dużo mocy, ale na zakrętach trzeba uważać.",
				"mods": {"*engine_force_max": 1.35, "+max_speed_kmh": 18.0, "*high_speed_steer": 0.9}},
		],
	},
	{
		"id": "brakes", "name": "Hamulce", "tiered": true, "focus": 0.4,
		"levels": [
			{"name": "Fabryczne", "price": 0, "desc": "Zwykłe klocki. Hamują, tylko trochę z opóźnieniem.", "mods": {}},
			{"name": "Wzmocnione", "price": 900, "desc": "Lepsze klocki i nowe tarcze. Krótsza droga hamowania.",
				"mods": {"*brake_strength": 1.25}},
			{"name": "Sportowe", "price": 2600, "desc": "Wentylowane tarcze i zaciski z wyścigówki.",
				"mods": {"*brake_strength": 1.55}},
		],
	},
	{
		"id": "suspension", "name": "Zawieszenie", "tiered": true, "focus": 5.5,
		"levels": [
			{"name": "Fabryczne", "price": 0, "desc": "Każda dziura czuć w pace. I słychać.", "mods": {}},
			{"name": "Miękkie", "price": 1200, "desc": "Łagodnie wybiera nierówności - meble mniej obrywają. Auto bardziej się przechyla.",
				"mods": {"=susp_stiffness": 24.0, "*cargo_damage_mult": 0.8, "*high_speed_steer": 0.92}},
			{"name": "Pneumatyczne", "price": 3800, "desc": "Poduszki powietrzne jak w autach do przewozu dzieł sztuki.",
				"mods": {"=susp_stiffness": 22.0, "*cargo_damage_mult": 0.6}},
		],
	},
	{
		"id": "cargo", "name": "Paka", "tiered": true, "focus": 2.6,
		"levels": [
			{"name": "Goła podłoga", "price": 0, "desc": "Blacha. Wszystko jeździ po pace.", "mods": {}},
			{"name": "Maty antypoślizgowe", "price": 800, "desc": "Gumowe maty na podłodze - przedmioty mniej się przesuwają.",
				"mods": {"*cargo_damage_mult": 0.85, "*cargo_threshold_mult": 1.2}},
			{"name": "Pasy i koce", "price": 2500, "desc": "Pasy mocujące na ścianach i koce przeprowadzkowe. Ładunek prawie nie czuje jazdy.",
				"mods": {"*cargo_damage_mult": 0.65, "*cargo_threshold_mult": 1.5}},
		],
	},
	{"id": "paint_cab", "name": "Lakier kabiny", "tiered": false, "focus": 5.95, "levels": []},
	{"id": "paint_box", "name": "Lakier paki", "tiered": false, "focus": 5.3, "levels": []},
	{"id": "wheels", "name": "Felgi", "tiered": false, "focus": 5.5, "levels": []},
	{
		"id": "livery", "name": "Okleina", "tiered": false, "focus": 5.3,
		"levels": [
			{"name": "Brak", "price": 0, "desc": "Goła blacha. Anonimowo, jak lubi nasz księgowy.", "mods": {}},
			{"name": "No Questions Asked", "price": 900, "desc": "Dywan, buty, zero pytań. Policja też nie pyta - jeszcze.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_no_questions.png"}},
			{"name": "We'll Take Half", "price": 900, "desc": "Rozwody to nasz chleb powszedni. Piła łańcuchowa w cenie.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_divorced.png"}},
			{"name": "Insured By Prayer", "price": 900, "desc": "Ubezpieczenie? Mamy różaniec na lusterku.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_insured.png"}},
			{"name": "Gentle With Your Drawers", "price": 900, "desc": "Delikatnie z bielizną. Z resztą jak leci.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_drawers.png"}},
			{"name": "We've Moved Your Mom", "price": 900, "desc": "Dwa razy. I wcale nie narzekała.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_mom.png"}},
			{"name": "Free Candy", "price": 300, "desc": "Napis sprayem na gołym lakierze. Rodzice dzwonią na policję w 3... 2...",
				"mods": {"=livery": "res://assets/textures/liveries/livery_free_candy.png"}},
			{"name": "Płomienie", "price": 700, "desc": "Auto nie jedzie szybciej, ale sąsiad myśli, że tak.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_flames.png"}},
			{"name": "Wyścigowa", "price": 700, "desc": "Sponsorów brak, numer startowy też. Ale stripy są.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_racing.png"}},
			{"name": "Donut Patrol", "price": 800, "desc": "Policja jeszcze nie zauważyła. Gołąb w czapce patrzy na ciebie.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_donut_patrol.png"}},
			{"name": "Cukierkowa", "price": 700, "desc": "Misie żelki uśmiechają się trochę za szeroko.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_candy.png"}},
			{"name": "Anime", "price": 1000, "desc": "Waifu podnosi kanapę. Ty nie musisz.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_anime.png"}},
			{"name": "Moro z kanap", "price": 600, "desc": "Kamuflaż idealny na wysypisku mebli.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_couch_camo.png"}},
			{"name": "Psychodelia", "price": 800, "desc": "Grzybki patrzą. Kierowca też już coś widzi.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_psychedelic.png"}},
			{"name": "Alfons", "price": 1200, "desc": "Lampart, złoto, szampan. Klienci płacą z góry - ze strachu.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_pimp.png"}},
			{"name": "Synthwave", "price": 800, "desc": "Lata 80. Kanapa leci w kosmos, ty jedziesz na Pragę.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_synthwave.png"}},
			{"name": "Grafitti", "price": 600, "desc": "Nikt nie wie, czy to okleina, czy ktoś ci nasprejował auto w nocy.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_graffiti.png"}},
		],
	},
	{
		"id": "tint", "name": "Szyby", "tiered": false, "focus": 5.95,
		"levels": [
			{"name": "Fabryczne", "price": 0, "desc": "Wszyscy widzą, kto prowadzi. Słabo.", "mods": {}},
			{"name": "Lekko przyciemniane", "price": 300, "desc": "Trochę prywatności przy dłubaniu w nosie na światłach.",
				"mods": {"=tint": Color(0.25, 0.28, 0.32, 0.55)}},
			{"name": "Ciemne", "price": 600, "desc": "Nikt nie zobaczy, co wieziesz na siedzeniu pasażera.",
				"mods": {"=tint": Color(0.1, 0.11, 0.13, 0.8)}},
			{"name": "Limuzyna", "price": 1000, "desc": "Czarne jak sumienie szefa. Ty też nic nie widzisz.",
				"mods": {"=tint": Color(0.03, 0.03, 0.04, 0.94)}},
			{"name": "Lustrzane", "price": 1200, "desc": "Klienci poprawiają sobie fryzurę, zanim zapłacą.",
				"mods": {"=tint": Color(0.62, 0.64, 0.7, 0.8)}},
		],
	},
	{
		"id": "lights", "name": "Reflektory", "tiered": false, "focus": 0.0,
		"levels": [
			{"name": "Fabryczne", "price": 0, "desc": "Żarówki z demobilu. Świecą, kiedy mają humor.", "mods": {}},
			{"name": "Białe LED", "price": 400, "desc": "Jasne jak przesłuchanie.", "mods": {"=lights": Color(1.0, 0.97, 0.9)}},
			{"name": "Ksenon", "price": 600, "desc": "Niebieskawe. Oślepiasz ludzi, ale z klasą.", "mods": {"=lights": Color(0.7, 0.85, 1.0)}},
			{"name": "Żółte", "price": 400, "desc": "Jak w starych rajdówkach. Mgła się boi.", "mods": {"=lights": Color(1.0, 0.82, 0.3)}},
			{"name": "Różowy neon", "price": 800, "desc": "Klienci myślą, że przyjechał ktoś zupełnie inny.", "mods": {"=lights": Color(1.0, 0.35, 0.8)}},
			{"name": "Zielone", "price": 800, "desc": "Wyglądasz jak UFO. Albo jak dealer.", "mods": {"=lights": Color(0.4, 1.0, 0.45)}},
		],
	},
	{
		"id": "plate", "name": "Tablica", "tiered": false, "focus": 0.0,
		"levels": [
			{"name": "Biała", "price": 0, "desc": "Zwykła tablica. Na razie legalna.", "mods": {}},
			{"name": "Żółta", "price": 200, "desc": "Wygląda na zabytek. Jak twoje auto.", "mods": {"=plate": 1}},
			{"name": "Czarna", "price": 300, "desc": "Dyplomatyczna. Mandaty same się gubią.", "mods": {"=plate": 2}},
			{"name": "Kartonowa", "price": 300, "desc": "W firmowym kolorze kartonu.", "mods": {"=plate": 3}},
			{"name": "Różowa", "price": 300, "desc": "Kontrowersyjna. Jak wszystko w tej firmie.", "mods": {"=plate": 4}},
		],
	},
	{
		"id": "horn", "name": "Klakson", "tiered": false, "focus": 0.3,
		"levels": [
			{"name": "Fabryczny", "price": 0, "desc": "Piszczy jak zmęczona kaczka. Q w aucie.", "mods": {}},
			{"name": "Ciężarówka", "price": 700, "desc": "Wszyscy schodzą z drogi. Nawet ci na chodniku.", "mods": {"=horn": "horn_truck"}},
			{"name": "Melodyjka", "price": 900, "desc": "Taki, za który dostaje się w zęby na parkingu.", "mods": {"=horn": "horn_melody"}},
			{"name": "Klaun", "price": 500, "desc": "Bo firma i tak jest cyrkiem.", "mods": {"=horn": "horn_clown"}},
			{"name": "Wściekła gęś", "price": 600, "desc": "Nikt nie wie, skąd to się wzięło. Nikt nie pyta.", "mods": {"=horn": "horn_goose"}},
		],
	},
]

## Kolory felg: [nazwa, kolor].
const RIM_COLORS: Array = [
	["Czarne", Color(0.08, 0.08, 0.09)],
	["Chrom", Color(0.9, 0.92, 0.95)],
	["Złote", Color(0.95, 0.72, 0.22)],
	["Czerwone", Color(0.82, 0.1, 0.1)],
	["Pomarańczowe", Color(0.96, 0.5, 0.1)],
	["Niebieskie", Color(0.12, 0.35, 0.85)],
	["Zielone", Color(0.2, 0.7, 0.3)],
	["Różowe", Color(0.95, 0.5, 0.7)],
]
const RIM_PRICE: int = 400

## 16 podstawowych kolorów lakieru: [nazwa, kolor].
const PAINT_COLORS: Array = [
	["Biały", Color(0.95, 0.95, 0.93)],
	["Srebrny", Color(0.72, 0.74, 0.77)],
	["Szary", Color(0.42, 0.43, 0.46)],
	["Czarny", Color(0.08, 0.08, 0.09)],
	["Czerwony", Color(0.82, 0.1, 0.1)],
	["Bordowy", Color(0.45, 0.06, 0.1)],
	["Pomarańczowy", Color(0.96, 0.5, 0.1)],
	["Żółty", Color(0.98, 0.83, 0.15)],
	["Limonkowy", Color(0.6, 0.86, 0.18)],
	["Zielony", Color(0.12, 0.55, 0.22)],
	["Turkusowy", Color(0.1, 0.7, 0.68)],
	["Błękitny", Color(0.4, 0.7, 0.95)],
	["Niebieski", Color(0.12, 0.35, 0.85)],
	["Granatowy", Color(0.08, 0.13, 0.36)],
	["Fioletowy", Color(0.5, 0.22, 0.72)],
	["Różowy", Color(0.95, 0.5, 0.7)],
]
const PAINT_PRICE: int = 300


static func _static_init() -> void:
	for c: Dictionary in CATEGORIES:
		if c["id"] == "wheels":
			var rims: Array = c["levels"]
			rims.clear()
			rims.append({"name": "Fabryczne", "price": 0, "desc": "Stalówki z odzysku. Kołpaki ukradli w 2009.", "mods": {}})
			for rc: Array in RIM_COLORS:
				rims.append({"name": rc[0], "price": RIM_PRICE, "desc": "Felgi: %s." % String(rc[0]).to_lower(),
						"mods": {"=rim_color": rc[1]}})
			continue
		if not String(c["id"]).begins_with("paint_"):
			continue
		var param: String = "=cab_color" if c["id"] == "paint_cab" else "=box_color"
		var part: String = "kabina" if c["id"] == "paint_cab" else "paka"
		var levels: Array = c["levels"]
		levels.clear()
		levels.append({"name": "Fabryczny", "price": 0,
				"desc": "Taki, jaki przyszedł z komisu (%s %s)." % [part, "biała" if part == "kabina" else "zielona"], "mods": {}})
		for pc: Array in PAINT_COLORS:
			levels.append({"name": pc[0], "price": PAINT_PRICE,
					"desc": "%s: %s." % [part.capitalize(), String(pc[0]).to_lower()], "mods": {param: pc[1]}})


## Statystyki na paskach w warsztacie: [podpis, id dla stat_value, wartość przy pustym pasku, przy pełnym].
const STATS: Array = [
	["Prędkość maks.", "speed", 60.0, 95.0],
	["Przyspieszenie", "accel", 0.8, 1.45],
	["Hamowanie", "brakes", 0.8, 1.65],
	["Ochrona ładunku", "protection", 0.5, 4.0],
	["Prowadzenie", "handling", 0.8, 1.05],
]


static func category(cat_id: String) -> Dictionary:
	for c: Dictionary in CATEGORIES:
		if c["id"] == cat_id:
			return c
	return {}


static func level(cat_id: String, lvl: int) -> Dictionary:
	var levels: Array = category(cat_id).get("levels", [])
	return levels[lvl] if lvl >= 0 and lvl < levels.size() else {}


static func level_count(cat_id: String) -> int:
	return (category(cat_id).get("levels", []) as Array).size()


## Parametry auta dla zamontowanych części ({kategoria: poziom}).
static func params(equipped: Dictionary) -> Dictionary:
	var p: Dictionary = BASE.duplicate()
	for c: Dictionary in CATEGORIES:
		var mods: Dictionary = level(c["id"], int(equipped.get(c["id"], 0))).get("mods", {})
		for key: String in mods:
			var param: String = key.substr(1)
			match key[0]:
				"+": p[param] = float(p[param]) + float(mods[key])
				"*": p[param] = float(p[param]) * float(mods[key])
				"=": p[param] = mods[key]
	return p


## Wartość statystyki (do paska i podpisu).
static func stat_value(stat: String, p: Dictionary) -> float:
	match stat:
		"speed":
			return float(p["max_speed_kmh"])
		"accel":
			return float(p["engine_force_max"]) / float(BASE["engine_force_max"])
		"brakes":
			return float(p["brake_strength"]) / float(BASE["brake_strength"])
		"protection":
			# Im mniejszy mnożnik szkód i wyższy próg uderzenia, tym lepiej.
			return float(p["cargo_threshold_mult"]) / float(p["cargo_damage_mult"])
		"handling":
			return float(p["high_speed_steer"]) / float(BASE["high_speed_steer"])
	return 0.0


static func stat_text(stat: String, value: float) -> String:
	if stat == "speed":
		return "%d km/h" % roundi(value)
	return "%d%%" % roundi(value * 100.0)
