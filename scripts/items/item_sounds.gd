class_name ItemSounds
extends Node3D
## Dźwięki uderzeń przedmiotów. Każdy model należy do rodziny brzmień (MODELS): z czego jest i co w nim lata
## (talerze w kredensie, struny pianina, bile w stole bilardowym). Rodzina ma 3 nagrania w assets/audio/uderzenia
## (tools/audio/impact_sounds.py), wyrównane do jednej głośności.
##
## Siłę uderzenia mierzy host (Grabbable._thud) i rozsyła, więc każdy słyszy to samo uderzenie u siebie.
## Lekkie stuknięcie jest cichsze i trochę wyższe, ciężka rzecz niższa i głośniejsza od lekkiej z tej samej rodziny.
##
## NOWY PRZEDMIOT: dopisz nazwę modelu (bez .glb) do rodziny. Bez wpisu dźwięk dobiera guess() z wagi i rozmiaru,
## a test tools/preview/impact_check.tscn wypisze brak.

const DIR: String = "res://assets/audio/uderzenia/%s_%d.wav"
const TAKES: int = 3
const VOICES: int = 14                 ## tyle uderzeń naraz; dalsze zabierają głos najstarszemu
const MIN_DV: float = 0.9              ## [m/s] lżejsze dotknięcie jest bezgłośne
const FULL_DV: float = 7.0             ## od tylu gra najgłośniej
const QUIET_DB: float = -23.0
const LOUD_DB: float = -1.0
const FAR: float = 34.0                ## [m] dalej nie słychać

