class_name ItemCatalog
extends RefCounted
## Rodzaje rzeczy, które mogą stać w domach ze zleceń (sloty ItemSlot mają `kind`).
##
## Każdy rodzaj: nazwa w grze, modele do wylosowania (Kenney Furniture, w skali 1:2),
## masa [kg] i wartość [zł] (losowane z zakresu), wytrzymałość (100 = norma, mniej = łatwiej
## o szkody) i czy model jest symetryczny (obojętne, którym bokiem stoi - co 90°).
##
## NOWY RODZAJ: dopisz go tutaj ORAZ do listy @export_enum w item_slot.gd (ta sama nazwa).
## Model z przodem w stronę +Z (tak są zrobione meble Kenney: oparcie kanapy z tyłu, -Z).
##
## NOWY MODEL SPOZA KENNEY (folder nowe_assety): wrzuć .glb do nowe_assety/, dopisz go do
## EXTRA_MODELS (skala + ewentualnie własna nazwa/cena) i dodaj jego nazwę (bez .glb) do
## "models" rodzaju w KINDS - ale tylko rodzaju z modelami z nowe_assety (sekcja na dole).
## Nie mieszamy ich z meblami Kenney w jednym rodzaju: mają inne tekstury i wyglądają
## dziwnie obok siebie.

const FURNITURE: String = "res://assets/models/furniture/%s.glb"
const NEW_ASSETS: String = "res://nowe_assety/%s.glb"
## Meble do domów ze zleceń (tools/furniture/build.py): w metrach, przód +Z; w EXTRA_MODELS mają "dir": "meble".
const MISSION: String = "res://assets/models/meble/%s.glb"
## Skala mebli Kenney (są w skali ~1:2).
const MODEL_SCALE: float = 2.0

