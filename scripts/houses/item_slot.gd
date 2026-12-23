@tool
class_name ItemSlot
extends Marker3D
## Miejsce na rzecz w domu ze zlecenia (stawiasz je ręcznie w scenie domu, w układzie Layouts/...).
##
## Węzeł stoi na PODŁODZE (albo blacie) w miejscu, gdzie ma stać środek rzeczy. Przód rzeczy
## patrzy w stronę niebieskiej osi (+Z) - np. kanapa siedziskiem w stronę +Z. W edytorze
## widać półprzezroczysty podgląd pierwszego modelu z rodzaju.
##
## W DOMU KLIENTA każdy slot układu dostaje losową rzecz swojego rodzaju (model i wartość
## losowane), część z nich jedzie. W DOMU DOCELOWYM slot to albo miejsce, na które trzeba
## postawić przewiezioną rzecz tego samego rodzaju (kontur w grze), albo stoi na nim już
## losowy mebel nowego właściciela. Losowanie robi JobBoard.
##
## `support` - slot, na którym ta rzecz stoi (np. telewizor na szafce RTV, lampka na szafce
## nocnej). Gdy na tamtym slocie nic nie ma, ten też zostaje pusty.

## Rodzaj rzeczy - patrz ItemCatalog.KINDS (tam nazwy, modele, ceny).
@export_enum("kanapa", "kanapa_dluga", "naroznik", "fotel", "krzeslo", "krzeslo_biurowe", "hoker",
		"stol", "stol_okragly", "stolik_kawowy", "komoda", "szafka_nocna", "szafka_rtv", "telewizor",
		"regal", "regal_szeroki", "regal_niski", "lozko", "lozko_pojedyncze", "lozko_pietrowe",
		"biurko", "biurko_narozne", "lodowka", "lodowka_mala", "pralka", "lampa", "lampka", "roslina",
		"glosnik", "monitor", "radio", "mikrofalowka", "ekspres", "wieszak", "lawka", "kosz",
		"karton", "szafka_kuchenna", "umywalka", "toaleta", "szafka_na_dokumenty", "dystrybutor_wody",
		"tablica", "gasnica", "dywan", "drabina", "regal_metalowy", "wozek_narzedziowy",
		"stol_warsztatowy", "beczka", "paleta", "pacholek", "folia", "pizza",
		"kanapa_brazowa", "fotel_biurowy", "biurko_drewniane", "telewizor_stary", "komputer",
		"sprzet_audio", "agd_kuchenne", "lampka_biurkowa", "roslina_doniczkowa", "kosz_duzy",
		"pudlo",
		"m_kanapa", "m_fotel", "m_stolik_kawowy", "m_szafka_rtv", "m_telewizor", "m_regal",
		"m_witryna", "m_lampa", "m_zegar", "m_pianino", "m_akwarium", "m_lodowka",
		"m_pralka", "m_mikrofalowka", "m_stol", "m_krzeslo", "m_lozko", "m_szafa",
		"m_komoda", "m_szafka_nocna", "m_toaletka", "m_lustro", "m_gitara", "m_puchar",
		"m_hantle", "m_rower", "m_maszyna", "m_manekin", "m_walizka", "m_skrzynia",
		"m_obraz", "m_grill", "m_pudlo", "m_gramofon", "m_wazon",
		"m_gazety", "m_sloiki", "m_krasnal", "m_maszyna_pisania", "m_parasole",
		"m_sofa_biala", "m_stolik_marmur", "m_fotel_jajo", "m_lampa_ring", "m_tlo", "m_neon",
		"m_popiersie", "m_ubrania", "m_lozko_glamour", "m_toaletka_led", "m_ekspres", "m_paczki",
		"m_lezak", "m_flaming", "m_parasol", "m_hoker", "m_chesterfield", "m_wanna", "m_kredens", "m_sekretarzyk", "m_wiolonczela", "m_globus",
		"m_fortepian", "m_mebloscianka", "m_wersalka", "m_kwietnik", "m_akordeon", "m_frania",
		"m_futon", "m_pralkosuszarka", "m_stolik_skladany", "m_krzeslo_skladane", "m_rower_skladany", "m_monstera",
		"m_automat", "m_biurko_regulowane", "m_pilkarzyki", "m_pufa", "m_serwer", "m_drukarka", "m_jednorozec", "m_fotel_gracza",
		"m_smietnik", "m_jamnik", "m_banan", "m_pisuar", "m_mobil", "m_szklo", "m_obraz_xxl", "m_kanapa_usta", "m_skrzynia_sztuki",
		"m_kula_disco", "m_szafa_grajaca", "m_bilard", "m_beczka", "m_hoker_barowy", "m_konsola_dj", "m_kolumna", "m_fliper", "m_loza",
		"m_skrzynia_cieknie", "m_skrzynia_tyka", "m_skrzynia_szczeka", "m_skrzynia_cicha", "m_chlodziarka", "m_dywan_rulon", "m_beczka_zupy",
		"m_sejf", "m_biurko_prezesa", "m_portret", "m_trybik", "m_zegar_zakladowy", "m_szafka_bhp", "m_tokarka",
		"m_labedz", "m_mamut", "m_tort_lodowy", "m_ryby", "m_szynki", "m_wiadro_lodow", "m_zamrazarka_lody", "m_pingwin",
		"m_trumna", "m_urna", "m_wieniec", "m_fisharmonia", "m_katafalk", "m_aniol", "m_kandelabr", "m_nagrobek",
		"m_hantel", "m_sztanga", "m_kettlebell", "m_pilka", "m_bieznia", "m_lawka_sztanga", "m_rower_st", "m_waga", "m_worek", "m_odzywka",
		"m_akwarium_xl", "m_kula", "m_papuga", "m_chomik", "m_waz", "m_kanapa_psa", "m_buda", "m_drapak", "m_karma",
		"m_kanapa_duch", "m_mimik", "m_zbroja", "m_lustro_duch", "m_lalka", "m_gargulec", "m_kociolek", "m_ksiega") var kind: String = "karton":
	set(v):
		kind = v
		_refresh_preview()
