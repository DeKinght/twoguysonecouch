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
		"id": "engine", "group": "mech", "name": "Engine", "tiered": true,
		"focus": 0.0,  ## z której strony kamera pokazuje auto (kąt wokół auta, 0 = przód)
		"levels": [
			{"name": "Stock", "price": 0, "desc": "A tired old diesel. It'll get you there. It won't say when.", "mods": {}},
			{"name": "Tuned", "price": 1500, "desc": "New filter, clean injectors, remapped. Gets up to speed quicker.",
				"mods": {"*engine_force_max": 1.15, "+max_speed_kmh": 8.0}},
			{"name": "Turbo", "price": 4200, "desc": "A turbocharger. Lots of power. Mind the corners.",
				"mods": {"*engine_force_max": 1.35, "+max_speed_kmh": 18.0, "*high_speed_steer": 0.9}},
		],
	},
	{
		"id": "brakes", "group": "mech", "name": "Brakes", "tiered": true, "focus": 0.4,
		"levels": [
			{"name": "Stock", "price": 0, "desc": "Regular pads. They brake, eventually.", "mods": {}},
			{"name": "Upgraded", "price": 900, "desc": "Better pads, new discs. Shorter stopping distance.",
				"mods": {"*brake_strength": 1.25}},
			{"name": "Sport", "price": 2600, "desc": "Vented discs and calipers off a race car.",
				"mods": {"*brake_strength": 1.55}},
		],
	},
	{
		"id": "suspension", "group": "mech", "name": "Suspension", "tiered": true, "focus": 5.5,
		"levels": [
			{"name": "Stock", "price": 0, "desc": "You can feel every pothole in the back. You can hear them too.", "mods": {}},
			{"name": "Soft", "price": 1200, "desc": "Smooths out the bumps, so the furniture takes less of a beating. The van leans more.",
				"mods": {"=susp_stiffness": 24.0, "*cargo_damage_mult": 0.8, "*high_speed_steer": 0.92}},
			{"name": "Air", "price": 3800, "desc": "Air bags, like on the trucks that move fine art.",
				"mods": {"=susp_stiffness": 22.0, "*cargo_damage_mult": 0.6}},
		],
	},
	{
		"id": "cargo", "group": "mech", "name": "Cargo Bay", "tiered": true, "focus": 3.93,
		"levels": [
			{"name": "Bare Floor", "price": 0, "desc": "Sheet metal. Everything slides.", "mods": {}},
			{"name": "Anti-Slip Mats", "price": 800, "desc": "Rubber mats on the floor. Things slide less.",
				"mods": {"=cargo": 1, "*cargo_damage_mult": 0.85, "*cargo_threshold_mult": 1.2}},
			{"name": "Straps and Blankets", "price": 2500, "desc": "Tie-downs on the walls and moving blankets. The cargo barely knows it's moving.",
				"mods": {"=cargo": 2, "*cargo_damage_mult": 0.65, "*cargo_threshold_mult": 1.5}},
		],
	},
	{"id": "paint_cab", "group": "paint", "name": "Cab Paint", "tiered": false, "focus": 5.95, "levels": []},
	{"id": "paint_box", "group": "paint", "name": "Box Paint", "tiered": false, "focus": 4.3, "levels": []},
	{"id": "wheels", "group": "wheels", "name": "Rim Color", "tiered": false, "focus": 5.5, "levels": []},
	{
		"id": "livery", "group": "paint", "name": "Livery", "tiered": false, "focus": 5.6,
		"levels": [
			{"name": "None", "price": 0, "desc": "Bare metal. Anonymous, the way our accountant likes it.", "mods": {}},
			# Kolejność to numery w zapisie gry: nowe dopisujemy na końcu. Rysuje je tools/liveries.
			{"name": "Grand Theft Couch", "price": 2200, "desc": "Full body. The whole neighborhood on one cover.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_gang.png"}},
			{"name": "Dead Last Racing", "price": 1600, "desc": "Full body. Sponsors, checkered flag, number 21.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_racing.png"}},
			{"name": "Regret Cola", "price": 1500, "desc": "Full body. Red, bubbles, and one big can.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_pigwa.png"}},
			{"name": "Probably Lamb", "price": 1400, "desc": "Full body. What's inside remains an open question.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_kebab.png"}},
			{"name": "Taxi", "price": 1300, "desc": "Full body. Takes the long way. Every time.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_taxi.png"}},
			{"name": "Free Candy", "price": 300, "desc": "Box only. Spray paint on bare metal. Parents calling the police in 3... 2...",
				"mods": {"=livery": "res://assets/textures/liveries/livery_free_candy.png"}},
			{"name": "Hot Rod", "price": 1500, "desc": "Full body. A hot rod classic, grille to tailgate.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_plomienie.png"}},
			{"name": "Shark Attack", "price": 2000, "desc": "Full body. A wartime bomber with a shark's mouth.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_rekin.png"}},
			{"name": "Couch City", "price": 1800, "desc": "Full body. Palm trees, high-rises, and the sun over the water.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_zachod.png"}},
			{"name": "M.I.L.F.", "price": 1200, "desc": "Full body. Man, I Lift Furniture. What did you think it meant?",
				"mods": {"=livery": "res://assets/textures/liveries/livery_graffiti.png"}},
			{"name": "Ambulance-ish", "price": 1600, "desc": "Full body. Cheaper than an ambulance, and you own the couch.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_pogotowie.png"}},
			{"name": "Classified Couch", "price": 1200, "desc": "Full body. Pixel camo. Count the hidden couches.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_moro.png"}},
			{"name": "Grandma Drift Club", "price": 2000, "desc": "Full body. Cherries, pastels, and a grandma as the pop idol.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_idolka.png"}},
			{"name": "Low Expectations", "price": 2600, "desc": "Full body. Plum, gold and roses, straight off a lowrider.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_lowrider.png"}},
			{"name": "Lost in Space", "price": 1800, "desc": "Full body. A rocket-powered couch between planets.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_kosmos.png"}},
			{"name": "The Great Wave", "price": 2400, "desc": "Full body. A woodblock print. Wave, foam, red sun.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_fala.png"}},
			{"name": "It Came Like That", "price": 900, "desc": "Sides and tailgate only. A courier trusted by everyone except its customers.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_spadlo.png"}},
			{"name": "Rust & Regret", "price": 700, "desc": "Full body. It looks like scrap, and it cost a lot to look like scrap.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_rdza.png"}},
			{"name": "Sticker Bomb", "price": 1700, "desc": "Full body. There's supposedly paint under there.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_naklejki.png"}},
			{"name": "Lone Hamster", "price": 1100, "desc": "Sides and tailgate only. Airbrushed like it's 1991.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_chomik.png"}},
			{"name": "Not Police", "price": 1900, "desc": "Full body. Everybody slows down, and then they read it.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_nie_policja.png"}},
			{"name": "Twin Stripes", "price": 500, "desc": "Subtle, your paint shows through. Two stripes over the hood and roof.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_pasy.png"}},
			{"name": "Seventies", "price": 600, "desc": "Subtle, your paint shows through. Four stripes in the colors of grandma's wallpaper.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_retro.png"}},
			{"name": "Two-Tone", "price": 700, "desc": "Subtle, your paint shows through. Black bottom and a thin gold line.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_dwukolor.png"}},
			{"name": "Discreet Removals", "price": 400, "desc": "Subtle, your paint shows through. A logo, a phone number, and nothing else.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_szyldzik.png"}},
			{"name": "Facets", "price": 650, "desc": "Subtle, your paint shows through. Geometric cuts in shades of your color.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_tonwton.png"}},
			{"name": "Fake Carbon", "price": 800, "desc": "Subtle, your paint shows through. Black weave with a red thread.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_karbon.png"}},
			{"name": "Pinstripes", "price": 750, "desc": "Subtle, your paint shows through. Fine lines, painted by hand.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_kreski.png"}},
			{"name": "Number 21", "price": 550, "desc": "Subtle, your paint shows through. A number and slanted stripes. No sponsors.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_bok.png"}},
			{"name": "Leopard", "price": 1300, "desc": "Full body. The background is your paint. Change the cab and box color, change the leopard.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_panterka.png"}},
			{"name": "Dirty Money", "price": 2500, "desc": "Full body. Banknotes from bumper to tailgate.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_dolary.png"}},
			{"name": "Laundered Money", "price": 2500, "desc": "Full body. Banknotes in your paint color. Freshly washed.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_dolary_lakier.png"}},
			{"name": "Mamma Mafia Pizza", "price": 1600, "desc": "Full body. Thirty minutes or it's your problem.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_pizza.png"}},
			{"name": "'Merica", "price": 3000, "desc": "Full body. An eagle, rifles, a burger, and fine print.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_ameryka.png"}},
			{"name": "High Roller", "price": 3000, "desc": "Full body. Gold couch, roulette and chips. The casino denies knowing you.",
				"mods": {"=livery": "res://assets/textures/liveries/livery_kasyno.png"}},
		],
	},
	{
		"id": "tint", "group": "paint", "name": "Windows", "tiered": false, "focus": 5.95,
		"levels": [
			{"name": "Stock", "price": 0, "desc": "So dirty you can't see in anyway. Factory privacy.", "mods": {}},
			{"name": "Light Tint", "price": 300, "desc": "A little privacy for picking your nose at red lights.",
				"mods": {"=tint": Color(0.25, 0.28, 0.32, 0.55)}},
			{"name": "Dark Tint", "price": 600, "desc": "Nobody will see what's in the passenger seat.",
				"mods": {"=tint": Color(0.1, 0.11, 0.13, 0.8)}},
			{"name": "Limo", "price": 1000, "desc": "Black as the boss's conscience. You can't see out either.",
				"mods": {"=tint": Color(0.03, 0.03, 0.04, 0.94)}},
			{"name": "Mirrored", "price": 1200, "desc": "Clients fix their hair in it before they pay.",
				"mods": {"=tint": Color(0.62, 0.64, 0.7, 0.8)}},
			{"name": "Gold Mirror", "price": 1600, "desc": "Like the dictator of a small country with a lot of oil.",
				"mods": {"=tint": Color(0.95, 0.66, 0.2, 1.0)}},
			{"name": "Purple", "price": 1200, "desc": "The world looks better through it. You look suspicious through it.",
				"mods": {"=tint": Color(0.42, 0.16, 0.62, 1.0)}},
			{"name": "Blood Red", "price": 1200, "desc": "Vampires move house too.",
				"mods": {"=tint": Color(0.6, 0.05, 0.06, 1.0)}},
		],
	},
	{
		"id": "lights", "group": "lights", "name": "Headlights", "tiered": false, "focus": 0.0,
		"levels": [
			{"name": "Stock", "price": 0, "desc": "Army surplus bulbs. They work when they feel like it.", "mods": {}},
			{"name": "White LED", "price": 400, "desc": "Bright as an interrogation.", "mods": {"=lights": Color(1.0, 0.97, 0.9)}},
			{"name": "Xenon", "price": 600, "desc": "Bluish. You're blinding people, but with class.", "mods": {"=lights": Color(0.7, 0.85, 1.0)}},
			{"name": "Yellow", "price": 400, "desc": "Like an old rally car. Fog is afraid of them.", "mods": {"=lights": Color(1.0, 0.82, 0.3)}},
			{"name": "Pink Neon", "price": 800, "desc": "Clients think somebody else entirely has arrived.", "mods": {"=lights": Color(1.0, 0.35, 0.8)}},
			{"name": "Green", "price": 800, "desc": "You look like a UFO. Or a dealer.", "mods": {"=lights": Color(0.4, 1.0, 0.45)}},
		],
	},
	{
		"id": "plate", "group": "lights", "name": "License Plate", "tiered": false, "focus": 0.0,
		"levels": [
			{"name": "White", "price": 0, "desc": "A normal plate. Legal, for now.", "mods": {}},
			{"name": "Yellow", "price": 200, "desc": "Says \"antique.\" So does the rest of your van.", "mods": {"=plate": 1}},
			{"name": "Black", "price": 300, "desc": "Diplomatic. Parking tickets just lose themselves.", "mods": {"=plate": 2}},
			{"name": "Cardboard", "price": 300, "desc": "In our signature shade of cardboard.", "mods": {"=plate": 3}},
			{"name": "Pink", "price": 300, "desc": "Controversial. Like everything about this company.", "mods": {"=plate": 4}},
		],
	},
	{
		"id": "horn", "group": "lights", "name": "Horn", "tiered": false, "focus": 0.3,
		"levels": [
			{"name": "Stock", "price": 0, "desc": "Squeaks like a tired duck. Press Q in the van.", "mods": {}},
			{"name": "Truck", "price": 700, "desc": "Everybody gets out of the way. Even the ones on the sidewalk.", "mods": {"=horn": "horn_truck"}},
			{"name": "Jingle", "price": 900, "desc": "The kind that gets you punched in a parking lot.", "mods": {"=horn": "horn_melody"}},
			{"name": "Clown", "price": 500, "desc": "Because the company's a circus anyway.", "mods": {"=horn": "horn_clown"}},
			{"name": "Angry Goose", "price": 600, "desc": "Nobody knows where it came from. Nobody asks.", "mods": {"=horn": "horn_goose"}},
		],
	},
	# --- Mechanika ---
	{
		"id": "tires", "group": "mech", "name": "Tires", "tiered": false, "focus": 5.5,
		"levels": [
			{"name": "Used Summer Tires", "price": 0, "desc": "They have tread. In photos from 2011.", "mods": {}},
			{"name": "Sport", "price": 1400, "desc": "They stick to the road like a mother-in-law to a family dinner.",
				"mods": {"=tire": 1, "*tire_grip": 1.28, "*high_speed_steer": 1.08}},
			{"name": "Off-Road", "price": 1600, "desc": "Curb? What curb? The cargo barely notices, but they hate asphalt.",
				"mods": {"=tire": 2, "*tire_grip": 1.12, "*cargo_damage_mult": 0.82, "+max_speed_kmh": -4.0}},
			{"name": "Whitewalls", "price": 700, "desc": "They grip just as badly, but with class.", "mods": {"=tire": 3}},
		],
	},
	{
		"id": "drive", "group": "mech", "name": "Drivetrain", "tiered": true, "focus": 5.6,
		"levels": [
			{"name": "Rear-Wheel Drive", "price": 0, "desc": "One wheel pulls, the other one watches.", "mods": {}},
			{"name": "Limited Slip", "price": 1800, "desc": "Both rear wheels are working. The union objects.",
				"mods": {"=drive": 1, "*engine_force_max": 1.05}},
			{"name": "4x4", "price": 4500, "desc": "Gets you out of any ditch you end up in. And you will.",
				"mods": {"=drive": 2, "*engine_force_max": 1.12, "*high_speed_steer": 1.06}},
		],
	},
	{
		"id": "nitro", "group": "mech", "name": "Nitro", "tiered": true, "focus": 5.6,
		"levels": [
			{"name": "None", "price": 0, "desc": "You drive within the laws of physics. Sad.", "mods": {}},
			{"name": "One Bottle", "price": 2500, "desc": "Hold sprint behind the wheel. Hold on to the furniture too.",
				"mods": {"=nitro": 1, "=nitro_force": 2600.0, "=nitro_time": 2.0}},
			{"name": "Two Bottles", "price": 4500, "desc": "The client asked for express. The client will get express.",
				"mods": {"=nitro": 2, "=nitro_force": 3400.0, "=nitro_time": 3.2}},
			{"name": "Three Bottles", "price": 7500, "desc": "Your insurer saw a picture and changed their number.",
				"mods": {"=nitro": 3, "=nitro_force": 4400.0, "=nitro_time": 4.5}},
		],
	},
	{
		"id": "height", "group": "mech", "name": "Ride Height", "tiered": false, "focus": 5.5,
		"levels": [
			{"name": "Stock", "price": 0, "desc": "As much as the factory gave it, minus what the rust took.", "mods": {}},
			{"name": "Slammed", "price": 1100, "desc": "Speed bumps are now your personal enemy. The corners, though...",
				"mods": {"=ride_height": -0.07, "*high_speed_steer": 1.14, "*cargo_damage_mult": 1.12}},
			{"name": "Lifted", "price": 1300, "desc": "You look down on everybody. Finally, with reason.",
				"mods": {"=ride_height": 0.12, "*high_speed_steer": 0.9, "*cargo_damage_mult": 0.88}},
		],
	},
	{
		"id": "tailgate", "group": "mech", "name": "Tailgate", "tiered": true, "focus": 3.93,
		"levels": [
			{"name": "String", "price": 0, "desc": "Lets go after a crash above 25 mph, and sometimes just because.", "mods": {}},
			{"name": "Gas Struts", "price": 700, "desc": "Twice as fast. Only lets go after a crash above 25 mph.", "mods": {"=door_time": 0.5, "=door_latch": 1}},
			{"name": "Hydraulic", "price": 1900, "desc": "Drops like a guillotine and always holds. Even upside down.", "mods": {"=door_time": 0.25, "=door_latch": 2}},
		],
	},
	{
		"id": "exhaust", "group": "mech", "name": "Exhaust", "tiered": false, "focus": 5.5,
		"levels": [
			{"name": "Rusty", "price": 0, "desc": "Held on by a clamp and prayer.", "mods": {}},
			{"name": "Side Pipes", "price": 1500, "desc": "Burns pedestrians' ankles. Sounds like a sin.",
				"mods": {"=exhaust": 1, "*engine_force_max": 1.05, "+engine_volume_db": 2.5}},
			{"name": "Stacks", "price": 2200, "desc": "For people who wanted a semi and got a van.",
				"mods": {"=exhaust": 2, "*engine_force_max": 1.08, "+engine_volume_db": 4.0}},
			{"name": "Jet Nozzles", "price": 3600, "desc": "Taken off something that never landed.", "focus": 3.93,
				"mods": {"=exhaust": 3, "*engine_force_max": 1.1, "+max_speed_kmh": 4.0, "+engine_volume_db": 3.0}},
		],
	},
	# --- Nadwozie ---
	{
		"id": "bumper", "group": "body", "name": "Front Bumper", "tiered": false, "focus": 0.0,
		"levels": [
			{"name": "Plastic", "price": 0, "desc": "Cracks if you look at it.", "mods": {}},
			{"name": "Chrome With Fangs", "price": 900, "desc": "Your grandfather would cry with joy. A cyclist would cry for other reasons.", "mods": {"=bumper": 1}},
			{"name": "Bull Bar", "price": 1700, "desc": "Takes the hits before the client's couch does.",
				"mods": {"=bumper": 2, "*cargo_damage_mult": 0.9, "*cargo_threshold_mult": 1.1}},
			{"name": "Battering Ram", "price": 3200, "desc": "Traffic is a state of mind. The spikes are decorative, Your Honor.",
				"mods": {"=bumper": 3, "*cargo_damage_mult": 0.8, "*cargo_threshold_mult": 1.25, "+max_speed_kmh": -3.0}},
		],
	},
	{
		"id": "grille", "group": "body", "name": "Grille", "tiered": false, "focus": 0.0,
		"levels": [
			{"name": "Classic", "price": 0, "desc": "Five slats and zero ambition.", "mods": {}},
			{"name": "Bared Teeth", "price": 700, "desc": "Smile number 14, \"where's our deposit.\"", "mods": {"=grille": 1}},
			{"name": "Sport Mesh", "price": 500, "desc": "Cools the engine and the ego.", "mods": {"=grille": 2}},
			{"name": "Gold Teeth", "price": 1500, "desc": "A rapper pawned them. He never came back.", "mods": {"=grille": 3}},
		],
	},
	{
		"id": "roof", "group": "body", "name": "Roof", "tiered": false, "focus": 5.9,
		"levels": [
			{"name": "Empty", "price": 0, "desc": "Strictly bird business.", "mods": {}},
			{"name": "Air Deflector", "price": 1300, "desc": "You can cheat the wind too. Actually faster on a straight.",
				"mods": {"=roof": 1, "*drag_coefficient": 0.55, "+max_speed_kmh": 5.0}},
			{"name": "Light Bar", "price": 900, "desc": "The neighbors wake up and think it's morning.", "mods": {"=roof": 2}},
			{"name": "Beacons", "price": 800, "desc": "They don't mean anything, but everybody pulls over. Well, almost.", "mods": {"=roof": 3}},
			{"name": "Couch", "price": 1200, "desc": "Company sign. No, it's not for sale. Okay, 400 bucks.",
				"mods": {"=roof": 4, "*drag_coefficient": 1.25}},
			{"name": "Duck", "price": 1500, "desc": "It looks right into your soul. It saw what you did to that piano.",
				"mods": {"=roof": 5, "*drag_coefficient": 1.15}},
		],
	},
	{
		"id": "skirt", "group": "body", "name": "Side Skirts", "tiered": false, "focus": 5.5,
		"levels": [
			{"name": "None", "price": 0, "desc": "You can see right up the skirt.", "mods": {}},
			{"name": "Sport", "price": 600, "desc": "They add 15 horsepower. When you tell the story.", "mods": {"=skirt": 1}},
			{"name": "War Plates", "price": 900, "desc": "The rivets are real, and so is the rust. Apocalypse welcome.", "mods": {"=skirt": 2}},
		],
	},
	{
		"id": "spoiler", "group": "body", "name": "Spoiler", "tiered": false, "focus": 3.93,
		"levels": [
			{"name": "None", "price": 0, "desc": "Dignity intact.", "mods": {}},
			{"name": "Wing", "price": 1800, "desc": "Dries laundry at 50 miles an hour. Pushes the rear down.",
				"mods": {"=spoiler": 1, "*high_speed_steer": 1.12, "*tire_grip": 1.05, "*drag_coefficient": 1.2}},
			{"name": "Lip", "price": 700, "desc": "Modest. Almost like a sane person did it.",
				"mods": {"=spoiler": 2, "*high_speed_steer": 1.04}},
		],
	},
	{
		"id": "bling", "group": "body", "name": "Ornaments", "tiered": false, "focus": 0.3,
		"levels": [
			{"name": "None", "price": 0, "desc": "Boring. The client will fall asleep.", "mods": {}},
			{"name": "Eyelashes", "price": 300, "desc": "It's winking at you. No strings attached.", "mods": {"=bling": 1}},
			{"name": "Bull Horns", "price": 800, "desc": "The bull did not consent.", "mods": {"=bling": 2}},
			{"name": "Gold Couch", "price": 1000, "desc": "A luxury hood ornament, but with armrests.", "mods": {"=bling": 3}},
			{"name": "Truck Jewels", "price": 400, "desc": "They swing off the back. The van's a boy, and it wants you to know.", "mods": {"=bling": 4}, "focus": 3.93},
			{"name": "Blower Through the Hood", "price": 1400, "desc": "It does nothing, but it does it loudly.",
				"mods": {"=bling": 5, "+engine_volume_db": 1.5}},
		],
	},
	# --- Koła, lakier, światła ---
	{
		"id": "rims", "group": "wheels", "name": "Rim Style", "tiered": false, "focus": 5.5,
		"levels": [
			{"name": "Steelies", "price": 0, "desc": "Eight holes. Like the budget.", "mods": {}},
			{"name": "Hubcaps", "price": 300, "desc": "You'll lose them at the first curb.", "mods": {"=rim": 1}},
			{"name": "Five-Spoke", "price": 800, "desc": "A classic from the back of a used car lot.", "mods": {"=rim": 2}},
			{"name": "Spokes", "price": 1000, "desc": "Ten of them, all in need of straightening.", "mods": {"=rim": 3}},
			{"name": "Off-Road", "price": 900, "desc": "For mud, gravel, and clients' lawns.", "mods": {"=rim": 4}},
			{"name": "Cross-Spoke", "price": 1200, "desc": "A muscle car in the body of a refrigerator.", "mods": {"=rim": 5}},
			{"name": "Lowrider", "price": 1800, "desc": "24 spokes in a deep dish. You could serve soup in it.", "mods": {"=rim": 6}},
		],
	},
	{
		"id": "finish", "group": "paint", "name": "Finish", "tiered": false, "focus": 5.9,
		"levels": [
			{"name": "Regular Paint", "price": 0, "desc": "Shiny until the first rain.", "mods": {}},
			{"name": "Metallic", "price": 800, "desc": "Tiny flecks of glitter. They'll be in your sandwiches too.", "mods": {"=finish": 1}},
			{"name": "Matte", "price": 900, "desc": "Looks expensive. Washing it is a tragedy.", "mods": {"=finish": 2}},
			{"name": "Pearl", "price": 1500, "desc": "Changes color depending on the angle. Like testimony.", "mods": {"=finish": 3}},
			{"name": "Chrome", "price": 3000, "desc": "Pilots keep reporting us to the tower.", "mods": {"=finish": 4}},
		],
	},
	{"id": "neon", "group": "lights", "name": "Neons", "tiered": false, "focus": 5.5, "levels": []},
]