## Modele z folderu nowe_assety. Są znormalizowane do ~1 m (najdłuższy bok) i wyśrodkowane,
## więc każdy ma własną skalę - "scale" [x]. Opcjonalnie nadpisują pola rodzaju:
## "name", "mass", "value", "durability", "symmetric". Wymiary po skali w komentarzach [m].
const EXTRA_MODELS: Dictionary = {
	"sofa_brown": {"scale": 1.82},                                        # 1.73 x 0.86 x 0.82
	"office_chair": {"scale": 0.95},                                      # 0.67 x 0.90 x 0.58
	"desk_wooden": {"scale": 1.53},                                       # 1.47 x 0.66 x 0.75
	"tv_vintage": {"scale": 0.65, "name": "Stary telewizor",              # 0.53 x 0.62 x 0.46
			"mass": [12, 20], "value": [150, 600]},
	"computer_vintage_set": {"scale": 0.65, "name": "Stary komputer",     # 0.60 x 0.42 x 0.62
			"mass": [8, 12], "value": [150, 600], "durability": 30},
	"laptop_open": {"scale": 0.36, "name": "Laptop",                      # 0.34 x 0.21 x 0.32
			"mass": [2, 3], "value": [1000, 4000], "durability": 25},
	"radio_retro": {"scale": 0.45, "name": "Radio retro"},                # 0.40 x 0.43 x 0.15
	"glosnik_hifi": {"scale": 1.0, "dir": "meble", "name": "Kolumna hi-fi"},  # 0.31 x 0.52 x 0.33
	"coffee_machine": {"scale": 0.45, "name": "Ekspres do kawy"},                                    # 0.27 x 0.40 x 0.43
	"kitchen_blender": {"scale": 0.42, "name": "Blender",                 # 0.23 x 0.40 x 0.21
			"mass": [2, 4], "value": [100, 400]},
	"table_lamp": {"scale": 0.5, "name": "Lampka"},                                         # 0.47 x 0.35 x 0.21
	"plant_fern": {"scale": 0.5, "name": "Paproć"},                       # 0.48 x 0.41 x 0.43
	"plant_monstera": {"scale": 0.6, "name": "Monstera",                  # 0.51 x 0.57 x 0.51
			"mass": [8, 14], "value": [100, 300]},
	"plant_cactus": {"scale": 0.65, "name": "Kaktus"},                    # 0.45 x 0.62 x 0.32
	"plant_succulent": {"scale": 0.45, "name": "Sukulent",                # 0.29 x 0.43 x 0.30
			"mass": [1, 3], "value": [20, 60]},
	"trash_bin": {"scale": 0.65, "name": "Kosz na śmieci"},                                         # 0.47 x 0.62 x 0.40
	"box_taped": {"scale": 0.45, "name": "Karton"},                                         # 0.43 x 0.39 x 0.42
	"box_open": {"scale": 0.45, "name": "Otwarty karton",                 # 0.43 x 0.20 x 0.43
			"mass": [1, 4], "value": [20, 80]},
	"tote_yellow": {"scale": 0.45, "name": "Skrzynka",                    # 0.43 x 0.25 x 0.29
			"value": [40, 120]},
	"pizza_boxes": {"scale": 0.42},                                       # 0.40 x 0.19 x 0.38
	"bubble_wrap": {"scale": 0.65},                                       # 0.62 x 0.11 x 0.57
	"barrel_blue": {"scale": 0.95},                                       # 0.65 x 0.90 x 0.65
	"filing_cabinet": {"scale": 1.15},                                    # 0.59 x 1.09 x 0.98
	"fire_extinguisher": {"scale": 0.6},                                  # 0.39 x 0.57 x 0.20
	"water_cooler": {"scale": 1.2},                                       # 0.42 x 1.14 x 0.40
	"whiteboard_stand": {"scale": 1.6},                                   # 1.54 x 1.38 x 0.56
	"coffee_counter": {"scale": 1.0},                                     # 0.95 x 0.93 x 0.55
	"sink_pedestal": {"scale": 0.95},                                     # 0.60 x 0.90 x 0.52
	"toilet": {"scale": 0.85},                                            # 0.45 x 0.81 x 0.69
	"rug_rolled": {"scale": 1.5},                                         # 1.43 x 0.39 x 0.57
	"step_ladder": {"scale": 1.2},                                        # 1.07 x 1.14 x 0.62
	"storage_shelf": {"scale": 1.9},                                      # 1.58 x 1.80 x 0.80
	"tool_cart": {"scale": 1.0},                                          # 0.94 x 0.95 x 0.57
	"workbench": {"scale": 1.9},                                          # 1.80 x 1.50 x 1.03
	"pallet_wooden": {"scale": 1.25},                                     # 1.20 x 0.52 x 1.04
	"traffic_cone": {"scale": 0.75},                                      # 0.53 x 0.71 x 0.52
	# --- assets/models/meble (domy ze zleceń, tools/furniture/build.py) ---
	"sofa_pastelowa": {"scale": 0.95, "dir": "meble", "name": "Różowa kanapa"},  # 1.89 x 0.85 x 0.84
	"fotel_uszak": {"scale": 1.0, "dir": "meble", "name": "Fotel uszak"},    # 0.84 x 1.10 x 0.86
	"fotel_rozkladany": {"scale": 0.87, "dir": "meble", "name": "Fotel rozkładany"},  # 0.92 x 0.99 x 0.85
	"stolik_kawowy": {"scale": 1.0, "dir": "meble"},                         # 1.10 x 0.42 x 0.64
	"szafka_rtv_debowa": {"scale": 1.0, "dir": "meble"},                     # 1.60 x 0.49 x 0.45
	"telewizor_plaski": {"scale": 1.0, "dir": "meble"},                      # 1.24 x 0.82 x 0.27
	"regal_ksiazki": {"scale": 1.0, "dir": "meble"},                         # 0.94 x 1.93 x 0.33
	"witryna": {"scale": 1.0, "dir": "meble"},                               # 1.04 x 1.87 x 0.48
	"lampa_stojaca": {"scale": 1.0, "dir": "meble"},                         # 0.46 x 1.52 x 0.46
	"zegar_stojacy": {"scale": 1.0, "dir": "meble"},                         # 0.54 x 2.14 x 0.34
	"pianino": {"scale": 1.0, "dir": "meble"},                               # 1.52 x 1.24 x 0.63
	"akwarium": {"scale": 1.0, "dir": "meble"},                              # 0.84 x 0.54 x 0.40
	"lodowka_retro": {"scale": 1.0, "dir": "meble"},                         # 0.64 x 1.72 x 0.79
	"pralka_ladowana": {"scale": 1.0, "dir": "meble"},                       # 0.60 x 0.85 x 0.67
	"mikrofala_retro": {"scale": 1.0, "dir": "meble"},                       # 0.50 x 0.30 x 0.40
	"stol_jadalny": {"scale": 1.0, "dir": "meble"},                          # 1.60 x 0.76 x 0.86
	"krzeslo_drewniane": {"scale": 1.0, "dir": "meble"},                     # 0.43 x 0.90 x 0.49
	"lozko_malzenskie": {"scale": 1.0, "dir": "meble"},                      # 1.74 x 0.80 x 2.08
	"szafa_dwudrzwiowa": {"scale": 1.0, "dir": "meble"},                     # 1.30 x 2.05 x 0.66
	"komoda_szuflady": {"scale": 1.0, "dir": "meble"},                       # 1.06 x 0.87 x 0.49
	"szafka_nocna": {"scale": 1.0, "dir": "meble"},                          # 0.48 x 0.53 x 0.42
	"toaletka": {"scale": 1.0, "dir": "meble"},                              # 1.00 x 1.41 x 0.44
	"lustro_stojace": {"scale": 1.0, "dir": "meble"},                        # 0.66 x 1.68 x 0.46
	"gitara": {"scale": 1.0, "dir": "meble"},                                # 0.36 x 1.06 x 0.35
	"puchar": {"scale": 1.0, "dir": "meble"},                                # 0.26 x 0.36 x 0.18
	"hantle_stojak": {"scale": 1.0, "dir": "meble"},                         # 0.90 x 0.61 x 0.54
	"rower": {"scale": 1.0, "dir": "meble"},                                 # 0.58 x 0.99 x 1.66
	"maszyna_do_szycia": {"scale": 1.0, "dir": "meble"},                     # 0.51 x 0.40 x 0.25
	"manekin": {"scale": 1.0, "dir": "meble"},                               # 0.41 x 1.52 x 0.42
	"walizka": {"scale": 1.0, "dir": "meble"},                               # 0.69 x 0.51 x 0.22
	"skrzynia_wiano": {"scale": 1.0, "dir": "meble"},                        # 1.04 x 0.51 x 0.53
	"obraz_ona": {"scale": 1.0, "dir": "meble", "name": "Zdjęcie ślubne (panna młoda)"},  # 0.52 x 0.60 x 0.04
	"obraz_on": {"scale": 1.0, "dir": "meble", "name": "Zdjęcie ślubne (pan młody)"},  # 0.52 x 0.60 x 0.04
	"grill": {"scale": 1.0, "dir": "meble"},                                 # 0.65 x 1.01 x 0.57
	"pudlo_jej": {"scale": 1.0, "dir": "meble", "name": "Karton JEJ"},       # 0.48 x 0.36 x 0.36
	"pudlo_jego": {"scale": 1.0, "dir": "meble", "name": "Karton JEGO"},     # 0.48 x 0.36 x 0.36
	"gramofon": {"scale": 1.0, "dir": "meble"},                              # 0.46 x 0.45 x 0.46
	"wazon": {"scale": 1.0, "dir": "meble"},                                 # 0.30 x 0.45 x 0.25
	"gazety": {"scale": 1.0, "dir": "meble"},                                # 0.44 x 0.38 x 0.33
	"sloiki": {"scale": 1.0, "dir": "meble"},                                # 0.46 x 0.19 x 0.30
	"krasnal": {"scale": 1.0, "dir": "meble"},                               # 0.32 x 0.64 x 0.28
	"maszyna_do_pisania": {"scale": 1.0, "dir": "meble"},                    # 0.52 x 0.36 x 0.34
	"parasole": {"scale": 1.0, "dir": "meble"},                              # 0.32 x 0.84 x 0.27
	"sofa_modulowa": {"scale": 1.0, "dir": "meble"},  # 2.32 x 0.86 x 1.02
	"stolik_marmurowy": {"scale": 1.0, "dir": "meble"},  # 0.89 x 0.54 x 0.89
	"fotel_jajo": {"scale": 0.92, "dir": "meble"},  # 0.88 x 1.80 x 0.96
	"lampa_pierscieniowa": {"scale": 1.0, "dir": "meble"},  # 0.56 x 1.87 x 0.49
	"tlo_foto": {"scale": 1.0, "dir": "meble"},  # 2.01 x 2.09 x 0.81
	"neon_lajk": {"scale": 1.0, "dir": "meble"},  # 0.96 x 0.51 x 0.18
	"popiersie": {"scale": 1.0, "dir": "meble"},  # 0.38 x 1.31 x 0.38
	"stojak_ubran": {"scale": 1.0, "dir": "meble"},  # 1.25 x 1.58 x 0.50
	"lozko_glamour": {"scale": 1.0, "dir": "meble"},  # 1.82 x 0.80 x 2.15
	"toaletka_gwiazdy": {"scale": 1.0, "dir": "meble"},  # 1.22 x 1.50 x 0.49
	"ekspres_kawy": {"scale": 1.0, "dir": "meble"},  # 0.34 x 0.49 x 0.47
	"paczki_pr": {"scale": 1.0, "dir": "meble"},  # 0.57 x 0.57 x 0.43
	"lezak": {"scale": 1.0, "dir": "meble"},  # 0.76 x 0.85 x 1.54
	"flaming": {"scale": 1.0, "dir": "meble"},  # 1.28 x 1.17 x 1.59
	"parasol_plazowy": {"scale": 1.0, "dir": "meble"},  # 1.97 x 2.20 x 1.95
	"hoker_zloty": {"scale": 1.0, "dir": "meble"},  # 0.46 x 0.99 x 0.46
	"sofa_chesterfield": {"scale": 1.0, "dir": "meble"},  # 2.14 x 0.83 x 0.92
	"wanna_lwia": {"scale": 1.0, "dir": "meble"},  # 1.73 x 0.82 x 0.80
	"kredens": {"scale": 1.0, "dir": "meble"},  # 1.36 x 2.12 x 0.54
	"sekretarzyk": {"scale": 1.0, "dir": "meble"},  # 1.04 x 1.09 x 0.59
	"wiolonczela": {"scale": 1.0, "dir": "meble"},  # 0.47 x 1.37 x 0.44
	"automat": {"scale": 1.0, "dir": "meble"},
	"biurko_regulowane": {"scale": 1.0, "dir": "meble"},
	"pilkarzyki": {"scale": 1.0, "dir": "meble"},
	"pufa": {"scale": 1.0, "dir": "meble"},
	"serwer": {"scale": 1.0, "dir": "meble"},
	"drukarka": {"scale": 1.0, "dir": "meble"},
	"jednorozec": {"scale": 1.0, "dir": "meble"},
	"fotel_gracza": {"scale": 1.0, "dir": "meble"},
	"kosz_a": {"scale": 1.0, "dir": "meble"},
	"jamnik_balonowy": {"scale": 1.0, "dir": "meble"},
	"banan_na_tasmie": {"scale": 1.0, "dir": "meble"},
	"pisuar_zrodlo": {"scale": 1.0, "dir": "meble"},
	"mobil": {"scale": 1.0, "dir": "meble"},
	"szklany_lek": {"scale": 1.0, "dir": "meble"},
	"obraz_plamy": {"scale": 1.0, "dir": "meble"},
	"obraz_kratka": {"scale": 1.0, "dir": "meble"},
	"obraz_bialy": {"scale": 1.0, "dir": "meble"},
	"kanapa_usta": {"scale": 1.0, "dir": "meble"},
	"skrzynia_na_sztuke": {"scale": 1.0, "dir": "meble"},
	"kula_disco": {"scale": 1.0, "dir": "meble"},
	"szafa_grajaca": {"scale": 1.0, "dir": "meble"},
	"stol_bilardowy": {"scale": 1.0, "dir": "meble"},
	"beczka_piwa": {"scale": 1.0, "dir": "meble"},
	"hoker_barowy": {"scale": 1.0, "dir": "meble"},
	"konsola_dj": {"scale": 1.0, "dir": "meble"},
	"kolumna_klubowa": {"scale": 1.0, "dir": "meble"},
	"fliper": {"scale": 1.0, "dir": "meble"},
	"loza_vip": {"scale": 1.0, "dir": "meble"},
	"skrzynia_ciekaca": {"scale": 1.0, "dir": "meble"},
	"skrzynia_tykajaca": {"scale": 1.0, "dir": "meble"},
	"skrzynia_szczekajaca": {"scale": 1.0, "dir": "meble"},
	"skrzynia_cicha": {"scale": 1.0, "dir": "meble"},
	"chlodziarka_klodka": {"scale": 1.0, "dir": "meble"},
	"dywan_rulon": {"scale": 1.0, "dir": "meble"},
	"beczka_zupa": {"scale": 1.0, "dir": "meble"},
	"sejf_prezesa": {"scale": 1.0, "dir": "meble"},
	"biurko_prezesa": {"scale": 1.0, "dir": "meble"},
	"portret_prezesa": {"scale": 1.0, "dir": "meble"},
	"zloty_trybik": {"scale": 1.0, "dir": "meble"},
	"zegar_zakladowy": {"scale": 1.0, "dir": "meble"},
	"szafka_bhp": {"scale": 1.0, "dir": "meble"},
	"tokarka_stolowa": {"scale": 1.0, "dir": "meble"},
	"labedz_z_lodu": {"scale": 1.0, "dir": "meble"},
	"mamut_w_lodzie": {"scale": 1.0, "dir": "meble"},
	"tort_lodowy": {"scale": 1.0, "dir": "meble"},
	"skrzynka_ryb": {"scale": 1.0, "dir": "meble"},
	"wozek_szynek": {"scale": 1.0, "dir": "meble"},
	"wiadro_lodow": {"scale": 1.0, "dir": "meble"},
	"lodziarka": {"scale": 1.0, "dir": "meble"},
	"pingwin_roman": {"scale": 1.0, "dir": "meble"},
	"trumna_debowa": {"scale": 1.0, "dir": "meble"},
	"trumna_turbo": {"scale": 1.0, "dir": "meble"},
	"urna": {"scale": 1.0, "dir": "meble"},
	"wieniec": {"scale": 1.0, "dir": "meble"},
	"fisharmonia": {"scale": 1.0, "dir": "meble"},
	"katafalk": {"scale": 1.0, "dir": "meble"},
	"aniol_znudzony": {"scale": 1.0, "dir": "meble"},
	"kandelabr": {"scale": 1.0, "dir": "meble"},
	"nagrobek_wystawowy": {"scale": 1.0, "dir": "meble"},
	"hantel_60": {"scale": 1.0, "dir": "meble"},
	"sztanga": {"scale": 1.0, "dir": "meble"},
	"kettlebell": {"scale": 1.0, "dir": "meble"},
	"pilka_fitness": {"scale": 1.0, "dir": "meble"},
	"bieznia": {"scale": 1.0, "dir": "meble"},
	"lawka_do_wyciskania": {"scale": 1.0, "dir": "meble"},
	"rower_stacjonarny": {"scale": 1.0, "dir": "meble"},
	"waga_lekarska": {"scale": 1.0, "dir": "meble"},
	"worek_treningowy": {"scale": 1.0, "dir": "meble"},
	"odzywka": {"scale": 1.0, "dir": "meble"},
	"akwarium_duze": {"scale": 1.0, "dir": "meble"},
	"akwarium_kula": {"scale": 1.0, "dir": "meble"},
	"klatka_papuga": {"scale": 1.0, "dir": "meble"},
	"klatka_chomik": {"scale": 1.0, "dir": "meble"},
	"terrarium_waz": {"scale": 1.0, "dir": "meble"},
	"kanapa_dla_psa": {"scale": 1.0, "dir": "meble"},
	"buda_willa": {"scale": 0.88, "dir": "meble"},
	"drapak": {"scale": 1.0, "dir": "meble"},
	"karma_dla_psa": {"scale": 1.0, "dir": "meble"},
	"kanapa_nawiedzona": {"scale": 1.0, "dir": "meble"},
	"kufer_mimik": {"scale": 1.0, "dir": "meble"},
	"zbroja": {"scale": 1.0, "dir": "meble"},
	"lustro_duch": {"scale": 1.0, "dir": "meble"},
	"lalka_bujana": {"scale": 1.0, "dir": "meble"},
	"gargulec": {"scale": 1.0, "dir": "meble"},
	"kociolek": {"scale": 1.0, "dir": "meble"},
	"ksiega_zaklec": {"scale": 1.0, "dir": "meble"},
	"futon": {"scale": 1.0, "dir": "meble"},  # 1.57 x 0.88 x 0.86
	"pralkosuszarka": {"scale": 1.0, "dir": "meble"},  # 0.61 x 1.90 x 0.62
	"stolik_skladany": {"scale": 1.0, "dir": "meble"},  # 0.90 x 0.83 x 0.58
	"krzeslo_skladane": {"scale": 1.0, "dir": "meble"},  # 0.44 x 0.83 x 0.52
	"rower_skladany": {"scale": 1.0, "dir": "meble"},  # 0.56 x 0.97 x 1.31
	"monstera": {"scale": 1.0, "dir": "meble"},  # 1.02 x 1.32 x 1.02
	"fortepian": {"scale": 1.0, "dir": "meble"},  # 1.43 x 0.93 x 1.40
	"mebloscianka": {"scale": 0.94, "dir": "meble"},  # 2.01 x 1.94 x 0.42
	"wersalka": {"scale": 1.0, "dir": "meble"},  # 1.97 x 0.90 x 0.90
	"kwietnik": {"scale": 1.0, "dir": "meble"},  # 0.60 x 1.28 x 0.60
	"akordeon": {"scale": 1.0, "dir": "meble"},  # 0.52 x 0.44 x 0.34
	"frania": {"scale": 1.0, "dir": "meble"},  # 0.60 x 1.03 x 0.56
	"globus": {"scale": 1.0, "dir": "meble"},  # 0.68 x 0.92 x 0.68
}

