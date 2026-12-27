extends Node3D
## Pokoje i rzeczy na parapet do okien budynków tła (shaders/building.gdshaderinc: window_glass).
## Umeblowane pokoje z modeli gry -> zdjęcia "przez okno": ściany z tym, co przy nich stoi, i osobno meble wycięte
## na przezroczystym tle (środek pokoju, bliżej okna); dalej tools/textures/windows.py składa z tego
## assets/models/buildings/okna_pokoje.webp, okna_meble.webp i okna_parapet.png.
## xvfb-run ... godot --path . res://tools/preview/window_rooms.tscn -- <katalog> pokoje|parapet [część] [z ilu] [nr ...]
##
## Pokój ma 3,2 x 2,7 x 3,6 m (te same liczby w shaderze). Układ: x w prawo, y w górę, z w głąb od szyby.

const ROOM := Vector3(3.2, 2.7, 3.6)
const EYE: float = 4.0          ## kamera tyle przed szybą (EYE w shaderze i w windows.py)
const PX := Vector2i(2048, 1728)
const WALL_Z: float = 2.8       ## co zaczyna się dalej, zostaje na zdjęciu ściany
const NEAR_Z: float = 2.1       ## meble ze środkiem bliżej są w warstwie przy oknie
const L: float = -100.0         ## x przy lewej ścianie
const R: float = 100.0          ## przy prawej ścianie / przy tylnej (z)
const TEX: String = "res://assets/textures/wnetrza/%s.jpg"