## Podmenu warsztatu: [id, nazwa, opis, kąt kamery].
const GROUPS: Array = [
	["mech", "Mechanical", "Engine, nitro, drivetrain, tires. The stuff you feel behind the wheel.", 0.4],
	["body", "Body", "Bumpers, roofs, spoilers, and things your mother wouldn't approve of.", 5.9],
	["wheels", "Wheels", "Rim style and color. Tires are under Mechanical.", 5.5],
	["paint", "Paint and Livery", "Cab, box, finish, liveries and windows.", 5.9],
	["lights", "Lights and Toys", "Headlights, neons, plate and horn.", 0.3],
]

## Kolory neonów: [nazwa, kolor].
const NEON_COLORS: Array = [
	["Blue", Color(0.1, 0.35, 1.0)],
	["Pink", Color(1.0, 0.15, 0.7)],
	["Green", Color(0.15, 1.0, 0.25)],
	["Red", Color(1.0, 0.08, 0.05)],
	["Purple", Color(0.55, 0.15, 1.0)],
	["Amber", Color(1.0, 0.5, 0.05)],
]
const NEON_PRICE: int = 1000

## Kolory felg: [nazwa, kolor].
const RIM_COLORS: Array = [
	["Black", Color(0.08, 0.08, 0.09)],
	["Chrome", Color(0.9, 0.92, 0.95)],
	["Gold", Color(0.95, 0.72, 0.22)],
	["Red", Color(0.82, 0.1, 0.1)],
	["Orange", Color(0.96, 0.5, 0.1)],
	["Blue", Color(0.12, 0.35, 0.85)],
	["Green", Color(0.2, 0.7, 0.3)],
	["Pink", Color(0.95, 0.5, 0.7)],
]
const RIM_PRICE: int = 400