const KINDS: Dictionary = {
	"kanapa": {"name": "Kanapa", "models": ["loungeSofa", "loungeDesignSofa"],
			"mass": [35, 50], "value": [400, 900], "durability": 120},
	"kanapa_dluga": {"name": "Kanapa z szezlongiem", "models": ["loungeSofaLong"],
			"mass": [45, 60], "value": [700, 1300], "durability": 120},
	"naroznik": {"name": "Narożnik", "models": ["loungeSofaCorner", "loungeDesignSofaCorner"],
			"mass": [55, 75], "value": [900, 1600], "durability": 120},
	"fotel": {"name": "Fotel", "models": ["loungeChair", "loungeDesignChair", "loungeChairRelax"],
			"mass": [12, 20], "value": [200, 450], "durability": 100},
	"krzeslo": {"name": "Krzesło", "models": ["chair", "chairCushion", "chairModernCushion", "chairModernFrameCushion", "chairRounded"],
			"mass": [4, 7], "value": [40, 120], "durability": 100},
	"krzeslo_biurowe": {"name": "Krzesło biurowe", "models": ["chairDesk"],
			"mass": [9, 13], "value": [150, 400], "durability": 90},
	"hoker": {"name": "Hoker", "models": ["stoolBar", "stoolBarSquare"],
			"mass": [4, 6], "value": [60, 140], "durability": 100},
	"stol": {"name": "Stół", "models": ["table", "tableCloth", "tableCross", "tableCrossCloth", "tableGlass"],
			"mass": [18, 30], "value": [250, 600], "durability": 100},
	"stol_okragly": {"name": "Okrągły stół", "models": ["tableRound"],
			"mass": [15, 22], "value": [200, 450], "durability": 100, "symmetric": true},
	"stolik_kawowy": {"name": "Stolik kawowy", "models": ["tableCoffee", "tableCoffeeGlass", "tableCoffeeSquare", "tableCoffeeGlassSquare"],
			"mass": [8, 14], "value": [100, 300], "durability": 90, "symmetric": true},
	"komoda": {"name": "Komoda", "models": ["sideTable", "sideTableDrawers"],
			"mass": [15, 22], "value": [180, 400], "durability": 100},
	"szafka_nocna": {"name": "Szafka nocna", "models": ["cabinetBed", "cabinetBedDrawer", "cabinetBedDrawerTable"],
			"mass": [5, 9], "value": [60, 180], "durability": 100},
	"szafka_rtv": {"name": "Szafka RTV", "models": ["cabinetTelevision", "cabinetTelevisionDoors"],
			"mass": [16, 24], "value": [180, 400], "durability": 100},
	"telewizor": {"name": "Telewizor", "models": ["televisionModern", "televisionVintage"],
			"mass": [8, 15], "value": [400, 1800], "durability": 28},
	"regal": {"name": "Regał", "models": ["bookcaseClosed", "bookcaseClosedDoors", "bookcaseOpen"],
			"mass": [22, 32], "value": [150, 400], "durability": 100},
	"regal_szeroki": {"name": "Szeroki regał", "models": ["bookcaseClosedWide"],
			"mass": [35, 45], "value": [250, 550], "durability": 100},
	"regal_niski": {"name": "Niski regał", "models": ["bookcaseOpenLow"],
			"mass": [10, 15], "value": [80, 200], "durability": 100},
	"lozko": {"name": "Łóżko", "models": ["bedDouble"],
			"mass": [40, 55], "value": [500, 1200], "durability": 120},
	"lozko_pojedyncze": {"name": "Łóżko pojedyncze", "models": ["bedSingle"],
			"mass": [25, 35], "value": [300, 650], "durability": 120},
	"lozko_pietrowe": {"name": "Łóżko piętrowe", "models": ["bedBunk"],
			"mass": [45, 60], "value": [500, 900], "durability": 110},
	"biurko": {"name": "Biurko", "models": ["desk"],
			"mass": [18, 26], "value": [250, 600], "durability": 100},
	"biurko_narozne": {"name": "Biurko narożne", "models": ["deskCorner"],
			"mass": [28, 38], "value": [400, 800], "durability": 100},
	"lodowka": {"name": "Lodówka", "models": ["kitchenFridge", "kitchenFridgeLarge"],
			"mass": [55, 80], "value": [700, 2200], "durability": 80},
	"lodowka_mala": {"name": "Mała lodówka", "models": ["kitchenFridgeSmall"],
			"mass": [30, 40], "value": [400, 800], "durability": 80},
	"pralka": {"name": "Pralka", "models": ["washer", "dryer"],
			"mass": [60, 75], "value": [800, 1800], "durability": 80},
	"lampa": {"name": "Lampa", "models": ["lampRoundFloor", "lampSquareFloor"],
			"mass": [3, 6], "value": [80, 250], "durability": 40, "symmetric": true},
	"lampka": {"name": "Lampka", "models": ["lampRoundTable", "lampSquareTable"],
			"mass": [1, 3], "value": [40, 150], "durability": 30, "symmetric": true},
	"roslina": {"name": "Roślina", "models": ["pottedPlant"],
			"mass": [5, 10], "value": [50, 200], "durability": 45, "symmetric": true},
	"glosnik": {"name": "Głośnik", "models": ["speaker"],
			"mass": [8, 14], "value": [300, 900], "durability": 70},
	"monitor": {"name": "Monitor", "models": ["computerScreen"],
			"mass": [4, 7], "value": [300, 1000], "durability": 25},
	"radio": {"name": "Radio", "models": ["radio", "speakerSmall"],
			"mass": [2, 5], "value": [100, 400], "durability": 50},
	"mikrofalowka": {"name": "Mikrofalówka", "models": ["kitchenMicrowave"],
			"mass": [10, 14], "value": [200, 500], "durability": 60},
	"ekspres": {"name": "Ekspres do kawy", "models": ["kitchenCoffeeMachine"],
			"mass": [6, 9], "value": [300, 1500], "durability": 50},
	"wieszak": {"name": "Wieszak", "models": ["coatRackStanding"],
			"mass": [4, 7], "value": [60, 180], "durability": 90, "symmetric": true},
	"lawka": {"name": "Ławka", "models": ["bench", "benchCushion"],
			"mass": [10, 16], "value": [100, 250], "durability": 100},
	"kosz": {"name": "Kosz na śmieci", "models": ["trashcan"],
			"mass": [2, 4], "value": [20, 60], "durability": 100},
	"karton": {"name": "Karton", "models": ["cardboardBoxClosed"],
			"mass": [4, 9], "value": [50, 150], "durability": 90, "symmetric": true},
	# --- Rodzaje tylko z modelami z nowe_assety ---
	# Osobno od mebli Kenney: inne tekstury, więc nie mieszają się w jednym slocie.
	# Do mieszkań dobiera się je ręcznie (rodzaj slotu).
	"kanapa_brazowa": {"name": "Brązowa kanapa", "models": ["sofa_brown"],
			"mass": [35, 50], "value": [400, 900], "durability": 120},
	"fotel_biurowy": {"name": "Fotel biurowy", "models": ["office_chair"],
			"mass": [9, 13], "value": [150, 400], "durability": 90},
	"biurko_drewniane": {"name": "Drewniane biurko", "models": ["desk_wooden"],
			"mass": [18, 26], "value": [250, 600], "durability": 100},
	"telewizor_stary": {"name": "Stary telewizor", "models": ["tv_vintage"],
			"mass": [12, 20], "value": [150, 600], "durability": 40},
	"komputer": {"name": "Komputer", "models": ["computer_vintage_set", "laptop_open"],
			"mass": [4, 7], "value": [300, 1000], "durability": 40},
	"sprzet_audio": {"name": "Sprzęt audio", "models": ["radio_retro", "glosnik_hifi"],
			"mass": [2, 5], "value": [100, 400], "durability": 50},
	"agd_kuchenne": {"name": "Sprzęt kuchenny", "models": ["coffee_machine", "kitchen_blender"],
			"mass": [6, 9], "value": [300, 1500], "durability": 50},
	"lampka_biurkowa": {"name": "Lampka biurkowa", "models": ["table_lamp"],
			"mass": [1, 3], "value": [40, 150], "durability": 30, "symmetric": true},
	"roslina_doniczkowa": {"name": "Roślina doniczkowa", "models": ["plant_fern", "plant_monstera", "plant_cactus", "plant_succulent"],
			"mass": [5, 10], "value": [50, 200], "durability": 45, "symmetric": true},
	"kosz_duzy": {"name": "Kosz na śmieci", "models": ["trash_bin"],
			"mass": [2, 4], "value": [20, 60], "durability": 100},
	"pudlo": {"name": "Pudło", "models": ["box_taped", "box_open", "tote_yellow"],
			"mass": [4, 9], "value": [50, 150], "durability": 90, "symmetric": true},
	"szafka_kuchenna": {"name": "Szafka kuchenna", "models": ["coffee_counter"],
			"mass": [30, 45], "value": [300, 700], "durability": 100},
	"umywalka": {"name": "Umywalka", "models": ["sink_pedestal"],
			"mass": [15, 25], "value": [150, 400], "durability": 30},
	"toaleta": {"name": "Sedes", "models": ["toilet"],
			"mass": [20, 30], "value": [200, 500], "durability": 30},
	"szafka_na_dokumenty": {"name": "Szafka na dokumenty", "models": ["filing_cabinet"],
			"mass": [25, 40], "value": [150, 400], "durability": 110},
	"dystrybutor_wody": {"name": "Dystrybutor wody", "models": ["water_cooler"],
			"mass": [15, 25], "value": [200, 500], "durability": 60},
	"tablica": {"name": "Tablica", "models": ["whiteboard_stand"],
			"mass": [8, 14], "value": [100, 300], "durability": 90},
	"gasnica": {"name": "Gaśnica", "models": ["fire_extinguisher"],
			"mass": [6, 9], "value": [80, 200], "durability": 220},
	"dywan": {"name": "Zwinięty dywan", "models": ["rug_rolled"],
			"mass": [8, 15], "value": [100, 500], "durability": 400},
	"drabina": {"name": "Drabina", "models": ["step_ladder"],
			"mass": [5, 9], "value": [80, 250], "durability": 200},
	"regal_metalowy": {"name": "Regał metalowy", "models": ["storage_shelf"],
			"mass": [20, 30], "value": [100, 300], "durability": 160},
	"wozek_narzedziowy": {"name": "Wózek narzędziowy", "models": ["tool_cart"],
			"mass": [35, 60], "value": [400, 1200], "durability": 130},
	"stol_warsztatowy": {"name": "Stół warsztatowy", "models": ["workbench"],
			"mass": [40, 70], "value": [300, 800], "durability": 130},
	"beczka": {"name": "Beczka", "models": ["barrel_blue"],
			"mass": [15, 30], "value": [50, 150], "durability": 200, "symmetric": true},
	"paleta": {"name": "Paleta", "models": ["pallet_wooden"],
			"mass": [20, 25], "value": [20, 60], "durability": 250},
	"pacholek": {"name": "Pachołek", "models": ["traffic_cone"],
			"mass": [2, 4], "value": [20, 50], "durability": 400, "symmetric": true},
	"folia": {"name": "Folia bąbelkowa", "models": ["bubble_wrap"],
			"mass": [1, 2], "value": [10, 30], "durability": 500},
	"pizza": {"name": "Pudełka po pizzy", "models": ["pizza_boxes"],
			"mass": [1, 2], "value": [5, 15], "durability": 250},
	# --- Domy ze zleceń (PLAN_ZLECEN.md): własne meble, bez Kenney ---
	"m_kanapa": {"name": "Kanapa", "models": ["sofa_pastelowa", "sofa_brown"],
			"mass": [40, 55], "value": [900, 1900], "durability": 120},
	"m_fotel": {"name": "Fotel", "models": ["fotel_uszak", "fotel_rozkladany"],
			"mass": [22, 38], "value": [450, 1200], "durability": 110},
	"m_stolik_kawowy": {"name": "Stolik kawowy", "models": ["stolik_kawowy"],
			"mass": [12, 18], "value": [200, 500], "durability": 100, "symmetric": true},
	"m_szafka_rtv": {"name": "Szafka RTV", "models": ["szafka_rtv_debowa"],
			"mass": [24, 34], "value": [400, 800], "durability": 100},
	"m_telewizor": {"name": "Telewizor 65 cali", "models": ["telewizor_plaski"],
			"mass": [20, 26], "value": [2200, 4500], "durability": 20},
	"m_regal": {"name": "Regał z książkami", "models": ["regal_ksiazki"],
			"mass": [45, 65], "value": [300, 700], "durability": 110},
	"m_witryna": {"name": "Witryna z porcelaną", "models": ["witryna"],
			"mass": [60, 80], "value": [900, 2200], "durability": 20},
	"m_lampa": {"name": "Lampa stojąca", "models": ["lampa_stojaca"],
			"mass": [4, 7], "value": [150, 400], "durability": 45, "symmetric": true},
	"m_zegar": {"name": "Zegar po dziadku", "models": ["zegar_stojacy"],
			"mass": [40, 55], "value": [1500, 4000], "durability": 35},
	"m_pianino": {"name": "Pianino", "models": ["pianino"],
			"mass": [170, 210], "value": [3000, 8000], "durability": 70},
	"m_akwarium": {"name": "Akwarium z rybkami", "models": ["akwarium"],
			"mass": [70, 95], "value": [500, 1200], "durability": 12},
	"m_lodowka": {"name": "Lodówka retro", "models": ["lodowka_retro"],
			"mass": [65, 85], "value": [1200, 2800], "durability": 80},
	"m_pralka": {"name": "Pralka", "models": ["pralka_ladowana"],
			"mass": [62, 75], "value": [900, 1900], "durability": 80},
	"m_mikrofalowka": {"name": "Mikrofalówka", "models": ["mikrofala_retro"],
			"mass": [11, 15], "value": [200, 450], "durability": 60},
	"m_stol": {"name": "Stół jadalny", "models": ["stol_jadalny"],
			"mass": [32, 44], "value": [500, 1200], "durability": 100},
	"m_krzeslo": {"name": "Krzesło", "models": ["krzeslo_drewniane"],
			"mass": [5, 7], "value": [80, 200], "durability": 100},
	"m_lozko": {"name": "Łóżko małżeńskie", "models": ["lozko_malzenskie"],
			"mass": [65, 90], "value": [900, 2200], "durability": 120},
	"m_szafa": {"name": "Szafa z lustrem", "models": ["szafa_dwudrzwiowa"],
			"mass": [75, 100], "value": [700, 1500], "durability": 55},
	"m_komoda": {"name": "Komoda", "models": ["komoda_szuflady"],
			"mass": [32, 45], "value": [350, 800], "durability": 100},
	"m_szafka_nocna": {"name": "Szafka nocna", "models": ["szafka_nocna"],
			"mass": [9, 13], "value": [120, 300], "durability": 100},
	"m_toaletka": {"name": "Toaletka z lustrem", "models": ["toaletka"],
			"mass": [22, 30], "value": [400, 1000], "durability": 28},
	"m_lustro": {"name": "Lustro stojące", "models": ["lustro_stojace"],
			"mass": [12, 18], "value": [250, 600], "durability": 12},
	"m_gitara": {"name": "Gitara", "models": ["gitara"],
			"mass": [3, 5], "value": [400, 2500], "durability": 35},
	"m_puchar": {"name": "Puchar mistrza osiedla", "models": ["puchar"],
			"mass": [1, 3], "value": [50, 150], "durability": 140},
	"m_hantle": {"name": "Stojak z hantlami", "models": ["hantle_stojak"],
			"mass": [90, 130], "value": [400, 900], "durability": 200},
	"m_rower": {"name": "Rower", "models": ["rower"],
			"mass": [13, 17], "value": [500, 1800], "durability": 90},
	"m_maszyna": {"name": "Maszyna do szycia", "models": ["maszyna_do_szycia"],
			"mass": [11, 15], "value": [300, 900], "durability": 80},
	"m_manekin": {"name": "Manekin krawiecki", "models": ["manekin"],
			"mass": [6, 9], "value": [150, 400], "durability": 90},
	"m_walizka": {"name": "Walizka", "models": ["walizka"],
			"mass": [10, 22], "value": [100, 300], "durability": 180},
	"m_skrzynia": {"name": "Skrzynia z wianem", "models": ["skrzynia_wiano"],
			"mass": [35, 55], "value": [400, 1100], "durability": 130},
	"m_obraz": {"name": "Pół zdjęcia ślubnego", "models": ["obraz_ona", "obraz_on"],
			"mass": [2, 4], "value": [10, 60], "durability": 25},
	"m_grill": {"name": "Grill", "models": ["grill"],
			"mass": [11, 15], "value": [250, 700], "durability": 100, "symmetric": true},
	"m_pudlo": {"name": "Podpisany karton", "models": ["pudlo_jej", "pudlo_jego"],
			"mass": [6, 14], "value": [80, 250], "durability": 90},
	"m_gramofon": {"name": "Gramofon", "models": ["gramofon"],
			"mass": [7, 10], "value": [400, 1300], "durability": 35},
	"m_wazon": {"name": "Wazon od teściów", "models": ["wazon"],
			"mass": [3, 5], "value": [200, 900], "durability": 10, "symmetric": true},
	"m_gazety": {"name": "Sterta gazet", "models": ["gazety"],
			"mass": [9, 14], "value": [10, 30], "durability": 500},
	"m_sloiki": {"name": "Skrzynka przetworów", "models": ["sloiki"],
			"mass": [10, 14], "value": [60, 180], "durability": 12},
	"m_krasnal": {"name": "Krasnal Zdzisiu", "models": ["krasnal"],
			"mass": [6, 9], "value": [60, 250], "durability": 22},
	"m_maszyna_pisania": {"name": "Maszyna do pisania", "models": ["maszyna_do_pisania"],
			"mass": [9, 13], "value": [200, 700], "durability": 140},
	"m_parasole": {"name": "Stojak z parasolami", "models": ["parasole"],
			"mass": [4, 6], "value": [50, 150], "durability": 180, "symmetric": true},
	"m_sofa_biala": {"name": "Biała sofa", "models": ["sofa_modulowa"],
			"mass": [50, 65], "value": [3500, 8000], "durability": 110},
	"m_stolik_marmur": {"name": "Marmurowy stolik", "models": ["stolik_marmurowy"],
			"mass": [38, 55], "value": [1200, 3200], "durability": 40, "symmetric": true},
	"m_fotel_jajo": {"name": "Wiszący fotel", "models": ["fotel_jajo"],
			"mass": [24, 32], "value": [900, 2200], "durability": 70},
	"m_lampa_ring": {"name": "Lampa pierścieniowa", "models": ["lampa_pierscieniowa"],
			"mass": [4, 6], "value": [300, 900], "durability": 25},
	"m_tlo": {"name": "Tło do zdjęć", "models": ["tlo_foto"],
			"mass": [9, 13], "value": [250, 700], "durability": 40},
	"m_neon": {"name": "Neon LIKE", "models": ["neon_lajk"],
			"mass": [5, 8], "value": [600, 1600], "durability": 12},
	"m_popiersie": {"name": "Popiersie w okularach", "models": ["popiersie"],
			"mass": [45, 60], "value": [1500, 5000], "durability": 14},
	"m_ubrania": {"name": "Wieszak z ubraniami", "models": ["stojak_ubran"],
			"mass": [18, 28], "value": [1500, 4000], "durability": 300},
	"m_lozko_glamour": {"name": "Pikowane łóżko", "models": ["lozko_glamour"],
			"mass": [70, 95], "value": [2500, 6000], "durability": 90},
	"m_toaletka_led": {"name": "Toaletka z żarówkami", "models": ["toaletka_gwiazdy"],
			"mass": [32, 42], "value": [1200, 3000], "durability": 25},
	"m_ekspres": {"name": "Różowy ekspres", "models": ["ekspres_kawy"],
			"mass": [10, 15], "value": [1800, 4500], "durability": 45},
	"m_paczki": {"name": "Paczki od marek", "models": ["paczki_pr"],
			"mass": [6, 12], "value": [400, 1800], "durability": 60},
	"m_lezak": {"name": "Leżak", "models": ["lezak"],
			"mass": [14, 20], "value": [400, 1100], "durability": 130, "waterproof": true},
	"m_flaming": {"own_spot": true, "name": "Dmuchany flaming", "models": ["flaming"],
			"mass": [2, 4], "value": [80, 250], "durability": 220, "waterproof": true},
	"m_parasol": {"name": "Parasol ogrodowy", "models": ["parasol_plazowy"],
			"mass": [22, 30], "value": [300, 800], "durability": 90, "symmetric": true, "waterproof": true},
	"m_hoker": {"name": "Złoty hoker", "models": ["hoker_zloty"],
			"mass": [6, 9], "value": [350, 900], "durability": 80},
	"m_chesterfield": {"name": "Kanapa po pradziadku", "models": ["sofa_chesterfield"],
			"mass": [75, 95], "value": [2500, 6000], "durability": 130},
	"m_wanna": {"name": "Wanna na lwich łapach", "models": ["wanna_lwia"],
			"mass": [110, 140], "value": [1800, 4500], "durability": 160, "waterproof": true},
	"m_kredens": {"name": "Kredens z porcelaną", "models": ["kredens"],
			"mass": [90, 115], "value": [1600, 4200], "durability": 25},
	"m_sekretarzyk": {"name": "Sekretarzyk", "models": ["sekretarzyk"],
			"mass": [48, 62], "value": [1400, 3600], "durability": 80},
	"m_wiolonczela": {"name": "Wiolonczela", "models": ["wiolonczela"],
			"mass": [5, 8], "value": [3000, 9000], "durability": 22},
	"m_fortepian": {"name": "Fortepian po cioci", "models": ["fortepian"],
			"mass": [230, 270], "value": [9000, 26000], "durability": 45},
	"m_mebloscianka": {"name": "Meblościanka na wysoki połysk", "models": ["mebloscianka"],
			"mass": [95, 120], "value": [400, 1100], "durability": 65},
	"m_wersalka": {"name": "Wersalka", "models": ["wersalka"],
			"mass": [55, 72], "value": [250, 800], "durability": 120},
	"m_kwietnik": {"name": "Kwietnik z paprotką", "models": ["kwietnik"],
			"mass": [7, 11], "value": [80, 260], "durability": 20},
	"m_akordeon": {"name": "Akordeon wujka Zenka", "models": ["akordeon"],
			"mass": [9, 12], "value": [900, 3200], "durability": 35},
	"m_frania": {"name": "Pralka Frania", "models": ["frania"],
			"mass": [28, 36], "value": [150, 700], "durability": 160, "waterproof": true},
	"m_automat": {"name": "Automat z przekąskami", "models": ["automat"],
			"mass": [150, 185], "value": [3500, 8500], "durability": 70},
	"m_biurko_regulowane": {"name": "Biurko z silnikiem i monitorem", "models": ["biurko_regulowane"],
			"mass": [38, 52], "value": [1400, 3800], "durability": 60, "no_top": true},
	"m_pilkarzyki": {"name": "Stół do piłkarzyków", "models": ["pilkarzyki"],
			"mass": [48, 66], "value": [900, 2800], "durability": 90},
	"m_pufa": {"name": "Worek do siedzenia", "models": ["pufa"],
			"mass": [5, 8], "value": [150, 500], "durability": 600},
	"m_serwer": {"name": "Szafa serwerowa", "models": ["serwer"],
			"mass": [80, 115], "value": [6000, 18000], "durability": 45},
	"m_drukarka": {"name": "Kombajn z zacięciem papieru", "models": ["drukarka"],
			"mass": [62, 85], "value": [1800, 5200], "durability": 80},
	"m_jednorozec": {"name": "Jednorożec firmowy", "models": ["jednorozec"],
			"mass": [16, 24], "value": [700, 3200], "durability": 35},
	"m_fotel_gracza": {"name": "Fotel dyrektora do spraw gier", "models": ["fotel_gracza"],
			"mass": [17, 23], "value": [500, 1900], "durability": 110},
	"m_smietnik": {"name": "Bez tytułu (kosz)", "models": ["kosz_a"],
			"mass": [38, 46], "value": [6000, 14000], "durability": 25, "signature": true,
			"decoy": {"mass": 3.0, "value": 10, "durability": 300.0}},
	"m_jamnik": {"name": "Balonowy jamnik", "models": ["jamnik_balonowy"],
			"mass": [34, 48], "value": [5000, 12000], "durability": 35},
	"m_banan": {"name": "Banan na taśmie", "models": ["banan_na_tasmie"],
			"mass": [12, 18], "value": [3000, 9000], "durability": 12},
	"m_pisuar": {"name": "Źródło, hydraulik", "models": ["pisuar_zrodlo"],
			"mass": [45, 62], "value": [4000, 10000], "durability": 20},
	"m_mobil": {"name": "Ruchoma rzeźba", "models": ["mobil"],
			"mass": [9, 14], "value": [3000, 8000], "durability": 18},
	"m_szklo": {"name": "Szklana instalacja", "models": ["szklany_lek"],
			"mass": [26, 36], "value": [5000, 13000], "durability": 10},
	"m_obraz_xxl": {"name": "Płótno XXL", "models": ["obraz_plamy", "obraz_kratka", "obraz_bialy"],
			"mass": [14, 20], "value": [3000, 11000], "durability": 30},
	"m_kanapa_usta": {"name": "Kanapa usta", "models": ["kanapa_usta"],
			"mass": [42, 56], "value": [2500, 6500], "durability": 110},
	"m_skrzynia_sztuki": {"name": "Skrzynia na sztukę", "models": ["skrzynia_na_sztuke"],
			"mass": [35, 60], "value": [600, 2400], "durability": 90},
	"m_kula_disco": {"name": "Kula dyskotekowa", "models": ["kula_disco"],
			"mass": [14, 20], "value": [900, 3200], "durability": 10, "signature": true},
	"m_szafa_grajaca": {"name": "Szafa grająca", "models": ["szafa_grajaca"],
			"mass": [95, 130], "value": [3500, 9000], "durability": 55},
	"m_bilard": {"name": "Stół bilardowy", "models": ["stol_bilardowy"],
			"mass": [170, 220], "value": [2800, 7500], "durability": 120},
	"m_beczka": {"name": "Beczka piwa", "models": ["beczka_piwa"],
			"mass": [30, 60], "value": [250, 700], "durability": 200, "waterproof": true},
	"m_hoker_barowy": {"name": "Stołek barowy", "models": ["hoker_barowy"],
			"mass": [8, 12], "value": [120, 420], "durability": 150},
	"m_konsola_dj": {"name": "Konsola didżeja", "models": ["konsola_dj"],
			"mass": [55, 75], "value": [4000, 9500], "durability": 40},
	"m_kolumna": {"name": "Kolumna klubowa", "models": ["kolumna_klubowa"],
			"mass": [48, 70], "value": [1500, 4200], "durability": 110},
	"m_fliper": {"name": "Fliper Turbo Kanapa", "models": ["fliper"],
			"mass": [85, 115], "value": [3000, 8000], "durability": 50},
	"m_loza": {"name": "Loża VIP", "models": ["loza_vip"],
			"mass": [55, 75], "value": [1500, 4500], "durability": 100},
	"m_skrzynia_cieknie": {"name": "Skrzynia (nie cieknie)", "models": ["skrzynia_ciekaca"],
			"mass": [45, 70], "value": [1500, 5200], "durability": 60, "signature": true, "quirk": "leak"},
	"m_skrzynia_tyka": {"name": "Skrzynia (nie tyka)", "models": ["skrzynia_tykajaca"],
			"mass": [35, 55], "value": [2200, 7000], "durability": 25, "signature": true, "quirk": "tick"},
	"m_skrzynia_szczeka": {"name": "Skrzynia (nie szczeka)", "models": ["skrzynia_szczekajaca"],
			"mass": [40, 60], "value": [900, 3800], "durability": 70, "signature": true, "quirk": "bark"},
	"m_skrzynia_cicha": {"name": "Długa skrzynia", "models": ["skrzynia_cicha"],
			"mass": [85, 120], "value": [3000, 9000], "durability": 90},
	"m_chlodziarka": {"name": "Chłodziarka z kłódką", "models": ["chlodziarka_klodka"],
			"mass": [60, 90], "value": [800, 6000], "durability": 80},
	"m_dywan_rulon": {"name": "Dywan (tylko dywan)", "models": ["dywan_rulon"],
			"mass": [70, 95], "value": [300, 2600], "durability": 450},
	"m_beczka_zupy": {"name": "Beczka zupy", "models": ["beczka_zupa"],
			"mass": [80, 115], "value": [400, 2400], "durability": 180, "quirk": "leak", "waterproof": true},
	"m_sejf": {"name": "Sejf prezesa", "models": ["sejf_prezesa"],
			"mass": [140, 190], "value": [6000, 16000], "durability": 700, "wheels": true, "signature": true},
	"m_biurko_prezesa": {"name": "Biurko prezesa", "models": ["biurko_prezesa"],
			"mass": [85, 115], "value": [2500, 7000], "durability": 130},
	"m_portret": {"name": "Portret prezesa", "models": ["portret_prezesa"],
			"mass": [12, 18], "value": [300, 3500], "durability": 45},
	"m_trybik": {"name": "Złoty Trybik 1974", "models": ["zloty_trybik"],
			"mass": [6, 11], "value": [400, 2200], "durability": 60},
	"m_zegar_zakladowy": {"name": "Zegar na karty", "models": ["zegar_zakladowy"],
			"mass": [22, 34], "value": [500, 1800], "durability": 70},
	"m_szafka_bhp": {"name": "Szafka BHP", "models": ["szafka_bhp"],
			"mass": [38, 52], "value": [120, 480], "durability": 200},
	"m_tokarka": {"name": "Tokarka stołowa", "models": ["tokarka_stolowa"],
			"mass": [75, 100], "value": [1800, 5200], "durability": 260},
	"m_labedz": {"name": "Łabędź z lodu", "models": ["labedz_z_lodu"],
			"mass": [38, 52], "value": [2600, 7200], "durability": 12, "signature": true, "quirk": "thaw", "waterproof": true},
	"m_mamut": {"name": "Mamut w bryle lodu", "models": ["mamut_w_lodzie"],
			"mass": [110, 145], "value": [4500, 12000], "durability": 70, "signature": true, "quirk": "thaw", "waterproof": true},
	"m_tort_lodowy": {"name": "Tort lodowy na wesele", "models": ["tort_lodowy"],
			"mass": [14, 20], "value": [700, 2600], "durability": 15, "quirk": "thaw"},
	"m_ryby": {"name": "Skrzynka ryb na lodzie", "models": ["skrzynka_ryb"],
			"mass": [24, 34], "value": [400, 1500], "durability": 80, "quirk": "thaw", "waterproof": true},
	"m_szynki": {"name": "Wózek z szynkami", "models": ["wozek_szynek"],
			"mass": [60, 85], "value": [900, 3200], "durability": 150, "quirk": "thaw", "wheels": true},
	"m_wiadro_lodow": {"name": "Wiadro lodów pistacjowych", "models": ["wiadro_lodow"],
			"mass": [9, 14], "value": [200, 900], "durability": 90, "quirk": "thaw"},
	"m_zamrazarka_lody": {"name": "Lodziarka sklepowa", "models": ["lodziarka"],
			"mass": [62, 85], "value": [900, 3400], "durability": 90},
	"m_pingwin": {"name": "Pingwin Roman", "models": ["pingwin_roman"],
			"mass": [18, 28], "value": [350, 2200], "durability": 55},
	"m_trumna": {"name": "Trumna (pusta, chyba)", "models": ["trumna_debowa", "trumna_turbo"],
			"mass": [62, 84], "value": [3500, 12000], "durability": 90, "signature": true, "quirk": "coffin"},
	"m_urna": {"name": "Urna (to nie kawa)", "models": ["urna"],
			"mass": [5, 9], "value": [600, 3200], "durability": 16},
	"m_wieniec": {"name": "Wieniec na sztaludze", "models": ["wieniec"],
			"mass": [9, 14], "value": [250, 900], "durability": 60},
	"m_fisharmonia": {"name": "Fisharmonia", "models": ["fisharmonia"],
			"mass": [88, 118], "value": [2500, 7500], "durability": 65},
	"m_katafalk": {"name": "Katafalk na kółkach", "models": ["katafalk"],
			"mass": [48, 66], "value": [900, 2600], "durability": 160, "wheels": true},
	"m_aniol": {"name": "Znudzony anioł", "models": ["aniol_znudzony"],
			"mass": [95, 130], "value": [1800, 6500], "durability": 70},
	"m_kandelabr": {"name": "Kandelabr", "models": ["kandelabr"],
			"mass": [14, 22], "value": [500, 2200], "durability": 55},
	"m_nagrobek": {"name": "Nagrobek wystawowy", "models": ["nagrobek_wystawowy"],
			"mass": [80, 115], "value": [900, 3200], "durability": 200},
	"m_hantel": {"name": "Hantel 60 kg", "models": ["hantel_60"],
			"mass": [45, 68], "value": [250, 900], "durability": 900, "signature": true, "roller": true},
	"m_sztanga": {"name": "Sztanga z talerzami", "models": ["sztanga"],
			"mass": [88, 125], "value": [1200, 3600], "durability": 900, "signature": true, "roller": true},
	"m_kettlebell": {"name": "Zły kettlebell", "models": ["kettlebell"],
			"mass": [48, 75], "value": [300, 1100], "durability": 900, "signature": true},
	"m_pilka": {"name": "Piłka fitness", "models": ["pilka_fitness"],
			"mass": [2, 4], "value": [60, 220], "durability": 400, "roller": true},
	"m_bieznia": {"name": "Bieżnia", "models": ["bieznia"],
			"mass": [72, 98], "value": [2500, 8000], "durability": 90},
	"m_lawka_sztanga": {"name": "Ławka do wyciskania", "models": ["lawka_do_wyciskania"],
			"mass": [82, 112], "value": [1100, 3400], "durability": 300},
	"m_rower_st": {"name": "Rower stacjonarny", "models": ["rower_stacjonarny"],
			"mass": [34, 48], "value": [700, 2600], "durability": 110},
	"m_waga": {"name": "Waga, która kłamie", "models": ["waga_lekarska"],
			"mass": [26, 38], "value": [350, 1400], "durability": 80},
	"m_worek": {"name": "Worek z kierownikiem", "models": ["worek_treningowy"],
			"mass": [55, 75], "value": [400, 1500], "durability": 450},
	"m_odzywka": {"name": "Białko 10 kg (beton)", "models": ["odzywka"],
			"mass": [10, 13], "value": [120, 480], "durability": 250},
	"m_akwarium_xl": {"name": "Akwarium z zamkiem", "models": ["akwarium_duze"],
			"mass": [78, 104], "value": [1800, 5600], "durability": 15, "signature": true, "quirk": "spill", "waterproof": true},
	"m_kula": {"name": "Kula ze złotą rybką", "models": ["akwarium_kula"],
			"mass": [9, 13], "value": [250, 900], "durability": 12, "signature": true, "quirk": "spill", "waterproof": true},
	"m_papuga": {"name": "Papuga Henryk", "models": ["klatka_papuga"],
			"mass": [10, 15], "value": [1500, 5200], "durability": 60, "signature": true, "quirk": "cage"},
	"m_chomik": {"name": "Chomik Mietek", "models": ["klatka_chomik"],
			"mass": [7, 11], "value": [200, 850], "durability": 60, "signature": true, "quirk": "cage"},
	"m_waz": {"name": "Wąż Zygmunt", "models": ["terrarium_waz"],
			"mass": [30, 42], "value": [1400, 4800], "durability": 45, "signature": true, "quirk": "cage"},
	"m_kanapa_psa": {"name": "Kanapa dla psa", "models": ["kanapa_dla_psa"],
			"mass": [12, 18], "value": [600, 2600], "durability": 250},
	"m_buda": {"name": "Buda willowa", "models": ["buda_willa"],
			"mass": [34, 48], "value": [500, 2200], "durability": 130},
	"m_drapak": {"name": "Drapak z kotem", "models": ["drapak"],
			"mass": [20, 29], "value": [400, 1700], "durability": 90},
	"m_karma": {"name": "Karma 15 kg", "models": ["karma_dla_psa"],
			"mass": [15, 16], "value": [80, 260], "durability": 350},
	"m_kanapa_duch": {"name": "Kanapa, która ziewa", "models": ["kanapa_nawiedzona"],
			"mass": [58, 78], "value": [2200, 7200], "durability": 90, "signature": true},
	"m_mimik": {"name": "Kufer z zębami", "models": ["kufer_mimik"],
			"mass": [32, 46], "value": [900, 3600], "durability": 120, "signature": true},
	"m_zbroja": {"name": "Zbroja z zegarkiem", "models": ["zbroja"],
			"mass": [44, 62], "value": [2600, 8600], "durability": 140, "signature": true},
	"m_lustro_duch": {"name": "Lustro z lokatorem", "models": ["lustro_duch"],
			"mass": [24, 34], "value": [1300, 4600], "durability": 14},
	"m_lalka": {"name": "Lalka na bujaku", "models": ["lalka_bujana"],
			"mass": [9, 14], "value": [500, 2300], "durability": 60},
	"m_gargulec": {"name": "Gargulec domowy", "models": ["gargulec"],
			"mass": [58, 82], "value": [900, 3400], "durability": 260},
	"m_kociolek": {"name": "Kociołek z ogórkową", "models": ["kociolek"],
			"mass": [28, 40], "value": [400, 1700], "durability": 200},
	"m_ksiega": {"name": "Księga zaklęć", "models": ["ksiega_zaklec"],
			"mass": [17, 25], "value": [1500, 5600], "durability": 180},
	"m_futon": {"name": "Futon na stelażu", "models": ["futon"],
			"mass": [32, 44], "value": [400, 1200], "durability": 140},
	"m_pralkosuszarka": {"name": "Wieża pralka + suszarka", "models": ["pralkosuszarka"],
			"mass": [92, 116], "value": [2800, 6000], "durability": 100},
	"m_stolik_skladany": {"name": "Składany stolik", "models": ["stolik_skladany"],
			"mass": [7, 11], "value": [120, 380], "durability": 90},
	"m_krzeslo_skladane": {"name": "Składane krzesło", "models": ["krzeslo_skladane"],
			"mass": [4, 6], "value": [60, 180], "durability": 110},
	"m_rower_skladany": {"name": "Składak", "models": ["rower_skladany"],
			"mass": [12, 15], "value": [500, 1900], "durability": 90, "waterproof": true},
	"m_monstera": {"name": "Monstera", "models": ["monstera"],
			"mass": [9, 15], "value": [150, 700], "durability": 25},
	"m_globus": {"name": "Globus podłogowy", "models": ["globus"],
			"mass": [9, 14], "value": [500, 1600], "durability": 40},
}