## rodzina -> [typowa waga w kg (dla niej nagranie gra bez zmiany wysokości), poprawka głośności dB, modele]
const FAMILIES: Dictionary = {
	# miękkie
	"sofa": [55.0, 0.0, ["loungeSofa", "loungeDesignSofa", "loungeSofaLong", "loungeSofaCorner", "loungeDesignSofaCorner", "brownCouch",
			"sofa_brown", "sofa_pastelowa", "sofa_modulowa", "sofa_chesterfield", "kanapa_usta", "kanapa_nawiedzona", "wersalka",
			"futon", "loza_vip", "przebranie_kanapy"]],
	"armchair": [20.0, -1.0, ["loungeChair", "loungeDesignChair", "loungeChairRelax", "loungeSofaOttoman", "fotel_uszak", "fotel_rozkladany",
			"kanapa_dla_psa", "hoker_zloty", "hoker_barowy"]],
	"bed": [60.0, 0.0, ["bedDouble", "bedSingle", "bedBunk", "lozko_malzenskie", "lozko_glamour"]],
	"beanbag": [7.0, -3.0, ["pufa", "torba_lupy"]],
	"heavy_bag": [40.0, 0.0, ["worek_treningowy", "karma_dla_psa", "suchy_lod", "pingwin_roman"]],
	"rug": [25.0, -1.0, ["rug_rolled", "dywan_rulon"]],
	"cloth": [0.5, -5.0, ["lup_teddy", "bear", "rekawice", "rekawiczki", "kominiarka", "pasy_transportowe", "papier_rolka", "pillow",
			"pillowBlue", "pillowBlueLong", "pillowLong"]],
	"clothes_rack": [22.0, -1.0, ["stojak_ubran", "coatRackStanding", "suszarka"]],
	"bubble_wrap": [1.5, -5.0, ["bubble_wrap", "folia_babelkowa"]],
	# papier i karton
	"box": [7.0, -1.0, ["cardboardBoxClosed", "box_taped", "pudlo_jej", "pudlo_jego", "paczki_pr", "box_kitchen", "box_bedroom",
			"box_wardrobe", "box_arrows", "box_small", "box_kuba", "box_bathroom", "box_bananas", "box_mystery", "box_basement", "box_gift",
			"box_painting"]],
	"box_light": [1.5, -4.0, ["cardboardBoxOpen", "box_open", "pizza_boxes", "paczki"]],
	"box_glass": [7.0, 0.0, ["box_fragile", "box_tv"]],
	"books": [45.0, 0.0, ["regal_ksiazki", "bookcaseClosed", "bookcaseClosedDoors", "bookcaseClosedWide", "bookcaseOpen"]],
	"book": [3.0, -3.0, ["lup_album", "book_stack", "books", "box_books"]],
	"papers": [11.0, -2.0, ["gazety"]],
	"cash": [0.25, -8.0, ["lup_cash", "lup_envelope", "falszywe_banknoty"]],
	# drewno
	"wood_big": [60.0, 0.0, ["mebloscianka", "buda_willa", "buda", "biurko_prezesa"]],
	"wood_drawers": [25.0, 0.0, ["sideTable", "sideTableDrawers", "cabinetBed", "cabinetBedDrawer", "cabinetBedDrawerTable", "cabinetTelevision",
			"cabinetTelevisionDoors", "bookcaseOpenLow", "komoda_szuflady", "szafka_nocna", "szafka_rtv_debowa", "coffee_counter", "sekretarzyk"]],
	"wood_table": [25.0, 0.0, ["table", "tableCloth", "tableCross", "tableCrossCloth", "tableRound", "tableCoffee", "tableCoffeeSquare", "desk",
			"deskCorner", "bench", "benchCushion", "benchCushionLow", "desk_wooden", "stolik_kawowy", "stol_jadalny", "biurko_regulowane",
			"lawka_a", "lawka_c", "ksiega_zaklec", "stol_piknikowy", "stol_ogrodowy", "stol_okragly", "potykacz_a", "potykacz_b"]],
	"wood_chair": [6.0, -1.0, ["chair", "chairCushion", "chairModernCushion", "chairModernFrameCushion", "chairRounded", "stoolBar", "stoolBarSquare",
			"krzeslo_drewniane", "lalka_bujana", "krzeslo_a", "bowling_pin", "przepychacz", "wieniec", "lezak"]],
	"wood_crate": [55.0, 0.0, ["skrzynia_na_sztuke", "skrzynia_ciekaca", "skrzynia_tykajaca", "skrzynia_szczekajaca", "skrzynia_cicha",
			"skrzynia_wiano", "beben_kablowy", "kompostownik", "piaskownica"]],
	"pallet": [22.0, 0.0, ["pallet_wooden", "deska_na_kolkach"]],
	"coffin": [72.0, 0.0, ["trumna_debowa", "trumna_turbo"]],
	"frame": [8.0, -2.0, ["obraz_ona", "obraz_on", "obraz_plamy", "obraz_kratka", "obraz_bialy", "portret_prezesa", "tlo_foto", "banan_na_tasmie",
			"whiteboard_stand"]],
	"cat_tree": [24.0, -1.0, ["drapak"]],
	"wicker": [25.0, 0.0, ["fotel_jajo"]],
	"pool_table": [190.0, 1.0, ["stol_bilardowy"]],
	"foosball": [55.0, 0.0, ["pilkarzyki"]],
	# szkło i ceramika
	"glass_table": [15.0, 0.0, ["tableGlass", "tableCoffeeGlass", "tableCoffeeGlassSquare"]],
	"mirror": [30.0, 0.0, ["lustro_stojace", "lustro_duch", "szafa_dwudrzwiowa", "toaletka", "toaletka_gwiazdy", "bathroomMirror"]],
	"tv": [15.0, 0.0, ["televisionModern", "telewizor_plaski", "computerScreen"]],
	"crt": [15.0, 0.0, ["televisionVintage", "tv_vintage"]],
	"china_cabinet": [85.0, 0.0, ["witryna", "kredens"]],
	"jars": [12.0, 0.0, ["sloiki", "skrzynka_piwa", "skrzynki"]],
	"vase": [5.0, -1.0, ["wazon", "urna", "lup_piggy", "lup_teeth"]],
	"mug": [0.6, -6.0, ["mug"]],
	"porcelain": [30.0, 0.0, ["toilet", "sink_pedestal", "pisuar_zrodlo"]],
	"aquarium": [80.0, 0.0, ["akwarium", "akwarium_duze", "terrarium_waz"]],
	"fishbowl": [11.0, 0.0, ["akwarium_kula"]],
	"lamp": [5.0, -2.0, ["lampRoundFloor", "lampSquareFloor", "lampRoundTable", "lampSquareTable", "table_lamp", "lampa_stojaca", "lampa_pierscieniowa",
			"neon_lajk"]],
	"glass_art": [22.0, 0.0, ["szklany_lek", "kula_disco"]],
	"bottle": [1.4, -3.0, ["lup_whisky"]],
	# metal
	"appliance": [65.0, 0.0, ["kitchenFridge", "kitchenFridgeLarge", "kitchenFridgeSmall", "lodowka_retro", "lodziarka", "water_cooler",
			"kitchenStove"]],
	"washer": [70.0, 0.0, ["washer", "dryer", "pralka_ladowana", "pralkosuszarka", "frania"]],
	"small_appliance": [10.0, -1.0, ["kitchenMicrowave", "kitchenCoffeeMachine", "mikrofala_retro", "coffee_machine", "kitchen_blender", "ekspres_kawy",
			"zegar_zakladowy", "toaster"]],
	"locker": [40.0, 0.0, ["filing_cabinet", "szafka_bhp", "skrzynka_pocztowa", "szafka_energetyczna", "gazetomat", "skrzynka_0", "skrzynka_1",
			"skrzynka_2", "budka_telefoniczna", "przystanek", "slup_ogloszeniowy"]],
	"safe": [165.0, 2.0, ["sejf_prezesa"]],
	"tools": [45.0, 0.0, ["tool_cart", "workbench"]],
	"machine": [70.0, 1.0, ["tokarka_stolowa", "agregat", "hydrant", "maszyna_do_szycia", "wiertarka", "tool_drill"]],
	"ladder": [8.0, -1.0, ["step_ladder", "rampa_zlozona", "stolik_skladany"]],
	"folding_chair": [5.0, -1.0, ["krzeslo_skladane", "krzeslo_b"]],
	"metal_shelf": [28.0, 0.0, ["storage_shelf", "stojak_rowery", "winda_platforma", "trampolina", "karuzela", "hustawka_ogrodowa", "barierka", "bujak"]],
	"bicycle": [14.0, 0.0, ["rower", "rower_skladany"]],
	"gym_machine": [80.0, 0.0, ["bieznia", "lawka_do_wyciskania", "rower_stacjonarny", "waga_lekarska"]],
	"barrel_metal": [25.0, 0.0, ["beczka_a", "beczka_b", "koksownik"]],
	"keg": [45.0, 0.0, ["beczka_piwa"]],
	"barrel_soup": [95.0, 0.0, ["beczka_zupa"]],
	"dumbbell": [55.0, 1.0, ["hantel_60", "kettlebell"]],
	"barbell": [105.0, 1.0, ["sztanga", "hantle_stojak"]],
	"tank": [8.0, 0.0, ["fire_extinguisher", "rakieta", "napoj_dzwig"]],
	"trophy": [4.0, -2.0, ["puchar", "zloty_trybik", "kandelabr", "lup_watch"]],
	"keys": [0.25, -6.0, ["lup_keys", "wytrychy", "wytrych_auto"]],
	"tool_small": [3.0, -2.0, ["lom", "nozyce", "hak_z_lina", "minigolf"]],
	"cauldron": [60.0, 0.0, ["kociolek", "wanna_lwia"]],
	"armor": [53.0, 0.0, ["zbroja"]],
	"grill": [14.0, 0.0, ["grill", "grill_a", "grill_b"]],
	"cage": [11.0, 0.0, ["klatka_papuga", "klatka_chomik"]],
	"sign": [14.0, 0.0, ["znak_ulica", "znak_30", "znak_zakaz", "znak_uwaga", "parkometr", "pacholek", "parasol", "parasol_plazowy"]],
	"trash_can": [15.0, -1.0, ["trashcan", "trash_bin", "kosz_b", "smietnik_0", "smietnik_1", "smietnik_2", "smietnik_3", "smietnik_4", "kontener_smieci", "kosz_a"]],
	"vending": [140.0, 1.0, ["automat"]],
	"cart": [35.0, 0.0, ["hand_truck", "wozek_schodowy", "katafalk", "wozek_hotdog", "taczka"]],
	"steel_sculpture": [40.0, 0.0, ["jamnik_balonowy"]],
	"mobile": [11.0, -1.0, ["mobil"]],
	# elektronika i zabawki
	"gadget": [0.8, -4.0, ["lup_phone", "lup_remote", "lup_console", "aparat_przed_po", "zagluszacz", "czolowka", "megafon", "pistolet_na_pileczki",
			"kask_z_kamerka", "hard_hat", "rubik_cube", "tasma_pakowa", "klej_kropelka", "smar_silikonowy", "petarda_konfetti", "lup_jewelry",
			"minigolf_pileczka"]],
	"computer": [8.0, -1.0, ["computer_vintage_set", "laptop_open", "laptop", "dmuchawa"]],
	"typewriter": [11.0, 0.0, ["maszyna_do_pisania"]],
	"speaker": [15.0, 0.0, ["speaker", "speakerSmall", "speaker_box", "glosnik_hifi", "kolumna_klubowa", "radio", "radio_retro", "magnetofon"]],
	"pinball": [100.0, 0.0, ["fliper", "szafa_grajaca"]],
	"printer": [72.0, 0.0, ["drukarka"]],
	"server": [80.0, 0.0, ["serwer", "konsola_dj"]],
	# instrumenty
	"piano": [210.0, 1.0, ["pianino", "fortepian"]],
	"guitar": [4.0, 0.0, ["gitara"]],
	"cello": [6.5, 0.0, ["wiolonczela"]],
	"accordion": [10.0, 0.0, ["akordeon"]],
	"organ": [100.0, 0.0, ["fisharmonia"]],
	"record_player": [8.0, 0.0, ["gramofon"]],
	"clock": [47.0, 0.0, ["zegar_stojacy"]],
	# kamień, ziemia, lód
	"stone": [80.0, 1.0, ["popiersie", "aniol_znudzony", "gargulec", "nagrobek_wystawowy", "stolik_marmurowy", "lawka_b", "donica_a", "donica_b", "poidlo"]],
	"gnome": [7.0, -1.0, ["krasnal", "krasnal_a", "krasnal_b", "garden_gnome"]],
	"plant": [8.0, -1.0, ["pottedPlant", "plant_fern", "plant_monstera", "plant_cactus", "plant_succulent", "monstera", "kwietnik", "donica_c", "donica_d",
			"plantSmall1", "plantSmall2", "plantSmall3"]],
	"ice": [80.0, 0.0, ["labedz_z_lodu", "mamut_w_lodzie"]],
	"fish_ice": [29.0, 0.0, ["skrzynka_ryb"]],
	"cake": [17.0, 0.0, ["tort_lodowy"]],
	"meat_cart": [72.0, 0.0, ["wozek_szynek"]],
	# plastik i guma
	"plastic_bin": [4.0, -2.0, ["tote_yellow", "toi_toi", "basenik"]],
	"plastic_barrel": [22.0, 0.0, ["barrel_blue"]],
	"bucket": [11.0, -1.0, ["wiadro_lodow", "odzywka"]],
	"cone": [3.0, -3.0, ["traffic_cone", "pacholek_drogowy"]],
	"inflatable": [3.0, -3.0, ["flaming", "pilka_fitness", "materac", "materac_zlozony", "poduszka_pierdziuszka"]],
	"ball": [1.0, -3.0, ["pilka"]],
	"duck": [0.3, -5.0, ["duck_rubber", "kaczka_wabik"]],
	"tire": [12.0, 0.0, ["opona", "opony", "tires_stack"]],
	"cooler": [75.0, 0.0, ["chlodziarka_klodka"]],
	"paint_can": [3.0, -2.0, ["paint_can_red", "paint_can_white", "paint_can_blue"]],
	"suitcase": [15.0, 0.0, ["walizka"]],
	"umbrellas": [5.0, -1.0, ["parasole"]],
	"office_chair": [13.0, 0.0, ["chairDesk", "office_chair", "fotel_gracza"]],
	"mannequin": [9.0, -1.0, ["manekin", "jednorozec", "globus", "globe"]],
	"trash_bags": [15.0, -1.0, ["worki_smieci"]],
	"chomp_chest": [39.0, 0.0, ["kufer_mimik"]],
}