## walls / floor: tekstura, ile metrów ma jej powtórzenie, kolor. items: [model, x, z, obrót (stopnie, 0 = przodem do okna), y].
const ROOMS: Array = [
	{"name": "salon_prl", "walls": ["tapeta_prl", 1.2, "ffffff"], "floor": ["podloga_parkiet", 1.6, "ffffff"], "lamp": "ffd9a0",
		"items": [["rugRectangle", 1.7, 1.9, 0], ["mebloscianka", 1.15, R, 0], ["wersalka", R, 1.75, -90], ["stolik_kawowy", 1.5, 1.7, 90],
			["kwietnik", 2.75, R, 0], ["televisionVintage", L, 1.5, 60, 0.49], ["szafka_rtv_debowa", L, 1.5, 90]]},
	{"name": "salon_nowy", "walls": ["farba", 1.5, "8fa3a8"], "floor": ["podloga_panele", 1.6, "ffffff"], "lamp": "fff0d8",
		"items": [["rugRounded", 1.5, 1.9, 0], ["sofa_modulowa", 1.45, R, 0], ["monstera", R, R, 0], ["stolik_marmurowy", 1.4, 1.75, 0],
			["szafka_rtv_debowa", L, 1.2, 90], ["telewizor_plaski", L, 1.2, 90, 0.49], ["lampa_stojaca", L, R, 0], ["obraz_plamy", 1.5, R, 0, 1.1]]},
	{"name": "kuchnia", "walls": ["plytki_metro", 1.0, "ffffff"], "floor": ["plytki_szachownica", 1.2, "ffffff"], "lamp": "fff2dc",
		"items": [["kitchenCabinet", 0.45, R, 0], ["kitchenSink", 1.3, R, 0], ["kitchenStove", 2.1, R, 0], ["lodowka_retro", R, R, 0],
			["kitchenCabinetUpperDouble", 0.55, R, 0, 1.5], ["kitchenCabinetUpper", 1.4, R, 0, 1.5], ["hoodModern", 2.1, R, 0, 1.45],
			["stol_jadalny", 1.55, 1.5, 0], ["krzeslo_drewniane", 1.1, 2.2, 0], ["krzeslo_drewniane", 2.0, 2.2, 0],
			["wazon", 1.55, 1.5, 0, 0.76], ["mikrofala_retro", 0.45, R, 0, 0.9]]},
	{"name": "sypialnia", "walls": ["tapeta_retro", 1.4, "ffffff"], "floor": ["wykladzina", 1.5, "c9b8a8"], "lamp": "ffcf94",
		"items": [["lozko_malzenskie", 1.6, R, 0], ["szafka_nocna", 0.42, R, 0], ["szafka_nocna", 2.78, R, 0],
			["lampRoundTable", 0.42, 3.35, 0, 0.53], ["lampRoundTable", 2.78, 3.35, 0, 0.53], ["obraz_ona", 1.3, R, 0, 1.45], ["obraz_on", 1.95, R, 0, 1.45],
			["toaletka", L, 1.1, 90]]},
	{"name": "biblioteka", "walls": ["farba", 1.5, "4d6b54"], "floor": ["podloga_stara", 1.6, "ffffff"], "lamp": "ffc985",
		"items": [["regal_ksiazki", 0.5, R, 0], ["regal_ksiazki", 1.45, R, 0], ["regal_ksiazki", 2.4, R, 0], ["regal_ksiazki", R, 2.4, -90],
			["biurko_prezesa", 1.45, 2.1, 180], ["globus", L, 2.2, 0], ["fotel_uszak", 2.55, 1.2, -60], ["lampRoundTable", 0.95, 2.1, 0, 0.8]]},
	{"name": "gracz", "walls": ["farba", 1.5, "4a4668"], "floor": ["podloga_panele", 1.6, "8a8a94"], "lamp": "c890ff",
		"items": [["biurko_regulowane", 1.3, R, 0], ["computerScreen", 1.0, 3.2, 0, 0.78], ["computerScreen", 1.65, 3.2, 0, 0.78], ["fotel_gracza", 1.35, 2.35, 160],
			["fliper", R, 2.7, -90], ["neon_lajk", 1.35, R, 0, 1.65], ["kolumna_klubowa", L, R, 0], ["szafka_rtv_debowa", L, 1.4, 90], ["televisionVintage", L, 1.4, 60, 0.49],
			["serwer", 2.35, R, 0]]},
	{"name": "jadalnia", "walls": ["boazeria", 1.4, "ffffff"], "floor": ["podloga_parkiet", 1.6, "d8c0a8"], "lamp": "ffd9a0",
		"items": [["kredens", 0.75, R, 0], ["witryna", 2.05, R, 0], ["zegar_stojacy", R, R, 0], ["rugRectangle", 1.6, 1.7, 0], ["stol_jadalny", 1.6, 1.65, 0],
			["krzeslo_drewniane", 1.15, 2.3, 0], ["krzeslo_drewniane", 2.05, 2.3, 0], ["krzeslo_drewniane", 0.55, 1.6, 90], ["krzeslo_drewniane", 2.7, 1.6, -90], ["wazon", 1.6, 1.65, 0, 0.76]]},
	{"name": "dzieciecy", "walls": ["farba", 1.5, "e8b9a0"], "floor": ["podloga_panele", 1.6, "ffffff"], "lamp": "fff0d0",
		"items": [["bedBunk", 0.75, R, 0], ["jednorozec", 2.4, 2.5, -25], ["rugRound", 2.0, 1.7, 0], ["pudlo_jej", 1.55, 1.5, 20], ["gitara", 1.75, R, 0], ["komoda_szuflady", R, 1.4, -90],
			["akwarium_kula", R, 1.4, 0, 0.87], ["obraz_kratka", 2.4, R, 0, 1.2]]},
	{"name": "silownia", "walls": ["farba", 1.5, "a8a49c"], "floor": ["linoleum", 1.5, "6a6a70"], "lamp": "f4f6ff",
		"items": [["bieznia", 0.7, 2.4, 180], ["worek_treningowy", 2.55, 2.9, 0], ["hantle_stojak", 1.75, R, 0], ["pilka_fitness", 2.6, 1.6, 0], ["lustro_stojace", 1.75, R, 0, 0.75],
			["lawka_do_wyciskania", 1.6, 1.7, 90]]},
	{"name": "babcia", "walls": ["tapeta_ona", 1.2, "ffffff"], "floor": ["podloga_stara", 1.6, "ffffff"], "lamp": "ffca88",
		"items": [["rugRounded", 1.6, 1.9, 0], ["fotel_uszak", 1.0, 2.7, 15], ["lampa_stojaca", L, R, 0], ["zegar_stojacy", 1.75, R, 0], ["sekretarzyk", 2.55, R, 0],
			["televisionVintage", R, 1.5, -60, 0.51], ["skrzynia_wiano", R, 1.5, -90], ["kwietnik", L, 1.5, 0], ["portret_prezesa", 0.95, R, 0, 1.45], ["maszyna_do_szycia", 2.55, R, 0, 1.09]]},
	{"name": "muzyczny", "walls": ["farba", 1.5, "b46a4c"], "floor": ["podloga_parkiet", 1.6, "ffffff"], "lamp": "ffd296",
		"items": [["pianino", 1.0, R, 0], ["wiolonczela", 2.15, R, 0], ["gitara", 2.7, R, 0], ["rugRound", 1.6, 1.8, 0], ["szafa_grajaca", R, 2.3, -90], ["pufa", 1.0, 2.4, 0],
			["stolik_kawowy", L, 1.3, 90], ["gramofon", L, 1.3, 90, 0.42], ["obraz_plamy", 1.0, R, 0, 1.28]]},
	{"name": "impreza", "walls": ["farba", 1.5, "6b3f70"], "floor": ["podloga_panele", 1.6, "70605c"], "lamp": "ff70c0",
		"items": [["konsola_dj", 1.6, 2.9, 0], ["kolumna_klubowa", 0.45, R, 0], ["kolumna_klubowa", 2.75, R, 0], ["kula_disco", 0.95, 2.2, 0], ["beczka_piwa", R, 1.7, 0],
			["kanapa_usta", L, 1.6, 90], ["neon_lajk", 1.6, R, 0, 1.6], ["hoker_barowy", 2.6, 2.4, 0]]},
	{"name": "kartony", "walls": ["farba", 1.5, "d8cdb8"], "floor": ["podloga_stara", 1.6, "ffffff"], "lamp": "ffe6c0",
		"items": [["pudlo_jej", 0.5, 3.1, 8], ["pudlo_jego", 1.05, 3.2, -5], ["pudlo_jej", 0.75, 3.15, 15, 0.36], ["skrzynia_na_sztuke", 2.55, R, 0], ["pudlo_jego", 0.45, 2.3, 30],
			["lampa_stojaca", 1.75, R, 0], ["dywan_rulon", R, 1.7, 90], ["cardboardBoxOpen", 1.55, 2.0, 20], ["krzeslo_drewniane", 1.0, 2.35, 200], ["walizka", 0.5, 1.4, 60], ["parasole", L, 1.9, 0]]},
	{"name": "lazienka", "walls": ["plytki_wzor", 1.2, "ffffff"], "floor": ["mozaika", 1.2, "ffffff"], "lamp": "f2fbff",
		"items": [["wanna_lwia", 1.05, 2.9, 0], ["pralka_ladowana", 2.7, R, 0], ["bathroomSink", R, 1.8, -90], ["bathroomMirror", R, 1.8, -90, 1.2], ["monstera", 2.0, R, 0], ["bathroomCabinet", 1.0, R, 0, 1.3]]},
	{"name": "zwierzeta", "walls": ["farba", 1.5, "7fa07a"], "floor": ["podloga_panele", 1.6, "ffffff"], "lamp": "fff0d0",
		"items": [["drapak", 0.55, R, 0], ["akwarium_duze", 1.75, R, 0], ["klatka_papuga", 2.8, R, 0], ["kanapa_dla_psa", 1.4, 2.0, 0], ["terrarium_waz", R, 1.6, -90, 0.49], ["szafka_rtv_debowa", R, 1.6, -90], ["karma_dla_psa", L, 1.7, 90]]},
	{"name": "glamour", "walls": ["farba", 1.5, "e3a9b4"], "floor": ["podloga_marmur", 1.6, "ffffff"], "lamp": "ffd8e0",
		"items": [["lozko_glamour", 1.25, R, 0], ["toaletka_gwiazdy", R, 2.0, -90], ["neon_lajk", 1.25, R, 0, 1.6], ["stojak_ubran", 2.65, R, 0], ["lampa_pierscieniowa", L, 1.5, 60], ["hoker_zloty", 2.1, 2.0, 0]]},
	# --- biura do wieżowców (warstwy 16-23, building.gdshaderinc: office) ---
	{"name": "biuro", "walls": ["farba", 1.5, "c9d2d6"], "floor": ["wykladzina", 1.5, "7d8894"], "lamp": "f4f8ff", "office": true,
		"items": [["desk_wooden", 0.85, 2.75, 0], ["computerScreen", 0.75, 2.75, 0, 0.75], ["office_chair", 0.9, 3.25, 0], ["desk_wooden", 2.4, 2.75, 0], ["computerScreen", 2.5, 2.75, 0, 0.75], ["office_chair", 2.35, 3.25, 10],
			["desk_wooden", 0.85, 1.35, 180], ["laptop_open", 0.75, 1.35, 180, 0.75], ["office_chair", 0.9, 1.95, 170], ["filing_cabinet", R, 1.5, -90], ["plant_fern", R, 1.5, 0, 1.09],
			["obraz_kratka", 1.6, R, 0, 1.12], ["table_lamp", 1.25, 1.3, 180, 0.75]]},
	{"name": "konferencyjna", "walls": ["boazeria", 1.4, "d8c4a8"], "floor": ["wykladzina", 1.5, "5a6b78"], "lamp": "fff4e0", "office": true,
		"items": [["telewizor_plaski", 1.6, R, 0, 1.05], ["stol_jadalny", 1.6, 2.35, 90], ["stol_jadalny", 1.6, 1.0, 90], ["office_chair", 0.75, 2.75, 90], ["office_chair", 0.75, 1.95, 80], ["office_chair", 0.75, 1.1, 95],
			["office_chair", 2.45, 2.75, -90], ["office_chair", 2.45, 1.95, -100], ["office_chair", 2.45, 1.1, -85], ["laptop_open", 1.6, 2.5, 90, 0.77], ["whiteboard_stand", 0.75, R, 20], ["plant_monstera", R, R, 0],
			["laptop_open", 1.65, 1.2, -90, 0.77]]},
	{"name": "prezes", "walls": ["boazeria", 1.4, "8a5a3c"], "floor": ["podloga_parkiet", 1.6, "b08a68"], "lamp": "ffd9a0", "office": true,
		"items": [["portret_prezesa", 1.55, R, 0, 1.35], ["biurko_prezesa", 1.55, 2.45, 0], ["fotel_uszak", 1.5, 3.1, 0], ["popiersie", L, R, 0], ["sejf_prezesa", R, R, 0], ["globus", R, 1.9, 0], ["sofa_chesterfield", L, 1.5, 90],
			["puchar", 2.95, 3.3, 0, 1.47], ["rugRectangle", 1.6, 1.8, 0], ["lampRoundTable", 0.95, 2.45, 0, 0.78]]},
	{"name": "socjalny", "walls": ["farba", 1.5, "d9c489"], "floor": ["linoleum", 1.5, "a9a49a"], "lamp": "fff2dc", "office": true,
		"items": [["kitchenCabinet", 0.45, R, 0], ["kitchenSink", 1.3, R, 0], ["kitchenCabinet", 2.1, R, 0], ["lodowka_retro", R, R, 0], ["kitchenCabinetUpperDouble", 0.6, R, 0, 1.5], ["kitchenCabinetUpper", 1.6, R, 0, 1.5],
			["ekspres_kawy", 0.45, R, 0, 0.9], ["mikrofala_retro", 2.05, R, 0, 0.9], ["tableRound", 1.45, 1.75, 0], ["krzeslo_drewniane", 0.65, 1.8, 90], ["krzeslo_drewniane", 2.25, 1.8, -90], ["water_cooler", R, 1.9, -90],
			["pizza_boxes", 1.45, 1.75, 15, 0.76], ["automat", L, 1.5, 90]]},
	{"name": "archiwum", "walls": ["farba", 1.5, "b9c0a8"], "floor": ["linoleum", 1.5, "8c8a80"], "lamp": "eef6ff", "office": true,
		"items": [["filing_cabinet", 0.35, R, 0], ["filing_cabinet", 0.98, R, 0], ["filing_cabinet", 1.61, R, 0], ["storage_shelf", 2.4, R, 0], ["box_taped", 0.35, 3.1, 5, 1.09], ["box_taped", 0.98, 3.1, -8, 1.09], ["box_open", 1.6, 3.1, 12, 1.09],
			["drukarka", L, 1.9, 90], ["rek_pudla_akta", 2.5, 1.7, -15], ["box_taped", 2.6, 2.3, 20], ["trash_bin", 1.45, 2.3, 0], ["step_ladder", R, 2.9, -60]]},
	{"name": "startup", "walls": ["farba", 1.5, "e08a5a"], "floor": ["podloga_panele", 1.6, "ffffff"], "lamp": "fff6e8", "office": true,
		"items": [["neon_lajk", 1.6, R, 0, 1.6], ["biurko_regulowane", 0.85, R, 0], ["computerScreen", 0.85, 3.3, 0, 0.78], ["fotel_gracza", 0.85, 2.7, 165], ["pilkarzyki", 2.3, 2.5, 90], ["pufa", 0.7, 1.5, 0], ["rugRound", 0.9, 1.6, 0],
			["water_cooler", R, R, 0], ["pilka_fitness", 1.7, 1.35, 0], ["rower_skladany", R, 1.2, -90]]},
	{"name": "biuro_prl", "walls": ["boazeria", 1.4, "c8a880"], "floor": ["podloga_parkiet", 1.6, "c0a080"], "lamp": "ffe2b0", "office": true,
		"items": [["zegar_zakladowy", 1.6, R, 0, 1.25], ["regal_ksiazki", 0.5, R, 0], ["regal_ksiazki", 2.7, R, 0], ["desk_wooden", 1.0, 2.3, 0], ["maszyna_do_pisania", 0.95, 2.3, 0, 0.75], ["office_chair", 1.0, 2.9, 0], ["desk_wooden", 2.45, 1.5, -90],
			["computer_vintage_set", 2.45, 1.4, -90, 0.75], ["office_chair", 1.75, 1.45, 80], ["filing_cabinet", L, 1.3, 90], ["plant_monstera", L, 1.3, 0, 1.09], ["kwietnik", 1.65, R, 0]]},
	{"name": "recepcja", "walls": ["farba", 1.5, "7fa3a6"], "floor": ["podloga_marmur", 1.6, "ffffff"], "lamp": "fff8ec", "office": true,
		"items": [["obraz_plamy", 1.45, R, 0, 1.12], ["sofa_modulowa", 1.15, R, 0], ["monstera", R, R, 0], ["stolik_marmurowy", 1.2, 2.2, 0], ["gazety", 1.2, 2.2, 0, 0.45], ["komoda_szuflady", R, 1.6, -90], ["ekspres_kawy", R, 1.6, -90, 0.87],
			["water_cooler", L, 1.7, 90], ["lampa_stojaca", L, R, 0], ["rugRectangle", 1.4, 2.1, 0]]},
]