## Rodziny: rzecz jednego rodzaju może w nowym domu stanąć na miejscu innego z tej samej rodziny
## (biała sofa influencerki tam, gdzie teściowa miała kanapę). Rodzaj bez rodziny pasuje tylko do siebie.
const FAMILY: Dictionary = {
	"m_smietnik": "ozdoba", "m_jamnik": "ozdoba", "m_pisuar": "ozdoba", "m_mobil": "lampa_m", "m_szklo": "ozdoba",
	"m_obraz_xxl": "obraz", "m_obraz": "obraz", "m_kanapa_usta": "sofa", "m_skrzynia_sztuki": "paki",
	"m_kula_disco": "lampa_m", "m_szafa_grajaca": "instrument", "m_konsola_dj": "biurko_m", "m_kolumna": "glosnik_m", "sprzet_audio": "glosnik_m",
	"m_bilard": "gry", "m_pilkarzyki": "gry", "m_fliper": "gry", "m_hoker_barowy": "siedzisko", "m_loza": "sofa",
	"m_skrzynia_cieknie": "paki", "m_skrzynia_tyka": "paki", "m_skrzynia_szczeka": "paki", "m_skrzynia_cicha": "paki", "m_beczka": "beczka", "m_beczka_zupy": "beczka",
	"m_sejf": "sejf", "m_biurko_prezesa": "biurko_m", "m_portret": "obraz", "m_trybik": "ozdoba", "m_szafka_bhp": "komoda_m",
	"m_pingwin": "ozdoba", "m_tort_lodowy": "ozdoba", "m_wiadro_lodow": "ozdoba",
	"m_urna": "ozdoba", "m_wieniec": "ozdoba", "m_fisharmonia": "instrument", "m_aniol": "ozdoba", "m_kandelabr": "lampa_m", "m_nagrobek": "ozdoba", "m_pilka": "ozdoba", "m_odzywka": "ozdoba", "m_kanapa_psa": "ozdoba", "m_karma": "ozdoba", "m_kanapa_duch": "sofa", "m_biurko_regulowane": "biurko_m", "m_pufa": "fotel", "m_fotel_gracza": "fotel", "m_jednorozec": "ozdoba",
	"m_futon": "sofa", "m_pralkosuszarka": "pranie", "m_pralka": "pranie", "m_frania": "pranie", "m_stolik_skladany": "stolik",
	"m_krzeslo_skladane": "siedzisko", "m_rower_skladany": "rower", "m_rower": "rower",
	"m_monstera": "zielen", "roslina_doniczkowa": "zielen", "m_kwietnik": "zielen",
	"m_chesterfield": "sofa", "m_kredens": "szklo", "m_witryna": "szklo", "m_sekretarzyk": "biurko_m", "biurko_drewniane": "biurko_m",
	"m_globus": "ozdoba", "m_wiolonczela": "instrument", "m_akordeon": "instrument", "m_wersalka": "sofa", "m_gitara": "instrument", "m_kanapa": "sofa", "m_sofa_biala": "sofa", "m_stolik_kawowy": "stolik", "m_stolik_marmur": "stolik",
	"m_lozko": "lozko", "m_lozko_glamour": "lozko", "m_toaletka": "toaletka", "m_toaletka_led": "toaletka",
	"m_fotel": "fotel", "m_fotel_jajo": "fotel", "m_lampa": "lampa_m", "m_lampa_ring": "lampa_m",
	"m_krzeslo": "siedzisko", "m_hoker": "siedzisko", "m_szafa": "ubrania", "m_ubrania": "ubrania",
	"m_mikrofalowka": "blat", "m_ekspres": "blat", "m_zegar": "ozdoba", "m_popiersie": "ozdoba",
	"m_paczki": "paki", "m_gazety": "paki", "m_pudlo": "paki", "pudlo": "paki", "m_sloiki": "paki",
	"m_maszyna": "drobiazg", "m_neon": "drobiazg", "m_akwarium": "drobiazg",
}