## Dawniej: szansa, że w domu klienta coś tu stoi. Teraz zlecenia stawiają rzeczy we wszystkich
## slotach - pole zostaje tylko dla zgodności ze scenami.
@export_range(0.0, 1.0, 0.05) var fill_chance: float = 0.85
## Na czym stoi (inny ItemSlot). Puste = na podłodze / blacie w miejscu węzła.
@export_node_path("ItemSlot") var support: NodePath:
	set(v):
		support = v
		_refresh_preview()
## Tylko te modele (nazwy plików z assets/models/furniture albo nowe_assety, bez .glb).
## Puste = dowolny z rodzaju.
@export var only_models: PackedStringArray = PackedStringArray():
	set(v):
		only_models = v
		_refresh_preview()

const PREVIEW_COLOR := Color(0.55, 0.85, 1.0, 0.45)


func _ready() -> void:
	if Engine.is_editor_hint():
		_refresh_preview()


func support_slot() -> ItemSlot:
	if support.is_empty():
		return null
	return get_node_or_null(support) as ItemSlot


## Pierwszy model, który może tu stanąć (do podglądu).
func preview_model() -> String:
	var models: Array[String] = ItemCatalog.models_for(kind, only_models)
	return models[0] if not models.is_empty() else ""


# --- Podgląd w edytorze (węzły bez właściciela - nie zapisują się w scenie) -----------------

func _refresh_preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	var old: Node = get_node_or_null("EditorPreview")
	if old != null:
		old.free()
	var holder := Node3D.new()
	holder.name = "EditorPreview"
	add_child(holder)
	var model_name: String = preview_model()
	var base: float = 0.0
	var sup: ItemSlot = support_slot()
	if sup != null and sup != self:
		var sup_model: String = sup.preview_model()
		base = ItemCatalog.model_size(sup_model).y if sup_model != "" else 0.0
		holder.position.y = to_local(sup.global_position).y + base  # na wierzchu tamtej rzeczy
	var label := Label3D.new()
	label.text = ItemCatalog.kind_name(kind)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.004
	label.font_size = 48
	label.outline_size = 10
	label.no_depth_test = true
	label.modulate = Color(0.75, 0.92, 1.0)
	holder.add_child(label)
	if model_name == "":
		label.text += " (brak modelu!)"
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = PREVIEW_COLOR
	var visual: Node3D = (load(ItemCatalog.model_path(model_name)) as PackedScene).instantiate()
	visual.scale = Vector3.ONE * ItemCatalog.model_scale(model_name)
	holder.add_child(visual)
	for mi: Node in visual.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat
	var box: AABB = ItemCatalog.model_aabb(model_name)
	var c: Vector3 = box.get_center()
	visual.position = -Vector3(c.x, box.position.y, c.z)  # podstawa na węźle, środek w osi
	label.position = Vector3(0, box.size.y + 0.25, 0)
	# Strzałka "przód" (+Z) na podłodze.
	var arrow := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.3, 0.3, 0.02)
	arrow.mesh = prism
	arrow.material_override = mat
	arrow.rotation = Vector3(-PI * 0.5, 0, 0)
	arrow.position = Vector3(0, 0.03, box.size.z * 0.5 + 0.25)
	holder.add_child(arrow)