## Rzeczy na parapet: [model, obrót, skala]; komórka ma CELL x CELL m, rzecz stoi na jej dolnej krawędzi.
## "@postać" - sąsiad oparty o parapet: [postać, obrót, o ile m podnieść kadr].
const CELL: float = 0.8
const PERSON: float = 1.05       ## to samo dla ludzi
const SILL_PX: int = 512
const SILL: Array = [
	["monstera", 20, 0.5], ["plant_fern", 0, 0.62], ["plant_cactus", 0, 0.6], ["plant_succulent", 30, 0.6],
	["wazon", 0, 1.0], ["krasnal", 0, 0.9], ["akwarium_kula", 0, 1.2], ["sloiki", 0, 1.0],
	["globus", 0, 0.55], ["lampRoundTable", 0, 1.3], ["klatka_papuga", 0, 0.5], ["gramofon", 0, 1.0],
	["@babcia", 42, 0.02], ["@grubas", 40, 0.31], ["@kark", 40, 0.04], ["@czarnababa", 42, 0.29],
]

var out: String = ""


func _ready() -> void:
	var a: Array = Array(OS.get_cmdline_user_args())
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var part: int = int(a[2]) if a.size() > 2 else 0
	var parts: int = int(a[3]) if a.size() > 3 else 1
	var only: Array = a.slice(4).map(func(s: String) -> int: return int(s))
	var list: Array = ROOMS if a[1] == "pokoje" else SILL
	for i in list.size():
		if i % parts != part or (not only.is_empty() and not i in only):
			continue
		if a[1] == "pokoje":
			await _room(i)
		else:
			await _sill(i)
	get_tree().quit()