## Karton ze szkłem: tyle kartonów (średnio) - cenniejszy, delikatny, z napisem.
const FRAGILE_BOX_CHANCE: float = 0.25

static var _aabb_cache: Dictionary = {}


static func has_kind(kind: String) -> bool:
	return KINDS.has(kind)


static func kind_name(kind: String) -> String:
	return String((KINDS.get(kind, {}) as Dictionary).get("name", kind))


static func family(kind: String) -> String:
	return FAMILY.get(kind, kind)


## Cecha rodzaju: "wheels" (na kółkach), "signature" (o tę rzecz chodzi w zleceniu - zawsze jedzie).
static func flag(kind: String, key: String) -> bool:
	return bool(KINDS.get(kind, {}).get(key, false))


## Dziwactwo rodzaju (ItemQuirk): "leak", "tick", "bark", "thaw", "coffin" albo pusty napis.
static func quirk(kind: String) -> String:
	var own: String = String(KINDS.get(kind, {}).get("quirk", ""))
	return own if own != "" else String(LIVELY.get(kind, ""))


## Zwykłe rzeczy, które w drodze żyją własnym życiem: instrumenty grają na wybojach, szafy gubią ubrania.
const LIVELY: Dictionary = {
	"m_pianino": "piano", "m_fortepian": "piano", "m_gitara": "strings", "m_wiolonczela": "strings", "m_akordeon": "squeeze",
	"m_zegar": "gong", "m_szafa": "clothes", "m_komoda": "clothes", "m_ubrania": "clothes", "komoda": "clothes",
}