static var _family_of: Dictionary = {}
static var _streams: Dictionary = {}
static var _node: ItemSounds = null

var _voices: Array[AudioStreamPlayer3D] = []
var _next: int = 0
## Do testu: ile uderzeń zagrało i ostatnie z nich [rodzina, głośność dB, wysokość].
static var played: int = 0
static var last: Array = []


static func family_of_model(model: String) -> String:
	if _family_of.is_empty():
		for f: String in FAMILIES:
			for m: String in FAMILIES[f][2]:
				_family_of[m] = f
	return _family_of.get(model, "")


## Rodzina rzeczy: z napisu GLASS na kartonie, potem z modelu, a w ostateczności z wagi i rozmiaru.
static func family_of(it: Grabbable) -> String:
	if it.label_text == "GLASS":
		return "box_glass"
	var model: String = String(it.get_meta("sound", ""))      # rzeczy z ulicy nie mają sceny modelu (GardenProps)
	if model == "" and it.model != null:
		model = it.model.resource_path.get_file().get_basename()
	var f: String = family_of_model(model)
	return f if f != "" else guess(it.mass, it.size, it.glass)


static func guess(mass: float, size: Vector3, glass: bool) -> String:
	if glass:
		return "vase" if mass < 15.0 else "mirror"
	if mass < 1.5:
		return "gadget"
	if mass < 9.0:
		return "wood_chair" if size[size.max_axis_index()] > 0.6 else "box"
	return "wood_table" if mass < 40.0 else "wood_big"


