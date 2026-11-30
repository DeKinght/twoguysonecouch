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
]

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
