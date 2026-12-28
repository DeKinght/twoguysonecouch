class_name GearCatalog
extends RefCounted
## Sprzęt z PLAN_SKLEPU.md: co to jest, ile ma użyć, co robi się nim w ręku. Działanie jest w GearWorld (host),
## GearHands (gracz) i GearState (rzecz, do której sprzęt przyczepiono).
##
## price: cena na regale w Siedzibie [zł]. uses: 0 = na stałe. hold: ile sekund trzymać LPM (0 = kliknięcie). big: nie wchodzi do kieszeni, nosi się jak mebel.
## worn: zakłada się na siebie (zostaje w kieszeni). use / alt: podpis pod LPM i R.

const DIR: String = "res://assets/models/sprzet/"

const ITEMS: Dictionary = {
	"folia": {"name": "Folia bąbelkowa", "price": 60, "model": "folia_babelkowa", "mass": 1.0, "uses": 1, "hold": 4.0, "use": "owiń rzecz"},
	"tasma": {"name": "Taśma pakowa", "price": 40, "model": "tasma_pakowa", "mass": 0.5, "uses": 1, "hold": 1.2, "use": "sklej rzeczy"},
	"napoj": {"name": "Napój „Dźwig”", "price": 80, "model": "napoj_dzwig", "mass": 0.5, "uses": 1, "hold": 1.6, "use": "wypij"},
	"smar": {"name": "Smar silikonowy", "price": 70, "model": "smar_silikonowy", "mass": 0.6, "uses": 1, "hold": 0.8, "use": "rozlej na podłodze"},
	"paczki": {"name": "Pudełko pączków", "price": 90, "model": "paczki", "mass": 1.0, "uses": 1, "hold": 0.0, "use": "poczęstuj klienta"},
	"suchy_lod": {"name": "Worek suchego lodu", "price": 120, "model": "suchy_lod", "mass": 4.0, "uses": 1, "hold": 0.0, "use": "otwórz i postaw"},
	"kaczka": {"name": "Gumowa kaczka-wabik", "price": 50, "model": "kaczka_wabik", "mass": 0.3, "uses": 1, "hold": 0.0, "use": "rzuć wabik"},
	"banknoty": {"name": "Rolka banknotów", "price": 150, "model": "falszywe_banknoty", "mass": 0.3, "uses": 1, "hold": 0.0, "use": "rzuć"},
	"klej": {"name": "Klej „Kropelka XXL”", "price": 280, "model": "klej_kropelka", "mass": 0.4, "uses": 5, "hold": 1.6, "use": "sklej uszkodzenia"},
	"materac": {"name": "Dmuchany materac", "price": 350, "model": "materac_zlozony", "mass": 6.0, "uses": 6, "hold": 1.5, "use": "nadmuchaj tutaj"},
	"rakieta": {"name": "Rakieta przyczepiana", "price": 450, "model": "rakieta", "mass": 3.0, "uses": 3, "hold": 0.8, "use": "przyczep i odpal"},
	"megafon": {"name": "Megafon", "price": 240, "model": "megafon", "mass": 1.2, "uses": 0, "hold": 0.0, "use": "mów do mikrofonu"},
	"aparat": {"name": "Aparat „Przed i po”", "price": 200, "model": "aparat_przed_po", "mass": 0.8, "uses": 10, "hold": 0.0, "use": "zrób zdjęcie rzeczy"},
	"rekawice": {"name": "Rękawice z gumą", "price": 400, "model": "rekawice", "mass": 0.3, "uses": 0, "hold": 0.0, "worn": true, "use": "załóż"},
	"pasy": {"name": "Pasy transportowe", "price": 600, "model": "pasy_transportowe", "mass": 2.0, "uses": 0, "hold": 0.0, "worn": true, "use": "zapnij (na kumpla patrząc: spnij was)"},
	"wozek": {"name": "Wózek dwukołowy", "price": 900, "model": "wozek_schodowy", "mass": 9.0, "uses": 0, "big": true, "e": "podłóż pod rzecz"},
	"deska": {"name": "Deska na kółkach", "price": 500, "model": "deska_na_kolkach", "mass": 5.0, "uses": 0, "big": true, "e": "podłóż pod rzecz"},
	"rampa": {"name": "Rampa składana", "price": 750, "model": "rampa_zlozona", "mass": 16.0, "uses": 0, "big": true, "e": "rozłóż", "time": 3.0},
	"dmuchawa": {"name": "Dmuchawa do liści", "price": 1100, "model": "dmuchawa", "mass": 5.0, "uses": 0, "big": true, "e": "dmuchaj (trzymaj)"},
	"hak": {"name": "Hak z liną", "price": 1600, "model": "hak_z_lina", "mass": 3.0, "uses": 0, "hold": 0.0, "use": "strzel hakiem"},
	"winda": {"name": "Mała winda okienna", "price": 3500, "model": "winda_platforma", "mass": 28.0, "uses": 0, "big": true, "e": "zmontuj", "time": 15.0},
	"pistolet": {"name": "Pistolet na piłeczki", "price": 150, "model": "pistolet_na_pileczki", "mass": 0.8, "uses": 0, "hold": 0.0, "use": "strzel", "alt": "postaw tarczę"},
	"trampolina": {"name": "Trampolina", "price": 800, "model": "trampolina", "mass": 14.0, "uses": 0, "big": true, "e": "rozstaw", "time": 1.5},
	"kask": {"name": "Kask z kamerką", "price": 300, "model": "kask_z_kamerka", "mass": 0.7, "uses": 0, "hold": 0.0, "worn": true, "use": "załóż"},
	"magnetofon": {"name": "Magnetofon", "price": 250, "model": "magnetofon", "mass": 3.0, "uses": 0, "hold": 0.0, "use": "graj / stop", "alt": "zmień kasetę"},
	"poduszka": {"name": "Poduszka pierdziuszka", "price": 30, "model": "poduszka_pierdziuszka", "mass": 0.2, "uses": 1, "hold": 0.6, "use": "podłóż"},
	"petarda": {"name": "Petarda konfetti", "price": 40, "model": "petarda_konfetti", "mass": 0.3, "uses": 1, "hold": 0.0, "use": "odpal"},
	"kanapa": {"name": "Przebranie kanapy", "price": 500, "model": "przebranie_kanapy", "mass": 6.0, "uses": 0, "hold": 0.0, "worn": true, "use": "zostań kanapą"},
	"wytrych": {"name": "Wytrych do aut", "price": 380, "model": "wytrych_auto", "mass": 0.5, "uses": 0, "hold": 0.0, "use": "podejdź do zaparkowanego auta i wciśnij {interact}"},
	"golf": {"name": "Kij do minigolfa", "price": 200, "model": "minigolf", "mass": 1.0, "uses": 0, "hold": 1.2, "use": "zamach", "alt": "piłeczka / dołek"},
	# Z darkwebu ("Cicha Noc", DarkwebCatalog.ITEMS - te same id): black = nie leży na regale w Siedzibie, body = po założeniu nie zajmuje kieszeni.
	"lockpick": {"name": "Zestaw wytrychów", "price": 450, "model": "wytrychy", "mass": 0.3, "uses": 0, "hold": 0.0, "use": "podejdź do zamka i wciśnij {interact}", "black": true},
	"crowbar": {"name": "Łom", "price": 180, "model": "lom", "mass": 3.0, "uses": 0, "hold": 0.0, "use": "przytrzymaj {interact} przy drzwiach", "black": true},
	"bolt_cutter": {"name": "Nożyce do kłódek", "price": 320, "model": "nozyce", "mass": 3.0, "uses": 0, "hold": 0.0, "use": "kłódka albo kabel telefonu: przytrzymaj {interact}", "black": true},
	"safe_drill": {"name": "Wiertarka do sejfów", "price": 5200, "model": "wiertarka", "mass": 6.0, "uses": 0, "hold": 0.0, "use": "wciśnij {interact} przy sejfie", "black": true},
	"alarm_jammer": {"name": "Zagłuszacz alarmu", "price": 2400, "model": "zagluszacz", "mass": 0.8, "uses": 0, "hold": 0.0, "use": "wciśnij {interact} przy panelu alarmu", "black": true},
	"balaclava": {"name": "Kominiarka", "price": 90, "model": "kominiarka", "mass": 0.2, "uses": 0, "hold": 0.5, "use": "załóż", "black": true, "body": true},
	"gloves": {"name": "Rękawiczki", "price": 60, "model": "rekawiczki", "mass": 0.2, "uses": 0, "hold": 0.5, "use": "załóż", "black": true, "body": true},
	"headlamp": {"name": "Latarka czołowa", "price": 120, "model": "czolowka", "mass": 0.3, "uses": 0, "hold": 0.5, "use": "załóż (włącznik: {torch})", "black": true, "body": true},
	"loot_bag": {"name": "Torba na łupy", "price": 150, "model": "torba_lupy", "mass": 0.8, "uses": 0, "hold": 0.5, "use": "załóż", "black": true, "body": true},
}