func _viewport(px: Vector2i, clear: bool) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = px
	vp.transparent_bg = clear
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.positional_shadow_atlas_size = 4096
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	return vp


func _shoot(vp: SubViewport, frames: int, path: String) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(path)


func _plane(root: Node3D, size: Vector2, at: Transform3D, tex: Array) -> void:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	m.mesh = q
	m.transform = at
	var mat := StandardMaterial3D.new()
	if tex[0] != "":
		mat.albedo_texture = load(TEX % tex[0])
		mat.uv1_scale = Vector3(size.x / tex[1], size.y / tex[1], 1)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_color = Color(tex[2])
	mat.roughness = 0.9
	mat.metallic_specular = 0.2
	m.material_override = mat
	root.add_child(m)


func _box(root: Node3D, a: Vector3, b: Vector3, color: String, glow: float = 0.0) -> void:
	var m := MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = b - a
	m.mesh = q
	m.position = (a + b) * 0.5 * Vector3(1, 1, -1)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.roughness = 0.6
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = Color(color)
		mat.emission_energy_multiplier = glow
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.material_override = mat
	root.add_child(m)


static func _model(model: String) -> Node3D:
	if ResourceLoader.exists("res://assets/models/meble/%s.glb" % model) or ItemCatalog.EXTRA_MODELS.has(model):
		return (load(ItemCatalog.model_path(model) if ItemCatalog.EXTRA_MODELS.has(model) else "res://assets/models/meble/%s.glb" % model) as PackedScene).instantiate()
	return (load("res://assets/models/furniture/%s.glb" % model) as PackedScene).instantiate()


