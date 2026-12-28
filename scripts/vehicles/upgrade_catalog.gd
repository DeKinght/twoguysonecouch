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
## `group` = podmenu, w którym leży kategoria (GROUPS).
## `focus` = z której strony patrzy kamera (kąt wokół auta, 0 = przód); poziom może mieć własny.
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
	"drag_coefficient": 2.0,     ## opór powietrza
	"tire_grip": 2.6,            ## przyczepność opon
	"drive": 0,                  ## napęd: 0 tył, 1 tył ze szperą, 2 na cztery koła (Van.DRIVE_*)
	"ride_height": 0.0,          ## zawieszenie wyżej / niżej [m]
	"door_time": 0.9,            ## ile trwa otwarcie klapy [s]
	"door_latch": 0,             ## zamek klapy: 0 puszcza od uderzeń i sam w trasie, 1 tylko od uderzeń, 2 nigdy (Van.LATCH_*)
	"nitro_force": 0.0,          ## dodatkowa siła na nitro (0 = brak butli)
	"nitro_time": 2.5,           ## na ile starcza pełna butla [s]
	"engine_volume_db": -4.0,
	# Numery części w modelu (VanStyle.PARTS, tools/blender/player_van.py).
	"bumper": 0, "grille": 0, "roof": 0, "exhaust": 0, "skirt": 0, "spoiler": 0, "bling": 0,
	"nitro": 0, "cargo": 0, "neon": 0, "rim": 0, "tire": 0,
	"neon_color": Color(1, 1, 1),
	"finish": 0,                     ## wykończenie lakieru (VanStyle.FINISHES)
	"rim_color": Color(0, 0, 0, 0),  ## kolor felg (alfa 0 = fabryczne)
	"livery": "",                    ## okleina auta (ścieżka tekstury, "" = brak)
	"tint": Color(0, 0, 0, 0),       ## kolor szyb (alfa 0 = fabryczne)
	"lights": Color(0, 0, 0, 0),     ## kolor reflektorów (alfa 0 = zgaszone, jak w modelu)
	"plate": 0,                      ## styl tablicy (VanStyle.PLATE_STYLES)
	"horn": "horn_stock",            ## dźwięk klaksonu (assets/audio/workshop/<nazwa>.wav)
}