## Szkło, lustra, ekrany, porcelana i lód: brzęczą przy uderzeniu (Grabbable.glass).
const GLASS: PackedStringArray = ["telewizor", "telewizor_stary", "monitor", "lampa", "lampka", "lampka_biurkowa", "umywalka", "toaleta",
	"m_telewizor", "m_witryna", "m_kredens", "m_akwarium", "m_akwarium_xl", "m_kula", "m_szafa", "m_toaletka", "m_toaletka_led",
	"m_lustro", "m_lustro_duch", "m_wazon", "m_sloiki", "m_krasnal", "m_kwietnik", "m_popiersie", "m_lampa_ring", "m_neon", "m_szklo",
	"m_kula_disco", "m_pisuar", "m_urna", "m_labedz", "m_zegar"]


static func is_glass(kind: String) -> bool:
	return kind in GLASS


static func is_waterproof(kind: String) -> bool:
	return bool(KINDS.get(kind, {}).get("waterproof", false))


## Modele, które mogą stanąć w slocie danego rodzaju (`only` - zawężenie ze slotu).
static func models_for(kind: String, only: PackedStringArray = PackedStringArray()) -> Array[String]:
	var out: Array[String] = []
	var all: Array = (KINDS.get(kind, {}) as Dictionary).get("models", [])
	for m: String in all:
		if only.is_empty() or m in only:
			out.append(m)
	if out.is_empty():
		for m: String in only:  # slot może wskazać model spoza listy rodzaju
			if ResourceLoader.exists(model_path(m)):
				out.append(m)
	return out