const TAPES: Array[String] = ["„Majteczki w ładunek”", "„Nie śpiesz się z tą szafą”", "„BHP: Bass, Hałas, Przeprowadzka”",
		"„Zostaw kanapę, kochanie”", "„Polka tragarska”"]
const HOOK_REACH: float = 10.0
const HOOK_PULL_MASS: float = 40.0
const HOOK_HOLD_MASS: float = 90.0
const CART_MASS: float = 120.0
const BOARD_MASS: float = 150.0

static var _scenes: Dictionary = {}
static var _icons: Dictionary = {}


static func info(id: String) -> Dictionary:
	return ITEMS.get(id, {})


## Jak tego użyć ("use"), z klawiszami z ustawień zamiast {akcji}.
static func use_text(id: String) -> String:
	var text: String = info(id).get("use", "")
	for action: String in ["interact", "torch"]:
		text = text.replace("{%s}" % action, Settings.event_text(action))
	return text


static func label(id: String) -> String:
	return String(info(id).get("name", id))


static func is_big(id: String) -> bool:
	return bool(info(id).get("big", false))


static func price(id: String) -> int:
	return int(info(id).get("price", 0))


## Dostawa na regał: [ile rodzajów, najmniej sztuk, najwięcej sztuk] dla jednorazowych, na kilka użyć i na stałe.
const STOCK: Array = [[8, 1, 3], [4, 1, 1], [8, 1, 1]]
## Drogie rzeczy trafiają się rzadziej (1 = zwykle).
const RARE: Dictionary = {"winda": 0.4, "hak": 0.6, "dmuchawa": 0.7}
## To zawsze jest na regale.
const ALWAYS: Array[String] = ["wytrych"]