static var CATEGORIES: Array[Dictionary] = [  # zmienna, bo lakiery dopisuje _static_init
	{
		"id": "engine", "group": "mech", "name": "Silnik", "tiered": true,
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
		"id": "brakes", "group": "mech", "name": "Hamulce", "tiered": true, "focus": 0.4,
		"levels": [
			{"name": "Fabryczne", "price": 0, "desc": "Zwykłe klocki. Hamują, tylko trochę z opóźnieniem.", "mods": {}},
			{"name": "Wzmocnione", "price": 900, "desc": "Lepsze klocki i nowe tarcze. Krótsza droga hamowania.",
				"mods": {"*brake_strength": 1.25}},
			{"name": "Sportowe", "price": 2600, "desc": "Wentylowane tarcze i zaciski z wyścigówki.",
				"mods": {"*brake_strength": 1.55}},
		],
	},
	{
		"id": "suspension", "group": "mech", "name": "Zawieszenie", "tiered": true, "focus": 5.5,
		"levels": [
			{"name": "Fabryczne", "price": 0, "desc": "Każda dziura czuć w pace. I słychać.", "mods": {}},
			{"name": "Miękkie", "price": 1200, "desc": "Łagodnie wybiera nierówności - meble mniej obrywają. Auto bardziej się przechyla.",
				"mods": {"=susp_stiffness": 24.0, "*cargo_damage_mult": 0.8, "*high_speed_steer": 0.92}},
			{"name": "Pneumatyczne", "price": 3800, "desc": "Poduszki powietrzne jak w autach do przewozu dzieł sztuki.",
				"mods": {"=susp_stiffness": 22.0, "*cargo_damage_mult": 0.6}},
		],
	},
	{
		"id": "cargo", "group": "mech", "name": "Paka", "tiered": true, "focus": 3.93,
		"levels": [
			{"name": "Goła podłoga", "price": 0, "desc": "Blacha. Wszystko jeździ po pace.", "mods": {}},
			{"name": "Maty antypoślizgowe", "price": 800, "desc": "Gumowe maty na podłodze - przedmioty mniej się przesuwają.",
				"mods": {"=cargo": 1, "*cargo_damage_mult": 0.85, "*cargo_threshold_mult": 1.2}},
			{"name": "Pasy i koce", "price": 2500, "desc": "Pasy mocujące na ścianach i koce przeprowadzkowe. Ładunek prawie nie czuje jazdy.",
				"mods": {"=cargo": 2, "*cargo_damage_mult": 0.65, "*cargo_threshold_mult": 1.5}},
		],
	},
	{"id": "paint_cab", "group": "paint", "name": "Lakier kabiny", "tiered": false, "focus": 5.95, "levels": []},
	{"id": "paint_box", "group": "paint", "name": "Lakier paki", "tiered": false, "focus": 4.3, "levels": []},
	{"id": "wheels", "group": "wheels", "name": "Kolor felg", "tiered": false, "focus": 5.5, "levels": []},
	{
		"id": "livery", "group": "paint", "name": "Okleina", "tiered": false, "focus": 5.6,
		"levels": [
			{"name": "Brak", "price": 0, "desc": "Goła blacha. Anonimowo, jak lubi nasz księgowy.", "mods": {}},
			# Kolejność to numery w zapisie gry: nowe dopisujemy na końcu. Rysuje je tools/liveries.
			{"name": "Grand Theft Couch", "price": 2200, "desc": "Całe auto. Cała dzielnica na jednej okładce.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_gang.png"}},
			{"name": "Dead Last Racing", "price": 1600, "desc": "Całe auto. Sponsorzy, szachownica i numer 21.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_racing.png"}},
			{"name": "Regret Cola", "price": 1500, "desc": "Całe auto. Czerwień, bąbelki i wielka puszka.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_pigwa.png"}},
			{"name": "Probably Lamb", "price": 1400, "desc": "Całe auto. Pytanie, co jest w środku, zostaje bez odpowiedzi.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_kebab.png"}},
			{"name": "Taxi", "price": 1300, "desc": "Całe auto. Jedzie naokoło. Zawsze.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_taxi.png"}},
			{"name": "Free Candy", "price": 300, "desc": "Tylko paka. Napis sprayem na gołym lakierze. Rodzice dzwonią na policję w 3... 2...",
				"mods": {"=livery": "res://assets/textures/liveries/livery_free_candy.png"}},
			{"name": "Hot Rod", "price": 1500, "desc": "Całe auto. Klasyk z hot rodów, od grilla po klapę.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_plomienie.png"}},
			{"name": "Shark Attack", "price": 2000, "desc": "Całe auto. Wojenny bombowiec z paszczą rekina.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_rekin.png"}},
			{"name": "Couch City", "price": 1800, "desc": "Całe auto. Palmy, wieżowce i słońce nad wodą.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_zachod.png"}},
			{"name": "M.I.L.F.", "price": 1200, "desc": "Całe auto. Man, I Lift Furniture. A co myślałeś?",
				"mods": {"=livery": "res://assets/textures/liveries/livery_graffiti.png"}},
			{"name": "Ambulance-ish", "price": 1600, "desc": "Całe auto. Taniej niż karetka i często szybciej.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_pogotowie.png"}},
			{"name": "Classified Couch", "price": 1200, "desc": "Całe auto. Moro w piksele. Policz ukryte kanapy.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_moro.png"}},
			{"name": "Grandma Drift Club", "price": 2000, "desc": "Całe auto. Wiśnie, pastele i babcia w roli idolki.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_idolka.png"}},
			{"name": "Low Expectations", "price": 2600, "desc": "Całe auto. Śliwka, złoto i róże jak z lowridera.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_lowrider.png"}},
			{"name": "Lost in Space", "price": 1800, "desc": "Całe auto. Kanapa z dopalaczem między planetami.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_kosmos.png"}},
			{"name": "The Great Wave", "price": 2400, "desc": "Całe auto. Drzeworyt: fala, piana i czerwone słońce.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_fala.png"}},
			{"name": "It Came Like That", "price": 900, "desc": "Tylko boki i klapa. Kurier, któremu ufają wszyscy oprócz klientów.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_spadlo.png"}},
			{"name": "Rust & Regret", "price": 700, "desc": "Całe auto. Wygląda na złom, a kosztowało.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_rdza.png"}},
			{"name": "Sticker Bomb", "price": 1700, "desc": "Całe auto. Pod naklejkami podobno jest lakier.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_naklejki.png"}},
			{"name": "Lone Hamster", "price": 1100, "desc": "Tylko boki i klapa. Aerograf jak z lat 90.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_chomik.png"}},
			{"name": "Not Police", "price": 1900, "desc": "Całe auto. Wszyscy zwalniają, a potem czytają.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_nie_policja.png"}},
			{"name": "Twin Stripes", "price": 500, "desc": "Subtelna: widać twój lakier. Dwa pasy przez maskę i dach.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_pasy.png"}},
			{"name": "Seventies", "price": 600, "desc": "Subtelna: widać twój lakier. Cztery pasy w kolorach tapety u babci.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_retro.png"}},
			{"name": "Two-Tone", "price": 700, "desc": "Subtelna: widać twój lakier. Czarny dół i cienka złota linia.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_dwukolor.png"}},
			{"name": "Discreet Removals", "price": 400, "desc": "Subtelna: widać twój lakier. Znak firmy i telefon, nic więcej.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_szyldzik.png"}},
			{"name": "Facets", "price": 650, "desc": "Subtelna: widać twój lakier. Geometryczny szlif w odcieniach lakieru.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_tonwton.png"}},
			{"name": "Fake Carbon", "price": 800, "desc": "Subtelna: widać twój lakier. Czarna plecionka i czerwona nitka.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_karbon.png"}},
			{"name": "Pinstripes", "price": 750, "desc": "Subtelna: widać twój lakier. Cienkie ornamenty malowane pędzelkiem.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_kreski.png"}},
			{"name": "Number 21", "price": 550, "desc": "Subtelna: widać twój lakier. Numer i ukośne pasy. Bez sponsorów.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_bok.png"}},
			{"name": "Leopard", "price": 1300, "desc": "Całe auto. Tło to twój lakier: zmień kolor kabiny i paki, a zmieni się panterka.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_panterka.png"}},
			{"name": "Dirty Money", "price": 2500, "desc": "Całe auto. Banknoty od zderzaka po klapę.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_dolary.png"}},
			{"name": "Laundered Money", "price": 2500, "desc": "Całe auto. Banknoty w kolorze twojego lakieru. Wyprane.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_dolary_lakier.png"}},
			{"name": "Mamma Mafia Pizza", "price": 1600, "desc": "Całe auto. Pół godziny albo twój problem.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_pizza.png"}},
			{"name": "'Merica", "price": 3000, "desc": "Całe auto. Orzeł, karabiny, burger i drobny druk.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_ameryka.png"}},
			{"name": "High Roller", "price": 3000, "desc": "Całe auto. Złota kanapa, ruletka i żetony. Kasyno udaje, że was nie zna.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_kasyno.png"}},
		],
	},
	{
		"id": "tint", "group": "paint", "name": "Szyby", "tiered": false, "focus": 5.95,
		"levels": [
			{"name": "Fabryczne", "price": 0, "desc": "Tak brudne, że i tak nic nie widać. Fabryczna prywatność.", "mods": {}},
			{"name": "Lekko przyciemniane", "price": 300, "desc": "Trochę prywatności przy dłubaniu w nosie na światłach.",
				"mods": {"=tint": Color(0.25, 0.28, 0.32, 0.55)}},
			{"name": "Ciemne", "price": 600, "desc": "Nikt nie zobaczy, co wieziesz na siedzeniu pasażera.",
				"mods": {"=tint": Color(0.1, 0.11, 0.13, 0.8)}},
			{"name": "Limuzyna", "price": 1000, "desc": "Czarne jak sumienie szefa. Ty też nic nie widzisz.",
				"mods": {"=tint": Color(0.03, 0.03, 0.04, 0.94)}},
			{"name": "Lustrzane", "price": 1200, "desc": "Klienci poprawiają sobie fryzurę, zanim zapłacą.",
				"mods": {"=tint": Color(0.62, 0.64, 0.7, 0.8)}},
			{"name": "Złote lustra", "price": 1600, "desc": "Jak u dyktatora z małego kraju z dużą ropą.",
				"mods": {"=tint": Color(0.95, 0.66, 0.2, 1.0)}},
			{"name": "Fioletowe", "price": 1200, "desc": "Świat przez nie wygląda lepiej. Ty przez nie - podejrzanie.",
				"mods": {"=tint": Color(0.42, 0.16, 0.62, 1.0)}},
			{"name": "Krwista czerwień", "price": 1200, "desc": "Wampir też czasem zmienia mieszkanie.",
				"mods": {"=tint": Color(0.6, 0.05, 0.06, 1.0)}},
		],
	},
	{
		"id": "lights", "group": "lights", "name": "Reflektory", "tiered": false, "focus": 0.0,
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
		"id": "plate", "group": "lights", "name": "Tablica", "tiered": false, "focus": 0.0,
		"levels": [
			{"name": "Biała", "price": 0, "desc": "Zwykła tablica. Na razie legalna.", "mods": {}},
			{"name": "Żółta", "price": 200, "desc": "Wygląda na zabytek. Jak twoje auto.", "mods": {"=plate": 1}},
			{"name": "Czarna", "price": 300, "desc": "Dyplomatyczna. Mandaty same się gubią.", "mods": {"=plate": 2}},
			{"name": "Kartonowa", "price": 300, "desc": "W firmowym kolorze kartonu.", "mods": {"=plate": 3}},
			{"name": "Różowa", "price": 300, "desc": "Kontrowersyjna. Jak wszystko w tej firmie.", "mods": {"=plate": 4}},
		],
	},
	{
		"id": "horn", "group": "lights", "name": "Klakson", "tiered": false, "focus": 0.3,
		"levels": [
			{"name": "Fabryczny", "price": 0, "desc": "Piszczy jak zmęczona kaczka. Q w aucie.", "mods": {}},
			{"name": "Ciężarówka", "price": 700, "desc": "Wszyscy schodzą z drogi. Nawet ci na chodniku.", "mods": {"=horn": "horn_truck"}},
			{"name": "Melodyjka", "price": 900, "desc": "Taki, za który dostaje się w zęby na parkingu.", "mods": {"=horn": "horn_melody"}},
			{"name": "Klaun", "price": 500, "desc": "Bo firma i tak jest cyrkiem.", "mods": {"=horn": "horn_clown"}},
			{"name": "Wściekła gęś", "price": 600, "desc": "Nikt nie wie, skąd to się wzięło. Nikt nie pyta.", "mods": {"=horn": "horn_goose"}},
		],
	},
	# --- Mechanika ---
	{
		"id": "tires", "group": "mech", "name": "Opony", "tiered": false, "focus": 5.5,
		"levels": [
			{"name": "Letnie z drugiej ręki", "price": 0, "desc": "Bieżnik jest. Na zdjęciach z 2011.", "mods": {}},
			{"name": "Sportowe", "price": 1400, "desc": "Kleją się do asfaltu jak teściowa do rodzinnego obiadu.",
				"mods": {"=tire": 1, "*tire_grip": 1.28, "*high_speed_steer": 1.08}},
			{"name": "Terenowe", "price": 1600, "desc": "Krawężnik? Jaki krawężnik? Ładunek prawie nie czuje, ale szosy nie lubią.",
				"mods": {"=tire": 2, "*tire_grip": 1.12, "*cargo_damage_mult": 0.82, "+max_speed_kmh": -4.0}},
			{"name": "Białe boki", "price": 700, "desc": "Trzymają tak samo źle, ale z klasą.", "mods": {"=tire": 3}},
		],
	},
	{
		"id": "drive", "group": "mech", "name": "Napęd", "tiered": true, "focus": 5.6,
		"levels": [
			{"name": "Na tył", "price": 0, "desc": "Jedno koło ciągnie, drugie się przygląda.", "mods": {}},
			{"name": "Szpera", "price": 1800, "desc": "Oba tylne koła pracują. Związki zawodowe protestują.",
				"mods": {"=drive": 1, "*engine_force_max": 1.05}},
			{"name": "4x4", "price": 4500, "desc": "Wyjedzie z każdego rowu, do którego wpadniesz. A wpadniesz.",
				"mods": {"=drive": 2, "*engine_force_max": 1.12, "*high_speed_steer": 1.06}},
		],
	},
	{
		"id": "nitro", "group": "mech", "name": "Nitro", "tiered": true, "focus": 5.6,
		"levels": [
			{"name": "Brak", "price": 0, "desc": "Jeździsz zgodnie z prawem fizyki. Smutne.", "mods": {}},
			{"name": "Jedna butla", "price": 2500, "desc": "Trzymaj sprint za kierownicą. Trzymaj też meble.",
				"mods": {"=nitro": 1, "=nitro_force": 2600.0, "=nitro_time": 2.0}},
			{"name": "Dwie butle", "price": 4500, "desc": "Klient prosił o ekspres. Klient dostanie ekspres.",
				"mods": {"=nitro": 2, "=nitro_force": 3400.0, "=nitro_time": 3.2}},
			{"name": "Trzy butle", "price": 7500, "desc": "Ubezpieczyciel zobaczył zdjęcie i zmienił numer telefonu.",
				"mods": {"=nitro": 3, "=nitro_force": 4400.0, "=nitro_time": 4.5}},
		],
	},
	{
		"id": "height", "group": "mech", "name": "Wysokość", "tiered": false, "focus": 5.5,
		"levels": [
			{"name": "Seryjna", "price": 0, "desc": "Tyle, ile dała fabryka. I ile zabrała rdza.", "mods": {}},
			{"name": "Gleba", "price": 1100, "desc": "Progi zwalniające to teraz twój osobisty wróg. Za to zakręty...",
				"mods": {"=ride_height": -0.07, "*high_speed_steer": 1.14, "*cargo_damage_mult": 1.12}},
			{"name": "Lift", "price": 1300, "desc": "Patrzysz na wszystkich z góry. Nareszcie słusznie.",
				"mods": {"=ride_height": 0.12, "*high_speed_steer": 0.9, "*cargo_damage_mult": 0.88}},
		],
	},
	{
		"id": "tailgate", "group": "mech", "name": "Klapa", "tiered": true, "focus": 3.93,
		"levels": [
			{"name": "Na sznurek", "price": 0, "desc": "Puszcza po dzwonie powyżej 40 km/h, a czasem w trasie, bo tak.", "mods": {}},
			{"name": "Siłowniki gazowe", "price": 700, "desc": "Dwa razy szybciej. Puści dopiero po dzwonie powyżej 40 km/h.", "mods": {"=door_time": 0.5, "=door_latch": 1}},
			{"name": "Hydraulika", "price": 1900, "desc": "Opada jak gilotyna i trzyma zawsze. Nawet na dachu.", "mods": {"=door_time": 0.25, "=door_latch": 2}},
		],
	},
	{
		"id": "exhaust", "group": "mech", "name": "Wydech", "tiered": false, "focus": 5.5,
		"levels": [
			{"name": "Zardzewiały", "price": 0, "desc": "Trzyma się na opasce i modlitwie.", "mods": {}},
			{"name": "Boczne rury", "price": 1500, "desc": "Parzy przechodniów w kostki. Brzmi jak grzech.",
				"mods": {"=exhaust": 1, "*engine_force_max": 1.05, "+engine_volume_db": 2.5}},
			{"name": "Kominy", "price": 2200, "desc": "Dla tych, którym tir w dowodzie nie wystarczył.",
				"mods": {"=exhaust": 2, "*engine_force_max": 1.08, "+engine_volume_db": 4.0}},
			{"name": "Dysze odrzutowe", "price": 3600, "desc": "Zdjęte z czegoś, co nigdy nie wylądowało.", "focus": 3.93,
				"mods": {"=exhaust": 3, "*engine_force_max": 1.1, "+max_speed_kmh": 4.0, "+engine_volume_db": 3.0}},
		],
	},
	# --- Nadwozie ---
	{
		"id": "bumper", "group": "body", "name": "Przedni zderzak", "tiered": false, "focus": 0.0,
		"levels": [
			{"name": "Plastik", "price": 0, "desc": "Pęka od samego patrzenia.", "mods": {}},
			{"name": "Chrom z kłami", "price": 900, "desc": "Dziadek płakałby ze wzruszenia. Rowerzysta z innych powodów.", "mods": {"=bumper": 1}},
			{"name": "Orurowanie", "price": 1700, "desc": "Bierze stłuczki na klatę, zanim poczuje je kanapa klienta.",
				"mods": {"=bumper": 2, "*cargo_damage_mult": 0.9, "*cargo_threshold_mult": 1.1}},
			{"name": "Taran", "price": 3200, "desc": "Korek to stan umysłu. Kolce są ozdobne, wysoki sądzie.",
				"mods": {"=bumper": 3, "*cargo_damage_mult": 0.8, "*cargo_threshold_mult": 1.25, "+max_speed_kmh": -3.0}},
		],
	},
	{
		"id": "grille", "group": "body", "name": "Grill", "tiered": false, "focus": 0.0,
		"levels": [
			{"name": "Klasyczny", "price": 0, "desc": "Pięć listew i zero ambicji.", "mods": {}},
			{"name": "Szczerzy zęby", "price": 700, "desc": "Uśmiech numer 14: 'gdzie jest zaliczka'.", "mods": {"=grille": 1}},
			{"name": "Sportowa siatka", "price": 500, "desc": "Chłodzi silnik i ego.", "mods": {"=grille": 2}},
			{"name": "Złote zęby", "price": 1500, "desc": "Raper oddał w zastaw. Nie wrócił.", "mods": {"=grille": 3}},
		],
	},
	{
		"id": "roof", "group": "body", "name": "Dach", "tiered": false, "focus": 5.9,
		"levels": [
			{"name": "Pusty", "price": 0, "desc": "Tylko ptasie sprawy.", "mods": {}},
			{"name": "Owiewka", "price": 1300, "desc": "Wiatr też można oszukać. Realnie szybciej na prostej.",
				"mods": {"=roof": 1, "*drag_coefficient": 0.55, "+max_speed_kmh": 5.0}},
			{"name": "Halogeny", "price": 900, "desc": "Sąsiedzi budzą się i myślą, że już rano.", "mods": {"=roof": 2}},
			{"name": "Koguty", "price": 800, "desc": "Nic nie znaczą, ale wszyscy zjeżdżają. No, prawie.", "mods": {"=roof": 3}},
			{"name": "Kanapa", "price": 1200, "desc": "Szyld firmowy. Nie, nie jest na sprzedaż. No dobra, 400 zł.",
				"mods": {"=roof": 4, "*drag_coefficient": 1.25}},
			{"name": "Kaczka", "price": 1500, "desc": "Patrzy prosto w duszę. Widziała, co zrobiłeś z pianinem.",
				"mods": {"=roof": 5, "*drag_coefficient": 1.15}},
		],
	},
	{
		"id": "skirt", "group": "body", "name": "Progi", "tiered": false, "focus": 5.5,
		"levels": [
			{"name": "Brak", "price": 0, "desc": "Widać wszystko pod spódnicą.", "mods": {}},
			{"name": "Sportowe", "price": 600, "desc": "Dodają 15 koni. W opowieściach.", "mods": {"=skirt": 1}},
			{"name": "Bojowe blachy", "price": 900, "desc": "Nity prawdziwe, rdza też. Apokalipsa mile widziana.", "mods": {"=skirt": 2}},
		],
	},
	{
		"id": "spoiler", "group": "body", "name": "Spojler", "tiered": false, "focus": 3.93,
		"levels": [
			{"name": "Brak", "price": 0, "desc": "Godność zachowana.", "mods": {}},
			{"name": "Skrzydło", "price": 1800, "desc": "Można na nim suszyć pranie przy 80 na godzinę. Dociska tył.",
				"mods": {"=spoiler": 1, "*high_speed_steer": 1.12, "*tire_grip": 1.05, "*drag_coefficient": 1.2}},
			{"name": "Lotka", "price": 700, "desc": "Skromnie. Prawie jak ktoś poczytalny.",
				"mods": {"=spoiler": 2, "*high_speed_steer": 1.04}},
		],
	},
	{
		"id": "bling", "group": "body", "name": "Ozdoby", "tiered": false, "focus": 0.3,
		"levels": [
			{"name": "Brak", "price": 0, "desc": "Nuda. Klient zaśnie.", "mods": {}},
			{"name": "Rzęsy", "price": 300, "desc": "Mruga do ciebie. Bez zobowiązań.", "mods": {"=bling": 1}},
			{"name": "Rogi byka", "price": 800, "desc": "Byk nie wyraził zgody.", "mods": {"=bling": 2}},
			{"name": "Złota kanapa", "price": 1000, "desc": "Duch ekstazy, ale z podłokietnikami.", "mods": {"=bling": 3}},
			{"name": "Klejnoty na haku", "price": 400, "desc": "Dyndają z tyłu. Auto jest samcem i chce, żebyś wiedział.", "mods": {"=bling": 4}, "focus": 3.93},
			{"name": "Kompresor przez maskę", "price": 1400, "desc": "Nic nie robi, ale robi to głośno.",
				"mods": {"=bling": 5, "+engine_volume_db": 1.5}},
		],
	},
	# --- Koła, lakier, światła ---
	{
		"id": "rims", "group": "wheels", "name": "Wzór felg", "tiered": false, "focus": 5.5,
		"levels": [
			{"name": "Stalówki", "price": 0, "desc": "Osiem dziur. Jak budżet.", "mods": {}},
			{"name": "Kołpaki", "price": 300, "desc": "Zgubisz je na pierwszym krawężniku.", "mods": {"=rim": 1}},
			{"name": "Pięć ramion", "price": 800, "desc": "Klasyka z zaplecza komisu.", "mods": {"=rim": 2}},
			{"name": "Szprychy", "price": 1000, "desc": "Dziesięć sztuk, każda do wyprostowania.", "mods": {"=rim": 3}},
			{"name": "Terenowe", "price": 900, "desc": "Do błota, żwiru i trawników klientów.", "mods": {"=rim": 4}},
			{"name": "Krzyżaki", "price": 1200, "desc": "Muscle car w ciele lodówki.", "mods": {"=rim": 5}},
			{"name": "Lowrider", "price": 1800, "desc": "24 szprychy w głębokiej misce. Dolej rosołu.", "mods": {"=rim": 6}},
		],
	},
	{
		"id": "finish", "group": "paint", "name": "Wykończenie", "tiered": false, "focus": 5.9,
		"levels": [
			{"name": "Zwykły lakier", "price": 0, "desc": "Połysk do pierwszego deszczu.", "mods": {}},
			{"name": "Metalik", "price": 800, "desc": "Drobinki brokatu. Będą też w kanapkach.", "mods": {"=finish": 1}},
			{"name": "Mat", "price": 900, "desc": "Wygląda drogo. Myje się dramatycznie.", "mods": {"=finish": 2}},
			{"name": "Perła", "price": 1500, "desc": "Zmienia kolor zależnie od kąta. Jak zeznania.", "mods": {"=finish": 3}},
			{"name": "Chrom", "price": 3000, "desc": "Piloci zgłaszają nas do wieży kontroli lotów.", "mods": {"=finish": 4}},
		],
	},
	{"id": "neon", "group": "lights", "name": "Neony", "tiered": false, "focus": 5.5, "levels": []},
]