static func is_symmetric(model_name: String) -> bool:
	var extra: Dictionary = EXTRA_MODELS.get(model_name, {})
	if extra.has("symmetric"):
		return bool(extra["symmetric"])
	for kind: String in KINDS:
		var k: Dictionary = KINDS[kind]
		if model_name in (k["models"] as Array):
			return bool(k.get("symmetric", false))
	return false


static func model_path(model_name: String) -> String:
	if EXTRA_MODELS.has(model_name):
		if (EXTRA_MODELS[model_name] as Dictionary).has("dir"):
			return MISSION % model_name
		return NEW_ASSETS % model_name
	return FURNITURE % model_name


## Skala, w jakiej model stoi w grze (Kenney 2.0, nowe_assety - każdy swoja).
static func model_scale(model_name: String) -> float:
	var extra: Dictionary = EXTRA_MODELS.get(model_name, {})
	return float(extra.get("scale", MODEL_SCALE))


## Obrys modelu w skali gry, w układzie modelu.
static func model_aabb(model_name: String) -> AABB:
	if _aabb_cache.has(model_name):
		return _aabb_cache[model_name]
	var box := AABB()
	if ResourceLoader.exists(model_path(model_name)):
		var model: Node3D = (load(model_path(model_name)) as PackedScene).instantiate()
		box = mesh_bounds(model, model)
		model.free()
		var s: float = model_scale(model_name)
		box = AABB(box.position * s, box.size * s)
	_aabb_cache[model_name] = box
	return box