## Czy firma o tej randze może to kupić w sklepie (ProgressCatalog).
static func is_open(id: String, rank: int) -> bool:
	return ProgressCatalog.rank_for("gear:" + id) <= rank


## Losowa dostawa {id: sztuk} z tego, co otwarte dla rangi. Tego, co leżało ostatnio (before), jest o połowę mniejsza szansa,
## a to, co doszło z ostatnim awansem (fresh = klucze), jest na pewno.
static func roll_stock(before: Dictionary = {}, rank: int = ProgressCatalog.MAX_RANK, fresh: Array = []) -> Dictionary:
	var out: Dictionary = {}
	for group in 3:
		var pool: Dictionary = {}
		for id: String in ITEMS:
			if ITEMS[id].get("black", false) or id in ALWAYS or not is_open(id, rank):
				continue
			var uses: int = int(ITEMS[id]["uses"])
			if (0 if uses == 1 else (1 if uses > 1 else 2)) == group:
				pool[id] = float(RARE.get(id, 1.0)) * (0.5 if before.has(id) else 1.0) * (1000.0 if ("gear:" + id) in fresh else 1.0)
		for k in mini(int(STOCK[group][0]), pool.size()):
			var total: float = 0.0
			for w: float in pool.values():
				total += w
			var r: float = randf() * total
			var pick: String = pool.keys().back()
			for id: String in pool:
				r -= pool[id]
				if r <= 0.0:
					pick = id
					break
			pool.erase(pick)
			out[pick] = randi_range(STOCK[group][1], STOCK[group][2])
	for id: String in ALWAYS:
		out[id] = 1
	return out


static func is_worn(id: String) -> bool:
	return bool(info(id).get("worn", false))


static func scene(model: String) -> PackedScene:
	if not _scenes.has(model):
		_scenes[model] = load(DIR + model + ".glb")
	return _scenes[model]


static func icon(id: String) -> Texture2D:
	if not _icons.has(id):
		var path: String = "res://assets/ui/sprzet/%s.png" % id
		_icons[id] = load(path) if ResourceLoader.exists(path) else null
	return _icons[id]


## Obrys modelu w jego własnym układzie (początek = środek spodu, przód +Z).
static func bounds(model: String) -> AABB:
	var root: Node3D = scene(model).instantiate()
	var box: AABB = GearFx.mesh_bounds(root)
	root.free()
	return box