## Podmenu warsztatu: [id, nazwa, opis, kąt kamery].
const GROUPS: Array = [
	["mech", "Mechanika", "Silnik, nitro, napęd, opony - to, co czuć za kierownicą.", 0.4],
	["body", "Nadwozie", "Zderzaki, dachy, spojlery i rzeczy, których mama by nie pochwaliła.", 5.9],
	["wheels", "Koła", "Wzór i kolor felg. Opony są w mechanice.", 5.5],
	["paint", "Lakier i okleina", "Kabina, paka, wykończenie, okleiny i szyby.", 5.9],
	["lights", "Światła i bajery", "Reflektory, neony, tablica i klakson.", 0.3],
]

## Kolory neonów: [nazwa, kolor].
const NEON_COLORS: Array = [
	["Niebieskie", Color(0.1, 0.35, 1.0)],
	["Różowe", Color(1.0, 0.15, 0.7)],
	["Zielone", Color(0.15, 1.0, 0.25)],
	["Czerwone", Color(1.0, 0.08, 0.05)],
	["Fioletowe", Color(0.55, 0.15, 1.0)],
	["Bursztynowe", Color(1.0, 0.5, 0.05)],
]
const NEON_PRICE: int = 1000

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
		if c["id"] == "neon":
			var neons: Array = c["levels"]
			neons.clear()
			neons.append({"name": "Brak", "price": 0, "desc": "Pod autem ciemno i coś kapie.", "mods": {}})
			for nc: Array in NEON_COLORS:
				neons.append({"name": nc[0], "price": NEON_PRICE, "desc": "Rok 2003 dzwonił. Kazał świecić dalej.",
						"mods": {"=neon": 1, "=neon_color": nc[1]}})
			continue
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
## Paski nie mają liczb, ale liczą się z prawdziwych osiągów (te same wzory co jazda w Van).
const STATS: Array = [
	["Prędkość maks.", "speed", 50.0, 105.0],
	["Przyspieszenie", "accel", 0.08, 0.42],
	["Hamowanie", "brakes", 0.035, 0.105],
	["Ochrona ładunku", "protection", 0.5, 7.0],
	["Prowadzenie", "handling", 0.7, 1.8],
]
const MASS: float = 1800.0            ## Van.vehicle_mass
const ROLLING: float = 0.015          ## Van.rolling_resistance
const BRAKE_DECEL: float = 0.137      ## [m/s²] opóźnienia na jednostkę brake_strength (zmierzone)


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