static func model_size(model_name: String) -> Vector3:
	return model_aabb(model_name).size


## Obrys wszystkich siatek pod `root` w układzie `relative_to`.
static func mesh_bounds(root: Node, relative_to: Node) -> AABB:
	var box := AABB()
	var first: bool = true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var t := Transform3D.IDENTITY
		var p: Node = mi
		while p != relative_to and p is Node3D:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		var b: AABB = t * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Losuje konkretną rzecz rodzaju `kind` (model, masa, wartość...). Zwraca słownik pola
## przedmiotu w zleceniu (bez węzła i slotów - te dokłada JobBoard).
static func roll_item(kind: String, rng: RandomNumberGenerator, only: PackedStringArray = PackedStringArray()) -> Dictionary:
	var k: Dictionary = KINDS.get(kind, {})
	var models: Array[String] = models_for(kind, only)
	if models.is_empty():
		return {}
	var model: String = models[rng.randi_range(0, models.size() - 1)]
	var extra: Dictionary = EXTRA_MODELS.get(model, {})  # model może mieć własne pola
	var mass_r: Array = extra.get("mass", k.get("mass", [10, 10]))
	var value_r: Array = extra.get("value", k.get("value", [100, 100]))
	var item: Dictionary = {
		"kind": kind,
		"model": model,
		"name": String(extra.get("name", k.get("name", kind))),
		"mass": snappedf(rng.randf_range(float(mass_r[0]), float(mass_r[1])), 0.5),
		"value": roundi(rng.randf_range(float(value_r[0]), float(value_r[1])) / 10.0) * 10,
		"durability": float(extra.get("durability", k.get("durability", 100))),
		"label": "",
	}
	# Szkło tylko w zwykłych (zamkniętych) kartonach - nie w skrzynce ani otwartym.
	if (kind == "karton" or model == "box_taped") and rng.randf() < FRAGILE_BOX_CHANCE:
		item["name"] = "Karton (szkło)"
		item["value"] = roundi(rng.randf_range(200.0, 400.0) / 10.0) * 10
		item["durability"] = 15.0
		item["label"] = "GLASS"
	return item