## 16 podstawowych kolorów lakieru: [nazwa, kolor].
const PAINT_COLORS: Array = [
	["White", Color(0.95, 0.95, 0.93)],
	["Silver", Color(0.72, 0.74, 0.77)],
	["Gray", Color(0.42, 0.43, 0.46)],
	["Black", Color(0.08, 0.08, 0.09)],
	["Red", Color(0.82, 0.1, 0.1)],
	["Maroon", Color(0.45, 0.06, 0.1)],
	["Orange", Color(0.96, 0.5, 0.1)],
	["Yellow", Color(0.98, 0.83, 0.15)],
	["Lime", Color(0.6, 0.86, 0.18)],
	["Green", Color(0.12, 0.55, 0.22)],
	["Turquoise", Color(0.1, 0.7, 0.68)],
	["Sky Blue", Color(0.4, 0.7, 0.95)],
	["Blue", Color(0.12, 0.35, 0.85)],
	["Navy", Color(0.08, 0.13, 0.36)],
	["Purple", Color(0.5, 0.22, 0.72)],
	["Pink", Color(0.95, 0.5, 0.7)],
]
const PAINT_PRICE: int = 300


static func _static_init() -> void:
	for c: Dictionary in CATEGORIES:
		if c["id"] == "neon":
			var neons: Array = c["levels"]
			neons.clear()
			neons.append({"name": "None", "price": 0, "desc": "It's dark under there, and something's dripping.", "mods": {}})
			for nc: Array in NEON_COLORS:
				neons.append({"name": nc[0], "price": NEON_PRICE, "desc": "2003 called. It said to keep glowing.",
						"mods": {"=neon": 1, "=neon_color": nc[1]}})
			continue
		if c["id"] == "wheels":
			var rims: Array = c["levels"]
			rims.clear()
			rims.append({"name": "Stock", "price": 0, "desc": "Salvaged steelies. The hubcaps were stolen in 2009.", "mods": {}})
			for rc: Array in RIM_COLORS:
				rims.append({"name": rc[0], "price": RIM_PRICE, "desc": "Rims in %s." % String(rc[0]).to_lower(),
						"mods": {"=rim_color": rc[1]}})
			continue
		if not String(c["id"]).begins_with("paint_"):
			continue
		var param: String = "=cab_color" if c["id"] == "paint_cab" else "=box_color"
		var part: String = "cab" if c["id"] == "paint_cab" else "box"
		var levels: Array = c["levels"]
		levels.clear()
		levels.append({"name": "Stock", "price": 0,
				"desc": "The way it came off the used car lot (%s %s)." % [part, "white" if part == "cab" else "green"], "mods": {}})
		for pc: Array in PAINT_COLORS:
			levels.append({"name": pc[0], "price": PAINT_PRICE,
					"desc": "%s, %s." % [part.capitalize(), String(pc[0]).to_lower()], "mods": {param: pc[1]}})


## Statystyki na paskach w warsztacie: [podpis, id dla stat_value, wartość przy pustym pasku, przy pełnym].
## Paski nie mają liczb, ale liczą się z prawdziwych osiągów (te same wzory co jazda w Van).
const STATS: Array = [
	["Top Speed", "speed", 50.0, 105.0],
	["Acceleration", "accel", 0.08, 0.42],
	["Braking", "brakes", 0.035, 0.105],
	["Cargo Safety", "protection", 0.5, 7.0],
	["Handling", "handling", 0.7, 1.8],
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