## Wartość statystyki (do paska); więcej = lepiej.
static func stat_value(stat: String, p: Dictionary) -> float:
	match stat:
		"speed":
			return float(p["max_speed_kmh"])
		"accel":
			return 1.0 / zero_to_50(p)  # krócej = dłuższy pasek
		"brakes":
			return 1.0 / stop_distance(p)
		"protection":
			# Im mniejszy mnożnik szkód i wyższy próg uderzenia, tym lepiej.
			return float(p["cargo_threshold_mult"]) / float(p["cargo_damage_mult"])
		"handling":
			# Skręt przy dużej prędkości i przyczepność opon.
			return float(p["high_speed_steer"]) / float(BASE["high_speed_steer"]) * float(p["tire_grip"]) / float(BASE["tire_grip"])
	return 0.0


## Czas rozpędzania pustego auta do 50 km/h [s] - całkowany z siły silnika i oporów Vana.
static func zero_to_50(p: Dictionary) -> float:
	var top: float = float(p["max_speed_kmh"]) / 3.6
	var v: float = 0.0
	var t: float = 0.0
	while v < 50.0 / 3.6 and t < 40.0:
		var resist: float = Van.resistance(v, p["drag_coefficient"], ROLLING, MASS)
		v += (2.0 * Van.drive_force(v, top, p["engine_force_max"], resist) - resist) / MASS * 0.02
		t += 0.02
	return t


## Droga hamowania z 50 km/h [m].
static func stop_distance(p: Dictionary) -> float:
	return pow(50.0 / 3.6, 2.0) / (2.0 * BRAKE_DECEL * float(p["brake_strength"]))
