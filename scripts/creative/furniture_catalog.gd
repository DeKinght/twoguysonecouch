class_name FurnitureCatalog
extends RefCounted
## Lista mebli trybu kreatywnego: wszystkie rodzaje z ItemCatalog w działach. Rodzaj bez działu trafia do OTHER, więc nowy mebel
## z katalogu sam pojawia się na liście. Każdy model to osobna pozycja (pięć krzeseł = pięć kart),
## a ten sam model z dwóch rodzajów jest na liście raz - pod rodzajem, który stoi wcześniej.

const OTHER: String = "Misc"
const GROUPS: Array = [
	["Couches & Armchairs", ["kanapa_brazowa", "m_kanapa", "m_sofa_biala", "m_chesterfield", "m_wersalka", "m_futon", "m_kanapa_usta", "m_loza", "m_fotel", "m_fotel_jajo",
		"m_fotel_gracza", "m_pufa", "fotel_biurowy", "kanapa", "kanapa_dluga", "naroznik", "fotel", "krzeslo_biurowe"]],
	["Tables & Chairs", ["m_stol", "m_stolik_kawowy", "m_stolik_marmur", "m_stolik_skladany", "m_krzeslo", "m_krzeslo_skladane", "m_hoker", "m_hoker_barowy", "krzeslo", "hoker",
		"lawka", "stol", "stol_okragly", "stolik_kawowy"]],
	["Wardrobes & Dressers", ["m_szafa", "m_mebloscianka", "m_komoda", "m_szafka_nocna", "m_szafka_rtv", "m_regal", "m_witryna", "m_kredens", "m_sekretarzyk", "m_toaletka",
		"m_toaletka_led", "m_lustro", "m_ubrania", "wieszak", "komoda", "szafka_nocna", "szafka_rtv", "regal", "regal_szeroki", "regal_niski"]],
	["Bedroom", ["m_lozko", "m_lozko_glamour", "lozko", "lozko_pojedyncze", "lozko_pietrowe"]],
	["Kitchen & Bath", ["m_lodowka", "lodowka", "lodowka_mala", "m_chlodziarka", "m_zamrazarka_lody", "m_mikrofalowka", "mikrofalowka", "m_ekspres", "ekspres", "agd_kuchenne",
		"szafka_kuchenna", "m_pralka", "m_pralkosuszarka", "m_frania", "pralka", "m_wanna", "umywalka", "toaleta", "m_grill"]],
	["Electronics & Music", ["m_telewizor", "telewizor", "telewizor_stary", "komputer", "monitor", "radio", "sprzet_audio", "glosnik", "m_kolumna", "m_konsola_dj", "m_szafa_grajaca",
		"m_gramofon", "m_pianino", "m_fortepian", "m_gitara", "m_wiolonczela", "m_akordeon", "m_fisharmonia", "m_maszyna", "m_maszyna_pisania"]],
	["Lamps & Plants", ["m_lampa", "m_lampa_ring", "m_neon", "m_kula_disco", "m_kandelabr", "lampa", "lampka", "lampka_biurkowa", "roslina_doniczkowa", "m_monstera", "m_kwietnik", "roslina"]],
	["Decor & Art", ["m_obraz", "m_obraz_xxl", "m_portret", "m_tlo", "m_popiersie", "m_jamnik", "m_banan", "m_pisuar", "m_smietnik", "m_mobil", "m_szklo", "m_wazon", "m_zegar",
		"m_globus", "m_krasnal", "m_puchar", "m_trybik", "m_jednorozec", "m_manekin", "m_aniol", "dywan", "m_dywan_rulon"]],
	["Sports & Fun", ["m_bilard", "m_pilkarzyki", "m_fliper", "m_rower", "m_rower_skladany", "m_rower_st", "m_bieznia", "m_lawka_sztanga", "m_sztanga", "m_hantel", "m_hantle", "m_kettlebell",
		"m_pilka", "m_worek", "m_odzywka", "m_waga", "m_flaming", "m_lezak", "m_parasol"]],
	["Office & Workshop", ["m_biurko_prezesa", "m_biurko_regulowane", "biurko_drewniane", "biurko", "biurko_narozne", "m_serwer", "m_drukarka", "m_automat", "m_sejf", "szafka_na_dokumenty",
		"dystrybutor_wody", "tablica", "gasnica", "m_szafka_bhp", "m_zegar_zakladowy", "m_tokarka", "stol_warsztatowy", "wozek_narzedziowy", "regal_metalowy", "drabina", "pacholek"]],
	["Pets", ["m_akwarium", "m_akwarium_xl", "m_kula", "m_papuga", "m_chomik", "m_waz", "m_kanapa_psa", "m_buda", "m_drapak", "m_karma", "m_pingwin"]],
	["Boxes & Crates", ["karton", "pudlo", "m_pudlo", "m_paczki", "m_skrzynia", "m_skrzynia_sztuki", "m_skrzynia_cieknie", "m_skrzynia_tyka", "m_skrzynia_szczeka", "m_skrzynia_cicha",
		"m_walizka", "beczka", "m_beczka", "m_beczka_zupy", "paleta", "folia", "pizza", "m_gazety", "m_sloiki", "m_parasole", "kosz", "kosz_duzy"]],
	["Weird Stuff", ["m_kanapa_duch", "m_mimik", "m_zbroja", "m_lustro_duch", "m_lalka", "m_gargulec", "m_kociolek", "m_ksiega", "m_trumna", "m_urna", "m_wieniec", "m_katafalk", "m_nagrobek",
		"m_mamut", "m_labedz", "m_tort_lodowy", "m_ryby", "m_szynki", "m_wiadro_lodow"]],
]
## Bez ogonków, żeby „lozko” znalazło „Łóżko”.
const PLAIN: Dictionary = {"ą": "a", "ć": "c", "ę": "e", "ł": "l", "ń": "n", "ó": "o", "ś": "s", "ź": "z", "ż": "z"}

