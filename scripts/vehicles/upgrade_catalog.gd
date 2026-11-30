class_name UpgradeCatalog
extends RefCounted
## Ulepszenia dostawczaka (stół warsztatowy w Siedzibie). Same dane i obliczenia - stan
## (co kupione, co zamontowane, kasa) trzyma autoload Company.
##
## Kategoria = jedna część auta. Poziom 0 to część fabryczna (darmowa, zawsze jest).
## Części "stopniowane" (tiered) kupuje się po kolei: poziom 2 dopiero po poziomie 1.
## Lakier nie jest stopniowany - każdy kolor kupuje się osobno.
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
	"paint": Color(1, 1, 1),     ## odcień lakieru (biały = kolory z modelu)
}

const CATEGORIES: Array[Dictionary] = [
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
	{
		"id": "paint", "name": "Lakier", "tiered": false, "focus": 5.95,
		"levels": [
			{"name": "Fabryczny", "price": 0, "desc": "Taki, jaki przyszedł z komisu.", "mods": {}},
			{"name": "Karton", "price": 300, "desc": "Kolor firmowy. Klienci od razu wiedzą, kto przyjechał.",
				"mods": {"=paint": Color(1.0, 0.72, 0.38)}},
			{"name": "Granat", "price": 300, "desc": "Poważny, solidny, budzi zaufanie.",
				"mods": {"=paint": Color(0.45, 0.55, 0.95)}},
			{"name": "Butelkowa zieleń", "price": 300, "desc": "Klasyka dostawczaków.",
				"mods": {"=paint": Color(0.5, 0.85, 0.55)}},
			{"name": "Wiśnia", "price": 300, "desc": "Widać z daleka.",
				"mods": {"=paint": Color(1.0, 0.45, 0.45)}},
			{"name": "Grafit", "price": 300, "desc": "Nie widać brudu po przeprowadzce.",
				"mods": {"=paint": Color(0.42, 0.42, 0.46)}},
		],
	},
]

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