static func stream(family: String, take: int) -> AudioStream:
	var path: String = DIR % [family, take + 1]
	if not _streams.has(path):
		_streams[path] = load(path) if ResourceLoader.exists(path) else null
	return _streams[path]


## [głośność dB, wysokość] uderzenia o sile dv [m/s] rzeczy o wadze mass.
static func shape(family: String, mass: float, dv: float) -> Vector2:
	var info: Array = FAMILIES[family]
	var power: float = pow(clampf(inverse_lerp(MIN_DV, FULL_DV, dv), 0.0, 1.0), 0.55)
	var heavier: float = log(maxf(mass, 0.1) / float(info[0])) / log(2.0)
	return Vector2(lerpf(QUIET_DB, LOUD_DB, power) + float(info[1]) + clampf(heavier, -2.0, 2.0),
			clampf(1.0 - heavier * 0.07, 0.84, 1.18) * lerpf(1.06, 0.97, power))


## Zagraj uderzenie u tego gracza.
static func hit(it: Grabbable, dv: float) -> void:
	if DisplayServer.get_name() == "headless" and not it.has_meta("sound_test"):
		return
	var cam: Camera3D = it.get_viewport().get_camera_3d()
	if cam != null and cam.global_position.distance_squared_to(it.global_position) > FAR * FAR:
		return
	var scene: Node = it.get_tree().current_scene
	if scene == null:
		return
	if not is_instance_valid(_node) or _node.get_parent() != scene:
		_node = ItemSounds.new()
		_node.name = "ItemSounds"
		scene.add_child(_node)
	var family: String = family_of(it)
	var how: Vector2 = shape(family, it.mass, dv)
	_node._play(family, it.global_position, how.x, how.y * randf_range(0.96, 1.04))


func _play(family: String, at: Vector3, db: float, pitch: float) -> void:
	var s: AudioStream = stream(family, randi() % TAKES)
	if s == null:
		return
	played += 1
	last = [family, db, pitch]
	var p: AudioStreamPlayer3D = _voice()
	p.stream = s
	p.volume_db = db
	p.max_db = minf(db + 3.0, 0.0)      # tuż przy uchu lekkie stuknięcie zostaje lekkie
	p.pitch_scale = pitch
	p.global_position = at
	p.play()


func _voice() -> AudioStreamPlayer3D:
	for v: AudioStreamPlayer3D in _voices:
		if not v.playing:
			return v
	if _voices.size() < VOICES:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"Effects"
		p.unit_size = 5.0
		p.max_distance = FAR
		add_child(p)
		_voices.append(p)
		return p
	_next = (_next + 1) % VOICES
	return _voices[_next]