static var _groups: Array = []


## Działy z zawartością: [nazwa, [{kind, model, name}]].
static func groups() -> Array:
	if not _groups.is_empty():
		return _groups
	var left: Array = ItemCatalog.KINDS.keys()
	var seen: Dictionary = {}
	for g: Array in GROUPS:
		var items: Array = []
		for kind: String in g[1]:
			if left.has(kind):
				left.erase(kind)
				items.append_array(_of_kind(kind, seen))
		_groups.append([g[0], items])
	var rest: Array = []
	for kind: String in left:
		rest.append_array(_of_kind(kind, seen))
	if not rest.is_empty():
		_groups.append([OTHER, rest])
	return _groups


static func _of_kind(kind: String, seen: Dictionary) -> Array:
	var out: Array = []
	for model: String in ItemCatalog.models_for(kind):
		if not seen.has(model) and ResourceLoader.exists(ItemCatalog.model_path(model)):
			seen[model] = true
			out.append({"kind": kind, "model": model, "name": name_of(kind, model)})
	return out


static func name_of(kind: String, model: String) -> String:
	return String((ItemCatalog.EXTRA_MODELS.get(model, {}) as Dictionary).get("name", ItemCatalog.kind_name(kind)))


static func has(kind: Variant, model: Variant) -> bool:
	return kind is String and model is String and ItemCatalog.has_kind(kind) and model in ItemCatalog.models_for(kind)


static func plain(text: String) -> String:
	var out: String = text.to_lower().strip_edges()
	for ch: String in PLAIN:
		out = out.replace(ch, PLAIN[ch])
	return out


## Wszystko, co ma w nazwie albo w dziale szukane słowa.
static func search(text: String) -> Array:
	var words: PackedStringArray = plain(text).split(" ", false)
	var out: Array = []
	for g: Array in groups():
		for it: Dictionary in g[1]:
			var where: String = plain("%s %s %s %s" % [it["name"], g[0], Lang.t(it["name"]), Lang.t(g[0])])      # po angielsku i w języku gracza
			if Array(words).all(func(w: String) -> bool: return where.contains(w)):
				out.append(it)
	return out


## Mebel do postawienia: bez wartości, więc się nie niszczy i nie liczy do szkód (jak rzeczy w Siedzibie).
static func make(kind: String, model: String) -> Grabbable:
	var k: Dictionary = ItemCatalog.KINDS[kind]
	var mass: Array = (ItemCatalog.EXTRA_MODELS.get(model, {}) as Dictionary).get("mass", k.get("mass", [10, 10]))
	var it := (load("res://scenes/items/grabbable.tscn") as PackedScene).instantiate() as Grabbable
	it.model = load(ItemCatalog.model_path(model))
	it.model_scale = ItemCatalog.model_scale(model)
	it.item_name = name_of(kind, model)
	it.mass = (float(mass[0]) + float(mass[1])) * 0.5
	it.value = 0.0
	it.waterproof = ItemCatalog.is_waterproof(kind)
	it.on_wheels = ItemCatalog.flag(kind, "wheels")
	it.roller = ItemCatalog.flag(kind, "roller")
	it.set_meta("furniture", [kind, model])
	return it