## Stawia model tak, żeby środek jego obrysu wypadł w (x, z), a dół na wysokości y; L / R = przy ścianie.
func _put(root: Node3D, e: Array) -> AABB:
	var n: Node3D = _model(e[0])
	var turn := Node3D.new()
	root.add_child(turn)
	turn.add_child(n)
	n.scale = Vector3.ONE * ItemCatalog.model_scale(e[0])
	turn.rotation.y = deg_to_rad(float(e[3]))
	var b: AABB = ItemCatalog.mesh_bounds(turn, root)
	var h: Vector3 = b.size * 0.5
	var x: float = clampf(float(e[1]), h.x + 0.02, ROOM.x - h.x - 0.02)
	var z: float = clampf(float(e[2]), h.z + 0.02, ROOM.z - h.z - 0.02)
	turn.position += Vector3(x, (float(e[4]) if e.size() > 4 else 0.0) + h.y, -z) - b.get_center()
	return AABB(Vector3(x, 0, z) - Vector3(h.x, 0, h.z), b.size)


func _room(i: int) -> void:
	var r: Dictionary = ROOMS[i]
	var vp := _viewport(PX, true)
	var top := Node3D.new()
	vp.add_child(top)
	var root := Node3D.new()                  # ściany
	top.add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	env.environment = e
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.9, 0.9, 1.0)
	e.ambient_light_energy = 0.55
	e.ssao_enabled = true
	e.ssao_radius = 0.6
	e.ssao_intensity = 3.0
	vp.add_child(env)
	var walls: Array = r["walls"]
	var side: Vector2 = Vector2(ROOM.z, ROOM.y)
	_plane(root, Vector2(ROOM.x, ROOM.y), Transform3D(Basis(), Vector3(ROOM.x / 2, ROOM.y / 2, -ROOM.z)), walls)
	_plane(root, side, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, ROOM.y / 2, -ROOM.z / 2)), walls)
	_plane(root, side, Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(ROOM.x, ROOM.y / 2, -ROOM.z / 2)), walls)
	_plane(root, Vector2(ROOM.x, ROOM.z), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(ROOM.x / 2, 0, -ROOM.z / 2)), r["floor"])
	_plane(root, Vector2(ROOM.x, ROOM.z), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(ROOM.x / 2, ROOM.y, -ROOM.z / 2)), ["", 1.0, "f2ede2"])
	for s: Array in [[Vector3(0, 0, ROOM.z - 0.02), Vector3(ROOM.x, 0.09, ROOM.z)], [Vector3(0, 0, 0), Vector3(0.02, 0.09, ROOM.z)], [Vector3(ROOM.x - 0.02, 0, 0), Vector3(ROOM.x, 0.09, ROOM.z)],
			[Vector3(0, ROOM.y - 0.07, ROOM.z - 0.05), ROOM], [Vector3(0, ROOM.y - 0.07, 0), Vector3(0.05, ROOM.y, ROOM.z)], [Vector3(ROOM.x - 0.05, ROOM.y - 0.07, 0), ROOM]]:
		_box(root, s[0], s[1], "ece6d8")
	var groups: Array[Node3D] = []            # przy ścianie, środek pokoju, przy oknie
	for k in 3:
		groups.append(Node3D.new())
		top.add_child(groups[k])
	for it: Array in r["items"]:
		var b: AABB = _put(groups[0], it)
		var flat: bool = String(it[0]).begins_with("rug") or String(it[0]).begins_with("kitchen") or it[0] == "lodowka_retro"
		if b.position.z < WALL_Z and not flat:   # dywany i zabudowa kuchni zostają na zdjęciu ściany i podłogi
			groups[0].get_child(-1).reparent(groups[2 if b.get_center().z < NEAR_Z else 1])
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(1.6, 2.35, -1.9)
	bulb.light_color = Color(r["lamp"])
	bulb.light_energy = 1.7
	bulb.omni_range = 7.0
	bulb.omni_attenuation = 0.8
	bulb.shadow_enabled = true
	bulb.shadow_blur = 2.0
	bulb.light_size = 0.15
	top.add_child(bulb)
	var day := DirectionalLight3D.new()       # dzienne światło wpadające przez okno
	day.rotation_degrees = Vector3(-28, 18, 0)
	day.light_energy = 0.45
	top.add_child(day)
	if r.has("office"):                       # kasetony świetlówek pod sufitem
		for at: Vector3 in [Vector3(0.85, 0, 1.0), Vector3(2.35, 0, 1.0), Vector3(0.85, 0, 2.5), Vector3(2.35, 0, 2.5)]:
			_box(root, Vector3(at.x - 0.62, ROOM.y - 0.03, at.z - 0.17), Vector3(at.x + 0.62, ROOM.y, at.z + 0.17), "ece6d8")
			_box(root, Vector3(at.x - 0.58, ROOM.y - 0.035, at.z - 0.13), Vector3(at.x + 0.58, ROOM.y - 0.029, at.z + 0.13), r["lamp"], 0.9)
	elif r["name"] != "impreza":              # plafon pod sufitem
		var lamp := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.22
		sm.bottom_radius = 0.19
		sm.height = 0.07
		lamp.mesh = sm
		lamp.position = Vector3(1.6, ROOM.y - 0.035, -1.9)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(r["lamp"])
		mat.emission_enabled = true
		mat.emission = Color(r["lamp"])
		mat.emission_energy_multiplier = 0.8
		lamp.material_override = mat
		root.add_child(lamp)
	var cam := Camera3D.new()
	cam.fov = rad_to_deg(2.0 * atan(ROOM.y * 0.5 / EYE))
	cam.position = Vector3(ROOM.x / 2, ROOM.y / 2, EYE)
	cam.near = EYE
	cam.far = 20.0
	vp.add_child(cam)
	cam.make_current()
	for k in 3:                               # reszta mebli tylko rzuca cień
		root.visible = k == 0
		for j in 3:
			for g: GeometryInstance3D in groups[j].find_children("*", "GeometryInstance3D", true, false):
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if j == k else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		await _shoot(vp, 6 if k == 0 else 4, out.path_join("pokoj_%02d_%d.png" % [i, k]))
	vp.free()


func _sill(i: int) -> void:
	var s: Array = SILL[i]
	var vp := _viewport(Vector2i(SILL_PX, SILL_PX), true)
	var root := Node3D.new()
	vp.add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	env.environment = e
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.55
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	root.add_child(sun)
	var name_: String = s[0]
	var at := Vector2(0, 0)
	if name_.begins_with("@"):
		var who: Node3D = (load("res://assets/characters/%s/%s.glb" % [name_.substr(1), name_.substr(1)]) as PackedScene).instantiate()
		root.add_child(who)
		who.rotation.y = deg_to_rad(float(s[1]))
		var ap: AnimationPlayer = who.find_children("*", "AnimationPlayer", true, false)[0]
		var pick: String = ""
		for c: String in ap.get_animation_list():
			if "idle" in c.to_lower() or "stand" in c.to_lower():
				pick = c
		print(name_, " ", ap.get_animation_list(), " -> ", pick)
		if pick != "":
			ap.play(pick)
			ap.seek(0.5, true)
			ap.pause()
		await get_tree().process_frame
		var sk: Skeleton3D = who.find_children("*", "Skeleton3D", true, false)[0]
		var top := Vector3(0, -9, 0)
		for bone in sk.get_bone_count():
			var p: Vector3 = sk.global_transform * sk.get_bone_global_pose(bone).origin
			if p.y > top.y:
				top = p
		at = Vector2(top.x, top.y - PERSON + 0.09 + float(s[2]))
	else:
		var n: Node3D = _model(name_)
		var turn := Node3D.new()
		root.add_child(turn)
		turn.add_child(n)
		n.scale = Vector3.ONE * float(s[2])
		turn.rotation.y = deg_to_rad(float(s[1]))
		var b: AABB = ItemCatalog.mesh_bounds(turn, root)
		at = Vector2(b.get_center().x, b.position.y)
		print(name_, " ", b.size)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = PERSON if name_.begins_with("@") else CELL
	cam.position = Vector3(at.x, at.y + cam.size * 0.5, 5.0)
	vp.add_child(cam)
	cam.make_current()
	await _shoot(vp, 5, out.path_join("parapet_%02d.png" % i))
	vp.free()
